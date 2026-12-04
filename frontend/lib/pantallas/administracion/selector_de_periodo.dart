import 'package:flutter/material.dart';

import '../../reportes/periodo.dart';
import '../../tema.dart';

/// El periodo que se consulta: los atajos de siempre a un toque (*Hoy*, *Últimos 7 días*,
/// *Mes anterior*…) y *Otras fechas* para escribir el desde y el hasta. Las fechas se
/// controlan aquí con las mismas reglas que el servidor: que existan, que «desde» no pase a
/// «hasta» y que no sean más de 92 días.
class SelectorDePeriodo extends StatelessWidget {
  const SelectorDePeriodo({super.key, required this.periodo, required this.alCambiar, this.reloj = DateTime.now});

  final Periodo periodo;
  final ValueChanged<Periodo> alCambiar;
  final DateTime Function() reloj;

  Future<void> _otrasFechas(BuildContext context) async {
    final elegido = await showDialog<Periodo>(
      context: context,
      builder: (context) => _DialogoDeFechas(inicial: periodo),
    );
    if (elegido != null) alCambiar(elegido);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final ahora = reloj();
    final atajoElegido = Atajo.values.where((a) => a.desde(ahora) == periodo).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final atajo in Atajo.values)
              ChoiceChip(
                key: Key('atajo-${atajo.name}'),
                label: Text(atajo.etiqueta),
                selected: atajo == atajoElegido,
                onSelected: (_) => alCambiar(atajo.desde(ahora)),
              ),
            ChoiceChip(
              key: const Key('otras-fechas'),
              avatar: const Icon(Icons.edit_calendar_outlined, size: 18),
              label: const Text('Otras fechas…'),
              selected: atajoElegido == null,
              onSelected: (_) => _otrasFechas(context),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          periodo.dias == 1 ? 'El día ${periodo.texto}' : 'Del ${periodo.texto} · ${periodo.dias} días',
          key: const Key('periodo-elegido'),
          style: tema.textTheme.bodyMedium?.copyWith(color: textoSecundario, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _DialogoDeFechas extends StatefulWidget {
  const _DialogoDeFechas({required this.inicial});
  final Periodo inicial;

  @override
  State<_DialogoDeFechas> createState() => _DialogoDeFechasState();
}

class _DialogoDeFechasState extends State<_DialogoDeFechas> {
  late final _desde = TextEditingController(text: fechaCorta(widget.inicial.desde));
  late final _hasta = TextEditingController(text: fechaCorta(widget.inicial.hasta));
  String? _errorDesde;
  String? _errorHasta;
  String? _error;

  @override
  void dispose() {
    _desde.dispose();
    _hasta.dispose();
    super.dispose();
  }

  void _aceptar() {
    final desde = leerFecha(_desde.text);
    final hasta = leerFecha(_hasta.text);
    const formato = 'Escríbela como día/mes/año: 03/12/2026.';
    setState(() {
      _errorDesde = desde == null ? formato : null;
      _errorHasta = hasta == null ? formato : null;
      _error = desde != null && hasta != null ? Periodo(desde, hasta).problema : null;
    });
    if (desde == null || hasta == null || _error != null) return;
    Navigator.of(context).pop(Periodo(desde, hasta));
  }

  @override
  Widget build(BuildContext context) {
    Widget campo(String etiqueta, TextEditingController control, String? error, String clave) => TextField(
      key: Key(clave),
      controller: control,
      keyboardType: TextInputType.datetime,
      maxLength: 10,
      decoration: InputDecoration(
        labelText: etiqueta,
        hintText: 'dd/mm/aaaa',
        errorText: error,
        errorMaxLines: 2,
        counterText: '',
        border: const OutlineInputBorder(),
      ),
      onSubmitted: (_) => _aceptar(),
    );

    return AlertDialog(
      title: const Text('Otras fechas'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            campo('Desde', _desde, _errorDesde, 'fecha-desde'),
            const SizedBox(height: 12),
            campo('Hasta', _hasta, _errorHasta, 'fecha-hasta'),
            const SizedBox(height: 8),
            Text(
              _error ?? 'Los dos días se incluyen. Hasta $maximoDeDias días de una vez.',
              key: const Key('fechas-aviso'),
              style: TextStyle(color: _error == null ? textoSecundario : Theme.of(context).colorScheme.error),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Volver')),
        FilledButton(
          key: const Key('fechas-consultar'),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: _aceptar,
          child: const Text('Consultar'),
        ),
      ],
    );
  }
}
