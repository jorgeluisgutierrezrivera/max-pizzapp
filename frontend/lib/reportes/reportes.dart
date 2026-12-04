import 'package:flutter/foundation.dart';

import '../pedidos/pedido.dart';
import 'periodo.dart';

// Los cinco reportes y el historial, como los devuelve la API (tarjeta 17). La app no suma
// ni cuenta nada: los números los calcula la base (D-85), y la pantalla y el PDF muestran
// los mismos.

/// Las tres formas en que sale un pedido. La venta directa de bebidas no tiene cliente
/// (D-38).
enum Modalidad {
  comerAqui('comer_aqui', 'Para comer aquí'),
  paraLlevar('para_llevar', 'Para llevar'),
  ventaDirecta('venta_directa', 'Venta de bebidas');

  const Modalidad(this.nombreApi, this.etiqueta);
  final String nombreApi;
  final String etiqueta;

  static Modalidad desdeApi(String texto) => values.firstWhere(
    (m) => m.nombreApi == texto,
    orElse: () => throw FormatException('Modalidad desconocida: $texto'),
  );
}

/// Las categorías por las que se filtran los productos (R2).
enum CategoriaDeReporte {
  pizza('pizza', 'Pizzas'),
  bebida('bebida', 'Bebidas'),
  extra('extra', 'Extras');

  const CategoriaDeReporte(this.nombreApi, this.etiqueta);
  final String nombreApi;
  final String etiqueta;
}

/// Los cinco reportes. El título es el nombre con que el tribunal pidió cada uno (los cuatro
/// primeros) o el de su recomendación (el quinto): la pantalla y el PDF lo usan igual, para que
/// cada reporte se reconozca sin traducir.
enum Reporte {
  pedidos('Pedidos por periodo, modalidad y estado'),
  productos('Productos más y menos solicitados'),
  cancelaciones('Cancelaciones y motivos'),
  importes('Importes de pedidos entregados'),
  tiempos('Tiempos entre estados');

  const Reporte(this.titulo);
  final String titulo;
}

Periodo _periodo(Map<String, dynamic> j) {
  final p = j['periodo'] as Map<String, dynamic>;
  return Periodo(leerFecha(p['desde'] as String)!, leerFecha(p['hasta'] as String)!);
}

DateTime _dia(Object? texto) => leerFecha(texto as String)!;

/// El dinero llega en bolivianos con dos decimales; la app lo lleva en centavos.
int _centavos(Object? bs) => ((bs as num) * 100).round();

Map<EstadoPedido, int> _porEstado(Object? j) => {
  for (final e in EstadoPedido.values) e: ((j as Map<String, dynamic>)[e.nombreApi] as num?)?.toInt() ?? 0,
};

Map<Modalidad, int> _porModalidad(Object? j) => {
  for (final m in Modalidad.values) m: ((j as Map<String, dynamic>)[m.nombreApi] as num?)?.toInt() ?? 0,
};

@immutable
class CantidadDelDia {
  const CantidadDelDia(this.dia, this.cantidad);
  final DateTime dia;
  final int cantidad;
}

/// R1. Pedidos por día, por modalidad y por estado.
@immutable
class ReportePedidos {
  const ReportePedidos({
    required this.periodo,
    required this.porDia,
    required this.cruce,
    required this.porModalidad,
    required this.porEstado,
    required this.total,
  });

  factory ReportePedidos.desdeJson(Map<String, dynamic> j) => ReportePedidos(
    periodo: _periodo(j),
    porDia: [
      for (final d in j['porDia'] as List<dynamic>)
        CantidadDelDia(_dia((d as Map<String, dynamic>)['dia']), (d['cantidad'] as num).toInt()),
    ],
    cruce: {
      for (final c in j['cruce'] as List<dynamic>)
        Modalidad.desdeApi((c as Map<String, dynamic>)['modalidad'] as String): _porEstado(c['porEstado']),
    },
    porModalidad: _porModalidad(j['porModalidad']),
    porEstado: _porEstado(j['porEstado']),
    total: (j['total'] as num).toInt(),
  );

  final Periodo periodo;
  final List<CantidadDelDia> porDia;

  /// Modalidad × estado.
  final Map<Modalidad, Map<EstadoPedido, int>> cruce;
  final Map<Modalidad, int> porModalidad;
  final Map<EstadoPedido, int> porEstado;
  final int total;
}

@immutable
class UnidadesDeProducto {
  const UnidadesDeProducto({required this.nombre, required this.categoria, required this.unidades});

