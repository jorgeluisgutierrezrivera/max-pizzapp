import 'package:flutter/foundation.dart';

import '../carta/producto.dart';
import '../pedidos/pedido.dart';
import 'periodo.dart';
import 'reportes.dart';

// Qué muestra cada reporte, dicho una sola vez: sus totales, sus gráficos y sus tablas, ya
// escritos como se leen. La pantalla y el PDF dibujan esta misma descripción, así que no
// pueden decir cosas distintas: los números salen de la misma respuesta de la API (D-85) y
// los textos, de aquí.

/// Una fila de un gráfico de barras: qué es, cuánto vale y cómo se escribe ese valor.
typedef Barra = ({String etiqueta, double valor, String texto});

/// Un día de un gráfico por día.
typedef DiaConValor = ({DateTime dia, double valor, String texto});

/// Una columna de una tabla: su título, cuánto ancho ocupa y si es un número (va a la
/// derecha).
typedef ColumnaDeTabla = ({String titulo, int flex, bool numero});

/// Un total destacado: "Pedidos en el periodo · 7". La clave la usan las pruebas.
typedef Total = ({String? clave, String etiqueta, String valor, String? detalle});

/// Lo que va dentro de una sección: un gráfico o una tabla.
sealed class Cuerpo {
  const Cuerpo();
}

/// Barras horizontales, para comparar cosas con nombre.
final class Barras extends Cuerpo {
  const Barras(this.barras, {this.clave, this.vacio = 'No hay datos en este periodo.'});
  final List<Barra> barras;
  final String? clave;

  /// Lo que se dice si no hay ninguna barra.
  final String vacio;
}

/// Columnas, una por día del periodo.
final class Columnas extends Cuerpo {
  const Columnas(this.dias, {this.vacio = 'No hubo ninguno en este periodo.'});
  final List<DiaConValor> dias;
  final String vacio;
}

/// Una tabla, con su fila de totales si la tiene.
final class Tabla extends Cuerpo {
  const Tabla({
    required this.columnas,
    required this.filas,
    this.pie,
    this.clave,
    this.vacio = 'No hay filas en este periodo.',
  });
  final List<ColumnaDeTabla> columnas;
  final List<List<String>> filas;
  final List<String>? pie;
  final String? clave;
  final String vacio;
}

/// Una parte del reporte: un título, una nota opcional y uno o más cuerpos.
@immutable
class Seccion {
  const Seccion(this.titulo, this.cuerpos, {this.nota});
  final String titulo;
  final String? nota;
  final List<Cuerpo> cuerpos;
}

/// Un reporte entero, listo para dibujar en la pantalla o en el PDF.
@immutable
class ContenidoDeReporte {
  const ContenidoDeReporte({
    required this.reporte,
    required this.periodo,
    this.filtros = const [],
    this.aviso,
    required this.totales,
    required this.secciones,
  });

  final Reporte reporte;
  final Periodo periodo;

  /// Los filtros aplicados además del periodo: ('Categoría', 'Pizzas').
  final List<(String, String)> filtros;

  /// Lo primero que se lee, destacado: los importes dicen que no son cobros.
  final String? aviso;
  final List<Total> totales;
  final List<Seccion> secciones;

  /// "El día 03/12/2026" o "Del 27/11/2026 al 03/12/2026 · 7 días".
  String get periodoTexto => periodo.desde == periodo.hasta
      ? 'El día ${fechaCorta(periodo.desde)}'
      : 'Del ${fechaCorta(periodo.desde)} al ${fechaCorta(periodo.hasta)} · ${periodo.dias} días';

  /// Todos los filtros, el periodo primero, como se imprimen.
  List<(String, String)> get filtrosAplicados => [('Periodo', periodoTexto), ...filtros];
}

String _dePedidos(int n) => n == 1 ? '1 pedido' : '$n pedidos';

// --- R1 -------------------------------------------------------------------------------------

