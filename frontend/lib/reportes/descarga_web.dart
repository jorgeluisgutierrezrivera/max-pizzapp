import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Entrega el PDF como una descarga del navegador: un enlace al archivo, armado en la misma
/// página, que se toca solo. No abre ventanas ni pide nada a otro sitio, así que la política
/// de contenido (CSP) no cambia. Solo se importa desde main.dart: las pruebas corren fuera
/// del navegador.
Future<void> descargarEnElNavegador(Uint8List bytes, String nombre) async {
  final archivo = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'application/pdf'));
  final direccion = web.URL.createObjectURL(archivo);
  final enlace = web.HTMLAnchorElement()
    ..href = direccion
    ..download = nombre;
  web.document.body?.append(enlace);
  enlace.click();
  enlace.remove();
  // Se suelta un rato después: el navegador lee el archivo cuando la descarga ya empezó.
  Future<void>.delayed(const Duration(minutes: 1), () => web.URL.revokeObjectURL(direccion));
}
