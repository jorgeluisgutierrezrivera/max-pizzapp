// Los cinco reportes de Administracion (tarjeta 17). Solo leen.
//
// D-85: los numeros los calcula la base. Cada reporte es SQL parametrizado que agrupa,
// cuenta, suma y saca percentiles; aqui solo se le da forma a la respuesta. Asi los totales
// de la pantalla y los del PDF salen de la misma respuesta y no pueden diferir.
//
// El periodo se filtra por pedido.dia, la fecha de Bolivia en que se registro el pedido (la
// misma del numero del dia, 07_...sql). Un pedido registrado a las 23:50 y entregado a las
// 00:10 cuenta en el dia en que se registro.
//
// Las tres modalidades salen de dos columnas: sin cliente es la venta directa de bebidas
// (D-38); con cliente, para llevar o para comer aqui.
const { diasDe } = require('./filtros');

const MODALIDAD = `CASE WHEN p.cliente_id IS NULL THEN 'venta_directa'
                        WHEN p.para_llevar THEN 'para_llevar'
                        ELSE 'comer_aqui' END`;

const EN_EL_PERIODO = 'p.dia BETWEEN $1::date AND $2::date';

const MODALIDADES = ['comer_aqui', 'para_llevar', 'venta_directa'];
const ESTADOS = ['pendiente', 'en_preparacion', 'listo', 'entregado', 'cancelado'];

// numeric llega de pg como texto; con dos decimales cabe exacto en un numero de JSON.
const aNumero = (texto) => (texto === null || texto === undefined ? 0 : Number(texto));

function ceros(claves) {
  return Object.fromEntries(claves.map((c) => [c, 0]));
}

// --- R1. Pedidos por periodo, modalidad y estado -------------------------------------------
// Un solo recorrido con GROUPING SETS: por dia, el cruce modalidad x estado, cada modalidad,
// cada estado y el total. GROUPING() dice a cual de los conjuntos pertenece cada fila.
const SQL_PEDIDOS = `
  WITH p AS (
    SELECT p.dia, ${MODALIDAD} AS modalidad, p.estado::text AS estado
      FROM pedido p
     WHERE ${EN_EL_PERIODO}
  )
  SELECT p.dia::text AS dia, p.modalidad, p.estado,
         GROUPING(p.dia, p.modalidad, p.estado)::int AS conjunto,
         count(*)::int AS cantidad
    FROM p
   GROUP BY GROUPING SETS ((p.dia), (p.modalidad, p.estado), (p.modalidad), (p.estado), ())`;

// GROUPING(dia, modalidad, estado): un bit por columna que NO agrupa (dia = 4, modalidad = 2,
// estado = 1).
const CONJUNTO = { porDia: 3, cruce: 4, porModalidad: 5, porEstado: 6, total: 7 };

async function reportePedidos(db, periodo) {
  const { rows } = await db.query(SQL_PEDIDOS, [periodo.desde, periodo.hasta]);
  const porDia = new Map(diasDe(periodo).map((d) => [d, 0]));
  const cruce = Object.fromEntries(MODALIDADES.map((m) => [m, ceros(ESTADOS)]));
  const porModalidad = ceros(MODALIDADES);
  const porEstado = ceros(ESTADOS);
  let total = 0;
  for (const f of rows) {
    if (f.conjunto === CONJUNTO.porDia && porDia.has(f.dia)) porDia.set(f.dia, f.cantidad);
    else if (f.conjunto === CONJUNTO.cruce) cruce[f.modalidad][f.estado] = f.cantidad;
    else if (f.conjunto === CONJUNTO.porModalidad) porModalidad[f.modalidad] = f.cantidad;
    else if (f.conjunto === CONJUNTO.porEstado) porEstado[f.estado] = f.cantidad;
    else if (f.conjunto === CONJUNTO.total) total = f.cantidad;
  }
  return {
    porDia: [...porDia].map(([dia, cantidad]) => ({ dia, cantidad })),
    cruce: MODALIDADES.map((modalidad) => ({ modalidad, porEstado: cruce[modalidad], total: porModalidad[modalidad] })),
    porModalidad,
    porEstado,
    total,
  };
}

