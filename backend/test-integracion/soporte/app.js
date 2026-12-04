// La API real, montada sobre la base desechable, para la suite de integracion (tarjeta 15).
// No es un archivo de pruebas: lo usan los que terminan en .test.js.
//
// Es la misma aplicacion que corre en produccion (crearApp), con un pg.Pool real y el
// autenticador real de la API. Lo unico de prueba son los tokens: los firma el emisor local
// de la suite de la API (test/soporte/emisor.js), porque Keycloak no los emite a voluntad.
// Las peticiones van por HTTP a un puerto local, como llegan las del local (D-83).
const http = require('node:http');
const { crearApp } = require('../../src/app');
const {
  firmar, deRecepcion, deCocina, deAdministracion, escuchar, levantarEmisor,
} = require('../../test/soporte/emisor');
const { crearPlantilla, crearBase } = require('./base');

const RECEPCION = firmar(deRecepcion);
const COCINA = firmar(deCocina);
const ADMINISTRACION = firmar(deAdministracion);

async function levantarApi(pool) {
  const emisor = await levantarEmisor();
  const servidor = await escuchar(http.createServer(crearApp({ pool, autenticar: emisor.autenticar })));
  return {
    base: `http://127.0.0.1:${servidor.address().port}/api/v1`,
    cerrar: async () => {
      servidor.closeAllConnections();
      await new Promise((listo) => servidor.close(listo));
      emisor.cerrar();
    },
  };
}

// Una peticion con el token de un rol. Devuelve el estado HTTP y el cuerpo ya leido.
async function llamar(base, metodo, ruta, token, cuerpo) {
  const headers = { authorization: `Bearer ${token}` };
  if (cuerpo !== undefined) headers['content-type'] = 'application/json';
  const r = await fetch(`${base}${ruta}`, {
    method: metodo,
    headers,
    body: cuerpo === undefined ? undefined : JSON.stringify(cuerpo),
  });
  return { estado: r.status, cuerpo: await r.json() };
}

// Lo que la suite necesita de la carta real (05_carta.sql): dos pizzas que se venden por
// mitades, una bebida y un extra, con su precio en numero.
async function leerCarta(pool) {
  const { rows } = await pool.query(`
    SELECT id, nombre, categoria, precio::float8 AS precio
      FROM producto
     WHERE disponible
     ORDER BY categoria, id`);
  const de = (categoria) => rows.filter((p) => p.categoria === categoria);
  const { rows: porMitades } = await pool.query(
    "SELECT id FROM producto WHERE categoria = 'pizza' AND disponible AND NOT solo_entera ORDER BY id LIMIT 2");
  const pizzas = porMitades.map(({ id }) => rows.find((p) => p.id === id));
  return { pizza: pizzas[0], otraPizza: pizzas[1], bebida: de('bebida')[0], extra: de('extra')[0] };
}

// Una venta de una pizza, como la arma la pantalla de Recepcion.
function ventaDe(pizza, nombre, { observacion } = {}) {
  return {
    paraLlevar: false,
    cliente: { nombre },
    ...(observacion === undefined ? {} : { observacion }),
    lineas: [{ productoId: pizza.id, cantidad: 1 }],
    totalEsperado: pizza.precio,
  };
}

// La plantilla del archivo y, por cada caso, su base y su API. Uso:
//
//   const entorno = prepararEntorno(test);
//   test('...', async () => { const { pool, base, carta } = await entorno.caso(); ... });
//
// Cada caso recibe una base recien clonada; al terminar el caso se cierran la API y el pool
// y se borra la base, pase o falle.
function prepararEntorno(test) {
  let plantilla;
  test.before(async () => {
    plantilla = await crearPlantilla();
  });
  test.after(async () => {
    if (plantilla) await plantilla.borrar();
  });
  return {
    get plantilla() {
      return plantilla;
    },
    async caso(t) {
      const bd = await crearBase(plantilla);
      const api = await levantarApi(bd.pool);
      t.after(async () => {
        await api.cerrar();
        await bd.borrar();
      });
      return { pool: bd.pool, base: api.base, carta: await leerCarta(bd.pool) };
    },
  };
}

module.exports = { RECEPCION, COCINA, ADMINISTRACION, llamar, ventaDe, prepararEntorno };
