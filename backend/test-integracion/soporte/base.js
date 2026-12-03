// La base desechable de la suite de integracion (tarjeta 15). No es un archivo de pruebas:
// lo usan los que terminan en .test.js.
//
// Cada archivo de pruebas arma UNA plantilla: una base nueva con las migraciones de
// docker/postgres/init/ aplicadas en orden, de la 01 en adelante (la 00 crea la base de
// Keycloak, que aqui no hace falta). Cada caso clona la plantilla (CREATE DATABASE ...
// TEMPLATE, que copia la base ya migrada en un instante) y la borra al terminar. Asi cada
// caso empieza con la carta cargada y sin un solo pedido, y ninguno ve lo que dejo otro.
//
// La conexion sale de variables propias de esta suite, no de PGHOST ni de las del .env: la
// suite CREA y BORRA bases, y no debe poder apuntar a la de produccion por una variable que
// quedo puesta. Por lo mismo, solo acepta un PostgreSQL de esta maquina, y solo borra bases
// cuyo nombre empieza con "integracion_".
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const { Client, Pool } = require('pg');

const MIGRACIONES = path.join(__dirname, '..', '..', '..', 'docker', 'postgres', 'init');
const HOSTS_LOCALES = new Set(['127.0.0.1', 'localhost', '::1']);
const NOMBRE_VALIDO = /^integracion_[a-z0-9_]+$/;

function conexion(database) {
  const host = process.env.INTEGRACION_PG_HOST || '127.0.0.1';
  if (!HOSTS_LOCALES.has(host)) {
    throw new Error(`La suite de integracion crea y borra bases: solo corre contra un PostgreSQL de esta maquina, no contra ${host}.`);
  }
  return {
    host,
    port: Number(process.env.INTEGRACION_PG_PORT || 5433),
    user: process.env.INTEGRACION_PG_USER || 'postgres',
    // La del contenedor efimero que levanta el README (y el servicio de la CI). No es un
    // secreto: esa base nace vacia y se tira al terminar.
    password: process.env.INTEGRACION_PG_PASSWORD || 'integracion',
    database,
  };
}

// Los archivos de migracion, en el orden en que los aplica PostgreSQL al crear el volumen.
function migraciones() {
  return fs.readdirSync(MIGRACIONES)
    .filter((f) => /^[0-9]{2}_.+\.sql$/.test(f) && !f.startsWith('00_'))
    .sort();
}

function nombreNuevo(prefijo) {
  return `${prefijo}_${process.pid}_${crypto.randomBytes(4).toString('hex')}`;
}

// Un nombre de base no puede ir como parametro: se arma aqui, nunca con datos de afuera, y
// se comprueba contra NOMBRE_VALIDO antes de pegarlo al texto SQL.
function comprobarNombre(nombre) {
  if (!NOMBRE_VALIDO.test(nombre)) throw new Error(`nombre de base no valido: ${nombre}`);
  return nombre;
}

async function conAdministracion(hacer) {
  const cliente = new Client(conexion('postgres'));
  await cliente.connect();
  try {
    return await hacer(cliente);
  } finally {
    await cliente.end();
  }
}

async function borrarBase(nombre) {
  comprobarNombre(nombre);
  // WITH (FORCE) corta las conexiones que hayan quedado abiertas (PostgreSQL 13 o mas).
  await conAdministracion((c) => c.query(`DROP DATABASE IF EXISTS ${nombre} WITH (FORCE)`));
}

// La plantilla: una base con todas las migraciones aplicadas. Una por archivo de pruebas.
async function crearPlantilla() {
  const nombre = comprobarNombre(nombreNuevo('integracion_plantilla'));
  const archivos = migraciones();
  await conAdministracion((c) => c.query(`CREATE DATABASE ${nombre}`));
  const cliente = new Client(conexion(nombre));
  await cliente.connect();
  try {
    // Cada archivo va entero, como lo corre PostgreSQL al crear el volumen: el protocolo
    // simple acepta varias sentencias juntas, sus BEGIN/COMMIT y sus bloques DO.
    for (const archivo of archivos) {
      await cliente.query(fs.readFileSync(path.join(MIGRACIONES, archivo), 'utf8'));
    }
    const { rows: [{ server_version: version }] } = await cliente.query('SHOW server_version');
    return { nombre, archivos, version, borrar: () => borrarBase(nombre) };
  } finally {
    await cliente.end();
  }
}

// Una base para un caso: copia de la plantilla, con su pool. El pool es como el de
// produccion (src/index.js): 10 conexiones como maximo.
async function crearBase(plantilla) {
  const nombre = comprobarNombre(nombreNuevo('integracion'));
  await conAdministracion((c) => c.query(`CREATE DATABASE ${nombre} TEMPLATE ${comprobarNombre(plantilla.nombre)}`));
  const pool = new Pool({ ...conexion(nombre), max: 10, idleTimeoutMillis: 30000, connectionTimeoutMillis: 5000 });
  pool.on('error', (err) => console.error('[integracion] error en un cliente inactivo:', err.message));
  return {
    nombre,
    pool,
    borrar: async () => {
      await pool.end();
      await borrarBase(nombre);
    },
  };
}

module.exports = { conexion, migraciones, crearPlantilla, crearBase };