// --- R2. Productos mas y menos pedidos -------------------------------------------------------
// Unidades por producto en los pedidos no cancelados. Una pizza de dos mitades cuenta media
// para cada sabor: 1 x "mitad Champinones / mitad Hawaiana" suma 0,5 a cada una. Los extras
// y las bebidas cuentan su cantidad. El LEFT JOIN desde producto trae tambien los que no se
// vendieron: son justamente los que la duena quiere ver al final de la lista.
const SQL_PRODUCTOS = `
  WITH lineas AS (
    SELECT d.producto_id, d.producto_mitad_id, d.cantidad
      FROM detalle_pedido d
      JOIN pedido p ON p.id = d.pedido_id
     WHERE ${EN_EL_PERIODO} AND p.estado <> 'cancelado'
  ), unidades AS (
    SELECT producto_id AS id,
           CASE WHEN producto_mitad_id IS NULL THEN cantidad::numeric ELSE cantidad / 2.0 END AS unidades
      FROM lineas
    UNION ALL
    SELECT producto_mitad_id, cantidad / 2.0
      FROM lineas
     WHERE producto_mitad_id IS NOT NULL
  )
  SELECT pr.id, pr.nombre, pr.categoria::text AS categoria,
         COALESCE(sum(u.unidades), 0)::text AS unidades
    FROM producto pr
    LEFT JOIN unidades u ON u.id = pr.id
   WHERE $3::text IS NULL OR pr.categoria::text = $3::text
   GROUP BY pr.id, pr.nombre, pr.categoria
   ORDER BY sum(u.unidades) DESC NULLS LAST, pr.nombre`;

const CUANTOS_EN_CADA_PUNTA = 10;

async function reporteProductos(db, periodo, categoria) {
  const { rows } = await db.query(SQL_PRODUCTOS, [periodo.desde, periodo.hasta, categoria]);
  const productos = rows.map((f) => ({ id: f.id, nombre: f.nombre, categoria: f.categoria, unidades: aNumero(f.unidades) }));
  return {
    categoria,
    productos,
    masPedidos: productos.slice(0, CUANTOS_EN_CADA_PUNTA),
    // Los menos pedidos, del que menos al que mas (los no vendidos primero) y, a igual
    // cantidad, por nombre: la lista se lee igual que la de los mas pedidos.
    menosPedidos: [...productos]
      .sort((a, b) => a.unidades - b.unidades || a.nombre.localeCompare(b.nombre, 'es'))
      .slice(0, CUANTOS_EN_CADA_PUNTA),
    totalUnidades: productos.reduce((s, p) => s + p.unidades, 0),
  };
}

// --- R3. Cancelaciones y motivos -------------------------------------------------------------
// El porcentaje es sobre los pedidos con cliente del periodo: la venta directa nace entregada
// y no se puede cancelar (D-38), asi que contarla bajaria el porcentaje sin motivo.
// Los motivos se agrupan sin distinguir mayusculas ni espacios de los extremos, y cada grupo
// se muestra con la primera forma en que se escribio (no depende de como ordene la base las
// mayusculas). La lista
// identifica cada pedido por su dia y su numero, nunca por el cliente (plan 17, seccion 6).
const SQL_CANCELACIONES_RESUMEN = `
  SELECT count(*) FILTER (WHERE p.cliente_id IS NOT NULL)::int AS pedidos,
         count(*) FILTER (WHERE p.estado = 'cancelado')::int AS cancelados,
         COALESCE(round(100.0 * count(*) FILTER (WHERE p.estado = 'cancelado')
                        / NULLIF(count(*) FILTER (WHERE p.cliente_id IS NOT NULL), 0), 1), 0)::text AS porcentaje
    FROM pedido p
   WHERE ${EN_EL_PERIODO}`;

