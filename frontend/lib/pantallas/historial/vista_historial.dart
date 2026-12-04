import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../carta/producto.dart';
import '../../pedidos/pedido.dart';
import '../../reportes/fuente_de_reportes.dart';
import '../../reportes/periodo.dart';
import '../../reportes/reportes.dart';
import '../../tema.dart';
import '../administracion/selector_de_periodo.dart';
import '../administracion/vistas_de_reportes.dart';

/// El nombre del cliente se busca con hasta 60 letras, como en el servidor.
const largoMaximoDelCliente = 60;

/// El historial de pedidos (tarjeta 17): los de cualquier día, con filtros y de a 20, del más
/// nuevo al más viejo; al tocar uno, sus líneas y cada cambio de estado con quién y cuándo.
/// Lo usan Administración (una pestaña) y Recepción (desde *Pedidos*), y es de solo lectura.
/// El celular del cliente solo llega si quien consulta es Recepción: lo decide el servidor.
class VistaHistorial extends StatefulWidget {
  const VistaHistorial({super.key, required this.fuente, this.reloj = DateTime.now});

  final FuenteDeReportes fuente;
  final DateTime Function() reloj;

  @override
  State<VistaHistorial> createState() => _VistaHistorialState();
}

class _VistaHistorialState extends State<VistaHistorial> {
  late Periodo _periodo = Atajo.hoy.desde(widget.reloj());
  final _estados = <EstadoPedido>{};
  final _modalidades = <Modalidad>{};
  final _numero = TextEditingController();
  final _cliente = TextEditingController();
  String? _errorNumero;

  /// Lo que se buscó la última vez: las páginas se piden con estos filtros, aunque después
  /// se haya tocado algo sin volver a buscar.
  late FiltrosDelHistorial _buscado = FiltrosDelHistorial(periodo: _periodo);

  @override
  void dispose() {
    _numero.dispose();
    _cliente.dispose();
    super.dispose();
  }

  void _buscar() {
    final texto = _numero.text.trim();
    final numero = texto.isEmpty ? null : int.tryParse(texto);
    final numeroMalo = texto.isNotEmpty && (numero == null || numero < 1 || numero > 9999);
    setState(() {
      _errorNumero = numeroMalo ? 'Un número del 1 al 9999.' : null;
      if (numeroMalo) return;
      _buscado = FiltrosDelHistorial(
        periodo: _periodo,
        estados: {..._estados},
        modalidades: {..._modalidades},
        numero: numero,
        cliente: _cliente.text.trim().isEmpty ? null : _cliente.text.trim(),
      );
    });
  }

  void _limpiar() {
    _numero.clear();
    _cliente.clear();
    setState(() {
      _estados.clear();
      _modalidades.clear();
      _errorNumero = null;
    });
    _buscar();
  }

  void _cambiarPeriodo(Periodo periodo) {
    setState(() => _periodo = periodo);
    _buscar();
  }

