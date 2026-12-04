// Los reportes y el historial contra un PostgreSQL de verdad (tarjeta 17). Un juego de datos
// conocido, sembrado directo en la base con sus horas, y cada reporte tiene que devolver los
// numeros calculados a mano (plan 17, seccion 5).
//
// Las horas van en hora de Bolivia (-04). El periodo es del 30-nov al 2-dic; hay un pedido el
// 29-nov y otro el 3-dic a las 00:10 que NO deben contarse, y uno el 2-dic a las 23:30 (ya
// 3-dic en UTC) que SI.
//
//   clave dia    hora  cliente  modalidad   estado          lineas                       total
//   A     30-nov 20:00 Ana      comer aqui  entregado       1 Champinones + extra queso     58
//   B     30-nov 20:30 Beto     para llevar entregado       2 mitad Champ./Hawaiana, 1 Soda 2 L 120
//   C     1-dic  19:00 Caro     comer aqui  cancelado (+3)  1 Clasica                       45
//   D     1-dic  19:10 Dani     para llevar cancelado (+1)  1 Hawaiana                      50
//   E     1-dic  19:20 -        venta dir.  entregado       2 Soda 2 L                      40
//   G     1-dic  20:00 Fede     comer aqui  cancelado (+2)  1 Clasica                       45
//   F     2-dic  23:30 Eva      comer aqui  en preparacion  1 Clasica                       45
//   X     29-nov 21:00 Xime     comer aqui  entregado       1 Champinones (fuera)           50
//   Y     3-dic  00:10 Yago     comer aqui  entregado       1 Hawaiana (fuera)              50
const test = require('node:test');
const assert = require('node:assert/strict');
const { ADMINISTRACION, RECEPCION, llamar, prepararEntorno } = require('./soporte/app');

const entorno = prepararEntorno(test);
const PERIODO = 'desde=2026-11-30&hasta=2026-12-02';

// minutos: desde el registro. "pasos" despues del registro; el primero (pendiente o, en la
// venta directa, entregado) va a la hora del registro, como lo guarda crear.js.
const DATOS = [
  {
    clave: 'A', en: '2026-11-30 20:00', cliente: ['Ana', '71111111'], paraLlevar: false, numero: 1, estado: 'entregado', total: 58,
    lineas: [{ producto: 'Champiñones', cantidad: 1, precio: 50, extras: [{ producto: 'Extra queso', cantidad: 1, precio: 8 }] }],
    // Listo a los 15 minutos JUSTOS: no cuenta como demorado (RF-10 dice "mas de 15").
    pasos: [['en_preparacion', 2], ['listo', 15], ['entregado', 17]],
  },
  {
    clave: 'B', en: '2026-11-30 20:30', cliente: ['Beto'], paraLlevar: true, numero: 2, estado: 'entregado', total: 120,
    lineas: [
      { producto: 'Champiñones', mitad: 'Hawaiana', cantidad: 2, precio: 50 },
      { producto: 'Soda 2 L', cantidad: 1, precio: 20 },
    ],
    pasos: [['en_preparacion', 5], ['listo', 20], ['entregado', 25]],
  },
  {
    clave: 'C', en: '2026-12-01 19:00', cliente: ['Caro'], paraLlevar: false, numero: 1, estado: 'cancelado', total: 45,
    lineas: [{ producto: 'Clásica', cantidad: 1, precio: 45 }],
    pasos: [['cancelado', 3, 'El cliente se fue']],
  },
  {
    clave: 'D', en: '2026-12-01 19:10', cliente: ['Dani'], paraLlevar: true, numero: 2, estado: 'cancelado', total: 50,
    lineas: [{ producto: 'Hawaiana', cantidad: 1, precio: 50 }],
    // El mismo motivo escrito de otra forma: se agrupa con el de C.
    pasos: [['cancelado', 1, '  el CLIENTE se fue ']],
  },
  {
    clave: 'E', en: '2026-12-01 19:20', cliente: null, paraLlevar: null, numero: null, estado: 'entregado', total: 40,
    lineas: [{ producto: 'Soda 2 L', cantidad: 2, precio: 20 }],
    pasos: [],
  },
  {
    clave: 'G', en: '2026-12-01 20:00', cliente: ['Fede'], paraLlevar: false, numero: 3, estado: 'cancelado', total: 45,
    lineas: [{ producto: 'Clásica', cantidad: 1, precio: 45 }],
    pasos: [['cancelado', 2, 'Error al tomar el pedido']],
  },
  {
    clave: 'F', en: '2026-12-02 23:30', cliente: ['Eva'], paraLlevar: false, numero: 1, estado: 'en_preparacion', total: 45,
    lineas: [{ producto: 'Clásica', cantidad: 1, precio: 45 }],
    pasos: [['en_preparacion', 4]],
  },
  {
    clave: 'X', en: '2026-11-29 21:00', cliente: ['Xime'], paraLlevar: false, numero: 1, estado: 'entregado', total: 50,
    lineas: [{ producto: 'Champiñones', cantidad: 1, precio: 50 }],
    pasos: [['en_preparacion', 1], ['listo', 40], ['entregado', 41]],
  },
  {
    clave: 'Y', en: '2026-12-03 00:10', cliente: ['Yago'], paraLlevar: false, numero: 1, estado: 'entregado', total: 50,
    lineas: [{ producto: 'Hawaiana', cantidad: 1, precio: 50 }],
    pasos: [['en_preparacion', 1], ['listo', 50], ['entregado', 55]],
  },
];

