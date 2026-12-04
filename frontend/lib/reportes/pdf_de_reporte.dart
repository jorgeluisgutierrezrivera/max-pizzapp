import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../pedidos/pedido.dart';
import 'contenido_de_reporte.dart';
import 'periodo.dart';

// El PDF de un reporte (D-85): se arma en el navegador con el paquete `pdf`, a partir de la
// misma descripción que dibuja la pantalla (contenido_de_reporte.dart), y se descarga. Lleva
// lo que pidió el tribunal: logotipo, título, filtros, gráficos, tablas, totales, quién lo
// generó y la fecha y hora de impresión; además, el número de página.

/// Arma el PDF de un reporte. La pantalla lo recibe hecho, así las pruebas de la pantalla
/// no dependen de la letra ni del logo.
typedef ArmarPdf =
    Future<Uint8List> Function(ContenidoDeReporte contenido, {required String generadoPor, required DateTime impreso});

/// Entrega el archivo a la persona: en la web, como una descarga del navegador.
typedef Descargar = Future<void> Function(Uint8List bytes, String nombre);

const _rojo = PdfColor.fromInt(0xFFC0392B); // rojoLadrillo, el de la app
const _gris = PdfColor.fromInt(0xFF5E574C); // textoSecundario
const _borde = PdfColor.fromInt(0xFFE8DCC8); // bordeSuave
const _crema = PdfColor.fromInt(0xFFFBF6EE); // cremaFondo
const _avisoFondo = PdfColor.fromInt(0xFFFFF7D6);
const _avisoBorde = PdfColor.fromInt(0xFFFFE58A);
const _avisoTexto = PdfColor.fromInt(0xFF4F3F00);

/// La letra y el logo, que van dentro de la app: el PDF no pide nada a otro sitio, y las
/// tildes, la eñe y las flechas salen siempre.
class RecursosDelPdf {
  RecursosDelPdf({required ByteData normal, required ByteData negrita, required Uint8List logo})
    : normal = pw.Font.ttf(normal),
      negrita = pw.Font.ttf(negrita),
      logo = pw.MemoryImage(logo);

  final pw.Font normal;
  final pw.Font negrita;
  final pw.MemoryImage logo;

  static Future<RecursosDelPdf> cargar([AssetBundle? paquete]) async {
    final p = paquete ?? rootBundle;
    return RecursosDelPdf(
      normal: await p.load('assets/fuentes/Roboto-Regular.ttf'),
      negrita: await p.load('assets/fuentes/Roboto-Bold.ttf'),
      logo: (await p.load('assets/marca/logo-mp.png')).buffer.asUint8List(),
    );
  }
}

Future<RecursosDelPdf>? _recursosDeLaApp;

/// El [ArmarPdf] de la app: carga la letra y el logo la primera vez y los reutiliza.
Future<Uint8List> armarPdfConLosRecursosDeLaApp(
  ContenidoDeReporte contenido, {
  required String generadoPor,
  required DateTime impreso,
}) async {
  final RecursosDelPdf recursos;
  try {
    recursos = await (_recursosDeLaApp ??= RecursosDelPdf.cargar());
  } catch (_) {
    _recursosDeLaApp = null; // que el próximo intento vuelva a cargarlos
    rethrow;
  }
  return armarPdf(contenido, generadoPor: generadoPor, impreso: impreso, recursos: recursos);
}

/// "03/12/2026 a las 21:05", en la hora del dispositivo: la del local.
String momentoDeImpresion(DateTime impreso) => '${fechaCorta(impreso.toLocal())} a las ${horaCorta(impreso)}';

/// Lo que se imprime debajo del título: los filtros aplicados, quién lo generó y cuándo.
List<(String, String)> datosDelEncabezado(
  ContenidoDeReporte contenido, {
  required String generadoPor,
  required DateTime impreso,
}) => [
  ...contenido.filtrosAplicados,
  ('Generado por', generadoPor),
  ('Fecha y hora de impresión', momentoDeImpresion(impreso)),
];

