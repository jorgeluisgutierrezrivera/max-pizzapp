import 'package:flutter/material.dart';

import '../../api/usuario.dart';
import '../../reportes/contenido_de_reporte.dart';
import '../../reportes/fuente_de_reportes.dart';
import '../../reportes/pdf_de_reporte.dart';
import '../../reportes/periodo.dart';
import '../../reportes/reportes.dart';
import '../../tema.dart';
import '../esqueleto_rol.dart';
import '../historial/vista_historial.dart';
import 'contenido_en_pantalla.dart';
import 'selector_de_periodo.dart';
import 'vistas_de_reportes.dart';

/// Las pestañas de Administración: los cinco reportes y el historial. La pestaña lleva un nombre
/// corto, para que las seis entren en la barra; arriba del contenido va el título completo.
enum PestanaDeAdministracion {
  pedidos('Pedidos', Reporte.pedidos),
  productos('Productos', Reporte.productos),
  cancelaciones('Cancelaciones', Reporte.cancelaciones),
  importes('Importes', Reporte.importes),
  tiempos('Tiempos', Reporte.tiempos),
  historial('Historial', null);

  const PestanaDeAdministracion(this.etiqueta, this.reporte);
  final String etiqueta;

  /// El reporte que muestra; el historial no es un reporte.
  final Reporte? reporte;

  String get titulo => reporte?.titulo ?? 'Historial de pedidos';
}

/// Quién generó el PDF: "Administracion Demostracion (administracion.demo)".
String generadoPor(Usuario usuario) =>
    usuario.nombre.isEmpty ? usuario.usuario : '${usuario.nombre} (${usuario.usuario})';

/// La pantalla de Administración (D-82): la dueña consulta, sin tocar la operación, qué se
/// vendió, cuánto, qué se canceló y por qué, y cuánto tardan los pedidos; y busca pedidos
/// pasados. Es de solo lectura: no registra, no cambia estados, no agota productos y no se
/// conecta al canal en vivo. Aunque la app ocultara mal algo, el servidor se lo negaría.
///
/// Un reporte por pestaña, con el mismo periodo para los cinco. El historial tiene sus propios
/// filtros, fechas incluidas. Cada pestaña consulta la primera vez que se abre, y después
/// cada vez que cambia el periodo.
class PantallaAdministracion extends StatefulWidget {
  const PantallaAdministracion({
    super.key,
    required this.usuario,
    required this.alCerrarSesion,
    required this.fuente,
    this.reloj = DateTime.now,
    this.descargar,
    this.armarPdf = armarPdfConLosRecursosDeLaApp,
  });

  final Usuario usuario;
  final VoidCallback alCerrarSesion;
  final FuenteDeReportes fuente;
  final DateTime Function() reloj;

  /// Cómo llega el PDF a la persona; en la web, una descarga del navegador. Nulo: sin botón.
  final Descargar? descargar;
  final ArmarPdf armarPdf;

  @override
  State<PantallaAdministracion> createState() => _PantallaAdministracionState();
}

class _PantallaAdministracionState extends State<PantallaAdministracion> with SingleTickerProviderStateMixin {
  late final TabController _pestanas = TabController(length: PestanaDeAdministracion.values.length, vsync: this);

  /// Por defecto, la última semana: lo que la dueña mira más seguido.
  late Periodo _periodo = Atajo.ultimos7.desde(widget.reloj());

  /// Las pestañas que ya se abrieron: las demás no consultan nada hasta que se abran.
  final _abiertas = <int>{0};
  var _mostrada = 0;
  final _desplazamiento = ScrollController();

  @override
  void initState() {
    super.initState();
    _pestanas.addListener(() {
      if (_pestanas.index == _mostrada) return;
      _mostrada = _pestanas.index;
      // Cada pestaña empieza arriba.
      if (_desplazamiento.hasClients) _desplazamiento.jumpTo(0);
      setState(() => _abiertas.add(_pestanas.index));
    });
  }

  @override
  void dispose() {
    _pestanas.dispose();
    _desplazamiento.dispose();
    super.dispose();
  }