async function sembrar(pool) {
  const { rows } = await pool.query('SELECT id, nombre FROM producto');
  const idDe = (nombre) => {
    const p = rows.find((f) => f.nombre === nombre);
    if (!p) throw new Error(`la carta no tiene ${nombre}`);
    return p.id;
  };
  const ids = {};
  for (const d of DATOS) {
    const creado = `${d.en}:00-04`;
    let clienteId = null;
    if (d.cliente) {
      const { rows: [c] } = await pool.query('INSERT INTO cliente (nombre, celular) VALUES ($1, $2) RETURNING id',
        [d.cliente[0], d.cliente[1] ?? null]);
      clienteId = c.id;
    }
    const { rows: [p] } = await pool.query(`
      INSERT INTO pedido (cliente_id, creado_por, creado_por_nombre, estado, total, creado_en, para_llevar, numero_del_dia)
      VALUES ($1, 'sub-recepcion', 'Recepcion de prueba', $2::estado_pedido, $3, $4::timestamptz, $5, $6)
      RETURNING id`, [clienteId, d.estado, d.total, creado, d.paraLlevar, d.numero]);
    ids[d.clave] = p.id;
    for (const l of d.lineas) {
      const { rows: [linea] } = await pool.query(`
        INSERT INTO detalle_pedido (pedido_id, producto_id, producto_mitad_id, cantidad, precio_unitario, subtotal)
        VALUES ($1, $2, $3, $4, $5, $6) RETURNING id`,
      [p.id, idDe(l.producto), l.mitad ? idDe(l.mitad) : null, l.cantidad, l.precio, l.cantidad * l.precio]);
      for (const e of l.extras || []) {
        await pool.query(`
          INSERT INTO detalle_pedido (pedido_id, producto_id, linea_de_id, cantidad, precio_unitario, subtotal)
          VALUES ($1, $2, $3, $4, $5, $6)`, [p.id, idDe(e.producto), linea.id, e.cantidad, e.precio, e.cantidad * e.precio]);
      }
    }
    const pasos = [[d.cliente ? 'pendiente' : 'entregado', 0], ...d.pasos];
    for (const [estado, minutos, motivo] of pasos) {
      const por = estado === 'en_preparacion' || estado === 'listo' ? ['sub-cocina', 'Cocina de prueba'] : ['sub-recepcion', 'Recepcion de prueba'];
      await pool.query(`
        INSERT INTO historial_estado (pedido_id, estado, usuario_id, usuario_nombre, motivo, fecha_hora)
        VALUES ($1, $2::estado_pedido, $3, $4, $5, $6::timestamptz + make_interval(mins => $7))`,
      [p.id, estado, por[0], por[1], motivo ?? null, creado, minutos]);
    }
  }
  return ids;
}

async function preparar(t) {
  const entornoDelCaso = await entorno.caso(t);
  const ids = await sembrar(entornoDelCaso.pool);
  const pedir = async (ruta, token = ADMINISTRACION) => {
    const r = await llamar(entornoDelCaso.base, 'GET', ruta, token);
    assert.equal(r.estado, 200, `${ruta}: ${JSON.stringify(r.cuerpo)}`);
    return r.cuerpo;
  };
  return { ...entornoDelCaso, ids, pedir };
}

