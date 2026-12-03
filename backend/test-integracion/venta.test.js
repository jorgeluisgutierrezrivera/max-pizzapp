// La venta contra un PostgreSQL de verdad (tarjeta 15): el numero del dia con ventas
// simultaneas, la venta que falla a mitad, el dia de Bolivia, el precio historico y la
// venta directa de bebidas. Casos 1, 2, 4, 5 y 10 del plan.
//
// La suite de la API (test/) prueba las mismas rutas con una base simulada: ahi se ve QUE
// consultas salen y en que orden. Aqui las ejecuta PostgreSQL, y lo que se mira es lo que
// queda en la base.
const test = require('node:test');
const assert = require('node:assert/strict');
const { RECEPCION, llamar, ventaDe, prepararEntorno } = require('./soporte/app');

const entorno = prepararEntorno(test);

test('0. la API responde contra la base real y la base tiene todas las migraciones', async (t) => {
  const { pool, base, carta } = await entorno.caso(t);
  const r = await fetch(`${base}/salud`);
  assert.equal(r.status, 200);
  assert.deepEqual(await r.json(), { estado: 'ok', baseDeDatos: 'ok' });

  const { rows: [{ productos }] } = await pool.query('SELECT count(*)::int AS productos FROM producto');
  assert.ok(productos > 0, 'la carta de 05_carta.sql esta cargada');
  assert.ok(carta.pizza && carta.otraPizza && carta.bebida && carta.extra);
  t.diagnostic(`PostgreSQL ${entorno.plantilla.version}; migraciones: ${entorno.plantilla.archivos.join(', ')}`);
});

test('1. treinta ventas a la vez reciben los numeros 1 a 30, sin repetidos ni huecos', async (t) => {
  const { pool, base, carta } = await entorno.caso(t);

  // Las 30 salen juntas: compiten por las 10 conexiones del pool y por el bloqueo del numero.
  const respuestas = await Promise.all(Array.from({ length: 30 }, (_, i) =>
    llamar(base, 'POST', '/pedidos', RECEPCION, ventaDe(carta.pizza, `Cliente ${i + 1}`))));

  assert.deepEqual(respuestas.map((r) => r.estado), Array(30).fill(201));
  const numeros = respuestas.map((r) => r.cuerpo.pedido.numero).sort((a, b) => a - b);
  assert.deepEqual(numeros, Array.from({ length: 30 }, (_, i) => i + 1));

  // En la base: los mismos 30, y el orden de los numeros es el orden de llegada (creado_en),
  // que es el que sigue la cola de cocina.
  const { rows } = await pool.query('SELECT numero_del_dia FROM pedido ORDER BY creado_en, id');
  assert.deepEqual(rows.map((r) => r.numero_del_dia), Array.from({ length: 30 }, (_, i) => i + 1));
});

