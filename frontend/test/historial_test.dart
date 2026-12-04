import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maxpizzapp/pantallas/historial/vista_historial.dart';
import 'package:maxpizzapp/pedidos/pedido.dart';
import 'package:maxpizzapp/reportes/periodo.dart';
import 'package:maxpizzapp/reportes/reportes.dart';
import 'package:maxpizzapp/tema.dart';

import 'anchos_del_rnf04.dart';
import 'soporte_reportes.dart';

Widget app(FuenteFalsa fuente) =>
    MaterialApp(theme: temaMaxPizzas(), home: PantallaHistorial(fuente: fuente, reloj: relojDePrueba));

void tamano(WidgetTester t, double ancho, double alto) {
  t.view.physicalSize = Size(ancho, alto);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

FiltrosDelHistorial ultimaBusqueda(FuenteFalsa f) => f.consultas.lastWhere((c) => c.$1 == 'historial').$2! as FiltrosDelHistorial;

void main() {
  final hoy = Periodo.delDia(DateTime(2026, 12, 3));

  testWidgets('abre con los pedidos de hoy, del mas nuevo al mas viejo, de a 20', (t) async {
    tamano(t, 1366, 900);
    final fuente = FuenteFalsa();
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();

    expect(find.text('Historial de pedidos'), findsOneWidget);
    expect(ultimaBusqueda(fuente).consulta, hoy.consulta);
    expect(find.text('45 pedidos · del 1 al 20'), findsOneWidget);
    expect(find.byKey(const Key('historial-pedido-45')), findsOneWidget);
    expect(find.text('Página 1 de 3'), findsOneWidget);
    // La venta de bebidas no tiene cliente ni número: se ve como tal.
    expect(find.descendant(of: find.byKey(const Key('historial-pedido-42')), matching: find.text('Venta de bebidas')), findsOneWidget);
  });

  testWidgets('las paginas siguen con los mismos filtros', (t) async {
    tamano(t, 1366, 900);
    final fuente = FuenteFalsa();
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();

    await t.ensureVisible(find.byKey(const Key('pagina-siguiente')));
    await t.tap(find.byKey(const Key('pagina-siguiente')));
    await t.pumpAndSettle();
    expect(ultimaBusqueda(fuente).pagina, 2);
    expect(find.text('45 pedidos · del 21 al 40'), findsOneWidget);

    await t.ensureVisible(find.byKey(const Key('pagina-siguiente')));
    await t.tap(find.byKey(const Key('pagina-siguiente')));
    await t.pumpAndSettle();
    expect(find.text('45 pedidos · del 41 al 45'), findsOneWidget);
    // En la última, Siguiente no lleva a ninguna parte.
    expect(t.widget<ButtonStyleButton>(find.byKey(const Key('pagina-siguiente'))).onPressed, isNull);
    expect(t.widget<ButtonStyleButton>(find.byKey(const Key('pagina-anterior'))).onPressed, isNotNull);
  });

  testWidgets('busca con los filtros elegidos: estado, modalidad, numero y cliente', (t) async {
    tamano(t, 1366, 900);
    final fuente = FuenteFalsa();
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('filtro-estado-cancelado')));
    await t.tap(find.byKey(const Key('filtro-modalidad-para_llevar')));
    await t.enterText(find.byKey(const Key('filtro-numero')), '12');
    await t.enterText(find.byKey(const Key('filtro-cliente')), '  Ana  ');
    await t.pump();
    // Elegir no busca: busca el botón.
    expect(fuente.tipos.where((x) => x == 'historial'), hasLength(1));

    await t.tap(find.byKey(const Key('buscar-historial')));
    await t.pumpAndSettle();
    final f = ultimaBusqueda(fuente);
    expect(f.estados, {EstadoPedido.cancelado});
    expect(f.modalidades, {Modalidad.paraLlevar});
    expect(f.numero, 12);
    expect(f.cliente, 'Ana');
    expect(f.pagina, 1);

    await t.tap(find.text('Quitar los filtros'));
    await t.pumpAndSettle();
    expect(ultimaBusqueda(fuente).consulta, hoy.consulta);
  });

  testWidgets('el numero solo acepta cifras, y del 1 al 9999', (t) async {
    tamano(t, 1366, 900);
    final fuente = FuenteFalsa();
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();

    await t.enterText(find.byKey(const Key('filtro-numero')), '12a345');
    expect(find.text('1234'), findsOneWidget);

    await t.enterText(find.byKey(const Key('filtro-numero')), '0');
    await t.tap(find.byKey(const Key('buscar-historial')));
    await t.pumpAndSettle();
    expect(find.text('Un número del 1 al 9999.'), findsOneWidget);
    expect(fuente.tipos.where((x) => x == 'historial'), hasLength(1));
  });

  testWidgets('cambiar el periodo busca de nuevo', (t) async {
    tamano(t, 1366, 900);
    final fuente = FuenteFalsa();
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('atajo-ultimos7')));
    await t.pumpAndSettle();
    expect(ultimaBusqueda(fuente).periodo, Periodo(DateTime(2026, 11, 27), DateTime(2026, 12, 3)));
  });

  testWidgets('sin resultados, lo dice', (t) async {
    tamano(t, 1366, 900);
    final fuente = FuenteFalsa()..totalDelHistorial = 0;
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();
    expect(find.text('No hay pedidos con esos filtros.'), findsOneWidget);
    expect(find.byKey(const Key('pagina-siguiente')), findsNothing);
  });

  testWidgets('al tocar un pedido se ven sus lineas y cada cambio de estado, con el motivo', (t) async {
    tamano(t, 1366, 900);
    final fuente = FuenteFalsa();
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('historial-pedido-44')));
    await t.pumpAndSettle();
    expect(fuente.consultas.last, ('pedido', 44));
    final detalle = find.byKey(const Key('detalle-44'));
    expect(find.descendant(of: detalle, matching: find.text('Pedido 44')), findsOneWidget);
    expect(find.descendant(of: detalle, matching: find.text('1 × Mitad Champiñones / mitad Hawaiana  + Extra queso')), findsOneWidget);
    expect(find.byKey(const Key('cambio-pendiente')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('cambio-en_preparacion')), matching: find.text('En preparación · Cocina Demostracion')), findsOneWidget);
    expect(find.text('Motivo: El cliente se fue'), findsOneWidget);
    // A Administración el servidor no le manda el celular: no aparece.
    expect(t.widget<Text>(find.byKey(const Key('detalle-cliente'))).data, 'Cliente 44');

    await t.tap(find.byKey(const Key('cerrar-detalle')));
    await t.pumpAndSettle();
    expect(detalle, findsNothing);
  });

  testWidgets('si el servidor manda el celular (Recepcion), el detalle lo muestra', (t) async {
    tamano(t, 1366, 900);
    final fuente = FuenteFalsa()..conCelular = true;
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('historial-pedido-44')));
    await t.pumpAndSettle();
    expect(t.widget<Text>(find.byKey(const Key('detalle-cliente'))).data, 'Cliente 44 · 70000001');
  });

  testWidgets('en el celular, el pedido se abre a pantalla completa', (t) async {
    tamano(t, 375, 812);
    final fuente = FuenteFalsa();
    await t.pumpWidget(app(fuente));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('historial-pedido-45')));
    await t.tap(find.byKey(const Key('historial-pedido-45')));
    await t.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(find.byKey(const Key('detalle-45')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  group('RNF-04: sin desplazamiento horizontal', () {
    for (final (ancho, alto) in [...tamanosDelRnf04, (375.0, 812.0)]) {
      testWidgets('el historial a ${ancho.toInt()} × ${alto.toInt()}', (t) async {
        tamano(t, ancho, alto);
        final fuente = FuenteFalsa();
        await t.pumpWidget(app(fuente));
        await t.pumpAndSettle();
        sinDesplazamientoHorizontal(t, 'el historial');
        await t.ensureVisible(find.byKey(const Key('historial-pedido-44')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('historial-pedido-44')));
        await t.pumpAndSettle();
        sinDesplazamientoHorizontal(t, 'el detalle del pedido');
      });
    }
  });
}