  void _irALaPagina(int pagina) => setState(() => _buscado = _buscado.enLaPagina(pagina));

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _filtros(context),
        const SizedBox(height: 16),
        VistaQueCarga<PaginaDelHistorial>(
          key: const Key('resultados-historial'),
          clave: _buscado,
          cargar: () => widget.fuente.historial(_buscado),
          dibujar: (context, pagina) => _resultados(context, pagina),
        ),
      ],
    );
  }

  Widget _filtros(BuildContext context) {
    final tema = Theme.of(context);
    final titulo = tema.textTheme.labelLarge?.copyWith(color: textoSecundario);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SelectorDePeriodo(periodo: _periodo, alCambiar: _cambiarPeriodo, reloj: widget.reloj),
            const SizedBox(height: 16),
            Text('Estado', style: titulo),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in EstadoPedido.values)
                  FilterChip(
                    key: Key('filtro-estado-${e.nombreApi}'),
                    label: Text(e.etiqueta),
                    selected: _estados.contains(e),
                    onSelected: (si) => setState(() => si ? _estados.add(e) : _estados.remove(e)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Modalidad', style: titulo),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in Modalidad.values)
                  FilterChip(
                    key: Key('filtro-modalidad-${m.nombreApi}'),
                    label: Text(m.etiqueta),
                    selected: _modalidades.contains(m),
                    onSelected: (si) => setState(() => si ? _modalidades.add(m) : _modalidades.remove(m)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.start,
              children: [
                SizedBox(
                  width: 150,
                  child: TextField(
                    key: const Key('filtro-numero'),
                    controller: _numero,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                    decoration: InputDecoration(
                      labelText: 'Número',
                      errorText: _errorNumero,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _buscar(),
                  ),
                ),
                SizedBox(
                  width: 260,
                  child: TextField(
                    key: const Key('filtro-cliente'),
                    controller: _cliente,
                    maxLength: largoMaximoDelCliente,
                    decoration: const InputDecoration(
                      labelText: 'Cliente',
                      hintText: 'Parte del nombre',
                      counterText: '',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _buscar(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const Key('buscar-historial'),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: _buscar,
                  icon: const Icon(Icons.search),
                  label: const Text('Buscar'),
                ),
                TextButton(onPressed: _limpiar, child: const Text('Quitar los filtros')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _resultados(BuildContext context, PaginaDelHistorial pagina) {
    final tema = Theme.of(context);
    if (pagina.total == 0) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'No hay pedidos con esos filtros.',
          key: const Key('historial-vacio'),
          textAlign: TextAlign.center,
          style: tema.textTheme.bodyLarge?.copyWith(color: textoSecundario),
        ),
      );
    }
    final primero = (pagina.pagina - 1) * pagina.porPagina + 1;
    final ultimo = primero + pagina.pedidos.length - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          pagina.total == 1 ? '1 pedido' : '${pagina.total} pedidos · del $primero al $ultimo',
          key: const Key('historial-cuantos'),
          style: tema.textTheme.titleSmall?.copyWith(color: textoSecundario),
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, p) in pagina.pedidos.indexed) ...[
                if (i > 0) const Divider(height: 1),
                _FilaDelHistorial(
                  pedido: p,
                  alTocar: () => mostrarPedidoDelHistorial(context, fuente: widget.fuente, id: p.pedido.id),
                ),
              ],
            ],
          ),
        ),
        if (pagina.paginas > 1) ...[
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              OutlinedButton.icon(
                key: const Key('pagina-anterior'),
                onPressed: pagina.pagina > 1 ? () => _irALaPagina(pagina.pagina - 1) : null,
                icon: const Icon(Icons.chevron_left),
                label: const Text('Anterior'),
              ),
              Text('Página ${pagina.pagina} de ${pagina.paginas}', key: const Key('pagina-actual')),
              OutlinedButton.icon(
                key: const Key('pagina-siguiente'),
                onPressed: pagina.pagina < pagina.paginas ? () => _irALaPagina(pagina.pagina + 1) : null,
                icon: const Icon(Icons.chevron_right),
                label: const Text('Siguiente'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// "03/12/2026 21:41".
String fechaYHora(DateTime momento) => '${fechaCorta(momento.toLocal())} ${horaCorta(momento)}';

class _FilaDelHistorial extends StatelessWidget {
  const _FilaDelHistorial({required this.pedido, required this.alTocar});

  final PedidoDelHistorial pedido;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final p = pedido.pedido;
    final directa = pedido.modalidad == Modalidad.ventaDirecta;
    return InkWell(
      key: Key('historial-pedido-${p.id}'),
      onTap: alTocar,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            SizedBox(
              width: 56,
              child: directa
                  ? const Icon(Icons.local_drink_outlined, color: rojoLadrillo)
                  : Text(
                      p.numero == null ? '#${p.id}' : '${p.numero}',
                      style: tema.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900, color: rojoLadrillo),
                    ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    directa ? 'Venta de bebidas' : p.cliente,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${fechaYHora(p.creadoEn)} · ${pedido.modalidad.etiqueta}',
                    style: tema.textTheme.bodySmall?.copyWith(color: textoSecundario),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ChipDeEstado(estado: p.estado),
                const SizedBox(height: 4),
                Text(formatoBs(p.total), style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// El estado, con su ícono y su nombre: no solo el color.
class ChipDeEstado extends StatelessWidget {
  const ChipDeEstado({super.key, required this.estado});
  final EstadoPedido estado;

  @override
  Widget build(BuildContext context) {
    final (icono, fondo, letra) = switch (estado) {
      EstadoPedido.pendiente => (Icons.schedule, const Color(0xFFF1E8DA), textoPrincipal),
      EstadoPedido.enPreparacion => (Icons.local_fire_department_outlined, rojoSuave, const Color(0xFF5C1A12)),
      EstadoPedido.listo => (Icons.notifications_active_outlined, amarilloSuave, textoSobreAmarillo),
      EstadoPedido.entregado => (Icons.check_circle_outline, const Color(0xFFDDEFD9), const Color(0xFF1E4620)),
      EstadoPedido.cancelado => (Icons.cancel_outlined, const Color(0xFFF9DEDC), const Color(0xFF410E0B)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 14, color: letra),
          const SizedBox(width: 4),
          Text(estado.etiqueta, style: TextStyle(color: letra, fontSize: 12, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

/// Abre un pedido del historial: en una ventana en pantallas anchas y a pantalla completa en
/// el celular.
Future<void> mostrarPedidoDelHistorial(BuildContext context, {required FuenteDeReportes fuente, required int id}) {
  final detalle = DetalleDelPedido(fuente: fuente, id: id);
  if (MediaQuery.sizeOf(context).width >= 700) {
    return showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640, maxHeight: 720),
          child: detalle,
        ),
      ),
    );
  }
  return Navigator.of(context).push(MaterialPageRoute<void>(builder: (context) => Scaffold(body: SafeArea(child: detalle))));
}

/// Un pedido entero: quién lo pidió y cómo, cada línea, el total y cada cambio de estado.
class DetalleDelPedido extends StatelessWidget {
  const DetalleDelPedido({super.key, required this.fuente, required this.id});

  final FuenteDeReportes fuente;
  final int id;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
          child: Row(
            children: [
              Expanded(child: Text('Detalle del pedido', style: Theme.of(context).textTheme.titleLarge)),
              IconButton(
                key: const Key('cerrar-detalle'),
                tooltip: 'Cerrar',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: VistaQueCarga<PedidoDelHistorial>(
              clave: id,
              cargar: () => fuente.pedidoDelHistorial(id),
              dibujar: (context, p) => _ContenidoDelDetalle(pedido: p),
            ),
          ),
        ),
      ],
    );
  }
}

class _ContenidoDelDetalle extends StatelessWidget {
  const _ContenidoDelDetalle({required this.pedido});
  final PedidoDelHistorial pedido;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final p = pedido.pedido;
    final directa = pedido.modalidad == Modalidad.ventaDirecta;
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: textoSecundario);
    final celular = p.celular;
    return Column(
      key: Key('detalle-${p.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              directa ? 'Venta de bebidas' : p.etiqueta,
              style: tema.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900, color: rojoLadrillo),
            ),
            ChipDeEstado(estado: p.estado),
          ],
        ),
        const SizedBox(height: 6),
        if (!directa)
          Text(
            [p.cliente, ?celular].join(' · '),
            key: const Key('detalle-cliente'),
            style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        Text(
          [
            pedido.modalidad.etiqueta,
            'registrado el ${fechaYHora(p.creadoEn)}',
            if (pedido.creadoPor != null && pedido.creadoPor!.isNotEmpty) 'por ${pedido.creadoPor}',
          ].join(' · '),
          style: secundario,
        ),
        const Divider(height: 24),
        for (final linea in p.lineas)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              [
                '${linea.cantidad} × ${linea.titulo}',
                for (final e in linea.extras) '+ ${e.cantidad > 1 ? '${e.cantidad} × ' : ''}${e.nombre}',
                if (linea.agregada) '(agregada ${horaCorta(linea.agregadoEn!)})',
              ].join('  '),
              style: tema.textTheme.bodyLarge,
            ),
          ),
        if (p.observacion != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('«${p.observacion}»', style: secundario?.copyWith(fontStyle: FontStyle.italic)),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text('Total', style: tema.textTheme.titleSmall),
            const SizedBox(width: 8),
            EtiquetaPrecio(formatoBs(p.total)),
          ],
        ),
        const Divider(height: 28),
        Text('Cambios de estado', style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (pedido.cambios.isEmpty) Text('Sin cambios registrados.', style: secundario),
        for (final c in pedido.cambios)
          Padding(
            key: Key('cambio-${c.estado.nombreApi}'),
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 52, child: Text(horaCorta(c.fechaHora), style: const TextStyle(fontWeight: FontWeight.w700))),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${c.estado.etiqueta}${c.usuario.isEmpty ? '' : ' · ${c.usuario}'}'),
                      if (c.motivo != null && c.motivo!.isNotEmpty)
                        Text('Motivo: ${c.motivo}', style: secundario),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// El historial a pantalla completa, para Recepción: se abre desde la pestaña *Pedidos*,
/// encima de todo, y la venta a medio armar queda como estaba.
class PantallaHistorial extends StatelessWidget {
  const PantallaHistorial({super.key, required this.fuente, this.reloj = DateTime.now});

  final FuenteDeReportes fuente;
  final DateTime Function() reloj;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Historial de pedidos')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: VistaHistorial(fuente: fuente, reloj: reloj),
            ),
          ),
        ),
      ),
    );
  }
}