test('2. una venta que falla a mitad no deja nada y no gasta su numero', async (t) => {
  const { pool, base, carta } = await entorno.caso(t);

  // El fallo se provoca en la base, no en el codigo: un disparador que existe SOLO en esta
  // base desechable rechaza la primera linea de un pedido con esta observacion. Para
  // entonces la venta ya guardo el cliente, tomo el numero y guardo el pedido.
  const MARCA = 'FALLA A MITAD (prueba de integracion)';
  await pool.query(`
    CREATE FUNCTION prueba_falla_a_mitad() RETURNS trigger LANGUAGE plpgsql AS $$
    BEGIN
      IF (SELECT observacion FROM pedido WHERE id = NEW.pedido_id) = '${MARCA}' THEN
        RAISE EXCEPTION 'falla provocada por la prueba de integracion';
      END IF;
      RETURN NEW;
    END $$;
    CREATE TRIGGER prueba_falla_a_mitad BEFORE INSERT ON detalle_pedido
      FOR EACH ROW EXECUTE FUNCTION prueba_falla_a_mitad();`);

  const primera = await llamar(base, 'POST', '/pedidos', RECEPCION, ventaDe(carta.pizza, 'Antes de la falla'));
  assert.equal(primera.estado, 201);
  assert.equal(primera.cuerpo.pedido.numero, 1);

  const fallida = await llamar(base, 'POST', '/pedidos', RECEPCION,
    ventaDe(carta.pizza, 'La venta que falla', { observacion: MARCA }));
  assert.equal(fallida.estado, 500);
  assert.equal(fallida.cuerpo.error.codigo, 'ERROR_INTERNO');

  // Nada de la venta fallida quedo: ni el cliente, ni el pedido, ni lineas, ni historial.
  const { rows: [quedo] } = await pool.query(`
    SELECT (SELECT count(*)::int FROM cliente WHERE nombre = 'La venta que falla') AS clientes,
           (SELECT count(*)::int FROM pedido WHERE observacion = $1)                AS pedidos,
           (SELECT count(*)::int FROM pedido)                                       AS pedidos_en_total,
           (SELECT count(*)::int FROM detalle_pedido)                               AS lineas,
           (SELECT count(*)::int FROM historial_estado)                             AS historial`, [MARCA]);
  assert.deepEqual(quedo, { clientes: 0, pedidos: 0, pedidos_en_total: 1, lineas: 1, historial: 1 });

  // La siguiente venta recibe el 2: el numero que tomo la fallida se devolvio con el ROLLBACK.
  const siguiente = await llamar(base, 'POST', '/pedidos', RECEPCION, ventaDe(carta.pizza, 'Despues de la falla'));
  assert.equal(siguiente.estado, 201);
  assert.equal(siguiente.cuerpo.pedido.numero, 2);
});

test('4. el numero del dia empieza en 1 cada dia de Bolivia, aunque en UTC sea otro', async (t) => {
  const { pool, base, carta } = await entorno.caso(t);

  // Cuatro pedidos de AYER (hora de Bolivia), cargados directo en la base. El ultimo, a las
  // 23:30 de Bolivia, en UTC ya es el dia siguiente (Bolivia es UTC-4): es el que haria
  // fallar una numeracion que contara el dia en UTC.
  const { rows: [cliente] } = await pool.query("INSERT INTO cliente (nombre) VALUES ('Cliente de ayer') RETURNING id");
  await pool.query(`
    INSERT INTO pedido (cliente_id, creado_por, creado_por_nombre, estado, total, para_llevar,
                        numero_del_dia, creado_en)
    SELECT $1, 'prueba', 'Prueba', 'entregado', 45, false, n,
           (((now() AT TIME ZONE 'America/La_Paz')::date - 1)
              + CASE WHEN n < 4 THEN time '20:00' + n * interval '1 minute' ELSE time '23:30' END)
             AT TIME ZONE 'America/La_Paz'
      FROM generate_series(1, 4) AS n`, [cliente.id]);

  const { rows: [tarde] } = await pool.query(`
    SELECT dia = (now() AT TIME ZONE 'America/La_Paz')::date - 1 AS es_ayer_en_bolivia,
           (creado_en AT TIME ZONE 'UTC')::date > dia             AS en_utc_ya_es_otro_dia
      FROM pedido WHERE numero_del_dia = 4`);
  assert.deepEqual(tarde, { es_ayer_en_bolivia: true, en_utc_ya_es_otro_dia: true });

  const hoy1 = await llamar(base, 'POST', '/pedidos', RECEPCION, ventaDe(carta.pizza, 'Primero de hoy'));
  const hoy2 = await llamar(base, 'POST', '/pedidos', RECEPCION, ventaDe(carta.pizza, 'Segundo de hoy'));
  assert.equal(hoy1.cuerpo.pedido.numero, 1);
  assert.equal(hoy2.cuerpo.pedido.numero, 2);
});

