import 'package:flutter_test/flutter_test.dart';
import 'package:maxpizzapp/reportes/contenido_de_reporte.dart';
import 'package:maxpizzapp/reportes/periodo.dart';
import 'package:maxpizzapp/reportes/reportes.dart';

import 'soporte_reportes.dart';

// La descripción de cada reporte: lo que dibujan, igual, la pantalla y el PDF.

void main() {
  final p = Periodo(DateTime(2026, 11, 30), DateTime(2026, 12, 2));

  ContenidoDeReporte pedidos() => contenidoDePedidos(ReportePedidos.desdeJson(pedidosJson(p)));
  ContenidoDeReporte productos([String? categoria]) =>
      contenidoDeProductos(ReporteProductos.desdeJson(productosJson(p, categoria)));
  ContenidoDeReporte cancelaciones([Map<String, dynamic>? json]) =>
      contenidoDeCancelaciones(ReporteCancelaciones.desdeJson(json ?? cancelacionesJson(p)));
  ContenidoDeReporte importes() => contenidoDeImportes(ReporteImportes.desdeJson(importesJson(p)));
  ContenidoDeReporte tiempos() => contenidoDeTiempos(ReporteTiempos.desdeJson(tiemposJson(p)));

  Total total(ContenidoDeReporte c, String etiqueta) => c.totales.firstWhere((t) => t.etiqueta == etiqueta);
  List<Cuerpo> cuerpos(ContenidoDeReporte c, String seccion) =>
      c.secciones.firstWhere((s) => s.titulo == seccion).cuerpos;
  List<String> etiquetas(Cuerpo barras) => [for (final b in (barras as Barras).barras) b.etiqueta];

  test('cada reporte lleva el nombre que le dio el tribunal, y el periodo es el primer filtro', () {
    final todos = [pedidos(), productos(), cancelaciones(), importes(), tiempos()];
    expect([for (final c in todos) c.reporte.titulo], [
      'Pedidos por periodo, modalidad y estado',
      'Productos más y menos solicitados',
      'Cancelaciones y motivos',
      'Importes de pedidos entregados',
      'Tiempos entre estados',
    ]);
    for (final c in todos) {
      expect(c.filtrosAplicados.first, ('Periodo', 'Del 30/11/2026 al 02/12/2026 · 3 días'), reason: c.reporte.name);
    }
  });

  test('un solo día se escribe como un día', () {
    final c = contenidoDePedidos(ReportePedidos.desdeJson(pedidosJson(Periodo.delDia(DateTime(2026, 12, 3)))));
    expect(c.periodoTexto, 'El día 03/12/2026');
  });

  test('R1: los totales, el día por día con su total y el cruce con la fila de totales', () {
    final c = pedidos();
    expect(total(c, 'Pedidos en el periodo').valor, '7');
    expect(total(c, 'Cancelados').valor, '3');
    final porDia = cuerpos(c, 'Pedidos por día');
    expect(porDia.first, isA<Columnas>());
    // El gráfico por día lleva su tabla al lado: en el PDF no hay tooltip.
    final tabla = porDia.last as Tabla;
    expect(tabla.filas, [
      ['lun 30/11', '2'],
      ['mar 01/12', '4'],
      ['mié 02/12', '1'],
    ]);
    expect(tabla.pie, ['Total', '7']);
    final cruce = cuerpos(c, 'Modalidad y estado').single as Tabla;
    expect(cruce.pie, ['Total', '0', '1', '0', '3', '3', '7']);
  });

  test('R2: el filtro de categoría se imprime; los más solicitados nunca incluyen los que no se vendieron', () {
    expect(productos().filtros, [('Categoría', 'Todas')]);
    expect(productos('pizza').filtros, [('Categoría', 'Pizzas')]);
    final c = productos();
    expect(etiquetas(cuerpos(c, 'Los más solicitados').single), isNot(contains('Napolitana')));
    expect(etiquetas(cuerpos(c, 'Los menos solicitados').single).first, 'Napolitana');
    expect(total(c, 'Productos sin ventas').valor, '1');
    expect((cuerpos(c, 'Todos los productos').single as Tabla).pie, ['Total', '', '8']);
  });

  test('R3: sin datos del cliente; si la lista se cortó, lo dice; un pedido sin número, con raya', () {
    final c = cancelaciones();
    expect(total(c, 'De cada 100 pedidos').valor, '50 %');
    final lista = cuerpos(c, 'Cada cancelación').single as Tabla;
    expect([for (final col in lista.columnas) col.titulo], ['Día', 'Pedido', 'Hora', 'Motivo', 'Canceló']);
    expect(lista.filas.first[0], '01/12/2026');

    final cortada = cancelacionesJson(p)
      ..['listaCompleta'] = false
      ..['lista'] = [
        {...(cancelacionesJson(p)['lista'] as List).first as Map<String, dynamic>, 'numero': null},
      ];
    final c2 = cancelaciones(cortada);
    expect(c2.secciones.last.nota, contains('primeras 1000'));
    expect((c2.secciones.last.cuerpos.single as Tabla).filas.single[1], '—');
  });

  test('R4: el aviso de que no son cobros va primero, y cada tabla cierra con el total', () {
    final c = importes();
    expect(c.aviso, 'Importe registrado de pedidos entregados; no es un registro de cobros.');
    expect(total(c, 'Importe registrado').valor, 'Bs 218');
    final modalidades = cuerpos(c, 'Por modalidad').last as Tabla;
    expect(modalidades.pie, ['Total', '3', 'Bs 218', 'Bs 72,67']);
    expect((cuerpos(c, 'Día por día').single as Tabla).pie, modalidades.pie);
  });

  test('R5: la mediana del recorrido entero y cuántos pasaron los 15 minutos', () {
    final c = tiempos();
    expect(total(c, 'Del registro a la entrega').valor, '21 min');
    expect(total(c, 'Pasaron los 15 minutos').valor, '1 de 2');
    expect((cuerpos(c, 'Mediana y percentil 90').single as Tabla).filas.last, [
      'Del registro a la entrega (el recorrido entero)',
      '2',
      '21 min',
      '24 min 12 s',
    ]);
  });
}