ContenidoDeReporte contenidoDePedidos(ReportePedidos r) => ContenidoDeReporte(
  reporte: Reporte.pedidos,
  periodo: r.periodo,
  totales: [
    (clave: 'total-pedidos', etiqueta: 'Pedidos en el periodo', valor: '${r.total}', detalle: null),
    (clave: null, etiqueta: 'Entregados', valor: '${r.porEstado[EstadoPedido.entregado]}', detalle: null),
    (clave: null, etiqueta: 'Cancelados', valor: '${r.porEstado[EstadoPedido.cancelado]}', detalle: null),
    (
      clave: null,
      etiqueta: 'Ventas de bebidas',
      valor: '${r.porModalidad[Modalidad.ventaDirecta]}',
      detalle: 'Sin cliente, entregadas al momento',
    ),
  ],
  secciones: [
    Seccion(
      'Pedidos por día',
      nota: 'Todos los pedidos registrados cada día, en cualquier estado.',
      [
        Columnas([for (final d in r.porDia) (dia: d.dia, valor: d.cantidad.toDouble(), texto: _dePedidos(d.cantidad))]),
        Tabla(
          clave: 'tabla-por-dia',
          columnas: const [(titulo: 'Día', flex: 3, numero: false), (titulo: 'Pedidos', flex: 2, numero: true)],
          filas: [
            for (final d in r.porDia) [diaConSemana(d.dia), '${d.cantidad}'],
          ],
          pie: ['Total', '${r.total}'],
        ),
      ],
    ),
    Seccion('Pedidos por modalidad', [
      Barras([
        for (final m in Modalidad.values)
          (etiqueta: m.etiqueta, valor: r.porModalidad[m]!.toDouble(), texto: '${r.porModalidad[m]}'),
      ]),
    ]),
    Seccion('Modalidad y estado', nota: 'Cuántos pedidos de cada modalidad quedaron en cada estado.', [
      Tabla(
        clave: 'tabla-cruce',
        columnas: [
          (titulo: 'Modalidad', flex: 3, numero: false),
          for (final e in EstadoPedido.values) (titulo: e.etiqueta, flex: 2, numero: true),
          (titulo: 'Total', flex: 2, numero: true),
        ],
        filas: [
          for (final m in Modalidad.values)
            [m.etiqueta, for (final e in EstadoPedido.values) '${r.cruce[m]![e]}', '${r.porModalidad[m]}'],
        ],
        pie: ['Total', for (final e in EstadoPedido.values) '${r.porEstado[e]}', '${r.total}'],
      ),
    ]),
  ],
);

// --- R2 -------------------------------------------------------------------------------------

ContenidoDeReporte contenidoDeProductos(ReporteProductos r) {
  final conVentas = r.productos.where((p) => p.unidades > 0).length;
  List<Barra> barras(Iterable<UnidadesDeProducto> lista) => [
    for (final p in lista) (etiqueta: p.nombre, valor: p.unidades, texto: unidadesTexto(p.unidades)),
  ];
  return ContenidoDeReporte(
    reporte: Reporte.productos,
    periodo: r.periodo,
    filtros: [('Categoría', r.categoria?.etiqueta ?? 'Todas')],
    totales: [
      (
        clave: 'total-unidades',
        etiqueta: 'Unidades vendidas',
        valor: unidadesTexto(r.totalUnidades),
        detalle: 'En pedidos no cancelados',
      ),
      (clave: null, etiqueta: 'Productos con ventas', valor: '$conVentas', detalle: null),
      (clave: null, etiqueta: 'Productos sin ventas', valor: '${r.productos.length - conVentas}', detalle: null),
    ],
    secciones: [
      Seccion('Los más solicitados', nota: 'Una pizza de dos mitades cuenta media para cada sabor.', [
        // Un producto que no se vendió no es de los más solicitados, aunque sobre lugar.
        Barras(
          barras(r.masPedidos.where((p) => p.unidades > 0)),
          clave: 'barras-mas',
          vacio: 'No se vendió nada en este periodo.',
        ),
      ]),
      Seccion('Los menos solicitados', nota: 'Incluye los que no se vendieron, primero.', [
        Barras(barras(r.menosPedidos), clave: 'barras-menos'),
      ]),
      Seccion('Todos los productos', [
        Tabla(
          columnas: const [
            (titulo: 'Producto', flex: 4, numero: false),
            (titulo: 'Categoría', flex: 2, numero: false),
            (titulo: 'Unidades', flex: 2, numero: true),
          ],
          filas: [
            for (final p in r.productos)
              [
                p.nombre,
                CategoriaDeReporte.values.where((c) => c.nombreApi == p.categoria).firstOrNull?.etiqueta ?? p.categoria,
                unidadesTexto(p.unidades),
              ],
          ],
          pie: ['Total', '', unidadesTexto(r.totalUnidades)],
        ),
      ]),
    ],
  );
}

// --- R3 -------------------------------------------------------------------------------------

ContenidoDeReporte contenidoDeCancelaciones(ReporteCancelaciones r) => ContenidoDeReporte(
  reporte: Reporte.cancelaciones,
  periodo: r.periodo,
  totales: [
    (clave: null, etiqueta: 'Pedidos con cliente', valor: '${r.pedidos}', detalle: 'La venta de bebidas no se cancela'),
    (clave: 'total-cancelados', etiqueta: 'Cancelados', valor: '${r.cancelados}', detalle: null),
    (
      clave: 'porcentaje-cancelados',
      etiqueta: 'De cada 100 pedidos',
      valor: porcentajeTexto(r.porcentaje),
      detalle: 'se cancelaron',
    ),
  ],
  secciones: [
    Seccion('Motivos', nota: 'Los motivos iguales se juntan aunque estén escritos con otras mayúsculas.', [
      Barras(
        [for (final m in r.motivos) (etiqueta: m.motivo, valor: m.cantidad.toDouble(), texto: '${m.cantidad}')],
        clave: 'barras-motivos',
        vacio: 'No hubo cancelaciones en este periodo.',
      ),
    ]),
    Seccion(
      'Cada cancelación',
      nota: r.listaCompleta
          ? 'Cada pedido se identifica por su día y su número, sin datos del cliente.'
          : 'Son muchas: se muestran las primeras 1000. Acorta el periodo para verlas todas.',
      [
        Tabla(
          columnas: const [
            (titulo: 'Día', flex: 2, numero: false),
            (titulo: 'Pedido', flex: 1, numero: true),
            (titulo: 'Hora', flex: 1, numero: false),
            (titulo: 'Motivo', flex: 4, numero: false),
            (titulo: 'Canceló', flex: 2, numero: false),
          ],
          vacio: 'No hubo cancelaciones en este periodo.',
          filas: [
            for (final c in r.lista)
              [
                fechaCorta(c.dia),
                c.numero == null ? '—' : '${c.numero}',
                horaCorta(c.fechaHora),
                c.motivo,
                c.canceladoPor,
              ],
          ],
        ),
      ],
    ),
  ],
);

