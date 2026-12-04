import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../reportes/periodo.dart';
import '../../tema.dart';

// Los gráficos de los reportes, dibujados con widgets, sin librería de gráficos (D-85). Una
// sola serie cada uno, en el rojo de las acciones: el título dice qué se mide y no hace falta
// leyenda. Las barras son finas (hasta 24 px), con la punta redondeada y la base recta, y el
// valor va en la punta solo donde ayuda; el resto lo dice el tooltip y, siempre, la tabla
// que acompaña a cada gráfico.

const _grosorMaximo = 24.0;
const _separacion = 2.0;
const _puntaRedondeada = Radius.circular(4);

/// Un total destacado: "Pedidos en el periodo · 128".
class TarjetaDeTotal extends StatelessWidget {
  const TarjetaDeTotal({super.key, required this.etiqueta, required this.valor, this.detalle});

  final String etiqueta;
  final String valor;
  final String? detalle;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(etiqueta, style: tema.textTheme.bodyMedium?.copyWith(color: textoSecundario)),
            const SizedBox(height: 4),
            Text(
              valor,
              style: tema.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: textoPrincipal),
            ),
            if (detalle != null) ...[
              const SizedBox(height: 2),
              Text(detalle!, style: tema.textTheme.bodySmall?.copyWith(color: textoSecundario)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Los totales de un reporte, repartidos en columnas según el ancho: cuatro en la
/// computadora, dos en el celular.
class FilaDeTotales extends StatelessWidget {
  const FilaDeTotales({super.key, required this.tarjetas});

  final List<Widget> tarjetas;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, lados) {
        const espacio = 12.0;
        final columnas = math.max(1, math.min(tarjetas.length, (lados.maxWidth / 200).floor()));
        final ancho = (lados.maxWidth - espacio * (columnas - 1)) / columnas;
        return Wrap(
          spacing: espacio,
          runSpacing: espacio,
          children: [for (final t in tarjetas) SizedBox(width: ancho, child: t)],
        );
      },
    );
  }
}

/// Una parte del reporte: un título, una nota opcional y su contenido.
class SeccionDeReporte extends StatelessWidget {
  const SeccionDeReporte({super.key, required this.titulo, this.nota, required this.child});

