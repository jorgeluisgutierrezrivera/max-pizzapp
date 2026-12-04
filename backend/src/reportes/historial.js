// El historial consultable (tarjeta 17): los pedidos de cualquier dia, con filtros y por
// paginas, del mas nuevo al mas viejo. Cada pedido sale con la misma forma que en la cola
// (pedidos/leer.js), asi la app lo dibuja con lo que ya tiene.
//
// Todo va como parametro: el texto del cliente llega ya con los comodines de LIKE escapados
// (filtros.js), y un filtro que no se uso viaja como NULL y no restringe.
const { MODALIDAD } = require('./consultas');
const { leerPedidos } = require('../pedidos/leer');

const POR_PAGINA = 20;

const FILTRO = `
    FROM pedido p
    LEFT JOIN cliente c ON c.id = p.cliente_id
   WHERE p.dia BETWEEN $1::date AND $2::date
     AND ($3::estado_pedido[] IS NULL OR p.estado = ANY($3::estado_pedido[]))
     AND ($4::text[] IS NULL OR ${MODALIDAD} = ANY($4::text[]))
     AND ($5::int IS NULL OR p.numero_del_dia = $5::int)
     AND ($6::text IS NULL OR lower(c.nombre) LIKE '%' || lower($6::text) || '%')`;

const SQL_CUANTOS = `SELECT count(*)::int AS total ${FILTRO}`;
const SQL_PAGINA = `SELECT p.id ${FILTRO} ORDER BY p.creado_en DESC, p.id DESC LIMIT $7 OFFSET $8`;

async function buscarEnHistorial(db, { periodo, estados, modalidades, numero, cliente, pagina }, { verCelular }) {
  const filtros = [periodo.desde, periodo.hasta, estados, modalidades, numero, cliente];
  const { rows: [{ total }] } = await db.query(SQL_CUANTOS, filtros);
  const { rows } = await db.query(SQL_PAGINA, [...filtros, POR_PAGINA, (pagina - 1) * POR_PAGINA]);
  const ids = rows.map((f) => f.id);
  // leerPedidos los devuelve en orden de llegada; aqui van del mas nuevo al mas viejo.
  const porId = new Map((await leerPedidos(db, ids, { verCelular })).map((p) => [p.id, p]));
  return {
    pedidos: ids.map((id) => porId.get(id)).filter(Boolean),
    pagina,
    porPagina: POR_PAGINA,
    total,
    paginas: Math.max(1, Math.ceil(total / POR_PAGINA)),
  };
}

module.exports = { buscarEnHistorial, POR_PAGINA };
