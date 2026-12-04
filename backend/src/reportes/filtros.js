// Los filtros de los reportes y del historial (tarjeta 17). Se validan ANTES de tocar la
// base, como los de la carta y los de la cola: un filtro mal escrito responde 400 y no llega
// a ninguna consulta.
//
// El periodo es "desde-hasta" en dias de Bolivia (la misma fecha que la columna pedido.dia,
// la del numero del dia), los dos incluidos y con un maximo de 92 dias: un trimestre. Mas
// que eso ya no es una consulta del local sino un respaldo.
const { ErrorApi } = require('../errores');

const MAXIMO_DE_DIAS = 92;
const DIA_MS = 24 * 60 * 60 * 1000;
const ESTADOS = ['pendiente', 'en_preparacion', 'listo', 'entregado', 'cancelado'];
const MODALIDADES = ['comer_aqui', 'para_llevar', 'venta_directa'];
const CATEGORIAS = ['pizza', 'bebida', 'extra'];
const LARGO_CLIENTE = 60;

function invalido(mensaje) {
  return new ErrorApi(400, 'FILTRO_INVALIDO', mensaje);
}

// Solo las claves que la ruta conoce. Una clave desconocida suele ser un error de escritura
// (fecha=, desde_=), y responder como si no estuviera mostraria datos que no se pidieron.
function soloEstas(query, permitidas) {
  const ajena = Object.keys(query).find((clave) => !permitidas.includes(clave));
  if (ajena !== undefined) {
    throw invalido(`El filtro "${ajena.slice(0, 30)}" no existe. Se admiten: ${permitidas.join(', ')}.`);
  }
}

// Una fecha AAAA-MM-DD que existe en el calendario: 2026-02-30 no pasa.
function leerFecha(texto, nombre) {
  if (typeof texto !== 'string' || !/^[0-9]{4}-[0-9]{2}-[0-9]{2}$/.test(texto)) {
    throw invalido(`"${nombre}" es obligatorio y va como AAAA-MM-DD.`);
  }
  const [a, m, d] = texto.split('-').map(Number);
  const fecha = new Date(Date.UTC(a, m - 1, d));
  if (fecha.getUTCFullYear() !== a || fecha.getUTCMonth() !== m - 1 || fecha.getUTCDate() !== d || a < 2000) {
    throw invalido(`"${nombre}" no es una fecha valida.`);
  }
  return fecha;
}

function aTexto(fecha) {
  return fecha.toISOString().slice(0, 10);
}

function leerPeriodo(query) {
  const desde = leerFecha(query.desde, 'desde');
  const hasta = leerFecha(query.hasta, 'hasta');
  if (desde > hasta) throw invalido('"desde" no puede ser posterior a "hasta".');
  const dias = Math.round((hasta - desde) / DIA_MS) + 1;
  if (dias > MAXIMO_DE_DIAS) {
    throw invalido(`El periodo admite hasta ${MAXIMO_DE_DIAS} dias; este tiene ${dias}.`);
  }
  return { desde: aTexto(desde), hasta: aTexto(hasta), dias };
}

// Cada dia del periodo, en orden: los graficos por dia muestran tambien los dias sin pedidos.
function diasDe({ desde, dias }) {
  const inicio = Date.parse(`${desde}T00:00:00Z`);
  return Array.from({ length: dias }, (_, i) => aTexto(new Date(inicio + i * DIA_MS)));
}

// Una lista separada por coma, de valores conocidos: ?estado=listo,entregado.
function leerLista(texto, validos, nombre) {
  if (texto === undefined) return null;
  const valores = typeof texto === 'string' ? texto.split(',') : null;
  if (!valores || valores.some((v) => !validos.includes(v))) {
    throw invalido(`"${nombre}" admite ${validos.join(', ')}, separados por coma.`);
  }
  return [...new Set(valores)];
}

function leerCategoria(texto) {
  if (texto === undefined) return null;
  if (!CATEGORIAS.includes(texto)) throw invalido(`"categoria" admite ${CATEGORIAS.join(', ')}.`);
  return texto;
}

// El numero que se canta en el mostrador (D-35): se repite cada dia, por eso va con el periodo.
function leerNumero(texto) {
  if (texto === undefined) return null;
  if (typeof texto !== 'string' || !/^[1-9][0-9]{0,3}$/.test(texto)) {
    throw invalido('"numero" es el numero del pedido en el dia: de 1 a 9999.');
  }
  return Number(texto);
}

// Parte del nombre del cliente. Los comodines de LIKE se escapan: "%" busca un "%" de verdad.
function leerCliente(texto) {
  if (texto === undefined) return null;
  const limpio = typeof texto === 'string' ? texto.trim() : '';
  if (limpio === '' || limpio.length > LARGO_CLIENTE || /[\u0000-\u001f\u007f]/.test(limpio)) {
    throw invalido(`"cliente" es parte del nombre: de 1 a ${LARGO_CLIENTE} caracteres.`);
  }
  return limpio.replace(/[\\%_]/g, (c) => `\\${c}`);
}

function leerPagina(texto) {
  if (texto === undefined) return 1;
  if (typeof texto !== 'string' || !/^[1-9][0-9]{0,3}$/.test(texto)) {
    throw invalido('"pagina" es un numero de 1 a 9999.');
  }
  return Number(texto);
}

module.exports = {
  MAXIMO_DE_DIAS, ESTADOS, MODALIDADES, CATEGORIAS,
  soloEstas, leerPeriodo, diasDe, leerLista, leerCategoria, leerNumero, leerCliente, leerPagina,
};