test('5. el pedido conserva el precio con que se vendio aunque la carta cambie', async (t) => {
  const { pool, base, carta } = await entorno.caso(t);
  const precioViejo = carta.pizza.precio;
  const precioNuevo = precioViejo + 10;

  const vendido = await llamar(base, 'POST', '/pedidos', RECEPCION, ventaDe(carta.pizza, 'Al precio viejo'));
  assert.equal(vendido.estado, 201);
  const id = vendido.cuerpo.pedido.id;

  await pool.query('UPDATE producto SET precio = $2 WHERE id = $1', [carta.pizza.id, precioNuevo]);

  // El pedido ya vendido no cambia: la linea guardo su precio y el pedido su total.
  const leido = await llamar(base, 'GET', `/pedidos/${id}`, RECEPCION);
  assert.equal(leido.cuerpo.pedido.lineas[0].precioUnitario, precioViejo);
  assert.equal(leido.cuerpo.pedido.total, precioViejo);
  const { rows: [enLaBase] } = await pool.query(
    'SELECT d.precio_unitario::float8 AS unitario, p.total::float8 AS total FROM detalle_pedido d JOIN pedido p ON p.id = d.pedido_id WHERE p.id = $1', [id]);
  assert.deepEqual(enLaBase, { unitario: precioViejo, total: precioViejo });

  // Una venta armada con el precio viejo se rechaza (la pantalla tenia la carta anterior)...
  const conPrecioViejo = await llamar(base, 'POST', '/pedidos', RECEPCION, ventaDe(carta.pizza, 'Carta vieja'));
  assert.equal(conPrecioViejo.estado, 409);
  assert.equal(conPrecioViejo.cuerpo.error.codigo, 'PRECIO_CAMBIADO');

  // ...y la venta nueva usa el precio nuevo.
  const nueva = await llamar(base, 'POST', '/pedidos', RECEPCION,
    ventaDe({ ...carta.pizza, precio: precioNuevo }, 'Al precio nuevo'));
  assert.equal(nueva.estado, 201);
  assert.equal(nueva.cuerpo.pedido.lineas[0].precioUnitario, precioNuevo);
  assert.equal(nueva.cuerpo.pedido.total, precioNuevo);
});

test('10. la venta directa de bebidas nace entregada, sin cliente ni numero, y no gasta numeros', async (t) => {
  const { pool, base, carta } = await entorno.caso(t);
  const directa = () => llamar(base, 'POST', '/pedidos', RECEPCION, {
    ventaDirecta: true,
    lineas: [{ productoId: carta.bebida.id, cantidad: 2 }],
    totalEsperado: carta.bebida.precio * 2,
  });

  const d1 = await directa();
  assert.equal(d1.estado, 201);
  assert.equal(d1.cuerpo.pedido.estado, 'entregado');
  assert.equal(d1.cuerpo.pedido.numero, null);
  assert.equal(d1.cuerpo.pedido.cliente, null);

  const p1 = await llamar(base, 'POST', '/pedidos', RECEPCION, ventaDe(carta.pizza, 'Primer pedido'));
  const d2 = await directa();
  const p2 = await llamar(base, 'POST', '/pedidos', RECEPCION, ventaDe(carta.pizza, 'Segundo pedido'));
  assert.equal(d2.estado, 201);
  assert.equal(p1.cuerpo.pedido.numero, 1);
  assert.equal(p2.cuerpo.pedido.numero, 2);

  const { rows: [b] } = await pool.query(`
    SELECT count(*) FILTER (WHERE cliente_id IS NULL AND numero_del_dia IS NULL
                              AND para_llevar IS NULL AND estado = 'entregado')::int AS directas,
           (SELECT count(*)::int FROM historial_estado h JOIN pedido p ON p.id = h.pedido_id
             WHERE p.cliente_id IS NULL AND h.estado = 'entregado')                   AS historial_directas
      FROM pedido`);
  assert.deepEqual(b, { directas: 2, historial_directas: 2 });
});
