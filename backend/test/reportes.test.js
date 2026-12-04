// Pruebas de los reportes y del historial (tarjeta 17): la aplicacion real, con el emisor de
// tokens local y una base simulada que anota cada consulta.
//
// Aqui se prueba quien entra a que (la matriz de acceso del plan 17, seccion 5), que los
// filtros se validan ANTES de tocar la base, que todo llega a la base como parametro y la
// forma de cada respuesta. Que los numeros sean los correctos contra el esquema real lo
// prueba la suite de integracion (test-integracion/reportes.test.js).
const test = require('node:test');
const assert = require('node:assert/strict');
const { crearApp } = require('../src/app');
const {
  firmar, deRecepcion, deCocina, deAdministracion, levantarEmisor, levantarApp,
} = require('./soporte/emisor');

const ADMINISTRACION = firmar(deAdministracion);
const RECEPCION = firmar(deRecepcion);
const COCINA = firmar(deCocina);

const PERIODO = 'desde=2026-12-01&hasta=2026-12-03';
const REPORTES = ['pedidos', 'productos', 'cancelaciones', 'importes', 'tiempos'].map((r) => `/reportes/${r}?${PERIODO}`);

// Lo que responde la base simulada, segun la consulta. Cada consulta queda anotada.
function baseSimulada() {
  const b = { consultas: [] };
  const FILAS = [
    [/GROUPING\(p\.dia, p\.modalidad, p\.estado\)/, [
      { dia: '2026-12-01', modalidad: null, estado: null, conjunto: 3, cantidad: 2 },
      { dia: '2026-12-03', modalidad: null, estado: null, conjunto: 3, cantidad: 1 },
      { dia: null, modalidad: 'comer_aqui', estado: 'entregado', conjunto: 4, cantidad: 2 },
      { dia: null, modalidad: 'venta_directa', estado: 'entregado', conjunto: 4, cantidad: 1 },
      { dia: null, modalidad: 'comer_aqui', estado: null, conjunto: 5, cantidad: 2 },
      { dia: null, modalidad: 'venta_directa', estado: null, conjunto: 5, cantidad: 1 },
      { dia: null, modalidad: null, estado: 'entregado', conjunto: 6, cantidad: 3 },
      { dia: null, modalidad: null, estado: null, conjunto: 7, cantidad: 3 },
    ]],
    [/FROM producto pr/, [
      { id: 2, nombre: 'Champiñones', categoria: 'pizza', unidades: '1.5' },
      { id: 9, nombre: 'Hawaiana', categoria: 'pizza', unidades: '0.5' },
      { id: 4, nombre: 'Clásica', categoria: 'pizza', unidades: '0' },
    ]],
    [/AS cancelados/, [{ pedidos: 4, cancelados: 1, porcentaje: '25.0' }]],
    [/GROUP BY lower\(btrim\(h\.motivo\)\)/, [{ motivo: 'El cliente se fue', cantidad: 1 }]],
    [/ORDER BY h\.fecha_hora, p\.id/, [{
      id: 7, dia: '2026-12-02', numero: 3, fecha_hora: new Date('2026-12-02T23:10:00Z'), motivo: 'El cliente se fue', usuario_nombre: 'Recepcion de prueba',
    }]],
    [/GROUPING\(e\.dia, e\.modalidad\)/, [
      { dia: '2026-12-01', modalidad: null, conjunto: 1, pedidos: 2, importe: '70.00', promedio: '35.00' },
      { dia: null, modalidad: 'comer_aqui', conjunto: 2, pedidos: 2, importe: '70.00', promedio: '35.00' },
      { dia: null, modalidad: null, conjunto: 3, pedidos: 2, importe: '70.00', promedio: '35.00' },
    ]],
    [/percentile_cont/, [{ tramo: 'registro_inicio', pedidos: 3, mediana: 120, percentil90: 300 }]],
    [/AS con_listo/, [{ con_listo: 3, demorados: 1, porcentaje: '33.3' }]],
    [/SELECT count\(\*\)::int AS total/, [{ total: 2 }]],
    [/SELECT p\.id\s+FROM pedido p/, [{ id: 8 }, { id: 5 }]],
    [/FROM pedido p\s+LEFT JOIN cliente c ON c\.id = p\.cliente_id\s+WHERE p\.id = ANY/, [
      // leerPedidos los devuelve en orden de llegada: primero el 5.
      { id: 5, numero_del_dia: 1, estado: 'entregado', para_llevar: false, observacion: null, total: '45.00', creado_en: new Date('2026-12-01T20:00:00Z'), creado_por_nombre: 'R', cliente_id: 1, cliente_nombre: 'Ana', cliente_celular: '71111111' },
      { id: 8, numero_del_dia: 2, estado: 'cancelado', para_llevar: true, observacion: null, total: '50.00', creado_en: new Date('2026-12-02T20:00:00Z'), creado_por_nombre: 'R', cliente_id: 2, cliente_nombre: 'Beto', cliente_celular: null },
    ]],
    [/FROM detalle_pedido d/, []],
    [/FROM historial_estado\s+WHERE pedido_id = \$1/, [{ estado: 'pendiente', usuario_nombre: 'R', fecha_hora: new Date('2026-12-01T20:00:00Z'), motivo: null }]],
  ];
  b.query = async (sql, parametros = []) => {
    b.consultas.push({ sql, parametros });
    const encontrada = FILAS.find(([patron]) => patron.test(sql));
    if (!encontrada) throw new Error(`consulta no prevista: ${sql.slice(0, 80)}`);
    // Para el historial de un pedido que no existe.
    if (/WHERE p\.id = ANY/.test(sql) && parametros[0].includes(404)) return { rows: [] };
    return { rows: encontrada[1].filter((f) => !(/WHERE p\.id = ANY/.test(sql)) || parametros[0].includes(f.id)) };
  };
  b.connect = async () => { throw new Error('la prueba no deberia abrir una transaccion'); };
  return b;
}

