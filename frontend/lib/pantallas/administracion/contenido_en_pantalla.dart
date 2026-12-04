import 'package:flutter/material.dart';

import '../../reportes/contenido_de_reporte.dart';
import '../../tema.dart';
import 'graficos.dart';

/// Lo que hace el botón *Descargar PDF* con el reporte que se está viendo.
typedef AlDescargarPdf = Future<void> Function(ContenidoDeReporte contenido);

/// Dibuja un reporte en la pantalla: el aviso, los totales y cada sección con sus gráficos y
/// tablas. El PDF dibuja la misma descripción (pdf_de_reporte.dart), así que muestra lo mismo.
class DibujoDeContenido extends StatelessWidget {
  const DibujoDeContenido({super.key, required this.contenido, this.alDescargar});

  final ContenidoDeReporte contenido;

  /// Nulo donde no se puede descargar (en las pruebas que no lo usan, por ejemplo).
  final AlDescargarPdf? alDescargar;

  @override
  Widget build(BuildContext context) {
    final descargar = alDescargar;
    final aviso = contenido.aviso;
    return PartesDeReporte([
      if (descargar != null)
        Align(alignment: Alignment.centerRight, child: _BotonDescargar(alDescargar: () => descargar(contenido))),
      if (aviso != null) _Aviso(aviso),
      FilaDeTotales(
        tarjetas: [
          for (final t in contenido.totales)
            TarjetaDeTotal(
              key: t.clave == null ? null : Key(t.clave!),
              etiqueta: t.etiqueta,
              valor: t.valor,
              detalle: t.detalle,
            ),
        ],
      ),
      for (final s in contenido.secciones)
        SeccionDeReporte(
          titulo: s.titulo,
          nota: s.nota,
          child: PartesDeReporte([for (final c in s.cuerpos) _cuerpo(c)]),
        ),
    ]);
  }

  Widget _cuerpo(Cuerpo cuerpo) => switch (cuerpo) {
    Barras(:final barras, :final clave, :final vacio) => BarrasHorizontales(
      key: clave == null ? null : Key(clave),
      barras: barras,
      vacio: vacio,
    ),
    Columnas(:final dias, :final vacio) => ColumnasPorDia(dias: dias, vacio: vacio),
    Tabla(:final columnas, :final filas, :final pie, :final clave, :final vacio) => TablaSimple(
      key: clave == null ? null : Key(clave),
      columnas: columnas,
      filas: filas,
      pie: pie,
      vacio: vacio,
    ),
  };
}

/// Las partes de un reporte, una debajo de la otra, con aire entre ellas.
class PartesDeReporte extends StatelessWidget {
  const PartesDeReporte(this.partes, {super.key});
  final List<Widget> partes;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, p) in partes.indexed) ...[if (i > 0) const SizedBox(height: 16), p],
    ],
  );
}

/// Lo primero que se lee, en amarillo: los importes dicen que no son un registro de cobros.
class _Aviso extends StatelessWidget {
  const _Aviso(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('aviso-del-reporte'),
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
            texto,
            style: const TextStyle(color: textoSobreAmarillo, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

/// *Descargar PDF*: mientras se arma, el botón espera y no se puede tocar dos veces.
class _BotonDescargar extends StatefulWidget {
  const _BotonDescargar({required this.alDescargar});
  final Future<void> Function() alDescargar;

  @override
  State<_BotonDescargar> createState() => _BotonDescargarState();
}

class _BotonDescargarState extends State<_BotonDescargar> {
  var _armando = false;

  Future<void> _descargar() async {
    setState(() => _armando = true);
    try {
      await widget.alDescargar();
    } finally {
      if (mounted) setState(() => _armando = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    key: const Key('descargar-pdf'),
    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
    onPressed: _armando ? null : _descargar,
    icon: _armando
        ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
        : const Icon(Icons.picture_as_pdf_outlined),
    label: Text(_armando ? 'Armando el PDF…' : 'Descargar PDF'),
  );
}
