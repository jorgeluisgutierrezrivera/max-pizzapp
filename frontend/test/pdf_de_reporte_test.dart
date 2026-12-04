import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maxpizzapp/reportes/contenido_de_reporte.dart';
import 'package:maxpizzapp/reportes/pdf_de_reporte.dart';
import 'package:maxpizzapp/reportes/periodo.dart';
import 'package:maxpizzapp/reportes/reportes.dart';

import 'soporte_reportes.dart';

// El PDF de los reportes: se arma con la letra y el logo de la app, lleva quién lo generó y
// cuándo, y una tabla larga sigue en otra página.

RecursosDelPdf recursos() => RecursosDelPdf(
  normal: ByteData.sublistView(File('assets/fuentes/Roboto-Regular.ttf').readAsBytesSync()),
  negrita: ByteData.sublistView(File('assets/fuentes/Roboto-Bold.ttf').readAsBytesSync()),
  logo: File('assets/marca/logo-mp.png').readAsBytesSync(),
);

/// Lo que el paquete `pdf` avisa mientras arma: si un carácter no está en la letra, lo dice
/// así y lo deja en blanco.
final avisosDelPdf = <String>[];

/// Sin comprimir, el PDF se puede leer por dentro: cuántas páginas tiene, quién es el autor
/// y qué letras lleva.
Future<String> pdfLegible(ContenidoDeReporte c) async => latin1.decode(
  await runZoned(
    () => armarPdf(
      c,
      generadoPor: 'Administracion Demostracion (administracion.demo)',
      impreso: DateTime(2026, 12, 3, 21, 5),
      recursos: recursos(),
      comprimir: false,
    ),
    zoneSpecification: ZoneSpecification(print: (_, _, _, linea) => avisosDelPdf.add(linea)),
  ),
);

int paginas(String pdf) => RegExp(r'/Type\s*/Page(?![s\w])').allMatches(pdf).length;

void main() {
  final p = Periodo(DateTime(2026, 11, 30), DateTime(2026, 12, 2));

  test('debajo del título: los filtros, quién lo generó y la fecha y hora de impresión', () {
    final c = contenidoDeProductos(ReporteProductos.desdeJson(productosJson(p, 'bebida')));
    expect(datosDelEncabezado(c, generadoPor: 'Administracion Demostracion (administracion.demo)', impreso: DateTime(2026, 12, 3, 21, 5)), [
      ('Periodo', 'Del 30/11/2026 al 02/12/2026 · 3 días'),
      ('Categoría', 'Bebidas'),
      ('Generado por', 'Administracion Demostracion (administracion.demo)'),
      ('Fecha y hora de impresión', '03/12/2026 a las 21:05'),
    ]);
  });

  test('el nombre del archivo dice qué reporte es y de qué fechas', () {
    expect(
      nombreDelPdf(contenidoDeImportes(ReporteImportes.desdeJson(importesJson(p)))),
      'max-pizzapp-importes-2026-11-30-al-2026-12-02.pdf',
    );
    expect(
      nombreDelPdf(contenidoDePedidos(ReportePedidos.desdeJson(pedidosJson(Periodo.delDia(DateTime(2026, 12, 3)))))),
      'max-pizzapp-pedidos-2026-12-03.pdf',
    );
  });

  test('los cinco reportes se arman, con la letra de la app adentro, sin letras en blanco y con su autor', () async {
    final todos = [
      contenidoDePedidos(ReportePedidos.desdeJson(pedidosJson(p))),
      contenidoDeProductos(ReporteProductos.desdeJson(productosJson(p, null))),
      contenidoDeCancelaciones(ReporteCancelaciones.desdeJson(cancelacionesJson(p))),
      contenidoDeImportes(ReporteImportes.desdeJson(importesJson(p))),
      contenidoDeTiempos(ReporteTiempos.desdeJson(tiemposJson(p))),
    ];
    for (final c in todos) {
      avisosDelPdf.clear();
      final pdf = await pdfLegible(c);
      // Cada carácter de los títulos, notas y tablas existe en la letra: nada sale en blanco.
      expect(avisosDelPdf, isEmpty, reason: c.reporte.name);
      expect(pdf, startsWith('%PDF-'), reason: c.reporte.name);
      expect(paginas(pdf), 1, reason: c.reporte.name);
      expect(pdf, contains('Administracion Demostracion'), reason: 'el autor, ${c.reporte.name}');
      // La letra va dentro del archivo (FontFile2: una TrueType), no es la Helvetica del visor.
      expect(pdf, contains('/FontFile2'), reason: c.reporte.name);
      expect(pdf, isNot(contains('/Helvetica')), reason: c.reporte.name);
    }
  });

  test('un periodo largo sigue en otra página', () async {
    // 92 días, el máximo: la tabla del día por día no entra en una hoja.
    final largo = Periodo(DateTime(2026, 9, 1), DateTime(2026, 12, 1));
    final json = pedidosJson(largo)
      ..['porDia'] = [
        for (final d in largo.cadaDia) {'dia': fechaApi(d), 'cantidad': d.day % 7},
      ];
    final pdf = await pdfLegible(contenidoDePedidos(ReportePedidos.desdeJson(json)));
    expect(paginas(pdf), greaterThan(1));
  });

  test('comprimido, como se descarga, también se arma', () async {
    final bytes = await armarPdf(
      contenidoDeTiempos(ReporteTiempos.desdeJson(tiemposJson(p))),
      generadoPor: 'Administracion Demostracion (administracion.demo)',
      impreso: DateTime(2026, 12, 3, 21, 5),
      recursos: recursos(),
    );
    expect(latin1.decode(bytes.sublist(0, 5)), '%PDF-');
  });
}
