const express = require('express');
const { exigirRol, ROL_DE_CONSULTA } = require('../autenticacion');
const { ErrorApi } = require('../errores');
const {
  soloEstas, leerPeriodo, leerLista, leerCategoria, leerNumero, leerCliente, leerPagina, ESTADOS, MODALIDADES,
} = require('../reportes/filtros');
const {
  reportePedidos, reporteProductos, reporteCancelaciones, reporteImportes, reporteTiempos,
} = require('../reportes/consultas');
const { buscarEnHistorial } = require('../reportes/historial');
const { leerPedidos, leerHistorial, puedeVerCelular } = require('../pedidos/leer');
const { leerId } = require('./pedidos');

// Los reportes y el historial (tarjeta 17, D-82). Todo es de solo lectura: GET y nada mas.
//
//   GET /api/v1/reportes/pedidos?desde&hasta              R1 (administracion)
//   GET /api/v1/reportes/productos?desde&hasta&categoria  R2 (administracion)
//   GET /api/v1/reportes/cancelaciones?desde&hasta        R3 (administracion)
//   GET /api/v1/reportes/importes?desde&hasta             R4 (administracion)
//   GET /api/v1/reportes/tiempos?desde&hasta              R5 (administracion)
//   GET /api/v1/historial?desde&hasta&estado&modalidad&numero&cliente&pagina
//                                                         (administracion y recepcion)
//   GET /api/v1/historial/:id                             uno, con lineas e historial
//
// Recepcion ve el historial porque atiende al cliente que vuelve a preguntar por un pedido;
// los reportes son de Administracion. Cocina no ve ni lo uno ni lo otro: trabaja con la cola.
// El celular del cliente sigue la regla de siempre (D-31): solo lo recibe recepcion.

const PERIODO = ['desde', 'hasta'];

function rutasReportes({ pool, autenticar }) {
  const rutas = express.Router();
  const deAdministracion = [autenticar, exigirRol(ROL_DE_CONSULTA)];
  const delHistorial = [autenticar, exigirRol(ROL_DE_CONSULTA, 'recepcion')];

  // Los cinco reportes comparten la forma: se valida el periodo y se responde con el periodo
  // que se uso, para que la pantalla y el PDF digan exactamente que se consulto.
  function reporte(permitidas, armar) {
    return [...deAdministracion, async (req, res) => {
      soloEstas(req.query, permitidas);
      const periodo = leerPeriodo(req.query);
      // La categoria se valida antes de leer la base, igual que el periodo.
      const categoria = permitidas.includes('categoria') ? leerCategoria(req.query.categoria) : null;
      res.json({ periodo, ...(await armar(periodo, categoria)) });
    }];
  }

  rutas.get('/reportes/pedidos', ...reporte(PERIODO, (periodo) => reportePedidos(pool, periodo)));
  rutas.get('/reportes/productos', ...reporte([...PERIODO, 'categoria'],
    (periodo, categoria) => reporteProductos(pool, periodo, categoria)));
  rutas.get('/reportes/cancelaciones', ...reporte(PERIODO, (periodo) => reporteCancelaciones(pool, periodo)));
  rutas.get('/reportes/importes', ...reporte(PERIODO, (periodo) => reporteImportes(pool, periodo)));
  rutas.get('/reportes/tiempos', ...reporte(PERIODO, (periodo) => reporteTiempos(pool, periodo)));

  rutas.get('/historial', ...delHistorial, async (req, res) => {
    const q = req.query;
    soloEstas(q, [...PERIODO, 'estado', 'modalidad', 'numero', 'cliente', 'pagina']);
    const filtros = {
      periodo: leerPeriodo(q),
      estados: leerLista(q.estado, ESTADOS, 'estado'),
      modalidades: leerLista(q.modalidad, MODALIDADES, 'modalidad'),
      numero: leerNumero(q.numero),
      cliente: leerCliente(q.cliente),
      pagina: leerPagina(q.pagina),
    };
    const resultado = await buscarEnHistorial(pool, filtros, { verCelular: puedeVerCelular(req.usuario) });
    res.json({ periodo: filtros.periodo, ...resultado });
  });

  rutas.get('/historial/:id', ...delHistorial, async (req, res) => {
    const id = leerId(req.params.id);
    const [pedido] = await leerPedidos(pool, [id], { verCelular: puedeVerCelular(req.usuario) });
    if (!pedido) throw new ErrorApi(404, 'PEDIDO_NO_ENCONTRADO', `No existe el pedido #${id}.`);
    res.json({ pedido: { ...pedido, historial: await leerHistorial(pool, id) } });
  });

  return rutas;
}

module.exports = { rutasReportes };