// Una base que no se debe tocar: si una peticion llega a ella, la prueba lo nota.
function baseIntocable() {
  const b = { tocada: false };
  b.query = async () => { b.tocada = true; throw new Error('no deberia llegar a la base'); };
  b.connect = async () => { b.tocada = true; throw new Error('no deberia llegar a la base'); };
  return b;
}

async function llamar(base, metodo, ruta, token, cuerpo) {
  const headers = token ? { authorization: `Bearer ${token}` } : {};
  if (cuerpo !== undefined) headers['content-type'] = 'application/json';
  const r = await fetch(`${base}${ruta}`, { method: metodo, headers, body: cuerpo === undefined ? undefined : JSON.stringify(cuerpo) });
  return { estado: r.status, cuerpo: await r.json() };
}

let emisor;
const abiertas = [];

async function levantar(pool) {
  const api = await levantarApp(crearApp({ pool, autenticar: emisor.autenticar }));
  abiertas.push(api);
  return api.base;
}

test.before(async () => {
  emisor = await levantarEmisor();
});

test.after(() => {
  emisor.cerrar();
  for (const api of abiertas) api.cerrar();
});

// --- la matriz de acceso (plan 17, seccion 5) ---------------------------------------------

const OPERATIVAS = [
  ['GET', '/productos'],
  ['PATCH', '/productos/disponibilidad', { categoria: 'pizza', disponible: false }],
  ['PATCH', '/productos/1/disponibilidad', { disponible: false }],
  ['GET', '/pedidos'],
  ['GET', '/pedidos/1'],
  ['POST', '/pedidos', { paraLlevar: false, cliente: { nombre: 'Ana' }, lineas: [{ productoId: 1, cantidad: 1 }], totalEsperado: 45 }],
  ['POST', '/pedidos/1/lineas', { lineas: [{ productoId: 1, cantidad: 1 }], totalEsperado: 45 }],
  ['PATCH', '/pedidos/1/estado', { estado: 'en_preparacion' }],
  ['POST', '/pedidos/1/cancelacion', { motivo: 'Prueba' }],
];

for (const [metodo, ruta, cuerpo] of OPERATIVAS) {
  test(`administracion recibe 403 en ${metodo} ${ruta}, sin tocar la base (D-82)`, async () => {
    const pool = baseIntocable();
    const base = await levantar(pool);
    const r = await llamar(base, metodo, ruta, ADMINISTRACION, cuerpo);
    assert.equal(r.estado, 403);
    assert.equal(r.cuerpo.error.codigo, 'ROL_SIN_PERMISO');
    assert.equal(pool.tocada, false);
  });
}