const SQL_CANCELACIONES_MOTIVOS = `
  SELECT (array_agg(btrim(h.motivo) ORDER BY h.fecha_hora, h.id))[1] AS motivo, count(*)::int AS cantidad
    FROM pedido p
    JOIN historial_estado h ON h.pedido_id = p.id AND h.estado = 'cancelado'
   WHERE ${EN_EL_PERIODO}
   GROUP BY lower(btrim(h.motivo))
   ORDER BY cantidad DESC, motivo`;

const LISTA_MAXIMA = 1000;
const SQL_CANCELACIONES_LISTA = `
  SELECT p.id, p.dia::text AS dia, p.numero_del_dia AS numero, h.fecha_hora, btrim(h.motivo) AS motivo,
         h.usuario_nombre
    FROM pedido p
    JOIN historial_estado h ON h.pedido_id = p.id AND h.estado = 'cancelado'
   WHERE ${EN_EL_PERIODO}
   ORDER BY h.fecha_hora, p.id
   LIMIT ${LISTA_MAXIMA + 1}`;

async function reporteCancelaciones(db, periodo) {
  const parametros = [periodo.desde, periodo.hasta];
  const { rows: [resumen] } = await db.query(SQL_CANCELACIONES_RESUMEN, parametros);
  const { rows: motivos } = await db.query(SQL_CANCELACIONES_MOTIVOS, parametros);
  const { rows: lista } = await db.query(SQL_CANCELACIONES_LISTA, parametros);
  return {
    pedidos: resumen.pedidos,
    cancelados: resumen.cancelados,
    porcentaje: aNumero(resumen.porcentaje),
    motivos,
    lista: lista.slice(0, LISTA_MAXIMA).map((f) => ({
      id: f.id, dia: f.dia, numero: f.numero, fechaHora: f.fecha_hora, motivo: f.motivo, canceladoPor: f.usuario_nombre,
    })),
    listaCompleta: lista.length <= LISTA_MAXIMA,
  };
}

// --- R4. Importes de pedidos entregados -----------------------------------------------------
// La suma de lo REGISTRADO en los pedidos entregados (la venta directa nace entregada). No es
// un registro de cobros: el sistema no registra pagos, y asi se rotula en pantalla y en el PDF.
const SQL_IMPORTES = `
  WITH e AS (
    SELECT p.dia, ${MODALIDAD} AS modalidad, p.total
      FROM pedido p
     WHERE ${EN_EL_PERIODO} AND p.estado = 'entregado'
  )
  SELECT e.dia::text AS dia, e.modalidad, GROUPING(e.dia, e.modalidad)::int AS conjunto,
         count(*)::int AS pedidos,
         COALESCE(sum(e.total), 0)::text AS importe,
         COALESCE(round(avg(e.total), 2), 0)::text AS promedio
    FROM e
   GROUP BY GROUPING SETS ((e.dia), (e.modalidad), ())`;

async function reporteImportes(db, periodo) {
  const { rows } = await db.query(SQL_IMPORTES, [periodo.desde, periodo.hasta]);
  const vacio = () => ({ pedidos: 0, importe: 0, promedio: 0 });
  const porDia = new Map(diasDe(periodo).map((d) => [d, vacio()]));
  const porModalidad = Object.fromEntries(MODALIDADES.map((m) => [m, vacio()]));
  let total = vacio();
  for (const f of rows) {
    const valores = { pedidos: f.pedidos, importe: aNumero(f.importe), promedio: aNumero(f.promedio) };
    if (f.conjunto === 1 && porDia.has(f.dia)) porDia.set(f.dia, valores);
    else if (f.conjunto === 2) porModalidad[f.modalidad] = valores;
    else if (f.conjunto === 3) total = valores;
  }
  return {
    aclaracion: 'Importe registrado de pedidos entregados; no es un registro de cobros.',
    porDia: [...porDia].map(([dia, v]) => ({ dia, ...v })),
    porModalidad,
    total,
  };
}

