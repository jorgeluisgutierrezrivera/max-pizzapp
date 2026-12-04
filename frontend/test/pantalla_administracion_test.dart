import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maxpizzapp/api/usuario.dart';
import 'package:maxpizzapp/pantallas/administracion/pantalla_administracion.dart';
import 'package:maxpizzapp/reportes/contenido_de_reporte.dart';
import 'package:maxpizzapp/reportes/pdf_de_reporte.dart';
import 'package:maxpizzapp/reportes/periodo.dart';
import 'package:maxpizzapp/reportes/reportes.dart';
import 'package:maxpizzapp/tema.dart';

import 'anchos_del_rnf04.dart';
import 'soporte_reportes.dart';

final cuentaDeAdministracion = Usuario.desdeJson({
  'sub': 'a',
  'nombre': 'Administracion Demostracion',
  'usuario': 'administracion.demo',
  'roles': ['administracion'],
});

/// Arma un PDF de mentira: la pantalla se prueba sin la letra ni el logo (el PDF de verdad se
/// prueba en pdf_de_reporte_test.dart).
Future<Uint8List> pdfDeMentira(ContenidoDeReporte c, {required String generadoPor, required DateTime impreso}) async =>
    Uint8List.fromList('%PDF-'.codeUnits);

Widget app(FuenteFalsa fuente, {Descargar? descargar, ArmarPdf armar = pdfDeMentira}) => MaterialApp(
  theme: temaMaxPizzas(),
  home: PantallaAdministracion(
    usuario: cuentaDeAdministracion,
    alCerrarSesion: () {},
    fuente: fuente,
    reloj: relojDePrueba,
    descargar: descargar,
    armarPdf: armar,
  ),
);