/// "max-pizzapp-pedidos-2026-11-27-al-2026-12-03.pdf"
String nombreDelPdf(ContenidoDeReporte contenido) {
  final p = contenido.periodo;
  final fechas = p.desde == p.hasta ? fechaApi(p.desde) : '${fechaApi(p.desde)}-al-${fechaApi(p.hasta)}';
  return 'max-pizzapp-${contenido.reporte.name}-$fechas.pdf';
}

/// Arma el PDF. Tamaño carta, el de las impresoras del local. [comprimir] en falso deja el
/// archivo legible por dentro, para las pruebas.
Future<Uint8List> armarPdf(
  ContenidoDeReporte c, {
  required String generadoPor,
  required DateTime impreso,
  required RecursosDelPdf recursos,
  bool comprimir = true,
}) {
  final documento = pw.Document(
    title: '${c.reporte.titulo} · ${c.periodoTexto}',
    author: generadoPor,
    creator: 'Max Pizzapp',
    subject: "Reporte de Max's Pizzas",
    compress: comprimir,
    version: comprimir ? PdfVersion.pdf_1_5 : PdfVersion.pdf_1_4,
    theme: pw.ThemeData.withFont(base: recursos.normal, bold: recursos.negrita),
  );
  final pie = 'Generado por $generadoPor · Impreso el ${momentoDeImpresion(impreso)}';
  documento.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.letter.copyWith(
        marginLeft: 40,
        marginRight: 40,
        marginTop: 36,
        marginBottom: 36,
      ),
      // Desde la segunda página, una línea que recuerda de qué reporte es.
      header: (contexto) => contexto.pageNumber == 1
          ? pw.SizedBox()
          : pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 10),
              child: pw.Text(
                "Max's Pizzas · ${c.reporte.titulo} · ${c.periodoTexto}",
                style: const pw.TextStyle(fontSize: 8, color: _gris),
              ),
            ),
      footer: (contexto) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 10),
        padding: const pw.EdgeInsets.only(top: 4),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: _borde, width: 0.5)),
        ),
        child: pw.Row(
          children: [
            pw.Expanded(child: pw.Text(pie, style: const pw.TextStyle(fontSize: 7.5, color: _gris))),
            pw.Text(
              'Página ${contexto.pageNumber} de ${contexto.pagesCount}',
              style: const pw.TextStyle(fontSize: 7.5, color: _gris),
            ),
          ],
        ),
      ),
      build: (contexto) => [
        _encabezado(c, recursos, datosDelEncabezado(c, generadoPor: generadoPor, impreso: impreso)),
        if (c.aviso case final aviso?) _aviso(aviso),
        _totales(c.totales),
        for (final s in c.secciones) ..._seccion(s),
      ],
    ),
  );
  return documento.save();
}

pw.Widget _encabezado(ContenidoDeReporte c, RecursosDelPdf recursos, List<(String, String)> datos) => pw.Column(
  crossAxisAlignment: pw.CrossAxisAlignment.start,
  children: [
    pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.SizedBox(width: 44, height: 44, child: pw.Image(recursos.logo)),
        pw.SizedBox(width: 10),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text("Max's Pizzas", style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
            pw.Text('Max Pizzapp · Reportes de Administración', style: const pw.TextStyle(fontSize: 9, color: _gris)),
          ],
        ),
      ],
    ),
    pw.SizedBox(height: 14),
    pw.Text(c.reporte.titulo, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
    pw.SizedBox(height: 8),
    for (final (etiqueta, valor) in datos)
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 2),
        child: pw.RichText(
          text: pw.TextSpan(
            style: const pw.TextStyle(fontSize: 9.5),
            children: [
              pw.TextSpan(text: '$etiqueta: ', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              pw.TextSpan(text: valor),
            ],
          ),
        ),
      ),
    pw.SizedBox(height: 12),
  ],
);

pw.Widget _aviso(String texto) => pw.Container(
  width: double.infinity,
  margin: const pw.EdgeInsets.only(bottom: 12),
  padding: const pw.EdgeInsets.all(8),
  decoration: pw.BoxDecoration(
    color: _avisoFondo,
    border: pw.Border.all(color: _avisoBorde),
    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
  ),
  child: pw.Text(texto, style: pw.TextStyle(fontSize: 9.5, color: _avisoTexto, fontWeight: pw.FontWeight.bold)),
);

