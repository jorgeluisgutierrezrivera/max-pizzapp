import 'package:flutter/material.dart';

/// La señal de demora (RF-10, CA-10.2): «Demorado», con su reloj de arena, en la tarjeta del
/// pedido que pasó los 15 minutos (D-84). La misma en la cola de cocina y en *Pedidos* de
/// recepción, para que las dos pantallas digan lo mismo.
///
/// La etiqueta, además del color (CA-10.2): con texto e ícono se entiende sin distinguir el
/// rojo. El rojo es el de los errores del tema, con letra blanca, más fuerte que el rojo suave
/// de *Para llevar*.
class EtiquetaDemorado extends StatelessWidget {
  const EtiquetaDemorado({super.key});

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: colores.error, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.hourglass_bottom, size: 16, color: colores.onError),
          const SizedBox(width: 4),
          Text(
            'Demorado',
            style: TextStyle(color: colores.onError, fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
