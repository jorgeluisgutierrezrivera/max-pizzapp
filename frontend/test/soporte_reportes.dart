// Una fuente de reportes falsa, con los números del juego de datos de la suite de
// integración del backend (test-integracion/reportes.test.js): siete pedidos entre el 30-nov
// y el 2-dic. Así la pantalla se prueba con números que la base de verdad devuelve.
// No es un archivo de pruebas: no termina en _test.
import 'package:maxpizzapp/api/cliente_api.dart';
import 'package:maxpizzapp/reportes/fuente_de_reportes.dart';
import 'package:maxpizzapp/reportes/periodo.dart';
import 'package:maxpizzapp/reportes/reportes.dart';

/// El reloj de las pruebas: jueves 3 de diciembre de 2026, 21:00.
DateTime relojDePrueba() => DateTime(2026, 12, 3, 21);

Map<String, dynamic> periodoJson(Periodo p) => {'desde': fechaApi(p.desde), 'hasta': fechaApi(p.hasta), 'dias': p.dias};

Map<String, dynamic> pedidosJson(Periodo p) => {
  'periodo': periodoJson(p),
  'porDia': [
    {'dia': '2026-11-30', 'cantidad': 2},
    {'dia': '2026-12-01', 'cantidad': 4},
    {'dia': '2026-12-02', 'cantidad': 1},
  ],
  'cruce': [
    {
      'modalidad': 'comer_aqui',
      'porEstado': {'pendiente': 0, 'en_preparacion': 1, 'listo': 0, 'entregado': 1, 'cancelado': 2},
      'total': 4,
    },
    {
      'modalidad': 'para_llevar',
      'porEstado': {'pendiente': 0, 'en_preparacion': 0, 'listo': 0, 'entregado': 1, 'cancelado': 1},
      'total': 2,
    },
    {
      'modalidad': 'venta_directa',
      'porEstado': {'pendiente': 0, 'en_preparacion': 0, 'listo': 0, 'entregado': 1, 'cancelado': 0},
      'total': 1,
    },
  ],
  'porModalidad': {'comer_aqui': 4, 'para_llevar': 2, 'venta_directa': 1},
  'porEstado': {'pendiente': 0, 'en_preparacion': 1, 'listo': 0, 'entregado': 3, 'cancelado': 3},
  'total': 7,
};

Map<String, dynamic> productosJson(Periodo p, String? categoria, {bool sinVentas = false}) {
  // Champiñones: una entera y dos mitades. Napolitana no se vendió.
  final todos =
      [
            {'id': 20, 'nombre': 'Soda 2 L', 'categoria': 'bebida', 'unidades': 3},
            {'id': 3, 'nombre': 'Champiñones', 'categoria': 'pizza', 'unidades': 2},
            {'id': 1, 'nombre': 'Clásica', 'categoria': 'pizza', 'unidades': 1},
            {'id': 30, 'nombre': 'Extra queso', 'categoria': 'extra', 'unidades': 1},
            {'id': 5, 'nombre': 'Hawaiana', 'categoria': 'pizza', 'unidades': 1},
            {'id': 7, 'nombre': 'Napolitana', 'categoria': 'pizza', 'unidades': 0},
          ]
          .where((x) => categoria == null || x['categoria'] == categoria)
          .map((x) => sinVentas ? {...x, 'unidades': 0} : x)
          .toList();
  final menos = [...todos]..sort((a, b) => (a['unidades'] as num).compareTo(b['unidades'] as num));
  return {
    'periodo': periodoJson(p),
    'categoria': categoria,
    'productos': todos,
    'masPedidos': todos,
    'menosPedidos': menos,
    'totalUnidades': todos.fold<num>(0, (s, x) => s + (x['unidades'] as num)),
  };
}