pw.Widget _totales(List<Total> totales) => pw.LayoutBuilder(
  builder: (contexto, lados) {
    const espacio = 8.0;
    final ancho = (lados!.maxWidth - espacio * 3) / 4;
    return pw.Wrap(
      spacing: espacio,
      runSpacing: espacio,
      children: [
        for (final t in totales)
          pw.Container(
            width: ancho,
            padding: const pw.EdgeInsets.fromLTRB(8, 6, 8, 7),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _borde, width: 0.8),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(t.etiqueta, style: const pw.TextStyle(fontSize: 8, color: _gris)),
                pw.SizedBox(height: 2),
                pw.Text(t.valor, style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
                if (t.detalle case final detalle?)
                  pw.Text(detalle, style: const pw.TextStyle(fontSize: 7, color: _gris)),
              ],
            ),
          ),
      ],
    );
  },
);

/// Una tabla de hasta tantas filas entra en una hoja junto con su título.
const _filasQueViajanConElTitulo = 30;

/// Cada sección va en piezas sueltas (cada barra, cada tabla), para que una sección larga
/// pueda seguir en la página siguiente. El título y la nota no se quedan solos al pie de una
/// hoja: viajan con la primera pieza. Si esa pieza es una tabla larga, que tiene que partirse
/// igual, el título va suelto antes de ella.
List<pw.Widget> _seccion(Seccion s) {
  final cabeza = [
    pw.Padding(
      padding: const pw.EdgeInsets.only(top: 16, bottom: 2),
      child: pw.Text(s.titulo, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
    ),
    if (s.nota case final nota?)
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 4),
        child: pw.Text(nota, style: const pw.TextStyle(fontSize: 8, color: _gris)),
      ),
    pw.SizedBox(height: 4),
  ];
  final piezas = [
    for (final (i, cuerpo) in s.cuerpos.indexed) ...[
      if (i > 0) pw.SizedBox(height: 10),
      ...switch (cuerpo) {
        Barras() => _barras(cuerpo),
        Columnas() => [_columnas(cuerpo)],
        Tabla() => [_tabla(cuerpo)],
      },
    ],
  ];
  final primera = s.cuerpos.firstOrNull;
  if (piezas.isEmpty || (primera is Tabla && primera.filas.length > _filasQueViajanConElTitulo)) {
    return [...cabeza, ...piezas];
  }
  return [
    pw.Inseparable(
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [...cabeza, piezas.first]),
    ),
    ...piezas.skip(1),
  ];
}

pw.Widget _sinDatos(String texto) => pw.Padding(
  padding: const pw.EdgeInsets.symmetric(vertical: 4),
  child: pw.Text(texto, style: const pw.TextStyle(fontSize: 9, color: _gris)),
);