test('R1: pedidos por dia, por modalidad y estado, con el borde del dia en hora de Bolivia', async (t) => {
  const { pedir } = await preparar(t);
  const r = await pedir(`/reportes/pedidos?${PERIODO}`);
  assert.deepEqual(r.periodo, { desde: '2026-11-30', hasta: '2026-12-02', dias: 3 });
  assert.deepEqual(r.porDia, [
    { dia: '2026-11-30', cantidad: 2 }, { dia: '2026-12-01', cantidad: 4 }, { dia: '2026-12-02', cantidad: 1 },
  ]);
  assert.equal(r.total, 7);
  assert.deepEqual(r.porModalidad, { comer_aqui: 4, para_llevar: 2, venta_directa: 1 });
  assert.deepEqual(r.porEstado, { pendiente: 0, en_preparacion: 1, listo: 0, entregado: 3, cancelado: 3 });
  assert.deepEqual(r.cruce, [
    { modalidad: 'comer_aqui', porEstado: { pendiente: 0, en_preparacion: 1, listo: 0, entregado: 1, cancelado: 2 }, total: 4 },
    { modalidad: 'para_llevar', porEstado: { pendiente: 0, en_preparacion: 0, listo: 0, entregado: 1, cancelado: 1 }, total: 2 },
    { modalidad: 'venta_directa', porEstado: { pendiente: 0, en_preparacion: 0, listo: 0, entregado: 1, cancelado: 0 }, total: 1 },
  ]);
});

test('R1: un periodo sin pedidos responde ceros, no un error', async (t) => {
  const { pedir } = await preparar(t);
  const r = await pedir('/reportes/pedidos?desde=2026-10-01&hasta=2026-10-02');
  assert.equal(r.total, 0);
  assert.deepEqual(r.porDia, [{ dia: '2026-10-01', cantidad: 0 }, { dia: '2026-10-02', cantidad: 0 }]);
});

test('R2: las mitades cuentan media para cada sabor; sin cancelados; con los no vendidos', async (t) => {
  const { pedir } = await preparar(t);
  const todo = await pedir(`/reportes/productos?${PERIODO}`);
  const de = (nombre) => todo.productos.find((p) => p.nombre === nombre).unidades;
  assert.equal(de('Soda 2 L'), 3);
  assert.equal(de('Champiñones'), 2, '1 entera de A y 2 mitades de B');
  assert.equal(de('Hawaiana'), 1, '2 mitades de B; la de D se cancelo y la de Y es del 3-dic');
  assert.equal(de('Clásica'), 1, 'la de F; C y G se cancelaron');
  assert.equal(de('Extra queso'), 1);
  assert.equal(de('Napolitana'), 0);
  assert.equal(todo.totalUnidades, 8);
  assert.equal(todo.masPedidos[0].nombre, 'Soda 2 L');

  const pizzas = await pedir(`/reportes/productos?${PERIODO}&categoria=pizza`);
  assert.ok(pizzas.productos.every((p) => p.categoria === 'pizza'));
  assert.deepEqual(pizzas.masPedidos.slice(0, 3).map((p) => [p.nombre, p.unidades]),
    [['Champiñones', 2], ['Clásica', 1], ['Hawaiana', 1]]);
  assert.equal(pizzas.masPedidos.length, 10);
  assert.ok(pizzas.menosPedidos.every((p) => p.unidades === 0), 'las 12 pizzas no vendidas van antes');
  assert.equal(pizzas.totalUnidades, 4);
});

test('R3: cancelaciones sobre los pedidos con cliente, motivos agrupados, lista sin el cliente', async (t) => {
  const { pedir, ids } = await preparar(t);
  const r = await pedir(`/reportes/cancelaciones?${PERIODO}`);
  assert.equal(r.pedidos, 6, 'A, B, C, D, F y G: la venta directa no se cuenta');
  assert.equal(r.cancelados, 3);
  assert.equal(r.porcentaje, 50);
  assert.deepEqual(r.motivos, [
    { motivo: 'El cliente se fue', cantidad: 2 },
    { motivo: 'Error al tomar el pedido', cantidad: 1 },
  ]);
  assert.deepEqual(r.lista.map((c) => [c.id, c.dia, c.numero, c.motivo, c.canceladoPor]), [
    [ids.C, '2026-12-01', 1, 'El cliente se fue', 'Recepcion de prueba'],
    [ids.D, '2026-12-01', 2, 'el CLIENTE se fue', 'Recepcion de prueba'],
    [ids.G, '2026-12-01', 3, 'Error al tomar el pedido', 'Recepcion de prueba'],
  ]);
  assert.equal(new Date(r.lista[0].fechaHora).toISOString(), '2026-12-01T23:03:00.000Z');
  assert.ok(!JSON.stringify(r).includes('Caro'), 'ningun nombre de cliente en el reporte');
});

test('R4: importes de los entregados, por dia y por modalidad, con la venta directa', async (t) => {
  const { pedir } = await preparar(t);
  const r = await pedir(`/reportes/importes?${PERIODO}`);
  assert.deepEqual(r.total, { pedidos: 3, importe: 218, promedio: 72.67 });
  assert.deepEqual(r.porDia, [
    { dia: '2026-11-30', pedidos: 2, importe: 178, promedio: 89 },
    { dia: '2026-12-01', pedidos: 1, importe: 40, promedio: 40 },
    { dia: '2026-12-02', pedidos: 0, importe: 0, promedio: 0 },
  ]);
  assert.deepEqual(r.porModalidad, {
    comer_aqui: { pedidos: 1, importe: 58, promedio: 58 },
    para_llevar: { pedidos: 1, importe: 120, promedio: 120 },
    venta_directa: { pedidos: 1, importe: 40, promedio: 40 },
  });
});