test('administracion abre su sesion: /sesion responde su rol', async () => {
  const base = await levantar(baseSimulada());
  const r = await llamar(base, 'GET', '/sesion', ADMINISTRACION);
  assert.equal(r.estado, 200);
  assert.deepEqual(r.cuerpo.roles, ['administracion']);
  assert.equal(r.cuerpo.usuario, 'administracion.demo');
});

for (const [rol, token] of [['recepcion', RECEPCION], ['cocina', COCINA]]) {
  test(`${rol} recibe 403 en los cinco reportes, sin tocar la base`, async () => {
    const pool = baseIntocable();
    const base = await levantar(pool);
    for (const ruta of REPORTES) {
      const r = await llamar(base, 'GET', ruta, token);
      assert.equal(r.estado, 403, ruta);
      assert.equal(r.cuerpo.error.codigo, 'ROL_SIN_PERMISO');
    }
    assert.equal(pool.tocada, false);
  });
}

test('cocina recibe 403 en el historial: trabaja con la cola', async () => {
  const pool = baseIntocable();
  const base = await levantar(pool);
  assert.equal((await llamar(base, 'GET', `/historial?${PERIODO}`, COCINA)).estado, 403);
  assert.equal((await llamar(base, 'GET', '/historial/5', COCINA)).estado, 403);
  assert.equal(pool.tocada, false);
});

test('sin token, las siete rutas nuevas responden 401', async () => {
  const pool = baseIntocable();
  const base = await levantar(pool);
  for (const ruta of [...REPORTES, `/historial?${PERIODO}`, '/historial/5']) {
    const r = await llamar(base, 'GET', ruta);
    assert.equal(r.estado, 401, ruta);
    assert.equal(r.cuerpo.error.codigo, 'TOKEN_AUSENTE');
  }
  assert.equal(pool.tocada, false);
});

test('administracion y recepcion entran al historial; administracion a los cinco reportes', async () => {
  const base = await levantar(baseSimulada());
  for (const ruta of REPORTES) assert.equal((await llamar(base, 'GET', ruta, ADMINISTRACION)).estado, 200, ruta);
  assert.equal((await llamar(base, 'GET', `/historial?${PERIODO}`, ADMINISTRACION)).estado, 200);
  assert.equal((await llamar(base, 'GET', `/historial?${PERIODO}`, RECEPCION)).estado, 200);
  assert.equal((await llamar(base, 'GET', '/historial/5', RECEPCION)).estado, 200);
});

// --- la validacion, antes de la base --------------------------------------------------------

const INVALIDOS = [
  ['sin periodo', '/reportes/pedidos'],
  ['sin "hasta"', '/reportes/pedidos?desde=2026-12-01'],
  ['una fecha con otro formato', '/reportes/pedidos?desde=01/12/2026&hasta=2026-12-03'],
  ['una fecha que no existe', '/reportes/pedidos?desde=2026-02-30&hasta=2026-03-03'],
  ['"desde" posterior a "hasta"', '/reportes/pedidos?desde=2026-12-05&hasta=2026-12-01'],
  ['93 dias', '/reportes/pedidos?desde=2026-09-01&hasta=2026-12-02'],
  ['un filtro que no existe', `/reportes/importes?${PERIODO}&estado=entregado`],
  ['la fecha repetida', `/reportes/tiempos?${PERIODO}&desde=2026-12-02`],
  ['una categoria que no existe', `/reportes/productos?${PERIODO}&categoria=postre`],
  ['un estado que no existe en el historial', `/historial?${PERIODO}&estado=perdido`],
  ['una modalidad que no existe', `/historial?${PERIODO}&modalidad=delivery`],
  ['el numero 0', `/historial?${PERIODO}&numero=0`],
  ['un numero con letras', `/historial?${PERIODO}&numero=3a`],
  ['un cliente vacio', `/historial?${PERIODO}&cliente=%20%20`],
  ['un cliente de 61 caracteres', `/historial?${PERIODO}&cliente=${'a'.repeat(61)}`],
  ['un cliente con un caracter de control', `/historial?${PERIODO}&cliente=An%07a`],
  ['la pagina 0', `/historial?${PERIODO}&pagina=0`],
];

for (const [nombre, ruta] of INVALIDOS) {
  test(`filtro invalido: ${nombre} -> 400 FILTRO_INVALIDO, sin tocar la base`, async () => {
    const pool = baseIntocable();
    const base = await levantar(pool);
    const r = await llamar(base, 'GET', ruta, ADMINISTRACION);
    assert.equal(r.estado, 400);
    assert.equal(r.cuerpo.error.codigo, 'FILTRO_INVALIDO');
    assert.equal(typeof r.cuerpo.error.mensaje, 'string');
    assert.equal(pool.tocada, false);
  });
}

