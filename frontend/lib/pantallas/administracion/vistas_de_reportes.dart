import 'package:flutter/material.dart';

import '../../api/cliente_api.dart';
import '../../carta/producto.dart';
import '../../pedidos/pedido.dart';
import '../../reportes/fuente_de_reportes.dart';
import '../../reportes/periodo.dart';
import '../../reportes/reportes.dart';
import '../../tema.dart';
import 'graficos.dart';

/// Carga algo de la API y lo dibuja: mientras tanto, un indicador; si falla, el mensaje y
/// *Reintentar*. Vuelve a cargar cuando cambia [clave] (el periodo, la categoría).
class VistaQueCarga<T> extends StatefulWidget {
  const VistaQueCarga({super.key, required this.clave, required this.cargar, required this.dibujar});

  final Object clave;
  final Future<T> Function() cargar;
  final Widget Function(BuildContext context, T datos) dibujar;

  @override
  State<VistaQueCarga<T>> createState() => _VistaQueCargaState<T>();
}

class _VistaQueCargaState<T> extends State<VistaQueCarga<T>> {
  late Future<T> _datos = widget.cargar();

  @override
  void didUpdateWidget(covariant VistaQueCarga<T> anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.clave != widget.clave) _datos = widget.cargar();
  }

  // Con llaves: setState no acepta un callback que devuelva un Future.
  void _reintentar() => setState(() {
    _datos = widget.cargar();
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _datos,
      builder: (context, estado) {
        if (estado.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (estado.hasError) {
          final error = estado.error;
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 40, color: Theme.of(context).colorScheme.error),
                const SizedBox(height: 12),
                Text(
                  error is ErrorApi ? error.mensaje : 'No se pudo consultar el reporte.',
                  key: const Key('reporte-error'),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: _reintentar,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar'),
                ),
              ],
            ),
          );
        }
        return widget.dibujar(context, estado.requireData);
      },
    );
  }
}

/// Las partes de un reporte, una debajo de la otra, con aire entre ellas.
class _Partes extends StatelessWidget {
  const _Partes(this.partes);
  final List<Widget> partes;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, p) in partes.indexed) ...[if (i > 0) const SizedBox(height: 16), p],
    ],
  );
}

String _dePedidos(int n) => n == 1 ? '1 pedido' : '$n pedidos';

// --- R1 -------------------------------------------------------------------------------------

class VistaPedidos extends StatelessWidget {
  const VistaPedidos({super.key, required this.fuente, required this.periodo});
  final FuenteDeReportes fuente;
  final Periodo periodo;

  @override
  Widget build(BuildContext context) => VistaQueCarga<ReportePedidos>(
    clave: periodo,
    cargar: () => fuente.pedidos(periodo),
    dibujar: (context, r) => _Partes([
      FilaDeTotales(
        tarjetas: [
          TarjetaDeTotal(key: const Key('total-pedidos'), etiqueta: 'Pedidos en el periodo', valor: '${r.total}'),
          TarjetaDeTotal(etiqueta: 'Entregados', valor: '${r.porEstado[EstadoPedido.entregado]}'),
          TarjetaDeTotal(etiqueta: 'Cancelados', valor: '${r.porEstado[EstadoPedido.cancelado]}'),
          TarjetaDeTotal(
            etiqueta: 'Ventas de bebidas',
            valor: '${r.porModalidad[Modalidad.ventaDirecta]}',
            detalle: 'Sin cliente, entregadas al momento',
          ),
        ],
      ),
      SeccionDeReporte(
        titulo: 'Pedidos por día',
        nota: 'Todos los pedidos registrados cada día, en cualquier estado.',
        child: ColumnasPorDia(
          dias: [for (final d in r.porDia) (dia: d.dia, valor: d.cantidad.toDouble(), texto: _dePedidos(d.cantidad))],
        ),
      ),
      SeccionDeReporte(
        titulo: 'Pedidos por modalidad',
        child: BarrasHorizontales(
          barras: [
            for (final m in Modalidad.values)
              (etiqueta: m.etiqueta, valor: r.porModalidad[m]!.toDouble(), texto: '${r.porModalidad[m]}'),
          ],
        ),
      ),
      SeccionDeReporte(
        titulo: 'Modalidad y estado',
        nota: 'Cuántos pedidos de cada modalidad quedaron en cada estado.',
        child: TablaSimple(
          key: const Key('tabla-cruce'),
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
      ),
    ]),
  );
}

// --- R2 -------------------------------------------------------------------------------------

class VistaProductos extends StatefulWidget {
  const VistaProductos({super.key, required this.fuente, required this.periodo});
  final FuenteDeReportes fuente;
  final Periodo periodo;