void tamano(WidgetTester t, double ancho, double alto) {
  t.view.physicalSize = Size(ancho, alto);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

Future<void> abrir(WidgetTester t, String pestana) async {
  await t.tap(find.byKey(Key('pestana-$pestana')));
  await t.pumpAndSettle();
}

void main() {
  final semana = Periodo(DateTime(2026, 11, 27), DateTime(2026, 12, 3));

  testWidgets('abre en Pedidos con la ultima semana, y solo consulta ese reporte', (t) async {
    tamano(t, 1366, 768);
    final fuente = FuenteFalsa();
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();

    expect(find.text('Administración'), findsOneWidget);
    expect(fuente.consultas, [('pedidos', semana)]);
    expect(find.text('Del 27/11/2026 al 03/12/2026 · 7 días'), findsOneWidget);
    // Los totales, como los calculó la base.
    expect(find.descendant(of: find.byKey(const Key('total-pedidos')), matching: find.text('7')), findsOneWidget);
    // El cruce modalidad × estado, con su fila de totales.
    final cruce = find.byKey(const Key('tabla-cruce'));
    expect(find.descendant(of: cruce, matching: find.text('Venta de bebidas')), findsOneWidget);
    expect(find.descendant(of: cruce, matching: find.text('Total')), findsNWidgets(2));
    // El número va solo sobre la columna más alta: 4 pedidos el 1-dic.
    expect(find.byKey(const Key('valor-maximo')), findsOneWidget);
    expect(find.text('4 pedidos'), findsOneWidget);
  });

  testWidgets('cada pestaña lleva como título el nombre que el tribunal le dio al reporte', (t) async {
    tamano(t, 1366, 768);
    final fuente = FuenteFalsa();
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();
    const titulos = {
      PestanaDeAdministracion.pedidos: 'Pedidos por periodo, modalidad y estado',
      PestanaDeAdministracion.productos: 'Productos más y menos solicitados',
      PestanaDeAdministracion.cancelaciones: 'Cancelaciones y motivos',
      PestanaDeAdministracion.importes: 'Importes de pedidos entregados',
      PestanaDeAdministracion.tiempos: 'Tiempos entre estados',
      PestanaDeAdministracion.historial: 'Historial de pedidos',
    };
    for (final MapEntry(key: pestana, value: titulo) in titulos.entries) {
      await abrir(t, pestana.name);
      // Uno solo a la vista: el de la pestaña abierta.
      expect(t.widget<Text>(find.byKey(const Key('titulo-reporte'))).data, titulo, reason: pestana.etiqueta);
    }
  });

  testWidgets('un atajo cambia el periodo y vuelve a consultar', (t) async {
    tamano(t, 1366, 768);
    final fuente = FuenteFalsa();
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('atajo-mesAnterior')));
    await t.pumpAndSettle();
    expect(fuente.consultas.last, ('pedidos', Periodo(DateTime(2026, 11, 1), DateTime(2026, 11, 30))));
    expect(find.text('Del 01/11/2026 al 30/11/2026 · 30 días'), findsOneWidget);

    await t.tap(find.byKey(const Key('atajo-hoy')));
    await t.pumpAndSettle();
    expect(find.text('El día 03/12/2026'), findsOneWidget);
  });

  testWidgets('cada pestaña consulta al abrirse, con el mismo periodo', (t) async {
    tamano(t, 1366, 768);
    final fuente = FuenteFalsa();
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();

    await abrir(t, 'productos');
    expect(fuente.consultas.last, ('productos', (semana, null)));
    expect(find.descendant(of: find.byKey(const Key('total-unidades')), matching: find.text('8')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('barras-mas')), matching: find.text('Soda 2 L')), findsOneWidget);
    // Los menos solicitados empiezan por los que no se vendieron; los más, nunca los incluyen.
    expect(
      find.descendant(of: find.byKey(const Key('barras-menos')), matching: find.text('Napolitana')),
      findsOneWidget,
    );
    expect(find.descendant(of: find.byKey(const Key('barras-mas')), matching: find.text('Napolitana')), findsNothing);

    await t.tap(find.byKey(const Key('categoria-bebida')));
    await t.pumpAndSettle();
    expect(fuente.consultas.last, ('productos', (semana, CategoriaDeReporte.bebida)));
    expect(find.text('Champiñones'), findsNothing);

    await abrir(t, 'cancelaciones');
    expect(fuente.consultas.last, ('cancelaciones', semana));
    expect(
      find.descendant(of: find.byKey(const Key('porcentaje-cancelados')), matching: find.text('50 %')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(const Key('barras-motivos')), matching: find.text('El cliente se fue')),
      findsOneWidget,
    );
    // La lista identifica el pedido por su día y número, nunca por el cliente.
    expect(find.textContaining('Cliente'), findsNothing);

    await abrir(t, 'importes');
    expect(fuente.consultas.last, ('importes', semana));
    expect(
      find.descendant(
        of: find.byKey(const Key('aviso-del-reporte')),
        matching: find.text('Importe registrado de pedidos entregados; no es un registro de cobros.'),
      ),
      findsOneWidget,
    );
    expect(find.descendant(of: find.byKey(const Key('total-importe')), matching: find.text('Bs 218')), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const Key('tabla-modalidades')), matching: find.text('Bs 72,67')),
      findsOneWidget,
    );

    await abrir(t, 'tiempos');
    expect(fuente.consultas.last, ('tiempos', semana));
    expect(find.descendant(of: find.byKey(const Key('mediana-total')), matching: find.text('21 min')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('demorados')), matching: find.text('1 de 2')), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const Key('tabla-tiempos')), matching: find.text('24 min 12 s')),
      findsOneWidget,
    );

    // Volver a una pestaña ya abierta no consulta de nuevo.
    final antes = fuente.consultas.length;
    await abrir(t, 'pedidos');
    expect(fuente.consultas.length, antes);
  });

  testWidgets('si no se vendió nada, no hay «más solicitados» con cero', (t) async {
    tamano(t, 1366, 768);
    final fuente = FuenteFalsa()..sinVentas = true;
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();
    await abrir(t, 'productos');
    final mas = find.byKey(const Key('barras-mas'));
    expect(find.descendant(of: mas, matching: find.text('No se vendió nada en este periodo.')), findsOneWidget);
    expect(find.descendant(of: mas, matching: find.text('Soda 2 L')), findsNothing);
    // Los menos solicitados siguen mostrando los que no se vendieron.
    expect(find.descendant(of: find.byKey(const Key('barras-menos')), matching: find.text('Soda 2 L')), findsOneWidget);
  });

  testWidgets('cambiar el periodo vuelve a consultar las pestañas abiertas, no las otras', (t) async {
    tamano(t, 1366, 768);
    final fuente = FuenteFalsa();
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();
    await abrir(t, 'importes');
    fuente.consultas.clear();

    await t.tap(find.byKey(const Key('atajo-ayer')));
    await t.pumpAndSettle();
    final ayer = Periodo.delDia(DateTime(2026, 12, 2));
    expect(fuente.consultas, unorderedEquals([('pedidos', ayer), ('importes', ayer)]));
  });

  testWidgets('si la consulta falla, dice por qué y se puede reintentar', (t) async {
    tamano(t, 1366, 768);
    final fuente = FuenteFalsa()..fallar = 1;
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();
    expect(find.text('No hay conexión con el servidor.'), findsOneWidget);

    await t.tap(find.text('Reintentar'));
    await t.pumpAndSettle();
    expect(fuente.tipos, ['pedidos', 'pedidos']);
    expect(find.byKey(const Key('total-pedidos')), findsOneWidget);
  });

  group('Otras fechas', () {
    Future<void> escribir(WidgetTester t, String desde, String hasta) async {
      await t.enterText(find.byKey(const Key('fecha-desde')), desde);
      await t.enterText(find.byKey(const Key('fecha-hasta')), hasta);
      await t.tap(find.byKey(const Key('fechas-consultar')));
      await t.pumpAndSettle();
    }

    testWidgets('controla las fechas como el servidor, antes de consultar', (t) async {
      tamano(t, 1366, 768);
      final fuente = FuenteFalsa();
      await t.pumpWidget(app(fuente));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('otras-fechas')));
      await t.pumpAndSettle();

      await escribir(t, '31/02/2026', '03/12/2026');
      expect(find.text('Escríbela como día/mes/año: 03/12/2026.'), findsOneWidget);

      await escribir(t, '03/12/2026', '01/12/2026');
      expect(find.textContaining('no puede ser posterior'), findsOneWidget);

      await escribir(t, '01/01/2026', '03/12/2026');
      expect(find.textContaining('hasta 92 días'), findsOneWidget);
      // Nada de eso llegó al servidor.
      expect(fuente.consultas, hasLength(1));

      await escribir(t, '15/11/2026', '20/11/2026');
      expect(find.byKey(const Key('fecha-desde')), findsNothing);
      expect(fuente.consultas.last, ('pedidos', Periodo(DateTime(2026, 11, 15), DateTime(2026, 11, 20))));
      expect(find.text('Del 15/11/2026 al 20/11/2026 · 6 días'), findsOneWidget);
    });
  });

  testWidgets('la pestaña Historial trae sus propios filtros, con sus fechas', (t) async {
    tamano(t, 1366, 768);
    final fuente = FuenteFalsa();
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();
    await abrir(t, 'historial');
    // Un solo selector de periodo a la vista: el del historial, que empieza en hoy.
    expect(find.byKey(const Key('periodo-elegido')), findsOneWidget);
    expect(find.text('El día 03/12/2026'), findsOneWidget);
    expect(fuente.tipos.last, 'historial');
    expect(find.byKey(const Key('historial-cuantos')), findsOneWidget);
  });

  group('El PDF', () {
    testWidgets('cada reporte se descarga con lo que se ve, quién lo generó y cuándo', (t) async {
      tamano(t, 1366, 768);
      final armados = <(ContenidoDeReporte, String, DateTime)>[];
      final descargas = <(int, String)>[];
      Future<Uint8List> armar(ContenidoDeReporte c, {required String generadoPor, required DateTime impreso}) async {
        armados.add((c, generadoPor, impreso));
        return pdfDeMentira(c, generadoPor: generadoPor, impreso: impreso);
      }

      await t.pumpWidget(
        app(FuenteFalsa(), armar: armar, descargar: (bytes, nombre) async => descargas.add((bytes.length, nombre))),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('descargar-pdf')));
      await t.pumpAndSettle();
      final (contenido, generadoPor, impreso) = armados.single;
      expect(contenido.reporte, Reporte.pedidos);
      expect(contenido.periodo, semana);
      expect(generadoPor, 'Administracion Demostracion (administracion.demo)');
      expect(impreso, relojDePrueba());
      expect(descargas.single, (5, 'max-pizzapp-pedidos-2026-11-27-al-2026-12-03.pdf'));
      expect(find.text('PDF descargado: max-pizzapp-pedidos-2026-11-27-al-2026-12-03.pdf'), findsOneWidget);

      // Productos, solo bebidas: el filtro va al PDF.
      await abrir(t, 'productos');
      await t.tap(find.byKey(const Key('categoria-bebida')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('descargar-pdf')));
      await t.pumpAndSettle();
      expect(armados.last.$1.reporte, Reporte.productos);
      expect(armados.last.$1.filtrosAplicados, contains(('Categoría', 'Bebidas')));
      expect(descargas.last.$2, 'max-pizzapp-productos-2026-11-27-al-2026-12-03.pdf');

      // Los otros tres, cada uno con el suyo.
      for (final (pestana, reporte) in [
        ('cancelaciones', Reporte.cancelaciones),
        ('importes', Reporte.importes),
        ('tiempos', Reporte.tiempos),
      ]) {
        await abrir(t, pestana);
        await t.tap(find.byKey(const Key('descargar-pdf')));
        await t.pumpAndSettle();
        expect(armados.last.$1.reporte, reporte);
      }

      // El historial no es un reporte: no tiene PDF.
      await abrir(t, 'historial');
      expect(find.byKey(const Key('descargar-pdf')), findsNothing);
    });

    testWidgets('si el PDF no se puede armar, lo dice y no descarga nada', (t) async {
      tamano(t, 1366, 768);
      final descargas = <String>[];
      await t.pumpWidget(
        app(
          FuenteFalsa(),
          armar: (c, {required generadoPor, required impreso}) async => throw StateError('sin letra'),
          descargar: (_, nombre) async => descargas.add(nombre),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('descargar-pdf')));
      await t.pumpAndSettle();
      expect(find.text('No se pudo armar el PDF. Inténtalo de nuevo.'), findsOneWidget);
      expect(descargas, isEmpty);
      // El botón vuelve a estar listo para otro intento.
      expect(t.widget<ButtonStyleButton>(find.byKey(const Key('descargar-pdf'))).enabled, isTrue);
    });

    testWidgets('donde no hay cómo descargar, no hay botón', (t) async {
      tamano(t, 1366, 768);
      await t.pumpWidget(app(FuenteFalsa()));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('descargar-pdf')), findsNothing);
    });
  });

  group('RNF-04: sin desplazamiento horizontal', () {
    for (final (ancho, alto) in tamanosDelRnf04) {
      testWidgets('cada pestaña a ${ancho.toInt()} × ${alto.toInt()}', (t) async {
        tamano(t, ancho, alto);
        final fuente = FuenteFalsa();
        // Con el botón del PDF, como en la web.
        await t.pumpWidget(app(fuente, descargar: (_, _) async {}));
        await t.pumpAndSettle();
        for (final p in PestanaDeAdministracion.values) {
          await abrir(t, p.name);
          sinDesplazamientoHorizontal(t, 'la pestaña ${p.etiqueta}');
        }
      });
    }
  });

  testWidgets('en el celular, las pestañas se deslizan y el contenido cabe', (t) async {
    // La dueña puede mirar los reportes desde su teléfono. Seis pestañas no entran en 375 px:
    // la tira se desliza de lado, como en cualquier app; lo de abajo no se desborda.
    tamano(t, 375, 812);
    final fuente = FuenteFalsa();
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();
    for (final p in PestanaDeAdministracion.values) {
      await t.ensureVisible(find.byKey(Key('pestana-${p.name}')));
      await t.pumpAndSettle();
      await abrir(t, p.name);
      expect(t.takeException(), isNull, reason: 'la pestaña ${p.etiqueta} se desborda');
    }
  });
}