test('el periodo admite 92 dias justos y un solo dia', async () => {
  const base = await levantar(baseSimulada());
  const largo = await llamar(base, 'GET', '/reportes/pedidos?desde=2026-09-02&hasta=2026-12-02', ADMINISTRACION);
  assert.equal(largo.estado, 200);
  assert.equal(largo.cuerpo.periodo.dias, 92);
  assert.equal(largo.cuerpo.porDia.length, 92);
  const corto = await llamar(base, 'GET', '/reportes/pedidos?desde=2026-12-02&hasta=2026-12-02', ADMINISTRACION);
  assert.deepEqual(corto.cuerpo.periodo, { desde: '2026-12-02', hasta: '2026-12-02', dias: 1 });
});

test('el historial de un pedido: id invalido 400, inexistente 404', async () => {
  const base = await levantar(baseSimulada());
  assert.equal((await llamar(base, 'GET', '/historial/abc', ADMINISTRACION)).cuerpo.error.codigo, 'ID_INVALIDO');
  const r = await llamar(base, 'GET', '/historial/404', ADMINISTRACION);
  assert.equal(r.estado, 404);
  assert.equal(r.cuerpo.error.codigo, 'PEDIDO_NO_ENCONTRADO');
});

// --- todo como parametro, y la forma de cada respuesta --------------------------------------

test('cada reporte manda el periodo como parametro, nunca pegado al texto SQL', async () => {
  const pool = baseSimulada();
  const base = await levantar(pool);
  for (const ruta of REPORTES) await llamar(base, 'GET', ruta, ADMINISTRACION);
  assert.equal(pool.consultas.length, 8, "R1 1, R2 1, R3 3, R4 1 y R5 2");
  for (const { sql, parametros } of pool.consultas) {
    assert.ok(!sql.includes('2026-12'), 'ninguna fecha en el texto SQL');
    assert.equal(parametros[0], '2026-12-01');
    assert.equal(parametros[1], '2026-12-03');
  }
});

test('R1: cada dia del periodo, tambien los sin pedidos; el cruce y los totales', async () => {
  const base = await levantar(baseSimulada());
  const { cuerpo } = await llamar(base, 'GET', `/reportes/pedidos?${PERIODO}`, ADMINISTRACION);
  assert.deepEqual(cuerpo.porDia, [
    { dia: '2026-12-01', cantidad: 2 }, { dia: '2026-12-02', cantidad: 0 }, { dia: '2026-12-03', cantidad: 1 },
  ]);
  assert.equal(cuerpo.total, 3);
  assert.deepEqual(cuerpo.porModalidad, { comer_aqui: 2, para_llevar: 0, venta_directa: 1 });
  assert.equal(cuerpo.porEstado.entregado, 3);
  assert.equal(cuerpo.porEstado.cancelado, 0);
  assert.deepEqual(cuerpo.cruce.map((c) => c.modalidad), ['comer_aqui', 'para_llevar', 'venta_directa']);
  assert.equal(cuerpo.cruce[0].porEstado.entregado, 2);
  assert.equal(cuerpo.cruce[0].total, 2);
});

test('R2: la categoria viaja como parametro; los mas y los menos pedidos, con medias', async () => {
  const pool = baseSimulada();
  const base = await levantar(pool);
  const { cuerpo } = await llamar(base, 'GET', `/reportes/productos?${PERIODO}&categoria=pizza`, ADMINISTRACION);
  assert.equal(pool.consultas.at(-1).parametros[2], 'pizza');
  assert.equal(cuerpo.categoria, 'pizza');
  assert.deepEqual(cuerpo.masPedidos.map((p) => p.unidades), [1.5, 0.5, 0]);
  assert.deepEqual(cuerpo.menosPedidos.map((p) => p.nombre), ['Clásica', 'Hawaiana', 'Champiñones']);
  assert.equal(cuerpo.totalUnidades, 2);
  await llamar(base, 'GET', `/reportes/productos?${PERIODO}`, ADMINISTRACION);
  assert.equal(pool.consultas.at(-1).parametros[2], null);
});

