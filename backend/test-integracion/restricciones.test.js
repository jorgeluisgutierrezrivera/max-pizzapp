// Las restricciones del esquema, ejecutadas por PostgreSQL (tarjeta 15). Casos 3 y 9 del
// plan.
//
// La API ya valida todo antes de escribir; estas reglas son la ultima linea: lo que quiera
// que llegue a la base por otro camino (una migracion, una consulta a mano, un error futuro
// del codigo) tambien choca con ellas. Por eso aqui se inserta DIRECTO en la base, sin la
// API, y se espera el rechazo con su codigo y el nombre de la restriccion.
const test = require('node:test');
const assert = require('node:assert/strict');
const { RECEPCION, llamar, ventaDe, prepararEntorno } = require('./soporte/app');

const entorno = prepararEntorno(test);

// Un rechazo de PostgreSQL: su codigo SQLSTATE y la restriccion que lo provoco.
function rechazo(code, constraint) {
  return (err) => {
    assert.equal(err.code, code, err.message);
    assert.equal(err.constraint, constraint, err.message);
    return true;
  };
}

const VIOLA_UNIQUE = '23505';
const VIOLA_CHECK = '23514';

test('3. un numero del dia repetido lo rechaza la base; el mismo numero otro dia, no', async (t) => {
  const { pool, base, carta } = await entorno.caso(t);
  const venta = await llamar(base, 'POST', '/pedidos', RECEPCION, ventaDe(carta.pizza, 'Numero uno'));
  assert.equal(venta.cuerpo.pedido.numero, 1);
  const { rows: [cliente] } = await pool.query("INSERT INTO cliente (nombre) VALUES ('A mano') RETURNING id");

  const insertar = (creadoEn) => pool.query(`
    INSERT INTO pedido (cliente_id, creado_por, creado_por_nombre, estado, total, para_llevar,
                        numero_del_dia, creado_en)
    VALUES ($1, 'prueba', 'Prueba', 'pendiente', 45, false, 1, ${creadoEn})`, [cliente.id]);

  await assert.rejects(insertar('now()'), rechazo(VIOLA_UNIQUE, 'pedido_numero_del_dia_unico'));
  await insertar("now() - interval '1 day'");
});

test('9. las reglas de dominio las hace cumplir la base aunque se salte la API', async (t) => {
  const { pool, base, carta } = await entorno.caso(t);
  const venta = await llamar(base, 'POST', '/pedidos', RECEPCION, ventaDe(carta.pizza, 'Con restricciones'));
  const pedido = venta.cuerpo.pedido.id;
  const pizza = carta.pizza.id;

  const linea = (cantidad, precio, subtotal, mitad = null) => pool.query(`
    INSERT INTO detalle_pedido (pedido_id, producto_id, producto_mitad_id, cantidad, precio_unitario, subtotal)
    VALUES ($1, $2, $3, $4, $5, $6)`, [pedido, pizza, mitad, cantidad, precio, subtotal]);
  const paso = (estado, motivo) => pool.query(`
    INSERT INTO historial_estado (pedido_id, estado, usuario_id, usuario_nombre, motivo)
    VALUES ($1, $2::estado_pedido, 'prueba', 'Prueba', $3)`, [pedido, estado, motivo]);

  await assert.rejects(linea(0, 45, 0), rechazo(VIOLA_CHECK, 'detalle_pedido_cantidad_valida'),
    'una linea con cantidad 0');
  await assert.rejects(linea(1, -1, 0), rechazo(VIOLA_CHECK, 'detalle_pedido_precio_valido'),
    'un precio negativo');
  await assert.rejects(linea(1, 45, 45, pizza), rechazo(VIOLA_CHECK, 'detalle_pedido_mitades_distintas'),
    'una pizza de dos mitades del mismo sabor');
  await assert.rejects(paso('listo', 'porque si'), rechazo(VIOLA_CHECK, 'historial_estado_motivo_solo_al_cancelar'),
    'un motivo en un paso que no es cancelacion');
  await assert.rejects(paso('cancelado', null), rechazo(VIOLA_CHECK, 'historial_estado_motivo_solo_al_cancelar'),
    'una cancelacion sin motivo');
  await assert.rejects(paso('cancelado', '   '), rechazo(VIOLA_CHECK, 'historial_estado_motivo_no_vacio'),
    'una cancelacion con un motivo en blanco');

  // Del pedido: un numero del dia que no es positivo, y un pedido sin cliente que no es la
  // venta directa de bebidas (esa nace entregada, sin numero ni "para llevar").
  const { rows: [cliente] } = await pool.query("INSERT INTO cliente (nombre) VALUES ('A mano') RETURNING id");
  await assert.rejects(pool.query(`
    INSERT INTO pedido (cliente_id, creado_por, creado_por_nombre, estado, total, para_llevar, numero_del_dia)
    VALUES ($1, 'prueba', 'Prueba', 'pendiente', 45, false, 0)`, [cliente.id]),
  rechazo(VIOLA_CHECK, 'pedido_numero_del_dia_valido'), 'el numero del dia 0');
  await assert.rejects(pool.query(`
    INSERT INTO pedido (cliente_id, creado_por, creado_por_nombre, estado, total, para_llevar, numero_del_dia)
    VALUES (NULL, 'prueba', 'Prueba', 'pendiente', 45, false, 7)`),
  rechazo(VIOLA_CHECK, 'pedido_o_venta_directa'), 'un pedido pendiente sin cliente');

  // Nada de lo rechazado quedo: el pedido de la venta sigue con su linea y su paso.
  const { rows: [quedo] } = await pool.query(`
    SELECT (SELECT count(*)::int FROM detalle_pedido)   AS lineas,
           (SELECT count(*)::int FROM historial_estado) AS historial,
           (SELECT count(*)::int FROM pedido)           AS pedidos`);
  assert.deepEqual(quedo, { lineas: 1, historial: 1, pedidos: 1 });
});