// --- R4 -------------------------------------------------------------------------------------

ContenidoDeReporte contenidoDeImportes(ReporteImportes r) {
  List<String> fila(String nombre, Importe i) => [nombre, '${i.pedidos}', formatoBs(i.importe), formatoBs(i.promedio)];
  const columnas = <ColumnaDeTabla>[
    (titulo: 'Pedidos', flex: 2, numero: true),
    (titulo: 'Importe', flex: 2, numero: true),
    (titulo: 'Promedio', flex: 2, numero: true),
  ];
  return ContenidoDeReporte(
    reporte: Reporte.importes,
    periodo: r.periodo,
    // Lo primero que se lee: que no es caja.
    aviso: r.aclaracion,
    totales: [
      (clave: 'total-importe', etiqueta: 'Importe registrado', valor: formatoBs(r.total.importe), detalle: null),
      (clave: null, etiqueta: 'Pedidos entregados', valor: '${r.total.pedidos}', detalle: null),
      (clave: null, etiqueta: 'Promedio por pedido', valor: formatoBs(r.total.promedio), detalle: null),
    ],
    secciones: [
      Seccion('Importe por día', [
        Columnas([for (final (dia, i) in r.porDia) (dia: dia, valor: i.importe.toDouble(), texto: formatoBs(i.importe))]),
      ]),
      Seccion('Por modalidad', [
        Barras([
          for (final m in Modalidad.values)
            (etiqueta: m.etiqueta, valor: r.porModalidad[m]!.importe.toDouble(), texto: formatoBs(r.porModalidad[m]!.importe)),
        ]),
        Tabla(
          clave: 'tabla-modalidades',
          columnas: const [(titulo: 'Modalidad', flex: 3, numero: false), ...columnas],
          filas: [for (final m in Modalidad.values) fila(m.etiqueta, r.porModalidad[m]!)],
          pie: fila('Total', r.total),
        ),
      ]),
      Seccion('Día por día', [
        Tabla(
          columnas: const [(titulo: 'Día', flex: 3, numero: false), ...columnas],
          filas: [for (final (dia, i) in r.porDia) fila(diaConSemana(dia), i)],
          pie: fila('Total', r.total),
        ),
      ]),
    ],
  );
}

// --- R5 -------------------------------------------------------------------------------------

ContenidoDeReporte contenidoDeTiempos(ReporteTiempos r) {
  final entero = r.tramos.where((t) => t.tramo == Tramo.registroEntrega).firstOrNull;
  return ContenidoDeReporte(
    reporte: Reporte.tiempos,
    periodo: r.periodo,
    totales: [
      (
        clave: 'mediana-total',
        etiqueta: 'Del registro a la entrega',
        valor: duracion(entero?.mediana),
        detalle: 'La mitad de los pedidos tardó menos',
      ),
      (
        clave: 'demorados',
        etiqueta: 'Pasaron los ${r.umbralMinutos} minutos',
        valor: '${r.demorados} de ${r.conListo}',
        detalle: '${porcentajeTexto(r.porcentajeDemorados)} de los que llegaron a listo',
      ),
    ],
    secciones: [
      Seccion('Tiempo típico de cada tramo', nota: 'La mediana: la mitad de los pedidos tardó menos que esto.', [
        Barras([
          for (final t in r.tramos)
            (etiqueta: t.tramo.etiqueta, valor: (t.mediana ?? 0).toDouble(), texto: duracion(t.mediana)),
        ]),
      ]),
      Seccion(
        'Mediana y percentil 90',
        nota:
            'El percentil 90: 9 de cada 10 pedidos tardaron menos que esto. Solo cuentan los pedidos '
            'que pasaron por los dos extremos del tramo.',
        [
          Tabla(
            clave: 'tabla-tiempos',
            columnas: const [
              (titulo: 'Tramo', flex: 4, numero: false),
              (titulo: 'Pedidos', flex: 1, numero: true),
              (titulo: 'Mediana', flex: 2, numero: true),
              (titulo: 'Percentil 90', flex: 2, numero: true),
            ],
            filas: [
              for (final t in r.tramos) [t.tramo.etiqueta, '${t.pedidos}', duracion(t.mediana), duracion(t.percentil90)],
            ],
          ),
        ],
      ),
    ],
  );
}
