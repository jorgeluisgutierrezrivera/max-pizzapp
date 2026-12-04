import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:maxpizzapp/api/cliente_api.dart';
import 'package:maxpizzapp/pedidos/pedido.dart';
import 'package:maxpizzapp/reportes/fuente_de_reportes.dart';
import 'package:maxpizzapp/reportes/periodo.dart';
import 'package:maxpizzapp/reportes/reportes.dart';

import 'soporte_reportes.dart';

void main() {
  group('las fechas', () {
    test('se leen como las da la API y como se escriben en el local', () {
      expect(leerFecha('2026-12-03'), DateTime(2026, 12, 3));
      expect(leerFecha('03/12/2026'), DateTime(2026, 12, 3));
      expect(leerFecha(' 3/12/2026 '), DateTime(2026, 12, 3));
    });

    test('una fecha que no existe en el calendario no se acepta', () {
      for (final mala in ['31/02/2026', '2026-13-01', '00/12/2026', '29/02/2026', 'ayer', '', '12/2026', '01/01/1999']) {
        expect(leerFecha(mala), isNull, reason: mala);
      }
      expect(leerFecha('29/02/2028'), DateTime(2028, 2, 29));
    });

    test('se escriben para la API y para la persona', () {
      expect(fechaApi(DateTime(2026, 1, 5)), '2026-01-05');
      expect(fechaCorta(DateTime(2026, 1, 5)), '05/01/2026');
      expect(diaConSemana(DateTime(2026, 12, 3)), 'jue 03/12');
    });
  });

  group('el periodo', () {
    test('cuenta los dos extremos y lista cada día', () {
      final p = Periodo(DateTime(2026, 11, 30), DateTime(2026, 12, 2));
      expect(p.dias, 3);
      expect(p.cadaDia, [DateTime(2026, 11, 30), DateTime(2026, 12, 1), DateTime(2026, 12, 2)]);
      expect(p.consulta, {'desde': '2026-11-30', 'hasta': '2026-12-02'});
      expect(p.texto, '30/11/2026 al 02/12/2026');
      expect(Periodo.delDia(DateTime(2026, 12, 3, 22, 15)).texto, '03/12/2026');
    });

    test('pone los mismos limites que el servidor: desde no pasa a hasta, y hasta 92 dias', () {
      expect(Periodo(DateTime(2026, 12, 3), DateTime(2026, 12, 1)).problema, contains('posterior'));
      expect(Periodo(DateTime(2026, 1, 1), DateTime(2026, 4, 2)).dias, 92);
      expect(Periodo(DateTime(2026, 1, 1), DateTime(2026, 4, 2)).problema, isNull);
      expect(Periodo(DateTime(2026, 1, 1), DateTime(2026, 4, 3)).problema, contains('93'));
    });

    test('los atajos, contados desde hoy', () {
      final ahora = relojDePrueba();
      expect(Atajo.hoy.desde(ahora), Periodo.delDia(DateTime(2026, 12, 3)));
      expect(Atajo.ayer.desde(ahora), Periodo.delDia(DateTime(2026, 12, 2)));
      expect(Atajo.ultimos7.desde(ahora), Periodo(DateTime(2026, 11, 27), DateTime(2026, 12, 3)));
      expect(Atajo.esteMes.desde(ahora), Periodo(DateTime(2026, 12, 1), DateTime(2026, 12, 3)));
      expect(Atajo.mesAnterior.desde(ahora), Periodo(DateTime(2026, 11, 1), DateTime(2026, 11, 30)));
      // En enero, el mes anterior es diciembre del año pasado.
      expect(Atajo.mesAnterior.desde(DateTime(2027, 1, 15)), Periodo(DateTime(2026, 12, 1), DateTime(2026, 12, 31)));
      expect(Atajo.ultimos7.desde(DateTime(2027, 1, 3)), Periodo(DateTime(2026, 12, 28), DateTime(2027, 1, 3)));
    });
  });

  group('los reportes se leen de la API', () {
    final periodo = Periodo(DateTime(2026, 11, 30), DateTime(2026, 12, 2));

    test('R1: por dia, el cruce y los totales', () {
      final r = ReportePedidos.desdeJson(pedidosJson(periodo));
      expect(r.periodo, periodo);
      expect([for (final d in r.porDia) d.cantidad], [2, 4, 1]);
      expect(r.cruce[Modalidad.comerAqui]![EstadoPedido.cancelado], 2);
      expect(r.cruce[Modalidad.paraLlevar]![EstadoPedido.entregado], 1);
      expect(r.porModalidad, {Modalidad.comerAqui: 4, Modalidad.paraLlevar: 2, Modalidad.ventaDirecta: 1});
      expect(r.porEstado[EstadoPedido.entregado], 3);
      expect(r.total, 7);
    });

    test('R2: las unidades, que pueden traer media pizza', () {
      final json = productosJson(periodo, null);
      (json['productos'] as List).add({'id': 9, 'nombre': 'Salame', 'categoria': 'pizza', 'unidades': 2.5});
      final r = ReporteProductos.desdeJson(json);
      expect(r.categoria, isNull);
      expect(r.productos.firstWhere((p) => p.nombre == 'Salame').unidades, 2.5);
      expect(r.totalUnidades, 8);
      expect(unidadesTexto(2.5), '2,5');
      expect(unidadesTexto(3), '3');
      final pizzas = ReporteProductos.desdeJson(productosJson(periodo, 'pizza'));
      expect(pizzas.categoria, CategoriaDeReporte.pizza);
      expect(pizzas.totalUnidades, 4);
    });

    test('R3: el porcentaje, los motivos y la lista sin datos del cliente', () {
      final r = ReporteCancelaciones.desdeJson(cancelacionesJson(periodo));
      expect((r.pedidos, r.cancelados, r.porcentaje), (6, 3, 50.0));
      expect([for (final m in r.motivos) (m.motivo, m.cantidad)], [('El cliente se fue', 2), ('Error al tomar el pedido', 1)]);
      expect(r.lista.first.numero, 1);
      expect(r.lista.first.dia, DateTime(2026, 12, 1));
      expect(r.lista.first.fechaHora, DateTime.utc(2026, 12, 1, 23, 3));
      expect(porcentajeTexto(50), '50 %');
      expect(porcentajeTexto(33.3), '33,3 %');
    });

    test('R4: el dinero pasa a centavos sin perder nada', () {
      final r = ReporteImportes.desdeJson(importesJson(periodo));
      expect(r.total.importe, 21800);
      expect(r.total.promedio, 7267);
      expect(r.porModalidad[Modalidad.paraLlevar]!.importe, 12000);
      expect(r.porDia.map((d) => d.$2.pedidos), [2, 1, 0]);
      expect(r.aclaracion, contains('no es un registro de cobros'));
    });

    test('R5: los tramos en orden, y la duracion para leerla', () {
      final r = ReporteTiempos.desdeJson(tiemposJson(periodo));
      expect(r.tramos.map((t) => t.tramo), Tramo.values);
      expect(r.tramos.last.mediana, 1260);
      expect((r.conListo, r.demorados, r.porcentajeDemorados), (2, 1, 50.0));
      expect(duracion(45), '45 s');
      expect(duracion(240), '4 min');
      expect(duracion(210), '3 min 30 s');
      expect(duracion(1452), '24 min 12 s');
      expect(duracion(3900), '1 h 05 min');
      expect(duracion(null), '—');
    });

    test('un tramo por el que no paso ningun pedido llega sin mediana', () {
      final json = tiemposJson(periodo);
      json['tramos'] = [
        for (final t in json['tramos'] as List)
          if ((t as Map)['tramo'] == 'listo_entrega')
            {'tramo': 'listo_entrega', 'pedidos': 0, 'mediana': null, 'percentil90': null}
          else
            t,
      ];
      final r = ReporteTiempos.desdeJson(json);
      expect(r.tramos[2].mediana, isNull);
      expect(duracion(r.tramos[2].percentil90), '—');
    });

    test('el historial: la venta directa se reconoce por no tener cliente', () {
      final directa = PedidoDelHistorial.desdeJson(pedidoJson(14, ventaDirecta: true));
      expect(directa.modalidad, Modalidad.ventaDirecta);
      expect(PedidoDelHistorial.desdeJson(pedidoJson(3)).modalidad, Modalidad.paraLlevar);
      final conCambios = PedidoDelHistorial.desdeJson(pedidoJson(4, conCelular: true, conHistorial: true));
      expect(conCambios.modalidad, Modalidad.comerAqui);
      expect(conCambios.pedido.celular, '70000001');
      expect(conCambios.creadoPor, 'Recepcion Demostracion');
      expect(conCambios.cambios.map((c) => c.estado), [EstadoPedido.pendiente, EstadoPedido.enPreparacion, EstadoPedido.cancelado]);
      expect(conCambios.cambios.last.motivo, 'El cliente se fue');
    });

    test('los filtros del historial: solo lo que se uso, siempre en el mismo orden', () {
      final hoy = Periodo.delDia(DateTime(2026, 12, 3));
      expect(FiltrosDelHistorial(periodo: hoy).consulta, {'desde': '2026-12-03', 'hasta': '2026-12-03'});
      final todos = FiltrosDelHistorial(
        periodo: hoy,
        estados: {EstadoPedido.cancelado, EstadoPedido.pendiente},
        modalidades: {Modalidad.ventaDirecta, Modalidad.comerAqui},
        numero: 12,
        cliente: '  Ana ',
        pagina: 2,
      );
      expect(todos.consulta, {
        'desde': '2026-12-03',
        'hasta': '2026-12-03',
        'estado': 'pendiente,cancelado',
        'modalidad': 'comer_aqui,venta_directa',
        'numero': '12',
        'cliente': 'Ana',
        'pagina': '2',
      });
      expect(FiltrosDelHistorial(periodo: hoy, cliente: '   ').consulta.containsKey('cliente'), isFalse);
    });
  });

  group('ReportesDeLaApi', () {
    late List<Uri> pedidas;
    late ReportesDeLaApi fuente;
    final periodo = Periodo(DateTime(2026, 11, 30), DateTime(2026, 12, 2));

    setUp(() {
      pedidas = [];
      fuente = ReportesDeLaApi(
        ClienteApi(
          base: Uri.parse('https://maxpizzapp.tech/api/v1'),
          token: () => 't',
          renovar: () async => true,
          alRechazarSesion: () {},
          cliente: MockClient((p) async {
            pedidas.add(p.url);
            final ruta = p.url.path.replaceFirst('/api/v1', '');
            final cuerpo = switch (ruta) {
              '/reportes/pedidos' => pedidosJson(periodo),
              '/reportes/productos' => productosJson(periodo, p.url.queryParameters['categoria']),
              '/reportes/cancelaciones' => cancelacionesJson(periodo),
              '/reportes/importes' => importesJson(periodo),
              '/reportes/tiempos' => tiemposJson(periodo),
              '/historial' => {'pedidos': [pedidoJson(1)], 'pagina': 1, 'porPagina': 20, 'total': 1, 'paginas': 1},
              _ => {'pedido': pedidoJson(9, conHistorial: true)},
            };
            return http.Response(jsonEncode(cuerpo), 200, headers: {'content-type': 'application/json; charset=utf-8'});
          }),
        ),
      );
    });

    test('cada reporte va a su ruta con el periodo', () async {
      await fuente.pedidos(periodo);
      await fuente.productos(periodo, categoria: CategoriaDeReporte.bebida);
      await fuente.cancelaciones(periodo);
      await fuente.importes(periodo);
      await fuente.tiempos(periodo);
      expect(pedidas.map((u) => u.path), [
        '/api/v1/reportes/pedidos',
        '/api/v1/reportes/productos',
        '/api/v1/reportes/cancelaciones',
        '/api/v1/reportes/importes',
        '/api/v1/reportes/tiempos',
      ]);
      for (final u in pedidas) {
        expect(u.queryParameters['desde'], '2026-11-30');
        expect(u.queryParameters['hasta'], '2026-12-02');
      }
      expect(pedidas[1].queryParameters['categoria'], 'bebida');
      expect(pedidas[0].queryParameters.containsKey('categoria'), isFalse);
    });

    test('el historial con sus filtros, y un pedido por su id', () async {
      final pagina = await fuente.historial(
        FiltrosDelHistorial(periodo: periodo, estados: {EstadoPedido.cancelado}, cliente: '50%_A'),
      );
      expect(pagina.total, 1);
      expect(pedidas.last.path, '/api/v1/historial');
      // El texto viaja tal cual, codificado en la dirección: los comodines los escapa el
      // servidor, no la app.
      expect(pedidas.last.queryParameters, {'desde': '2026-11-30', 'hasta': '2026-12-02', 'estado': 'cancelado', 'cliente': '50%_A'});
      final uno = await fuente.pedidoDelHistorial(9);
      expect(pedidas.last.path, '/api/v1/historial/9');
      expect(uno.cambios, hasLength(3));
    });
  });

  test('sin API, cada consulta falla con un mensaje', () async {
    const sin = SinReportes();
    await expectLater(sin.pedidos(Periodo.delDia(DateTime(2026, 12, 3))), throwsA(isA<ErrorApi>()));
  });
}