  @override
  State<VistaProductos> createState() => _VistaProductosState();
}

class _VistaProductosState extends State<VistaProductos> {
  CategoriaDeReporte? _categoria;

  @override
  Widget build(BuildContext context) {
    final categoria = _categoria;
    return _Partes([
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ChoiceChip(
            key: const Key('categoria-todas'),
            label: const Text('Todo'),
            selected: categoria == null,
            onSelected: (_) => setState(() => _categoria = null),
          ),
          for (final c in CategoriaDeReporte.values)
            ChoiceChip(
              key: Key('categoria-${c.nombreApi}'),
              label: Text(c.etiqueta),
              selected: categoria == c,
              onSelected: (_) => setState(() => _categoria = c),
            ),
        ],
      ),
      VistaQueCarga<ReporteProductos>(
        clave: (widget.periodo, categoria),
        cargar: () => widget.fuente.productos(widget.periodo, categoria: categoria),
        dibujar: (context, r) {
          final conVentas = r.productos.where((p) => p.unidades > 0).length;
          List<Barra> barras(List<UnidadesDeProducto> lista) => [
            for (final p in lista) (etiqueta: p.nombre, valor: p.unidades, texto: unidadesTexto(p.unidades)),
          ];
          return _Partes([
            FilaDeTotales(
              tarjetas: [
                TarjetaDeTotal(
                  key: const Key('total-unidades'),
                  etiqueta: 'Unidades vendidas',
                  valor: unidadesTexto(r.totalUnidades),
                  detalle: 'En pedidos no cancelados',
                ),
                TarjetaDeTotal(etiqueta: 'Productos con ventas', valor: '$conVentas'),
                TarjetaDeTotal(etiqueta: 'Productos sin ventas', valor: '${r.productos.length - conVentas}'),
              ],
            ),
            SeccionDeReporte(
              titulo: 'Los más solicitados',
              nota: 'Una pizza de dos mitades cuenta media para cada sabor.',
              // Un producto que no se vendió no es de los más solicitados, aunque sobre lugar.
              child: BarrasHorizontales(
                key: const Key('barras-mas'),
                barras: barras([
                  for (final p in r.masPedidos)
                    if (p.unidades > 0) p,
                ]),
                vacio: 'No se vendió nada en este periodo.',
              ),
            ),
            SeccionDeReporte(
              titulo: 'Los menos solicitados',
              nota: 'Incluye los que no se vendieron, primero.',
              child: BarrasHorizontales(key: const Key('barras-menos'), barras: barras(r.menosPedidos)),
            ),
            SeccionDeReporte(
              titulo: 'Todos los productos',
              child: TablaSimple(
                columnas: const [
                  (titulo: 'Producto', flex: 4, numero: false),
                  (titulo: 'Categoría', flex: 2, numero: false),
                  (titulo: 'Unidades', flex: 2, numero: true),
                ],
                filas: [
                  for (final p in r.productos)
                    [
                      p.nombre,
                      CategoriaDeReporte.values.where((c) => c.nombreApi == p.categoria).firstOrNull?.etiqueta ??
                          p.categoria,
                      unidadesTexto(p.unidades),
                    ],
                ],
                pie: ['Total', '', unidadesTexto(r.totalUnidades)],
              ),
            ),
          ]);
        },
      ),
    ]);
  }
}