test('R3: la lista identifica el pedido por dia y numero, sin el cliente', async () => {
  const base = await levantar(baseSimulada());
  const { cuerpo } = await llamar(base, 'GET', `/reportes/cancelaciones?${PERIODO}`, ADMINISTRACION);
  assert.equal(cuerpo.porcentaje, 25);
  assert.deepEqual(cuerpo.motivos, [{ motivo: 'El cliente se fue', cantidad: 1 }]);
  assert.deepEqual(Object.keys(cuerpo.lista[0]).sort(), ['canceladoPor', 'dia', 'fechaHora', 'id', 'motivo', 'numero']);
  assert.equal(cuerpo.listaCompleta, true);
});

test('R4: los importes en numero, con la aclaracion de que no son cobros', async () => {
  const base = await levantar(baseSimulada());
  const { cuerpo } = await llamar(base, 'GET', `/reportes/importes?${PERIODO}`, ADMINISTRACION);
  assert.match(cuerpo.aclaracion, /no es un registro de cobros/);
  assert.deepEqual(cuerpo.total, { pedidos: 2, importe: 70, promedio: 35 });
  assert.deepEqual(cuerpo.porDia[1], { dia: '2026-12-02', pedidos: 0, importe: 0, promedio: 0 });
  assert.deepEqual(cuerpo.porModalidad.para_llevar, { pedidos: 0, importe: 0, promedio: 0 });
});

test('R5: los cuatro tramos siempre, en orden; sin datos, la mediana es null', async () => {
  const base = await levantar(baseSimulada());
  const { cuerpo } = await llamar(base, 'GET', `/reportes/tiempos?${PERIODO}`, ADMINISTRACION);
  assert.deepEqual(cuerpo.tramos.map((t) => t.tramo), ['registro_inicio', 'inicio_listo', 'listo_entrega', 'registro_entrega']);
  assert.deepEqual(cuerpo.tramos[0], { tramo: 'registro_inicio', pedidos: 3, mediana: 120, percentil90: 300 });
  assert.deepEqual(cuerpo.tramos[1], { tramo: 'inicio_listo', pedidos: 0, mediana: null, percentil90: null });
  assert.deepEqual(cuerpo.demora, { umbralMinutos: 15, conListo: 3, demorados: 1, porcentaje: 33.3 });
});

test('historial: los filtros como parametros, el cliente con los comodines escapados', async () => {
  const pool = baseSimulada();
  const base = await levantar(pool);
  const r = await llamar(base, 'GET',
    `/historial?${PERIODO}&estado=entregado,cancelado&modalidad=para_llevar&numero=12&cliente=50%25_A&pagina=3`, ADMINISTRACION);
  assert.equal(r.estado, 200);
  const cuantos = pool.consultas.find((c) => /AS total/.test(c.sql));
  assert.deepEqual(cuantos.parametros, ['2026-12-01', '2026-12-03', ['entregado', 'cancelado'], ['para_llevar'], 12, '50\\%\\_A']);
  const pagina = pool.consultas.find((c) => /LIMIT \$7 OFFSET \$8/.test(c.sql));
  assert.deepEqual(pagina.parametros.slice(6), [20, 40]);
  assert.ok(!pool.consultas.some((c) => c.sql.includes('50')), 'el texto del cliente no va en el SQL');
});

test('historial: del mas nuevo al mas viejo; el celular, solo para recepcion (D-31)', async () => {
  const base = await levantar(baseSimulada());
  const deAdmin = await llamar(base, 'GET', `/historial?${PERIODO}`, ADMINISTRACION);
  assert.deepEqual(deAdmin.cuerpo.pedidos.map((p) => p.id), [8, 5]);
  assert.deepEqual(
    { total: deAdmin.cuerpo.total, pagina: deAdmin.cuerpo.pagina, porPagina: deAdmin.cuerpo.porPagina, paginas: deAdmin.cuerpo.paginas },
    { total: 2, pagina: 1, porPagina: 20, paginas: 1 });
  assert.equal(deAdmin.cuerpo.pedidos[1].cliente.celular, undefined);
  const deRecepcion = await llamar(base, 'GET', `/historial?${PERIODO}`, RECEPCION);
  assert.equal(deRecepcion.cuerpo.pedidos[1].cliente.celular, '71111111');
  const uno = await llamar(base, 'GET', '/historial/5', ADMINISTRACION);
  assert.equal(uno.cuerpo.pedido.cliente.celular, undefined);
  assert.equal(uno.cuerpo.pedido.historial.length, 1);
});