// Las horas de D y G son ilustrativas; los números, los de la integración.
Map<String, dynamic> cancelacionesJson(Periodo p) => {
  'periodo': periodoJson(p),
  'pedidos': 6,
  'cancelados': 3,
  'porcentaje': 50,
  'motivos': [
    {'motivo': 'El cliente se fue', 'cantidad': 2},
    {'motivo': 'Error al tomar el pedido', 'cantidad': 1},
  ],
  'lista': [
    {
      'id': 3,
      'dia': '2026-12-01',
      'numero': 1,
      'fechaHora': '2026-12-01T23:03:00.000Z',
      'motivo': 'El cliente se fue',
      'canceladoPor': 'Recepcion de prueba',
    },
    {
      'id': 4,
      'dia': '2026-12-01',
      'numero': 2,
      'fechaHora': '2026-12-01T23:20:00.000Z',
      'motivo': 'el CLIENTE se fue',
      'canceladoPor': 'Recepcion de prueba',
    },
    {
      'id': 7,
      'dia': '2026-12-01',
      'numero': 3,
      'fechaHora': '2026-12-02T01:00:00.000Z',
      'motivo': 'Error al tomar el pedido',
      'canceladoPor': 'Recepcion de prueba',
    },
  ],
  'listaCompleta': true,
};

Map<String, dynamic> importesJson(Periodo p) => {
  'periodo': periodoJson(p),
  'aclaracion': 'Importe registrado de pedidos entregados; no es un registro de cobros.',
  'porDia': [
    {'dia': '2026-11-30', 'pedidos': 2, 'importe': 178, 'promedio': 89},
    {'dia': '2026-12-01', 'pedidos': 1, 'importe': 40, 'promedio': 40},
    {'dia': '2026-12-02', 'pedidos': 0, 'importe': 0, 'promedio': 0},
  ],
  'porModalidad': {
    'comer_aqui': {'pedidos': 1, 'importe': 58, 'promedio': 58},
    'para_llevar': {'pedidos': 1, 'importe': 120, 'promedio': 120},
    'venta_directa': {'pedidos': 1, 'importe': 40, 'promedio': 40},
  },
  'total': {'pedidos': 3, 'importe': 218, 'promedio': 72.67},
};

Map<String, dynamic> tiemposJson(Periodo p) => {
  'periodo': periodoJson(p),
  'unidad': 'segundos',
  'tramos': [
    {'tramo': 'registro_inicio', 'pedidos': 3, 'mediana': 240, 'percentil90': 288},
    {'tramo': 'inicio_listo', 'pedidos': 2, 'mediana': 840, 'percentil90': 888},
    {'tramo': 'listo_entrega', 'pedidos': 2, 'mediana': 210, 'percentil90': 282},
    {'tramo': 'registro_entrega', 'pedidos': 2, 'mediana': 1260, 'percentil90': 1452},
  ],
  'demora': {'umbralMinutos': 15, 'conListo': 2, 'demorados': 1, 'porcentaje': 50},
};

/// Un pedido como lo devuelve la API. Su [id] decide el número, el cliente y el estado: los
/// pares, cancelados.
Map<String, dynamic> pedidoJson(
  int id, {
  bool ventaDirecta = false,
  bool conCelular = false,
  bool conHistorial = false,
}) => {
  'id': id,
  'numero': ventaDirecta ? null : id,
  'estado': ventaDirecta ? 'entregado' : (id.isEven ? 'cancelado' : 'entregado'),
  'paraLlevar': ventaDirecta ? null : id % 3 == 0,
  'cliente': ventaDirecta ? null : {'nombre': 'Cliente $id', 'celular': ?(conCelular ? '70000001' : null)},
  'observacion': null,
  'total': 65,
  'creadoEn': '2026-12-03T18:${(id % 60).toString().padLeft(2, '0')}:00.000Z',
  'creadoPor': 'Recepcion Demostracion',
  'version': 1,
  'lineas': [
    {
      'id': id * 10,
      'producto': {
        'id': 3,
        'nombre': ventaDirecta ? 'Soda 2 L' : 'Champiñones',
        'categoria': ventaDirecta ? 'bebida' : 'pizza',
      },
      'mitad': ventaDirecta ? null : {'id': 5, 'nombre': 'Hawaiana'},
      'cantidad': 1,
      'precioUnitario': 65,
      'subtotal': 65,
      'agregadoEn': null,
      'extras': [
        if (!ventaDirecta)
          {
            'id': id * 10 + 1,
            'producto': {'id': 30, 'nombre': 'Extra queso', 'categoria': 'extra'},
            'cantidad': 1,
          },
      ],
    },
  ],
  if (conHistorial)
    'historial': [
      {
        'estado': 'pendiente',
        'usuario': 'Recepcion Demostracion',
        'fechaHora': '2026-12-03T18:00:00.000Z',
        'motivo': null,
      },
      {
        'estado': 'en_preparacion',
        'usuario': 'Cocina Demostracion',
        'fechaHora': '2026-12-03T18:04:00.000Z',
        'motivo': null,
      },
      {
        'estado': 'cancelado',
        'usuario': 'Recepcion Demostracion',
        'fechaHora': '2026-12-03T18:10:00.000Z',
        'motivo': 'El cliente se fue',
      },
    ],
};