// --- R3 -------------------------------------------------------------------------------------

class VistaCancelaciones extends StatelessWidget {
  const VistaCancelaciones({super.key, required this.fuente, required this.periodo});
  final FuenteDeReportes fuente;
  final Periodo periodo;

  @override
  Widget build(BuildContext context) => VistaQueCarga<ReporteCancelaciones>(
    clave: periodo,
    cargar: () => fuente.cancelaciones(periodo),
    dibujar: (context, r) => _Partes([
      FilaDeTotales(
        tarjetas: [
          TarjetaDeTotal(
            etiqueta: 'Pedidos con cliente',
            valor: '${r.pedidos}',
            detalle: 'La venta de bebidas no se cancela',
          ),
          TarjetaDeTotal(key: const Key('total-cancelados'), etiqueta: 'Cancelados', valor: '${r.cancelados}'),
          TarjetaDeTotal(
            key: const Key('porcentaje-cancelados'),
            etiqueta: 'De cada 100 pedidos',
            valor: porcentajeTexto(r.porcentaje),
            detalle: 'se cancelaron',
          ),
        ],
      ),
      SeccionDeReporte(
        titulo: 'Motivos',
        nota: 'Los motivos iguales se juntan aunque estén escritos con otras mayúsculas.',
        child: BarrasHorizontales(
          key: const Key('barras-motivos'),
          vacio: 'No hubo cancelaciones en este periodo.',
          barras: [
            for (final m in r.motivos) (etiqueta: m.motivo, valor: m.cantidad.toDouble(), texto: '${m.cantidad}'),
          ],
        ),
      ),
      SeccionDeReporte(
        titulo: 'Cada cancelación',
        nota: r.listaCompleta
            ? 'Cada pedido se identifica por su día y su número, sin datos del cliente.'
            : 'Son muchas: se muestran las primeras 1000. Acorta el periodo para verlas todas.',
        child: TablaSimple(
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
      ),
    ]),
  );
}

// --- R4 -------------------------------------------------------------------------------------

class VistaImportes extends StatelessWidget {
  const VistaImportes({super.key, required this.fuente, required this.periodo});
  final FuenteDeReportes fuente;
  final Periodo periodo;