  factory UnidadesDeProducto.desdeJson(Map<String, dynamic> j) => UnidadesDeProducto(
    nombre: j['nombre'] as String,
    categoria: j['categoria'] as String,
    unidades: (j['unidades'] as num).toDouble(),
  );

  final String nombre;
  final String categoria;

  /// Puede tener media: una pizza de dos mitades cuenta 0,5 para cada sabor (D-90).
  final double unidades;
}

/// R2. Productos más y menos solicitados.
@immutable
class ReporteProductos {
  const ReporteProductos({
    required this.periodo,
    required this.categoria,
    required this.productos,
    required this.masPedidos,
    required this.menosPedidos,
    required this.totalUnidades,
  });

  factory ReporteProductos.desdeJson(Map<String, dynamic> j) {
    List<UnidadesDeProducto> lista(String clave) => [
      for (final p in j[clave] as List<dynamic>) UnidadesDeProducto.desdeJson(p as Map<String, dynamic>),
    ];
    final categoria = j['categoria'] as String?;
    return ReporteProductos(
      periodo: _periodo(j),
      categoria: CategoriaDeReporte.values.where((c) => c.nombreApi == categoria).firstOrNull,
      productos: lista('productos'),
      masPedidos: lista('masPedidos'),
      menosPedidos: lista('menosPedidos'),
      totalUnidades: (j['totalUnidades'] as num).toDouble(),
    );
  }

  final Periodo periodo;

  /// Nula: todas.
  final CategoriaDeReporte? categoria;
  final List<UnidadesDeProducto> productos;
  final List<UnidadesDeProducto> masPedidos;
  final List<UnidadesDeProducto> menosPedidos;
  final double totalUnidades;
}

@immutable
class MotivoDeCancelacion {
  const MotivoDeCancelacion(this.motivo, this.cantidad);
  final String motivo;
  final int cantidad;
}

@immutable
class Cancelacion {
  const Cancelacion({
    required this.dia,
    required this.numero,
    required this.fechaHora,
    required this.motivo,
    required this.canceladoPor,
  });

  factory Cancelacion.desdeJson(Map<String, dynamic> j) => Cancelacion(
    dia: _dia(j['dia']),
    numero: (j['numero'] as num?)?.toInt(),
    fechaHora: DateTime.parse(j['fechaHora'] as String),
    motivo: j['motivo'] as String? ?? '',
    canceladoPor: j['canceladoPor'] as String? ?? '',
  );

  final DateTime dia;
  final int? numero;
  final DateTime fechaHora;
  final String motivo;
  final String canceladoPor;
}

/// R3. Cancelaciones y motivos. Sin nombres ni celulares de clientes: cada pedido se
/// identifica por su día y su número (plan 17, sección 6).
@immutable
class ReporteCancelaciones {
  const ReporteCancelaciones({
    required this.periodo,
    required this.pedidos,
    required this.cancelados,
    required this.porcentaje,
    required this.motivos,
    required this.lista,
    required this.listaCompleta,
  });

  factory ReporteCancelaciones.desdeJson(Map<String, dynamic> j) => ReporteCancelaciones(
    periodo: _periodo(j),
    pedidos: (j['pedidos'] as num).toInt(),
    cancelados: (j['cancelados'] as num).toInt(),
    porcentaje: (j['porcentaje'] as num).toDouble(),
    motivos: [
      for (final m in j['motivos'] as List<dynamic>)
        MotivoDeCancelacion((m as Map<String, dynamic>)['motivo'] as String? ?? '', (m['cantidad'] as num).toInt()),
    ],
    lista: [for (final c in j['lista'] as List<dynamic>) Cancelacion.desdeJson(c as Map<String, dynamic>)],
    listaCompleta: j['listaCompleta'] as bool? ?? true,
  );

  final Periodo periodo;

  /// Los pedidos con cliente del periodo: sobre ellos se saca el porcentaje.
  final int pedidos;
  final int cancelados;
  final double porcentaje;
  final List<MotivoDeCancelacion> motivos;
  final List<Cancelacion> lista;

  /// Falso si había más de mil y la lista se cortó.
  final bool listaCompleta;
}

@immutable
class Importe {
  const Importe({required this.pedidos, required this.importe, required this.promedio});

  factory Importe.desdeJson(Map<String, dynamic> j) => Importe(
    pedidos: (j['pedidos'] as num).toInt(),
    importe: _centavos(j['importe']),
    promedio: _centavos(j['promedio']),
  );

  final int pedidos;

  /// En centavos.
  final int importe;
  final int promedio;
}

