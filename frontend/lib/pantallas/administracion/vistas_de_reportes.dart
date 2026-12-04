import 'package:flutter/material.dart';

import '../../api/cliente_api.dart';
import '../../reportes/contenido_de_reporte.dart';
import '../../reportes/fuente_de_reportes.dart';
import '../../reportes/periodo.dart';
import '../../reportes/reportes.dart';
import 'contenido_en_pantalla.dart';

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

// Cada reporte: lo consulta con el periodo elegido y dibuja su descripción
// (contenido_de_reporte.dart), la misma que va al PDF.

class VistaPedidos extends StatelessWidget {
  const VistaPedidos({super.key, required this.fuente, required this.periodo, this.alDescargar});
  final FuenteDeReportes fuente;
  final Periodo periodo;
  final AlDescargarPdf? alDescargar;

  @override
  Widget build(BuildContext context) => VistaQueCarga<ReportePedidos>(
    clave: periodo,
    cargar: () => fuente.pedidos(periodo),
    dibujar: (context, r) => DibujoDeContenido(contenido: contenidoDePedidos(r), alDescargar: alDescargar),
  );
}

/// Productos: además del periodo, se filtra por categoría.
class VistaProductos extends StatefulWidget {
  const VistaProductos({super.key, required this.fuente, required this.periodo, this.alDescargar});
  final FuenteDeReportes fuente;
  final Periodo periodo;
  final AlDescargarPdf? alDescargar;

  @override
  State<VistaProductos> createState() => _VistaProductosState();
}

class _VistaProductosState extends State<VistaProductos> {
  CategoriaDeReporte? _categoria;

  @override
  Widget build(BuildContext context) {
    final categoria = _categoria;
    return PartesDeReporte([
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
        dibujar: (context, r) => DibujoDeContenido(contenido: contenidoDeProductos(r), alDescargar: widget.alDescargar),
      ),
    ]);
  }
}

class VistaCancelaciones extends StatelessWidget {
  const VistaCancelaciones({super.key, required this.fuente, required this.periodo, this.alDescargar});
  final FuenteDeReportes fuente;
  final Periodo periodo;
  final AlDescargarPdf? alDescargar;

  @override
  Widget build(BuildContext context) => VistaQueCarga<ReporteCancelaciones>(
    clave: periodo,
    cargar: () => fuente.cancelaciones(periodo),
    dibujar: (context, r) => DibujoDeContenido(contenido: contenidoDeCancelaciones(r), alDescargar: alDescargar),
  );
}

class VistaImportes extends StatelessWidget {
  const VistaImportes({super.key, required this.fuente, required this.periodo, this.alDescargar});
  final FuenteDeReportes fuente;
  final Periodo periodo;
  final AlDescargarPdf? alDescargar;

  @override
  Widget build(BuildContext context) => VistaQueCarga<ReporteImportes>(
    clave: periodo,
    cargar: () => fuente.importes(periodo),
    dibujar: (context, r) => DibujoDeContenido(contenido: contenidoDeImportes(r), alDescargar: alDescargar),
  );
}

class VistaTiempos extends StatelessWidget {
  const VistaTiempos({super.key, required this.fuente, required this.periodo, this.alDescargar});
  final FuenteDeReportes fuente;
  final Periodo periodo;
  final AlDescargarPdf? alDescargar;

  @override
  Widget build(BuildContext context) => VistaQueCarga<ReporteTiempos>(
    clave: periodo,
    cargar: () => fuente.tiempos(periodo),
    dibujar: (context, r) => DibujoDeContenido(contenido: contenidoDeTiempos(r), alDescargar: alDescargar),
  );
}