  /// Arma el PDF del reporte que se está viendo, con quién lo genera y cuándo, y lo entrega.
  Future<void> _descargarPdf(ContenidoDeReporte contenido, Descargar descargar) async {
    final avisos = ScaffoldMessenger.of(context);
    try {
      final bytes = await widget.armarPdf(
        contenido,
        generadoPor: generadoPor(widget.usuario),
        impreso: widget.reloj(),
      );
      final nombre = nombreDelPdf(contenido);
      await descargar(bytes, nombre);
      avisos.showSnackBar(SnackBar(content: Text('PDF descargado: $nombre')));
    } catch (_) {
      avisos.showSnackBar(const SnackBar(content: Text('No se pudo armar el PDF. Inténtalo de nuevo.')));
    }
  }

  Widget _contenido(PestanaDeAdministracion pestana) {
    final fuente = widget.fuente;
    final descargar = widget.descargar;
    final AlDescargarPdf? alDescargar = descargar == null ? null : (c) => _descargarPdf(c, descargar);
    return switch (pestana) {
      PestanaDeAdministracion.pedidos => VistaPedidos(fuente: fuente, periodo: _periodo, alDescargar: alDescargar),
      PestanaDeAdministracion.productos => VistaProductos(fuente: fuente, periodo: _periodo, alDescargar: alDescargar),
      PestanaDeAdministracion.cancelaciones => VistaCancelaciones(
        fuente: fuente,
        periodo: _periodo,
        alDescargar: alDescargar,
      ),
      PestanaDeAdministracion.importes => VistaImportes(fuente: fuente, periodo: _periodo, alDescargar: alDescargar),
      PestanaDeAdministracion.tiempos => VistaTiempos(fuente: fuente, periodo: _periodo, alDescargar: alDescargar),
      PestanaDeAdministracion.historial => VistaHistorial(fuente: fuente, reloj: widget.reloj),
    };
  }

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width;
    final enLaBarra = ancho >= EsqueletoRol.anchoPestanasEnLaBarra;
    // En el celular las seis no caben: la tira se desliza de lado. En pantallas más anchas se
    // reparten el ancho, y si una no cabe, su nombre se achica antes que desbordar.
    final angosta = ancho < 600;
    final actual = PestanaDeAdministracion.values[_pestanas.index];
    return EsqueletoRol(
      titulo: 'Administración',
      usuario: widget.usuario,
      alCerrarSesion: widget.alCerrarSesion,
      pestanas: TabBar(
        controller: _pestanas,
        isScrollable: angosta,
        tabAlignment: angosta ? TabAlignment.start : TabAlignment.fill,
        labelColor: Colors.white,
        unselectedLabelColor: Colors.white70,
        indicatorColor: amarilloSuave,
        indicatorWeight: 4,
        indicatorSize: enLaBarra ? TabBarIndicatorSize.label : TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelPadding: angosta ? null : const EdgeInsets.symmetric(horizontal: 8),
        labelStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        tabs: [
          for (final p in PestanaDeAdministracion.values)
            Tab(
              key: Key('pestana-${p.name}'),
              child: angosta ? Text(p.etiqueta) : FittedBox(fit: BoxFit.scaleDown, child: Text(p.etiqueta)),
            ),
        ],
      ),
      cuerpo: SingleChildScrollView(
        key: const Key('contenido-administracion'),
        controller: _desplazamiento,
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    actual.titulo,
                    key: const Key('titulo-reporte'),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(height: 12),
                // El periodo de los reportes; el historial trae el suyo entre sus filtros.
                if (actual != PestanaDeAdministracion.historial) ...[
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SelectorDePeriodo(
                        periodo: _periodo,
                        alCambiar: (p) => setState(() => _periodo = p),
                        reloj: widget.reloj,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                // Las abiertas quedan vivas (el historial no pierde su búsqueda al ir a un
                // reporte y volver); solo se ve la actual, y las ocultas no ocupan lugar.
                for (final (i, p) in PestanaDeAdministracion.values.indexed)
                  if (_abiertas.contains(i))
                    Offstage(
                      offstage: i != _pestanas.index,
                      child: TickerMode(enabled: i == _pestanas.index, child: _contenido(p)),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