/// R4. Importes de los pedidos entregados. No es un registro de cobros, y lo dice.
@immutable
class ReporteImportes {
  const ReporteImportes({
    required this.periodo,
    required this.aclaracion,
    required this.porDia,
    required this.porModalidad,
    required this.total,
  });

  factory ReporteImportes.desdeJson(Map<String, dynamic> j) => ReporteImportes(
    periodo: _periodo(j),
    aclaracion: j['aclaracion'] as String? ?? '',
    porDia: [
      for (final d in j['porDia'] as List<dynamic>) (_dia((d as Map<String, dynamic>)['dia']), Importe.desdeJson(d)),
    ],
    porModalidad: {
      for (final m in Modalidad.values)
        m: Importe.desdeJson((j['porModalidad'] as Map<String, dynamic>)[m.nombreApi] as Map<String, dynamic>),
    },
    total: Importe.desdeJson(j['total'] as Map<String, dynamic>),
  );

  final Periodo periodo;
  final String aclaracion;
  final List<(DateTime, Importe)> porDia;
  final Map<Modalidad, Importe> porModalidad;
  final Importe total;
}

/// Los cuatro tramos que mide el R5, en el orden en que los recorre un pedido. Dichos con
/// palabras, sin flechas: la letra del PDF no tiene la flecha.
enum Tramo {
  registroInicio('registro_inicio', 'Del registro al inicio de la preparación'),
  inicioListo('inicio_listo', 'Del inicio de la preparación a listo'),
  listoEntrega('listo_entrega', 'De listo a la entrega'),
  registroEntrega('registro_entrega', 'Del registro a la entrega (el recorrido entero)');

  const Tramo(this.nombreApi, this.etiqueta);
  final String nombreApi;
  final String etiqueta;
}

@immutable
class TiempoDeTramo {
  const TiempoDeTramo({required this.tramo, required this.pedidos, required this.mediana, required this.percentil90});

  final Tramo tramo;

  /// Cuántos pedidos pasaron por los dos extremos del tramo.
  final int pedidos;

  /// En segundos; nulos si ningún pedido pasó por el tramo.
  final int? mediana;
  final int? percentil90;
}

/// R5. Tiempos entre estados y cuántos pasaron los 15 minutos (RF-10).
@immutable
class ReporteTiempos {
  const ReporteTiempos({
    required this.periodo,
    required this.tramos,
    required this.umbralMinutos,
    required this.conListo,
    required this.demorados,
    required this.porcentajeDemorados,
  });

  factory ReporteTiempos.desdeJson(Map<String, dynamic> j) {
    final porNombre = {for (final t in j['tramos'] as List<dynamic>) (t as Map<String, dynamic>)['tramo']: t};
    final demora = j['demora'] as Map<String, dynamic>;
    return ReporteTiempos(
      periodo: _periodo(j),
      tramos: [
        for (final tramo in Tramo.values)
          if (porNombre[tramo.nombreApi] case final Map<String, dynamic> t)
            TiempoDeTramo(
              tramo: tramo,
              pedidos: (t['pedidos'] as num).toInt(),
              mediana: (t['mediana'] as num?)?.toInt(),
              percentil90: (t['percentil90'] as num?)?.toInt(),
            ),
      ],
      umbralMinutos: (demora['umbralMinutos'] as num).toInt(),
      conListo: (demora['conListo'] as num).toInt(),
      demorados: (demora['demorados'] as num).toInt(),
      porcentajeDemorados: (demora['porcentaje'] as num).toDouble(),
    );
  }

  final Periodo periodo;
  final List<TiempoDeTramo> tramos;
  final int umbralMinutos;
  final int conListo;
  final int demorados;
  final double porcentajeDemorados;
}

/// "4 min 30 s", "1 h 05 min", "45 s"; "—" si no hay dato.
String duracion(int? segundos) {
  if (segundos == null) return '—';
  if (segundos < 60) return '$segundos s';
  final minutos = segundos ~/ 60;
  if (minutos < 60) {
    final resto = segundos % 60;
    return resto == 0 ? '$minutos min' : '$minutos min ${resto.toString().padLeft(2, '0')} s';
  }
  return '${minutos ~/ 60} h ${(minutos % 60).toString().padLeft(2, '0')} min';
}

/// "3", "2,5": las unidades con media pizza.
String unidadesTexto(double unidades) {
  if (unidades == unidades.roundToDouble()) return unidades.toInt().toString();
  return unidades.toStringAsFixed(1).replaceAll('.', ',');
}