/// Una fila por barra: el nombre, la barra desde la base y el valor escrito.
List<pw.Widget> _barras(Barras b) {
  if (b.barras.isEmpty) return [_sinDatos(b.vacio)];
  final maximo = b.barras.fold<double>(0, (m, x) => math.max(m, x.valor));
  return [
    for (final x in b.barras)
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
        child: pw.Row(
          children: [
            pw.SizedBox(width: 170, child: pw.Text(x.etiqueta, style: const pw.TextStyle(fontSize: 8.5), maxLines: 2)),
            pw.SizedBox(width: 8),
            pw.Expanded(child: _barraHorizontal(maximo == 0 ? 0 : x.valor / maximo)),
            pw.SizedBox(width: 8),
            pw.SizedBox(
              width: 62,
              child: pw.Text(
                x.texto,
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
  ];
}

pw.Widget _barraHorizontal(double fraccion) {
  final lleno = (fraccion * 1000).round().clamp(0, 1000);
  return pw.Row(
    children: [
      if (lleno > 0)
        pw.Expanded(
          flex: lleno,
          child: pw.Container(
            height: 8,
            decoration: const pw.BoxDecoration(
              color: _rojo,
              borderRadius: pw.BorderRadius.only(topRight: pw.Radius.circular(2), bottomRight: pw.Radius.circular(2)),
            ),
          ),
        ),
      if (lleno < 1000) pw.Expanded(flex: 1000 - lleno, child: pw.SizedBox(height: 8)),
    ],
  );
}

/// El grosor máximo de una columna por día: 18 puntos, los 24 px de la pantalla.
const _grosorDeColumna = 18.0;

/// Una columna por día, desde la base. Se escribe el valor del día más alto; los demás,
/// en la tabla que la acompaña.
pw.Widget _columnas(Columnas c) {
  final maximo = c.dias.fold<double>(0, (m, d) => math.max(m, d.valor));
  if (maximo == 0) return _sinDatos(c.vacio);
  final alto = c.dias.indexWhere((d) => d.valor == maximo);
  const altura = 90.0;
  final pocos = c.dias.length <= 14;
  const eje = pw.TextStyle(fontSize: 6.5, color: _gris);
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Text(
        'El día más alto: ${diaConSemana(c.dias[alto].dia)}, ${c.dias[alto].texto}.',
        style: const pw.TextStyle(fontSize: 8, color: _gris),
      ),
      pw.SizedBox(height: 4),
      pw.SizedBox(
        height: altura,
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            for (final d in c.dias)
              pw.Expanded(
                child: pw.Padding(
                  padding: pw.EdgeInsets.symmetric(horizontal: c.dias.length <= 31 ? 1.5 : 0.4),
                  // Fina, como en la pantalla: con pocos días no se vuelve un bloque.
                  child: pw.Align(
                    alignment: pw.Alignment.bottomCenter,
                    child: pw.ConstrainedBox(
                      constraints: const pw.BoxConstraints(maxWidth: _grosorDeColumna),
                      child: pw.Container(
                        height: d.valor <= 0 ? 0 : math.max(1, d.valor / maximo * altura),
                        decoration: pw.BoxDecoration(
                          color: _rojo,
                          borderRadius: pw.BorderRadius.vertical(top: pw.Radius.circular(c.dias.length <= 31 ? 3 : 1.5)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      pw.Container(height: 0.6, color: _gris),
      pw.SizedBox(height: 3),
      if (pocos)
        pw.Row(
          children: [
            for (final d in c.dias)
              pw.Expanded(child: pw.Text(diaConSemana(d.dia), style: eje, textAlign: pw.TextAlign.center)),
          ],
        )
      else
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [pw.Text(diaConSemana(c.dias.first.dia), style: eje), pw.Text(diaConSemana(c.dias.last.dia), style: eje)],
        ),
    ],
  );
}

pw.Widget _tabla(Tabla t) {
  if (t.filas.isEmpty) return _sinDatos(t.vacio);
  pw.Widget celda(String texto, ColumnaDeTabla columna, {bool negrita = false}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
    child: pw.Text(
      texto,
      textAlign: columna.numero ? pw.TextAlign.right : pw.TextAlign.left,
      style: pw.TextStyle(fontSize: 8.5, fontWeight: negrita ? pw.FontWeight.bold : pw.FontWeight.normal),
    ),
  );
  pw.TableRow fila(List<String> textos, {bool negrita = false, bool fondo = false, bool repetir = false}) =>
      pw.TableRow(
        repeat: repetir,
        decoration: fondo ? const pw.BoxDecoration(color: _crema) : null,
        children: [for (final (i, c) in t.columnas.indexed) celda(i < textos.length ? textos[i] : '', c, negrita: negrita)],
      );
  return pw.Table(
    columnWidths: {for (final (i, c) in t.columnas.indexed) i: pw.FlexColumnWidth(c.flex.toDouble())},
    border: const pw.TableBorder(
      top: pw.BorderSide(color: _borde, width: 0.5),
      bottom: pw.BorderSide(color: _borde, width: 0.5),
      horizontalInside: pw.BorderSide(color: _borde, width: 0.5),
    ),
    children: [
      // La cabecera se repite si la tabla sigue en otra página.
      fila([for (final c in t.columnas) c.titulo], negrita: true, fondo: true, repetir: true),
      for (final f in t.filas) fila(f),
      if (t.pie case final pie?) fila(pie, negrita: true, fondo: true),
    ],
  );
}