  final String titulo;
  final String? nota;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(titulo, style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            if (nota != null) ...[
              const SizedBox(height: 2),
              Text(nota!, style: tema.textTheme.bodySmall?.copyWith(color: textoSecundario)),
            ],
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

/// Una fila de un gráfico de barras: qué es, cuánto vale y cómo se escribe ese valor.
typedef Barra = ({String etiqueta, double valor, String texto});

/// Barras horizontales, de la base a la izquierda: para comparar cosas con nombre
/// (productos, modalidades, motivos). El valor va en la punta de cada barra: son pocas.
class BarrasHorizontales extends StatelessWidget {
  const BarrasHorizontales({super.key, required this.barras, this.vacio = 'No hay datos en este periodo.'});

  final List<Barra> barras;
  final String vacio;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final maximo = barras.fold<double>(0, (m, b) => math.max(m, b.valor));
    if (barras.isEmpty) return _SinDatos(vacio);
    return LayoutBuilder(
      builder: (context, lados) {
        // En el celular la etiqueta va arriba de su barra; en pantallas anchas, a la izquierda.
        final arriba = lados.maxWidth < 520;
        final anchoEtiqueta = arriba ? 0.0 : math.min(260.0, lados.maxWidth * 0.36);
        const anchoValor = 72.0;
        final anchoBarras = lados.maxWidth - anchoEtiqueta - anchoValor - (arriba ? 0 : 12);
        return Column(
          children: [
            for (final b in barras)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Tooltip(
                  message: '${b.etiqueta}: ${b.texto}',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (arriba)
                        Text(b.etiqueta, maxLines: 2, overflow: TextOverflow.ellipsis, style: tema.textTheme.bodyMedium),
                      Row(
                        children: [
                          if (!arriba) ...[
                            SizedBox(
                              width: anchoEtiqueta,
                              child: Text(
                                b.etiqueta,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: tema.textTheme.bodyMedium,
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                          SizedBox(
                            width: math.max(0, anchoBarras),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: _Barra(
                                largo: maximo == 0 ? 0 : math.max(0, anchoBarras) * b.valor / maximo,
                                grosor: 16,
                                horizontal: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: anchoValor,
                            child: Text(
                              b.texto,
                              textAlign: TextAlign.right,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Un valor por día del periodo, en columnas que crecen desde la base. El número va solo
/// sobre la columna más alta; los demás, en el tooltip y en la tabla. En el eje, cada día si
/// son pocos; si no, el primero y el último.
class ColumnasPorDia extends StatelessWidget {
  const ColumnasPorDia({super.key, required this.dias, this.alto = 160});

  final List<({DateTime dia, double valor, String texto})> dias;
  final double alto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final maximo = dias.fold<double>(0, (m, d) => math.max(m, d.valor));
    if (maximo == 0) return const _SinDatos('No hubo ninguno en este periodo.');
    final indiceMaximo = dias.indexWhere((d) => d.valor == maximo);
    final estiloEje = tema.textTheme.bodySmall?.copyWith(color: textoSecundario);
    return LayoutBuilder(
      builder: (context, lados) {
        final ranura = lados.maxWidth / dias.length;
        final grosor = math.max(1.0, math.min(_grosorMaximo, ranura - _separacion));
        final cadaDia = dias.length <= 7 || ranura >= 56;
        const altoValor = 20.0;
        final altoUtil = alto - altoValor;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: alto,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (i, d) in dias.indexed)
                    SizedBox(
                      width: ranura,
                      child: Tooltip(
                        message: '${diaConSemana(d.dia)}: ${d.texto}',
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (i == indiceMaximo)
                              SizedBox(
                                height: altoValor,
                                // Cerca de un borde, el número se recuesta hacia adentro: así
                                // no se sale del gráfico.
                                child: OverflowBox(
                                  maxWidth: 120,
                                  alignment: i < dias.length / 3
                                      ? Alignment.centerLeft
                                      : i >= dias.length * 2 / 3
                                          ? Alignment.centerRight
                                          : Alignment.center,
                                  child: Text(
                                    d.texto,
                                    key: const Key('valor-maximo'),
                                    maxLines: 1,
                                    style: tema.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                            _Barra(largo: altoUtil * d.valor / maximo, grosor: grosor, horizontal: false),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // La base: una línea fina, la única del gráfico.
            const Divider(height: 1, thickness: 1),
            const SizedBox(height: 4),
            if (cadaDia)
              Row(
                children: [
                  for (final d in dias)
                    SizedBox(
                      width: ranura,
                      child: Text(
                        diaConSemana(d.dia),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: estiloEje,
                      ),
                    ),
                ],
              )
            else
              Row(
                children: [
                  Text(diaConSemana(dias.first.dia), style: estiloEje),
                  const Spacer(),
                  Text(diaConSemana(dias.last.dia), style: estiloEje),
                ],
              ),
          ],
        );
      },
    );
  }
}

/// Una barra: recta en la base y redondeada en la punta.
class _Barra extends StatelessWidget {
  const _Barra({required this.largo, required this.grosor, required this.horizontal});

  final double largo;
  final double grosor;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    if (largo <= 0) return SizedBox(width: horizontal ? 0 : grosor, height: horizontal ? grosor : 0);
    // Un valor chico igual se ve: al menos un par de píxeles.
    final visible = math.max(2.0, largo);
    return Container(
      width: horizontal ? visible : grosor,
      height: horizontal ? grosor : visible,
      decoration: BoxDecoration(
        color: rojoLadrillo,
        borderRadius: horizontal
            ? const BorderRadius.horizontal(right: _puntaRedondeada)
            : const BorderRadius.vertical(top: _puntaRedondeada),
      ),
    );
  }
}

class _SinDatos extends StatelessWidget {
  const _SinDatos(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(texto, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: textoSecundario)),
  );
}

/// Una columna de una tabla: su título, cuánto ancho toma y si es un número (a la derecha).
typedef ColumnaDeTabla = ({String titulo, int flex, bool numero});

/// Una tabla que siempre cabe en el ancho: las columnas se reparten el espacio y el texto
/// largo pasa a otra línea, sin desplazarse de lado (RNF-04). La fila de [pie], si hay, va
/// en negrita: los totales.
class TablaSimple extends StatelessWidget {
  const TablaSimple({super.key, required this.columnas, required this.filas, this.pie, this.vacio = 'No hay filas en este periodo.'});

  final List<ColumnaDeTabla> columnas;
  final List<List<String>> filas;
  final List<String>? pie;
  final String vacio;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final normal = tema.textTheme.bodyMedium;
    final negrita = normal?.copyWith(fontWeight: FontWeight.w700);
    final cabecera = tema.textTheme.bodySmall?.copyWith(color: textoSecundario, fontWeight: FontWeight.w700);

    Widget fila(List<String> celdas, TextStyle? estilo, {Color? fondo}) => Container(
      color: fondo,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, c) in columnas.indexed)
            Expanded(
              flex: c.flex,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  i < celdas.length ? celdas[i] : '',
                  textAlign: c.numero ? TextAlign.right : TextAlign.left,
                  style: estilo,
                ),
              ),
            ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        fila([for (final c in columnas) c.titulo], cabecera),
        const Divider(height: 1),
        if (filas.isEmpty) _SinDatos(vacio),
        for (final (i, celdas) in filas.indexed) ...[
          fila(celdas, normal),
          if (i < filas.length - 1) const Divider(height: 1),
        ],
        if (pie != null) ...[
          const Divider(height: 1, thickness: 1.5, color: textoSecundario),
          fila(pie!, negrita, fondo: const Color(0xFFF6EFE3)),
        ],
      ],
    );
  }
}