/// "33,3 %".
String porcentajeTexto(double porcentaje) {
  final texto = porcentaje == porcentaje.roundToDouble()
      ? porcentaje.toInt().toString()
      : porcentaje.toStringAsFixed(1);
  return '${texto.replaceAll('.', ',')} %';
}

// --- El historial ---------------------------------------------------------------------------

/// Un paso del pedido: quién lo cambió, a qué estado, cuándo y, si lo canceló, por qué.
@immutable
class CambioDeEstado {
  const CambioDeEstado({required this.estado, required this.usuario, required this.fechaHora, this.motivo});

  factory CambioDeEstado.desdeJson(Map<String, dynamic> j) => CambioDeEstado(
    estado: EstadoPedido.desdeApi(j['estado'] as String),
    usuario: j['usuario'] as String? ?? '',
    fechaHora: DateTime.parse(j['fechaHora'] as String),
    motivo: j['motivo'] as String?,
  );

  final EstadoPedido estado;
  final String usuario;
  final DateTime fechaHora;
  final String? motivo;
}

/// Un pedido del historial: el mismo pedido de la cola, más su modalidad, quién lo registró
/// y, al abrirlo, sus cambios de estado.
@immutable
class PedidoDelHistorial {
  const PedidoDelHistorial({required this.pedido, required this.modalidad, this.creadoPor, this.cambios = const []});

  factory PedidoDelHistorial.desdeJson(Map<String, dynamic> j) {
    final pedido = Pedido.desdeJson(j);
    return PedidoDelHistorial(
      pedido: pedido,
      modalidad: j['cliente'] == null
          ? Modalidad.ventaDirecta
          : pedido.paraLlevar
          ? Modalidad.paraLlevar
          : Modalidad.comerAqui,
      creadoPor: j['creadoPor'] as String?,
      cambios: [
        for (final c in (j['historial'] as List<dynamic>? ?? const []))
          CambioDeEstado.desdeJson(c as Map<String, dynamic>),
      ],
    );
  }

  final Pedido pedido;
  final Modalidad modalidad;
  final String? creadoPor;
  final List<CambioDeEstado> cambios;
}

/// Lo que se busca en el historial. Lo que es nulo o está vacío, no filtra.
@immutable
class FiltrosDelHistorial {
  const FiltrosDelHistorial({
    required this.periodo,
    this.estados = const {},
    this.modalidades = const {},
    this.numero,
    this.cliente,
    this.pagina = 1,
  });

  final Periodo periodo;
  final Set<EstadoPedido> estados;
  final Set<Modalidad> modalidades;
  final int? numero;
  final String? cliente;
  final int pagina;

  FiltrosDelHistorial enLaPagina(int otra) => FiltrosDelHistorial(
    periodo: periodo,
    estados: estados,
    modalidades: modalidades,
    numero: numero,
    cliente: cliente,
    pagina: otra,
  );

  /// Los parámetros de GET /api/v1/historial, en el orden de los estados y modalidades de la
  /// app: el mismo filtro da siempre la misma dirección.
  Map<String, String> get consulta => {
    ...periodo.consulta,
    if (estados.isNotEmpty)
      'estado': [
        for (final e in EstadoPedido.values)
          if (estados.contains(e)) e.nombreApi,
      ].join(','),
    if (modalidades.isNotEmpty)
      'modalidad': [
        for (final m in Modalidad.values)
          if (modalidades.contains(m)) m.nombreApi,
      ].join(','),
    if (numero != null) 'numero': '$numero',
    if (cliente != null && cliente!.trim().isNotEmpty) 'cliente': cliente!.trim(),
    if (pagina > 1) 'pagina': '$pagina',
  };
}

@immutable
class PaginaDelHistorial {
  const PaginaDelHistorial({
    required this.pedidos,
    required this.pagina,
    required this.paginas,
    required this.total,
    required this.porPagina,
  });

  factory PaginaDelHistorial.desdeJson(Map<String, dynamic> j) => PaginaDelHistorial(
    pedidos: [for (final p in j['pedidos'] as List<dynamic>) PedidoDelHistorial.desdeJson(p as Map<String, dynamic>)],
    pagina: (j['pagina'] as num).toInt(),
    paginas: (j['paginas'] as num).toInt(),
    total: (j['total'] as num).toInt(),
    porPagina: (j['porPagina'] as num).toInt(),
  );

  final List<PedidoDelHistorial> pedidos;
  final int pagina;
  final int paginas;
  final int total;
  final int porPagina;
}