/// Responde con esos números y anota cada consulta, para que la prueba vea qué se pidió.
class FuenteFalsa implements FuenteDeReportes {
  /// Lo que se consultó, en orden: ('pedidos', periodo), ('historial', filtros)...
  final consultas = <(String, Object?)>[];

  /// Cuántas consultas más fallan antes de responder bien.
  var fallar = 0;

  /// Cuántos pedidos hay en el historial: 45 son tres páginas.
  var totalDelHistorial = 45;

  /// Con celular: lo que el servidor manda a Recepción.
  var conCelular = false;

  /// Un periodo en que no se vendió nada: todos los productos con cero.
  var sinVentas = false;

  Future<T> _responder<T>(String que, Object? con, T Function() armar) async {
    consultas.add((que, con));
    if (fallar > 0) {
      fallar--;
      throw const ErrorApi(0, 'SIN_CONEXION', 'No hay conexión con el servidor.');
    }
    return armar();
  }

  Iterable<String> get tipos => consultas.map((c) => c.$1);

  @override
  Future<ReportePedidos> pedidos(Periodo periodo) =>
      _responder('pedidos', periodo, () => ReportePedidos.desdeJson(pedidosJson(periodo)));

  @override
  Future<ReporteProductos> productos(Periodo periodo, {CategoriaDeReporte? categoria}) => _responder('productos', (
    periodo,
    categoria,
  ), () => ReporteProductos.desdeJson(productosJson(periodo, categoria?.nombreApi, sinVentas: sinVentas)));

  @override
  Future<ReporteCancelaciones> cancelaciones(Periodo periodo) =>
      _responder('cancelaciones', periodo, () => ReporteCancelaciones.desdeJson(cancelacionesJson(periodo)));

  @override
  Future<ReporteImportes> importes(Periodo periodo) =>
      _responder('importes', periodo, () => ReporteImportes.desdeJson(importesJson(periodo)));

  @override
  Future<ReporteTiempos> tiempos(Periodo periodo) =>
      _responder('tiempos', periodo, () => ReporteTiempos.desdeJson(tiemposJson(periodo)));

  @override
  Future<PaginaDelHistorial> historial(FiltrosDelHistorial filtros) => _responder('historial', filtros, () {
    const porPagina = 20;
    final total = totalDelHistorial;
    final desde = (filtros.pagina - 1) * porPagina;
    final hasta = (desde + porPagina).clamp(0, total);
    return PaginaDelHistorial.desdeJson({
      'pedidos': [
        for (var i = desde; i < hasta; i++)
          pedidoJson(total - i, ventaDirecta: (total - i) % 7 == 0, conCelular: conCelular),
      ],
      'pagina': filtros.pagina,
      'porPagina': porPagina,
      'total': total,
      'paginas': total == 0 ? 1 : (total / porPagina).ceil(),
    });
  });

  @override
  Future<PedidoDelHistorial> pedidoDelHistorial(int id) => _responder(
    'pedido',
    id,
    () => PedidoDelHistorial.desdeJson(pedidoJson(id, conCelular: conCelular, conHistorial: true)),
  );
}
