// Dos personas que tocan el mismo pedido a la vez, contra un PostgreSQL de verdad
// (tarjeta 15). Casos 6, 7 y 8 del plan.
//
// La regla que se pone a prueba: cada cambio toma la fila del pedido con SELECT ... FOR
// UPDATE (pedidos/estados.js y pedidos/agregar.js). La segunda peticion espera a que la
// primera termine, lee el estado que esta dejo y decide con eso. Nunca quedan los dos
// cambios ni ninguno.
//
// Cada caso repite la carrera sobre DIEZ pedidos a la vez, para que de verdad compitan. Las
// aserciones miran el resultado final en la base, no cual respuesta llego primero.
const test = require('node:test');
const assert = require('node:assert/strict');
const { RECEPCION, COCINA, llamar, ventaDe, prepararEntorno } = require('./soporte/app');

const entorno = prepararEntorno(test);
const VUELTAS = 10;

async function crearPedidos(base, carta, cantidad) {
  const ids = [];
  for (let i = 0; i < cantidad; i++) {
    const r = await llamar(base, 'POST', '/pedidos', RECEPCION, ventaDe(carta.pizza, `Cliente ${i + 1}`));
    assert.equal(r.estado, 201);
    ids.push(r.cuerpo.pedido.id);
  }
  return ids;
}

async function historialDe(pool, id) {
  const { rows } = await pool.query(
    'SELECT estado::text, motivo FROM historial_estado WHERE pedido_id = $1 ORDER BY fecha_hora, id', [id]);
  return rows;
}

test('6. dos «Empezar» de Cocina a la vez sobre el mismo pedido: uno gana y el otro recibe 409', async (t) => {
  const { pool, base, carta } = await entorno.caso(t);
  const ids = await crearPedidos(base, carta, VUELTAS);
  const empezar = (id) => llamar(base, 'PATCH', `/pedidos/${id}/estado`, COCINA, { estado: 'en_preparacion' });

  const pares = await Promise.all(ids.map((id) => Promise.all([empezar(id), empezar(id)])));

  for (const [i, par] of pares.entries()) {
    const id = ids[i];
    assert.deepEqual(par.map((r) => r.estado).sort(), [200, 409], `pedido ${id}`);
    assert.equal(par.find((r) => r.estado === 409).cuerpo.error.codigo, 'TRANSICION_NO_PERMITIDA');
    const { rows: [p] } = await pool.query('SELECT estado::text FROM pedido WHERE id = $1', [id]);
    assert.equal(p.estado, 'en_preparacion');
    assert.deepEqual((await historialDe(pool, id)).map((h) => h.estado), ['pendiente', 'en_preparacion'],
      `el pedido ${id} tiene UN solo paso a en preparacion`);
  }
});

test('7. «Cancelar» de Recepcion y «Empezar» de Cocina a la vez: queda uno de los dos, nunca ambos', async (t) => {
  const { pool, base, carta } = await entorno.caso(t);
  const ids = await crearPedidos(base, carta, VUELTAS);

  const pares = await Promise.all(ids.map((id) => Promise.all([
    llamar(base, 'POST', `/pedidos/${id}/cancelacion`, RECEPCION, { motivo: 'El cliente se fue' }),
    llamar(base, 'PATCH', `/pedidos/${id}/estado`, COCINA, { estado: 'en_preparacion' }),
  ])));

  const finales = { cancelado: 0, en_preparacion: 0 };
  for (const [i, [cancelar, empezar]] of pares.entries()) {
    const id = ids[i];
    assert.deepEqual([cancelar.estado, empezar.estado].sort(), [200, 409], `pedido ${id}`);
    const { rows: [p] } = await pool.query('SELECT estado::text FROM pedido WHERE id = $1', [id]);
    const historial = await historialDe(pool, id);
    if (cancelar.estado === 200) {
      assert.equal(p.estado, 'cancelado');
      assert.deepEqual(historial, [{ estado: 'pendiente', motivo: null }, { estado: 'cancelado', motivo: 'El cliente se fue' }]);
    } else {
      assert.equal(p.estado, 'en_preparacion');
      assert.deepEqual(historial, [{ estado: 'pendiente', motivo: null }, { estado: 'en_preparacion', motivo: null }]);
    }
    finales[p.estado] += 1;
  }
  t.diagnostic(`de ${VUELTAS} carreras: ${finales.cancelado} terminaron canceladas y ${finales.en_preparacion} en preparacion`);
});

test('8. «Agregar» una pizza y «Listo» a la vez: o la pizza entra antes, o se rechaza; el total cuadra', async (t) => {
  const { pool, base, carta } = await entorno.caso(t);
  const ids = await crearPedidos(base, carta, VUELTAS);
  for (const id of ids) {
    const r = await llamar(base, 'PATCH', `/pedidos/${id}/estado`, COCINA, { estado: 'en_preparacion' });
    assert.equal(r.estado, 200);
  }

  // Cocina marca «Listo» con la version que tiene en pantalla, como hace la app (D-37): una
  // linea. Recepcion agrega otra pizza al mismo tiempo.
  const pares = await Promise.all(ids.map((id) => Promise.all([
    llamar(base, 'POST', `/pedidos/${id}/lineas`, RECEPCION, {
      lineas: [{ productoId: carta.otraPizza.id, cantidad: 1 }],
      totalEsperado: carta.otraPizza.precio,
    }),
    llamar(base, 'PATCH', `/pedidos/${id}/estado`, COCINA, { estado: 'listo', version: 1 }),
  ])));

  const ganaron = { agregar: 0, listo: 0 };
  for (const [i, [agregar, listo]] of pares.entries()) {
    const id = ids[i];
    assert.deepEqual([agregar.estado, listo.estado].sort(), [200, 409], `pedido ${id}`);
    const { rows: [p] } = await pool.query(`
      SELECT p.estado::text, p.total::float8 AS total,
             (SELECT count(*)::int FROM detalle_pedido WHERE pedido_id = p.id)             AS lineas,
             (SELECT sum(subtotal)::float8 FROM detalle_pedido WHERE pedido_id = p.id)    AS suma
        FROM pedido p WHERE p.id = $1`, [id]);
    assert.equal(p.total, p.suma, `el total del pedido ${id} es la suma de sus lineas`);

    if (agregar.estado === 200) {
      // La pizza entro antes: Cocina tenia a la vista una version vieja y no lo marca listo
      // sin ver lo agregado.
      assert.equal(listo.cuerpo.error.codigo, 'PEDIDO_CAMBIADO');
      assert.deepEqual({ estado: p.estado, lineas: p.lineas }, { estado: 'en_preparacion', lineas: 2 });
      ganaron.agregar += 1;
    } else {
      // Ya estaba listo: una pizza nueva va en otro pedido.
      assert.equal(agregar.cuerpo.error.codigo, 'AGREGADO_NO_PERMITIDO');
      assert.deepEqual({ estado: p.estado, lineas: p.lineas }, { estado: 'listo', lineas: 1 });
      ganaron.listo += 1;
    }
  }
  t.diagnostic(`de ${VUELTAS} carreras: en ${ganaron.agregar} entro la pizza y en ${ganaron.listo} gano «Listo»`);
});
