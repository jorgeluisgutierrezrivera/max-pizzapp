// Corre la suite de integracion contra PostgreSQL y deja su reporte en el repositorio
// (tarjeta 15):
//   docs/pruebas/reportes/integracion.txt   para leer, con la fecha y el entorno al principio.
//
// Necesita un PostgreSQL de esta maquina (ver el README, "La suite de integracion"):
//   docker run --rm -d --name maxpizzapp-integracion -e POSTGRES_PASSWORD=integracion -p 5433:5432 postgres:17-alpine
//
// Uso, desde backend/:
//   npm run test:integracion:reporte
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const BACKEND = path.join(__dirname, '..');
const RAIZ = path.join(BACKEND, '..');
const REPORTES = path.join(RAIZ, 'docs', 'pruebas', 'reportes');
const TEXTO = path.join(REPORTES, 'integracion.txt');

// Las rutas, relativas a la raiz del repositorio: la absoluta depende de la maquina.
function relativas(texto) {
  const posix = RAIZ.split(path.sep).join('/');
  for (const prefijo of [`file:///${posix}/`, `${RAIZ}${path.sep}`, `${posix}/`]) {
    texto = texto.split(prefijo).join('');
  }
  return texto;
}

fs.mkdirSync(REPORTES, { recursive: true });
const inicio = new Date();
const corrida = spawnSync(process.execPath, [
  '--test', '--test-concurrency=1', '--test-reporter=spec', 'test-integracion/*.test.js',
], { cwd: BACKEND, encoding: 'utf8', env: { ...process.env, FORCE_COLOR: '0', NO_COLOR: '1' } });

const salida = relativas((corrida.stdout || '').replace(/\u001b\[[0-9;]*m/g, ''));
process.stdout.write(salida);
if (corrida.stderr) process.stderr.write(corrida.stderr);

const { version } = require(path.join(BACKEND, 'package.json'));
const postgres = (salida.match(/PostgreSQL ([0-9.]+)/) || [])[1] || 'desconocida';
const cabecera = [
  'Max Pizzapp - reporte de la suite de integracion (PostgreSQL real)',
  `Fecha:   ${inicio.toISOString()} (duro ${((Date.now() - inicio) / 1000).toFixed(1)} s)`,
  `Version: maxpizzapp-backend ${version}, Node ${process.version}, ${os.type()} ${os.release()}`,
  `Base:    PostgreSQL ${postgres}, una base desechable por caso, con las migraciones 01 a 09`,
  'Comando: cd backend && npm ci && npm run test:integracion   (este reporte: npm run test:integracion:reporte)',
  'La API real (crearApp) con un pg.Pool real de 10 conexiones, como en produccion; los tokens,',
  'de un emisor local. Las carreras van por HTTP, con peticiones simultaneas (D-83).',
  'El [error] del caso 2 es el registro de la API ante la falla que la prueba provoca: se espera.',
  `Resultado: ${corrida.status === 0 ? 'TODO EN VERDE' : 'CON FALLAS'}`,
  ''.padEnd(78, '-'),
  '',
].join('\n');
fs.writeFileSync(TEXTO, cabecera + salida);
console.log(`\nReporte: ${path.relative(process.cwd(), TEXTO)}`);
process.exit(corrida.status === null ? 1 : corrida.status);