// --- R5. Tiempos entre estados --------------------------------------------------------------
// Cada pedido con cliente del periodo, con la hora de cada paso tomada de historial_estado.
// Por cada tramo, la mediana y el percentil 90 en segundos, sobre los pedidos que pasaron por
// los dos extremos. La mediana y no el promedio: un pedido olvidado en "listo" una hora no
// debe mover el tiempo tipico.
// "Pasaron los 15 minutos" (RF-10, D-84): de los que llegaron a listo, cuantos tardaron MAS de
// 15 minutos desde el registro; son los que se vieron con la etiqueta «Demorado».
const SQL_TIEMPOS = `
  WITH t AS (
    SELECT p.id, p.creado_en AS registro,
           min(h.fecha_hora) FILTER (WHERE h.estado = 'en_preparacion') AS inicio,
           min(h.fecha_hora) FILTER (WHERE h.estado = 'listo') AS listo,
           min(h.fecha_hora) FILTER (WHERE h.estado = 'entregado') AS entrega
      FROM pedido p
      JOIN historial_estado h ON h.pedido_id = p.id
     WHERE ${EN_EL_PERIODO} AND p.cliente_id IS NOT NULL
     GROUP BY p.id, p.creado_en
  ), tramos AS (
    SELECT 'registro_inicio' AS tramo, extract(epoch FROM inicio - registro) AS s FROM t WHERE inicio IS NOT NULL
    UNION ALL
    SELECT 'inicio_listo', extract(epoch FROM listo - inicio) FROM t WHERE listo IS NOT NULL AND inicio IS NOT NULL
    UNION ALL
    SELECT 'listo_entrega', extract(epoch FROM entrega - listo) FROM t WHERE entrega IS NOT NULL AND listo IS NOT NULL
    UNION ALL
    SELECT 'registro_entrega', extract(epoch FROM entrega - registro) FROM t WHERE entrega IS NOT NULL
  )
  SELECT tramo, count(*)::int AS pedidos,
         round(percentile_cont(0.5) WITHIN GROUP (ORDER BY s)::numeric)::int AS mediana,
         round(percentile_cont(0.9) WITHIN GROUP (ORDER BY s)::numeric)::int AS percentil90
    FROM tramos
   GROUP BY tramo`;

const SQL_DEMORADOS = `
  WITH t AS (
    SELECT p.creado_en AS registro, min(h.fecha_hora) FILTER (WHERE h.estado = 'listo') AS listo
      FROM pedido p
      JOIN historial_estado h ON h.pedido_id = p.id
     WHERE ${EN_EL_PERIODO} AND p.cliente_id IS NOT NULL
     GROUP BY p.id, p.creado_en
  )
  SELECT count(*) FILTER (WHERE listo IS NOT NULL)::int AS con_listo,
         count(*) FILTER (WHERE listo - registro > interval '15 minutes')::int AS demorados,
         COALESCE(round(100.0 * count(*) FILTER (WHERE listo - registro > interval '15 minutes')
                        / NULLIF(count(*) FILTER (WHERE listo IS NOT NULL), 0), 1), 0)::text AS porcentaje
    FROM t`;

const TRAMOS = ['registro_inicio', 'inicio_listo', 'listo_entrega', 'registro_entrega'];

async function reporteTiempos(db, periodo) {
  const parametros = [periodo.desde, periodo.hasta];
  const { rows } = await db.query(SQL_TIEMPOS, parametros);
  const { rows: [d] } = await db.query(SQL_DEMORADOS, parametros);
  const deTramo = new Map(rows.map((f) => [f.tramo, f]));
  return {
    unidad: 'segundos',
    tramos: TRAMOS.map((tramo) => {
      const f = deTramo.get(tramo);
      return { tramo, pedidos: f ? f.pedidos : 0, mediana: f ? f.mediana : null, percentil90: f ? f.percentil90 : null };
    }),
    demora: {
      umbralMinutos: 15,
      conListo: d.con_listo,
      demorados: d.demorados,
      porcentaje: aNumero(d.porcentaje),
    },
  };
}

module.exports = {
  MODALIDAD, reportePedidos, reporteProductos, reporteCancelaciones, reporteImportes, reporteTiempos,
};
