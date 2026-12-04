import '../api/cliente_api.dart';
import 'periodo.dart';
import 'reportes.dart';

/// De dónde salen los reportes y el historial. En la app, de la API; en las pruebas, de una
/// fuente falsa con números conocidos.
abstract interface class FuenteDeReportes {
  Future<ReportePedidos> pedidos(Periodo periodo);
  Future<ReporteProductos> productos(Periodo periodo, {CategoriaDeReporte? categoria});
  Future<ReporteCancelaciones> cancelaciones(Periodo periodo);
  Future<ReporteImportes> importes(Periodo periodo);
  Future<ReporteTiempos> tiempos(Periodo periodo);
  Future<PaginaDelHistorial> historial(FiltrosDelHistorial filtros);

  /// Un pedido, con sus líneas y sus cambios de estado.
  Future<PedidoDelHistorial> pedidoDelHistorial(int id);
}

/// GET /api/v1/reportes/* y /api/v1/historial. Solo lectura: nada de esto cambia un pedido.
class ReportesDeLaApi implements FuenteDeReportes {
  const ReportesDeLaApi(this.api);

  final ClienteApi api;

  @override
  Future<ReportePedidos> pedidos(Periodo periodo) async =>
      ReportePedidos.desdeJson(await api.obtener('/reportes/pedidos', consulta: periodo.consulta));

  @override
  Future<ReporteProductos> productos(Periodo periodo, {CategoriaDeReporte? categoria}) async =>
      ReporteProductos.desdeJson(await api.obtener('/reportes/productos', consulta: {
        ...periodo.consulta,
        if (categoria != null) 'categoria': categoria.nombreApi,
      }));

  @override
  Future<ReporteCancelaciones> cancelaciones(Periodo periodo) async =>
      ReporteCancelaciones.desdeJson(await api.obtener('/reportes/cancelaciones', consulta: periodo.consulta));

  @override
  Future<ReporteImportes> importes(Periodo periodo) async =>
      ReporteImportes.desdeJson(await api.obtener('/reportes/importes', consulta: periodo.consulta));

  @override
  Future<ReporteTiempos> tiempos(Periodo periodo) async =>
      ReporteTiempos.desdeJson(await api.obtener('/reportes/tiempos', consulta: periodo.consulta));

  @override
  Future<PaginaDelHistorial> historial(FiltrosDelHistorial filtros) async =>
      PaginaDelHistorial.desdeJson(await api.obtener('/historial', consulta: filtros.consulta));

  @override
  Future<PedidoDelHistorial> pedidoDelHistorial(int id) async =>
      PedidoDelHistorial.desdeJson((await api.obtener('/historial/$id'))['pedido'] as Map<String, dynamic>);
}

/// Para las pantallas que se arman sin API (algunas pruebas): todo falla con un mensaje.
class SinReportes implements FuenteDeReportes {
  const SinReportes();

  static Future<T> _falla<T>() => Future.error(const ErrorApi(0, 'SIN_API', 'Esta pantalla no tiene cómo consultar reportes.'));

  @override
  Future<ReportePedidos> pedidos(Periodo periodo) => _falla();
  @override
  Future<ReporteProductos> productos(Periodo periodo, {CategoriaDeReporte? categoria}) => _falla();
  @override
  Future<ReporteCancelaciones> cancelaciones(Periodo periodo) => _falla();
  @override
  Future<ReporteImportes> importes(Periodo periodo) => _falla();
  @override
  Future<ReporteTiempos> tiempos(Periodo periodo) => _falla();
  @override
  Future<PaginaDelHistorial> historial(FiltrosDelHistorial filtros) => _falla();
  @override
  Future<PedidoDelHistorial> pedidoDelHistorial(int id) => _falla();
}