test('R5: mediana y percentil 90 de cada tramo; a los 15 minutos justos no es demora', async (t) => {
  const { pedir } = await preparar(t);
  const r = await pedir(`/reportes/tiempos?${PERIODO}`);
  // registro->inicio: A 2, B 5 y F 4 minutos. inicio->listo: A 13 y B 15. listo->entrega: A 2 y
  // B 5. registro->entrega: A 17 y B 25. Percentil 90 continuo, como percentile_cont.
  assert.deepEqual(r.tramos, [
    { tramo: 'registro_inicio', pedidos: 3, mediana: 240, percentil90: 288 },
    { tramo: 'inicio_listo', pedidos: 2, mediana: 840, percentil90: 888 },
    { tramo: 'listo_entrega', pedidos: 2, mediana: 210, percentil90: 282 },
    { tramo: 'registro_entrega', pedidos: 2, mediana: 1260, percentil90: 1452 },
  ]);
  assert.deepEqual(r.demora, { umbralMinutos: 15, conListo: 2, demorados: 1, porcentaje: 50 });
});

test('historial: del mas nuevo al mas viejo, con filtros, y el % del cliente es un % de verdad', async (t) => {
  const { pedir, ids } = await preparar(t);
  const todos = await pedir(`/historial?${PERIODO}`);
  assert.equal(todos.total, 7);
  assert.deepEqual(todos.pedidos.map((p) => p.id), ['F', 'G', 'E', 'D', 'C', 'B', 'A'].map((c) => ids[c]));

  const idsDe = async (filtro) => (await pedir(`/historial?${PERIODO}&${filtro}`)).pedidos.map((p) => p.id);
  assert.deepEqual(await idsDe('estado=cancelado'), [ids.G, ids.D, ids.C]);
  assert.deepEqual(await idsDe('modalidad=venta_directa'), [ids.E]);
  assert.deepEqual(await idsDe('numero=1'), [ids.F, ids.C, ids.A]);
  assert.deepEqual(await idsDe('cliente=ANA'), [ids.A]);
  assert.deepEqual(await idsDe('cliente=a'), [ids.F, ids.D, ids.C, ids.A], 'Eva, Dani, Caro y Ana');
  assert.deepEqual(await idsDe('cliente=%25'), [], 'el % se busca literal, no como comodin');
  assert.deepEqual(await idsDe('estado=entregado&modalidad=comer_aqui,para_llevar'), [ids.B, ids.A]);

  const segunda = await pedir(`/historial?${PERIODO}&pagina=2`);
  assert.deepEqual({ pedidos: segunda.pedidos, total: segunda.total, paginas: segunda.paginas }, { pedidos: [], total: 7, paginas: 1 });
});

test('historial de un pedido: sus lineas y sus cambios; el celular solo para recepcion', async (t) => {
  const { pedir, ids } = await preparar(t);
  const deAdmin = (await pedir(`/historial/${ids.A}`)).pedido;
  assert.equal(deAdmin.cliente.nombre, 'Ana');
  assert.equal(deAdmin.cliente.celular, undefined);
  assert.deepEqual(deAdmin.historial.map((h) => h.estado), ['pendiente', 'en_preparacion', 'listo', 'entregado']);
  assert.equal(deAdmin.lineas[0].extras[0].producto.nombre, 'Extra queso');
  assert.equal((await pedir(`/historial/${ids.A}`, RECEPCION)).pedido.cliente.celular, '71111111');
  const cancelado = (await pedir(`/historial/${ids.C}`)).pedido;
  assert.equal(cancelado.historial.at(-1).motivo, 'El cliente se fue');
});

test('administracion contra la base real: 403 en la cola, sin tocar nada', async (t) => {
  const { base, pool } = await preparar(t);
  const antes = (await pool.query('SELECT count(*)::int AS n FROM historial_estado')).rows[0].n;
  assert.equal((await llamar(base, 'GET', '/pedidos', ADMINISTRACION)).estado, 403);
  assert.equal((await llamar(base, 'POST', '/pedidos/1/cancelacion', ADMINISTRACION, { motivo: 'x' })).estado, 403);
  assert.equal((await pool.query('SELECT count(*)::int AS n FROM historial_estado')).rows[0].n, antes);
});