  @override
  Widget build(BuildContext context) => VistaQueCarga<ReporteImportes>(
    clave: periodo,
    cargar: () => fuente.importes(periodo),
    dibujar: (context, r) => _Partes([
      // Lo primero que se lee: que no es caja.
      Container(
        key: const Key('aclaracion-importes'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF7D6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: amarilloSuave),
        ),
        child: Row(
          children: [
            const Icon(Icons.info_outline, color: textoSobreAmarillo),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                r.aclaracion,
                style: const TextStyle(color: textoSobreAmarillo, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
      FilaDeTotales(
        tarjetas: [
          TarjetaDeTotal(
            key: const Key('total-importe'),
            etiqueta: 'Importe registrado',
            valor: formatoBs(r.total.importe),
          ),
          TarjetaDeTotal(etiqueta: 'Pedidos entregados', valor: '${r.total.pedidos}'),
          TarjetaDeTotal(etiqueta: 'Promedio por pedido', valor: formatoBs(r.total.promedio)),
        ],
      ),
      SeccionDeReporte(
        titulo: 'Importe por día',
        child: ColumnasPorDia(
          dias: [for (final (dia, i) in r.porDia) (dia: dia, valor: i.importe.toDouble(), texto: formatoBs(i.importe))],
        ),
      ),
      SeccionDeReporte(
        titulo: 'Por modalidad',
        child: _Partes([
          BarrasHorizontales(
            barras: [
              for (final m in Modalidad.values)
                (
                  etiqueta: m.etiqueta,
                  valor: r.porModalidad[m]!.importe.toDouble(),
                  texto: formatoBs(r.porModalidad[m]!.importe),
                ),
            ],
          ),
          TablaSimple(
            key: const Key('tabla-modalidades'),
            columnas: const [
              (titulo: 'Modalidad', flex: 3, numero: false),
              (titulo: 'Pedidos', flex: 2, numero: true),
              (titulo: 'Importe', flex: 2, numero: true),
              (titulo: 'Promedio', flex: 2, numero: true),
            ],
            filas: [
              for (final m in Modalidad.values)
                [
                  m.etiqueta,
                  '${r.porModalidad[m]!.pedidos}',
                  formatoBs(r.porModalidad[m]!.importe),
                  formatoBs(r.porModalidad[m]!.promedio),
                ],
            ],
            pie: ['Total', '${r.total.pedidos}', formatoBs(r.total.importe), formatoBs(r.total.promedio)],
          ),
        ]),
      ),
      SeccionDeReporte(
        titulo: 'Día por día',
        child: TablaSimple(
          columnas: const [
            (titulo: 'Día', flex: 3, numero: false),
            (titulo: 'Pedidos', flex: 2, numero: true),
            (titulo: 'Importe', flex: 2, numero: true),
            (titulo: 'Promedio', flex: 2, numero: true),
          ],
          filas: [
            for (final (dia, i) in r.porDia)
              [diaConSemana(dia), '${i.pedidos}', formatoBs(i.importe), formatoBs(i.promedio)],
          ],
          pie: ['Total', '${r.total.pedidos}', formatoBs(r.total.importe), formatoBs(r.total.promedio)],
        ),
      ),
    ]),
  );
}

// --- R5 -------------------------------------------------------------------------------------

class VistaTiempos extends StatelessWidget {
  const VistaTiempos({super.key, required this.fuente, required this.periodo});
  final FuenteDeReportes fuente;
  final Periodo periodo;

  @override
  Widget build(BuildContext context) => VistaQueCarga<ReporteTiempos>(
    clave: periodo,
    cargar: () => fuente.tiempos(periodo),
    dibujar: (context, r) {
      final entero = r.tramos.where((t) => t.tramo == Tramo.registroEntrega).firstOrNull;
      return _Partes([
        FilaDeTotales(
          tarjetas: [
            TarjetaDeTotal(
              key: const Key('mediana-total'),
              etiqueta: 'Del registro a la entrega',
              valor: duracion(entero?.mediana),
              detalle: 'La mitad de los pedidos tardó menos',
            ),
            TarjetaDeTotal(
              key: const Key('demorados'),
              etiqueta: 'Pasaron los ${r.umbralMinutos} minutos',
              valor: '${r.demorados} de ${r.conListo}',
              detalle: '${porcentajeTexto(r.porcentajeDemorados)} de los que llegaron a listo',
            ),
          ],
        ),
        SeccionDeReporte(
          titulo: 'Tiempo típico de cada tramo',
          nota: 'La mediana: la mitad de los pedidos tardó menos que esto.',
          child: BarrasHorizontales(
            barras: [
              for (final t in r.tramos)
                (etiqueta: t.tramo.etiqueta, valor: (t.mediana ?? 0).toDouble(), texto: duracion(t.mediana)),
            ],
          ),
        ),
        SeccionDeReporte(
          titulo: 'Mediana y percentil 90',
          nota:
              'El percentil 90: 9 de cada 10 pedidos tardaron menos que esto. Solo cuentan los pedidos '
              'que pasaron por los dos extremos del tramo.',
          child: TablaSimple(
            key: const Key('tabla-tiempos'),
            columnas: const [
              (titulo: 'Tramo', flex: 4, numero: false),
              (titulo: 'Pedidos', flex: 1, numero: true),
              (titulo: 'Mediana', flex: 2, numero: true),
              (titulo: 'Percentil 90', flex: 2, numero: true),
            ],
            filas: [
              for (final t in r.tramos)
                [t.tramo.etiqueta, '${t.pedidos}', duracion(t.mediana), duracion(t.percentil90)],
            ],
          ),
        ),
      ]);
    },
  );
}
