// Los pedidos en recepción (RF-03, RF-04, RF-05, RF-09, RF-14): la lista en vivo, lo que
// pasa cuando cocina marca uno listo, y Entregar, Cancelar, Llamar y Agregar, con un canal y
// un timbre de prueba y la API simulada.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maxpizzapp/api/canal_en_vivo.dart';
import 'package:maxpizzapp/api/cliente_api.dart';
import 'package:maxpizzapp/api/usuario.dart';
import 'package:maxpizzapp/carta/producto.dart';
import 'package:maxpizzapp/pantallas/pantalla_recepcion.dart';
import 'package:maxpizzapp/pantallas/timbre.dart';
import 'package:maxpizzapp/pedidos/pedido.dart';
import 'package:maxpizzapp/pedidos/pedidos_en_vivo.dart';
import 'package:maxpizzapp/tema.dart';
import 'package:maxpizzapp/reportes/fuente_de_reportes.dart';

import 'anchos_del_rnf04.dart';

class CanalDePrueba implements CanalEnVivo {
  final nuevos = StreamController<Map<String, dynamic>>.broadcast();
  final cambios = StreamController<Map<String, dynamic>>.broadcast();
  final actualizados = StreamController<Map<String, dynamic>>.broadcast();
  final disponibles = StreamController<Map<String, dynamic>>.broadcast();
  final categorias = StreamController<Map<String, dynamic>>.broadcast();
  final estados = StreamController<bool>.broadcast();
  var conexiones = 0;
  var cerrado = false;
  @override
  Stream<Map<String, dynamic>> get pedidosNuevos => nuevos.stream;
  @override
  Stream<Map<String, dynamic>> get cambiosDeEstado => cambios.stream;
  @override
  Stream<Map<String, dynamic>> get pedidosActualizados => actualizados.stream;
  @override
  Stream<Map<String, dynamic>> get disponibilidades => disponibles.stream;
  @override
  Stream<Map<String, dynamic>> get disponibilidadesDeCategoria => categorias.stream;
  @override
  Stream<bool> get conexion => estados.stream;
  @override
  bool get conectado => false;
  @override
  void conectar() => conexiones++;
  @override
  void cerrar() => cerrado = true;
}

class TimbreDePrueba implements Timbre {
  var sonidos = 0;
  final activo = ValueNotifier(false);

  /// Como el navegador recién cargado, que todavía no deja sonar.
  var pendiente = false;
  @override
  bool get habilitado => activo.value;
  @override
  bool get pendienteDeActivar => pendiente && !activo.value;
  @override
  Listenable get cambios => activo;
  @override
  Future<void> habilitar() async {}
  @override
  void sonar() => sonidos++;
}

final ahora = DateTime.utc(2026, 9, 24, 20, 30);

var _idProducto = 0;
Producto producto(String nombre, String categoria, num precio) => Producto.desdeJson({
  'id': ++_idProducto,
  'nombre': nombre,
  'categoria': categoria,
  'precio': precio,
  'descripcion': null,
  'imagen': null,
  'disponible': true,
});

final _productosDeLaCarta = <Producto>[
  producto('Salame', 'pizza', 45),
  producto('Peperoni', 'pizza', 50),
  producto('Extra queso', 'extra', 8),
  producto('Gaseosa 2 L', 'bebida', 18),
];

/// Una carta nueva en cada uso: la carta cambia en el lugar cuando un producto se agota
/// (RF-13), y una sola compartida pasaría lo agotado de una prueba a la siguiente.
Carta get carta => Carta(_productosDeLaCarta);
Producto de(String nombre) =>
    [...carta.pizzas, ...carta.extras, ...carta.bebidas].firstWhere((p) => p.nombre == nombre);

Map<String, dynamic> jsonPedido(
  int id, {
  String estado = 'pendiente',
  int minutos = 5,
  String cliente = 'Ana Prueba',
  String? celular = '70000001',
  bool paraLlevar = true,
  num total = 50,
  List<Map<String, dynamic>> agregadas = const [],
}) => {
  'id': id,
  'numero': id + 100,
  'version': 1 + agregadas.length,
  'estado': estado,
  'paraLlevar': paraLlevar,
  'cliente': {'nombre': cliente, 'celular': celular},
  'observacion': null,
  'total': total,
  'creadoEn': ahora.subtract(Duration(minutes: minutos)).toIso8601String(),
  'lineas': [
    {
      'producto': {'id': 2, 'nombre': 'Peperoni', 'categoria': 'pizza'},
      'mitad': null,
      'cantidad': 1,
      'agregadoEn': null,
      'extras': [],
    },
    ...agregadas,
  ],
};

final usuario = Usuario.desdeJson({
  'sub': 'x',
  'nombre': 'Recepcion Demo',
  'usuario': 'recepcion.demo',
  'roles': ['recepcion'],
});

/// La API simulada: guarda lo que se le pide y responde como el servidor.
class Escena {
  final canal = CanalDePrueba();
  final timbre = TimbreDePrueba();

  /// La hora del dispositivo, que la prueba puede adelantar (la señal de demora, RF-10).
  DateTime hora = ahora;
  List<Map<String, dynamic>> pedidos = [];
  var lecturas = 0;
  final cambios = <(int, EstadoPedido, int)>[];
  final cancelaciones = <(int, String)>[];
  final agregados = <(int, Map<String, dynamic>)>[];
  final llamadas = <String>[];
  final titulos = <int>[];
  Future<Pedido> Function(Pedido, EstadoPedido)? responderCambio;
  Future<Pedido> Function(Pedido, Map<String, dynamic>)? responderAgregado;
  Future<Pedido> Function(Pedido, String)? responderCancelacion;

  /// Si está, responde la lectura de los pedidos en lugar de la lista de arriba: para ver la
  /// pantalla mientras la lectura viaja, o cuando falla.
  Future<List<Pedido>> Function()? responderLectura;

  Widget app() => MaterialApp(
    theme: temaMaxPizzas(),
    home: PantallaRecepcion(
      // Como en la app: la barra trae el botón Historial (tarjeta 17).
      historial: const SinReportes(),
      usuario: usuario,
      alCerrarSesion: () {},
      cargarCarta: () async => carta,
      imagen: (ruta, respaldo, ajuste) => respaldo,
      enviarPedido: (p) async => {},
      cargarPedidos: () async {
        lecturas++;
        if (responderLectura != null) return responderLectura!();
        return [for (final p in pedidos) Pedido.desdeJson(p)];
      },
      cambiarEstado: (pedido, hacia) async {
        cambios.add((pedido.id, hacia, pedido.version));
        if (responderCambio != null) return responderCambio!(pedido, hacia);
        return pedido.conEstado(hacia);
      },
      cancelarPedido: (pedido, motivo) async {
        cancelaciones.add((pedido.id, motivo));
        if (responderCancelacion != null) return responderCancelacion!(pedido, motivo);
        return pedido.conEstado(EstadoPedido.cancelado);
      },
      agregarAlPedido: (pedido, cuerpo) async {
        agregados.add((pedido.id, cuerpo));
        if (responderAgregado != null) return responderAgregado!(pedido, cuerpo);
        final original = pedidos.firstWhere((p) => p['id'] == pedido.id);
        return Pedido.desdeJson({...original, 'total': (original['total'] as num) + (cuerpo['totalEsperado'] as num)});
      },
      crearCanal: () => canal,
      timbre: timbre,
      llamar: llamadas.add,
      ponerTitulo: titulos.add,
      reloj: () => hora,
    ),
  );
}

void tamano(WidgetTester t, double ancho, double alto) {
  t.view.physicalSize = Size(ancho, alto);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

/// Abre recepción y va a la pestaña Pedidos.
Future<Escena> abrir(
  WidgetTester t,
  List<Map<String, dynamic>> pedidos, {
  double ancho = 1400,
  double alto = 1000,
  bool irAPedidos = true,
}) async {
  tamano(t, ancho, alto);
  final e = Escena()..pedidos = pedidos;
  await t.pumpWidget(e.app());
  await t.pumpAndSettle();
  if (irAPedidos) {
    await t.tap(find.byKey(const Key('pestana-pedidos')));
    await t.pumpAndSettle();
  }
  return e;
}

Finder enTarjeta(int id, Finder f) => find.descendant(of: find.byKey(Key('recepcion-pedido-$id')), matching: f);

Future<void> tocar(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  group('la lógica en vivo (PedidosEnVivo)', () {
    Future<(PedidosEnVivo, CanalDePrueba)> iniciar(List<Map<String, dynamic>> pedidos) async {
      final canal = CanalDePrueba();
      final vivos = PedidosEnVivo(cargar: () async => [for (final p in pedidos) Pedido.desdeJson(p)], canal: canal)
        ..iniciar();
      await Future<void>.delayed(Duration.zero);
      return (vivos, canal);
    }

    test('lee los activos: los listos primero, después los de cocina, cada grupo por llegada', () async {
      final (vivos, _) = await iniciar([
        jsonPedido(1, minutos: 20),
        jsonPedido(2, estado: 'listo', minutos: 10),
        jsonPedido(3, estado: 'en_preparacion', minutos: 15),
        jsonPedido(4, estado: 'listo', minutos: 12),
        jsonPedido(5, estado: 'entregado'),
      ]);
      expect(vivos.ordenados.map((p) => p.id), [4, 2, 1, 3]);
      expect(vivos.listos, 2);
    });

    test('un pedido nuevo entra; el mismo aviso dos veces no lo duplica; una venta directa no entra', () async {
      final (vivos, canal) = await iniciar([]);
      canal.nuevos
        ..add(jsonPedido(1))
        ..add(jsonPedido(1))
        ..add({...jsonPedido(2, estado: 'entregado'), 'cliente': null, 'numero': null});
      await Future<void>.delayed(Duration.zero);
      expect(vivos.ordenados.map((p) => p.id), [1]);
    });

    test('cuando cocina lo marca listo, lo avisa una vez; entregado o cancelado, sale', () async {
      final (vivos, canal) = await iniciar([jsonPedido(1, estado: 'en_preparacion'), jsonPedido(2)]);
      final listos = <int>[];
      vivos.quedaronListos.listen((p) => listos.add(p.id));
      canal.cambios
        ..add({'id': 1, 'anterior': 'en_preparacion', 'nuevo': 'listo', 'fechaHora': 'x'})
        ..add({'id': 1, 'anterior': 'en_preparacion', 'nuevo': 'listo', 'fechaHora': 'x'});
      await Future<void>.delayed(Duration.zero);
      expect(listos, [1]);
      expect(vivos.listos, 1);
      canal.cambios.add({'id': 2, 'anterior': 'pendiente', 'nuevo': 'cancelado', 'fechaHora': 'x'});
      await Future<void>.delayed(Duration.zero);
      expect(vivos.ordenados.map((p) => p.id), [1]);
    });

    test('lo agregado reemplaza al pedido, y al reconectarse relee la lista', () async {
      var lecturas = 0;
      final canal = CanalDePrueba();
      var pedidos = [jsonPedido(1)];
      final vivos = PedidosEnVivo(
        cargar: () async {
          lecturas++;
          return [for (final p in pedidos) Pedido.desdeJson(p)];
        },
        canal: canal,
      )..iniciar();
      await Future<void>.delayed(Duration.zero);
      canal.actualizados.add(jsonPedido(1, total: 68));
      await Future<void>.delayed(Duration.zero);
      expect(vivos.ordenados.single.total, 6800);
      pedidos = [jsonPedido(1), jsonPedido(9)];
      canal.estados.add(true);
      await Future<void>.delayed(Duration.zero);
      expect(lecturas, 2);
      expect(vivos.conectado, isTrue);
      expect(vivos.ordenados.map((p) => p.id), [1, 9]);
      vivos.dispose();
      expect(canal.cerrado, isTrue);
    });
  });

  group('las dos pestañas', () {
    testWidgets('Nueva venta y Pedidos, con cuántos hay y cuántos están listos', (t) async {
      await abrir(t, [jsonPedido(1), jsonPedido(2, estado: 'listo')], irAPedidos: false);
      expect(find.text('Nueva venta'), findsOneWidget);
      expect(find.text('Pedidos (2)'), findsOneWidget);
      expect(find.text('1 listo'), findsOneWidget);
    });

    testWidgets('ir a Pedidos y volver no pierde la venta a medio armar', (t) async {
      await abrir(t, [], irAPedidos: false);
      await t.enterText(find.byKey(const Key('cliente-nombre')), 'Ana Prueba');
      await t.tap(find.byKey(const Key('pestana-pedidos')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('pestana-venta')));
      await t.pumpAndSettle();
      expect(t.widget<TextField>(find.byKey(const Key('cliente-nombre'))).controller!.text, 'Ana Prueba');
    });

    testWidgets('la barra no desborda en ningún ancho, con las pestañas debajo o en la barra', (t) async {
      for (final ancho in [320.0, 360.0, 600.0, 800.0, 1024.0, 1100.0, 1280.0, 1366.0, 1920.0]) {
        await abrir(t, [jsonPedido(1, estado: 'listo'), jsonPedido(2)], ancho: ancho, alto: 800, irAPedidos: false);
        expect(t.takeException(), isNull, reason: '$ancho px');
        expect(find.byKey(const Key('pestana-pedidos')).hitTestable(), findsOneWidget, reason: '$ancho px');
        expect(find.byKey(const Key('pestana-venta')).hitTestable(), findsOneWidget, reason: '$ancho px');
      }
    });

    testWidgets('sin pedidos lo dice, en vez de una pantalla en blanco', (t) async {
      await abrir(t, []);
      expect(find.textContaining('No hay pedidos por atender.'), findsOneWidget);
    });

    // RNF-03: los cuatro estados. Con datos y vacío tienen sus pruebas arriba y en "lo que
    // muestra cada pedido"; estas son las otras dos.
    testWidgets('cargando: lo dice mientras la lectura viaja, y después muestra los pedidos', (t) async {
      tamano(t, 1400, 1000);
      final lectura = Completer<List<Pedido>>();
      final e = Escena()..responderLectura = (() => lectura.future);
      await t.pumpWidget(e.app());
      await t.pump();
      await t.tap(find.byKey(const Key('pestana-pedidos')));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Cargando los pedidos…'), findsOneWidget);
      lectura.complete([Pedido.desdeJson(jsonPedido(1))]);
      await t.pumpAndSettle();
      expect(find.text('Cargando los pedidos…'), findsNothing);
      expect(find.byKey(const Key('recepcion-pedido-1')), findsOneWidget);
    });

    testWidgets('error: el mensaje del servidor, y Reintentar vuelve a leer', (t) async {
      tamano(t, 1400, 1000);
      final e = Escena()..pedidos = [jsonPedido(1)];
      e.responderLectura = () async {
        if (e.lecturas == 1) {
          throw const ErrorApi(503, 'BASE_NO_DISPONIBLE', 'No se pueden leer los datos en este momento.');
        }
        return [for (final p in e.pedidos) Pedido.desdeJson(p)];
      };
      await t.pumpWidget(e.app());
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('pestana-pedidos')));
      await t.pumpAndSettle();
      expect(find.text('No se pueden leer los datos en este momento.'), findsOneWidget);
      await t.tap(find.text('Reintentar'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('recepcion-pedido-1')), findsOneWidget);
      expect(e.lecturas, 2);
    });
  });

  group('RNF-04: a 1366 × 768 y a 768 × 1024, sin desplazamiento horizontal', () {
    final agregadaHace = ahora.subtract(const Duration(minutes: 2)).toIso8601String();
    for (final (ancho, alto) in tamanosDelRnf04) {
      testWidgets('los pedidos, a ${ancho.round()} × ${alto.round()}', (t) async {
        // Uno de cada estado, un nombre largo y lo agregado, que es lo que más ocupa.
        await abrir(
          t,
          [
            jsonPedido(1, estado: 'listo', cliente: 'María Fernanda Gutiérrez de la Fuente', minutos: 25),
            jsonPedido(
              2,
              estado: 'en_preparacion',
              minutos: 12,
              total: 68,
              agregadas: [
                {
                  'producto': {'id': 10, 'nombre': 'Gaseosa 2 L', 'categoria': 'bebida'},
                  'mitad': null,
                  'cantidad': 1,
                  'agregadoEn': agregadaHace,
                  'extras': [],
                },
              ],
            ),
            jsonPedido(3, paraLlevar: false, celular: null),
          ],
          ancho: ancho,
          alto: alto,
        );
        for (final id in [1, 2, 3]) {
          expect(find.byKey(Key('recepcion-pedido-$id')), findsOneWidget, reason: 'pedido $id');
        }
        sinDesplazamientoHorizontal(t, 'la lista de pedidos');

        // Cancelar, con sus motivos, es la ventana más ancha de esta pestaña.
        await tocar(t, enTarjeta(3, find.text('Cancelar')));
        sinDesplazamientoHorizontal(t, 'la ventana de cancelar');
      });
    }
  });

  group('el canal caído (CA-03.2, D-45)', () {
    final banda = find.byKey(const Key('aviso-sin-conexion'));

    testWidgets('la banda está sobre las dos pestañas: también en Nueva venta, donde no llegaría el aviso de listo', (
      t,
    ) async {
      await abrir(t, [jsonPedido(1)], irAPedidos: false);
      await t.pump(const Duration(seconds: 5));
      expect(banda, findsOneWidget);
      await t.tap(find.byKey(const Key('pestana-pedidos')));
      await t.pumpAndSettle();
      expect(banda, findsOneWidget);
    });

    testWidgets('Recargar vuelve a leer los pedidos y no toca la venta que se estaba armando', (t) async {
      final e = await abrir(t, [jsonPedido(1)], irAPedidos: false);
      await t.enterText(find.byKey(const Key('cliente-nombre')), 'Ana Prueba');
      await t.pump(const Duration(seconds: 5));
      e.pedidos = [jsonPedido(1), jsonPedido(2, estado: 'listo')];
      final lecturas = e.lecturas;
      await t.tap(find.byKey(const Key('boton-recargar')));
      await t.pumpAndSettle();
      expect(e.lecturas, lecturas + 1);
      expect(t.widget<TextField>(find.byKey(const Key('cliente-nombre'))).controller!.text, 'Ana Prueba');
      expect(find.byKey(const Key('contador-listos')), findsOneWidget);
    });

    testWidgets('cuando el canal vuelve, la banda se va sola', (t) async {
      final e = await abrir(t, [jsonPedido(1)]);
      await t.pump(const Duration(seconds: 5));
      expect(banda, findsOneWidget);
      e.canal.estados.add(true);
      await t.pumpAndSettle();
      expect(banda, findsNothing);
    });
  });

  group('el sonido apagado al entrar (tarjeta 07)', () {
    testWidgets('la franja está sobre las dos pestañas hasta que el sonido se activa', (t) async {
      tamano(t, 1400, 1000);
      final e = Escena()..timbre.pendiente = true;
      await t.pumpWidget(e.app());
      await t.pumpAndSettle();
      final franja = find.byKey(const Key('aviso-sin-sonido'));
      expect(franja, findsOneWidget);
      await t.tap(find.byKey(const Key('pestana-pedidos')));
      await t.pumpAndSettle();
      expect(franja, findsOneWidget);
      e.timbre.activo.value = true;
      await t.pumpAndSettle();
      expect(franja, findsNothing);
    });
  });

  group('lo que muestra cada pedido', () {
    testWidgets('número del día, cliente, para llevar, celular, líneas, lo agregado con su hora, total y estado', (
      t,
    ) async {
      final hora = '2026-09-24T20:41:00.000Z';
      await abrir(t, [
        jsonPedido(
          12,
          estado: 'en_preparacion',
          total: 68,
          agregadas: [
            {
              'producto': {'id': 10, 'nombre': 'Gaseosa 2 L', 'categoria': 'bebida'},
              'mitad': null,
              'cantidad': 1,
              'agregadoEn': hora,
              'extras': [],
            },
          ],
        ),
      ]);
      expect(enTarjeta(12, find.text('112')), findsOneWidget);
      expect(enTarjeta(12, find.text('Ana Prueba')), findsOneWidget);
      expect(enTarjeta(12, find.text('– Para llevar')), findsOneWidget);
      expect(enTarjeta(12, find.text('hace 5 min · 70000001')), findsOneWidget);
      expect(enTarjeta(12, find.text('1 × Peperoni')), findsOneWidget);
      expect(
        enTarjeta(12, find.text('1 × Gaseosa 2 L  (agregada ${horaCorta(DateTime.parse(hora))})')),
        findsOneWidget,
      );
      expect(enTarjeta(12, find.text('Bs 68')), findsOneWidget);
      expect(enTarjeta(12, find.text('En preparación')), findsOneWidget);
    });

    testWidgets('el listo ofrece Entregar, Llamar y Agregar bebida; el pendiente, Agregar y Cancelar; '
        'el que cocina ya empezó, solo Agregar (D-41)', (t) async {
      await abrir(t, [
        jsonPedido(1, estado: 'listo'),
        jsonPedido(2),
        jsonPedido(3, estado: 'listo', celular: null),
        jsonPedido(4, estado: 'en_preparacion'),
      ]);
      for (final clave in ['entregar-1', 'llamar-1', 'agregar-1']) {
        expect(find.byKey(Key(clave)), findsOneWidget, reason: clave);
      }
      expect(find.byKey(const Key('cancelar-1')), findsNothing, reason: 'un listo ya no se cancela (RF-09)');
      expect(find.byKey(const Key('llamar-3')), findsNothing, reason: 'sin celular no hay a quién llamar');
      expect(find.byKey(const Key('entregar-2')), findsNothing);
      expect(find.byKey(const Key('cancelar-2')), findsOneWidget);
      expect(find.byKey(const Key('agregar-2')), findsOneWidget);
      expect(find.byKey(const Key('cancelar-4')), findsNothing, reason: 'cocina ya lo empezó (D-41)');
      expect(find.byKey(const Key('agregar-4')), findsOneWidget);
    });

    testWidgets('en el celular, una columna y sin desbordes', (t) async {
      await abrir(t, [jsonPedido(1, estado: 'listo'), jsonPedido(2)], ancho: 360, alto: 740);
      expect(
        t.getTopLeft(find.byKey(const Key('recepcion-pedido-1'))).dx,
        t.getTopLeft(find.byKey(const Key('recepcion-pedido-2'))).dx,
      );
      expect(t.takeException(), isNull);
    });
  });

  group('la señal de demora (RF-10, CA-10.2, D-84)', () {
    Map<String, dynamic> conEspera(Map<String, dynamic> pedido, Duration espera) => {
      ...pedido,
      'creadoEn': ahora.subtract(espera).toIso8601String(),
    };
    const casi = Duration(minutes: 14, seconds: 59);
    const pasado = Duration(minutes: 15, seconds: 1);

    test('solo un pedido en cocina, y solo al superar los 15 minutos', () {
      final momento = ahora;
      Pedido pedido(String estado, Duration espera) =>
          Pedido.desdeJson(conEspera(jsonPedido(1, estado: estado), espera));
      expect(esperaRazonable, const Duration(minutes: 15));
      expect(pedido('pendiente', casi).demorado(momento), isFalse);
      expect(pedido('pendiente', const Duration(minutes: 15)).demorado(momento), isFalse, reason: 'superar, no llegar');
      expect(pedido('pendiente', pasado).demorado(momento), isTrue);
      expect(pedido('en_preparacion', pasado).demorado(momento), isTrue);
      for (final estado in ['listo', 'entregado', 'cancelado']) {
        expect(pedido(estado, const Duration(hours: 2)).demorado(momento), isFalse, reason: estado);
      }
    });

    testWidgets('en Pedidos: a los 14:59 no, a los 15:01 sí; el listo, nunca', (t) async {
      await abrir(t, [
        conEspera(jsonPedido(1), casi),
        conEspera(jsonPedido(2), pasado),
        conEspera(jsonPedido(3, estado: 'en_preparacion'), pasado),
        conEspera(jsonPedido(4, estado: 'listo'), const Duration(minutes: 40)),
      ]);
      expect(find.byKey(const Key('demorado-1')), findsNothing);
      expect(find.byKey(const Key('demorado-4')), findsNothing, reason: 'listo: ya no espera a cocina');
      for (final id in [2, 3]) {
        expect(enTarjeta(id, find.text('Demorado')), findsOneWidget, reason: 'pedido $id');
        expect(enTarjeta(id, find.byIcon(Icons.hourglass_bottom)), findsOneWidget, reason: 'pedido $id');
      }
      // Junto al tiempo de espera, que sigue ahí.
      expect(enTarjeta(2, find.text('hace 15 min · 70000001')), findsOneWidget);
    });

    testWidgets('aparece sola al pasar los 15 minutos, y se va cuando cocina lo marca listo', (t) async {
      final e = await abrir(t, [
        conEspera(jsonPedido(5, estado: 'en_preparacion'), const Duration(minutes: 14, seconds: 50)),
      ]);
      expect(find.byKey(const Key('demorado-5')), findsNothing);
      e.hora = ahora.add(const Duration(seconds: 30));
      await t.pump(const Duration(seconds: 30));
      expect(find.byKey(const Key('demorado-5')), findsOneWidget);
      e.canal.cambios.add({'id': 5, 'anterior': 'en_preparacion', 'nuevo': 'listo', 'fechaHora': 'x'});
      await t.pumpAndSettle();
      expect(enTarjeta(5, find.text('Listo')), findsOneWidget);
      expect(find.byKey(const Key('demorado-5')), findsNothing);
    });

    testWidgets('en el celular, la etiqueta entra sin desbordar la tarjeta', (t) async {
      await abrir(t, [conEspera(jsonPedido(2), pasado)], ancho: 360, alto: 740);
      expect(find.byKey(const Key('demorado-2')), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  group('cuando cocina lo marca listo (RF-04)', () {
    testWidgets('suena, avisa quién, cuenta en la pestaña y lo dice el título del navegador', (t) async {
      final e = await abrir(t, [jsonPedido(1, estado: 'en_preparacion', cliente: 'Luis Prueba')], irAPedidos: false);
      e.canal.cambios.add({'id': 1, 'anterior': 'en_preparacion', 'nuevo': 'listo', 'fechaHora': 'x'});
      await t.pumpAndSettle();
      expect(e.timbre.sonidos, 1);
      expect(find.text('Pedido 101 de Luis Prueba está listo'), findsOneWidget);
      expect(find.text('1 listo'), findsOneWidget);
      expect(e.titulos.last, 1);
      // "Ver pedidos" lleva a la pestaña, con el listo primero.
      await t.tap(find.text('Ver pedidos'));
      await t.pumpAndSettle();
      expect(enTarjeta(1, find.text('Listo')), findsOneWidget);
    });
  });

  group('entregar (RF-05)', () {
    testWidgets('manda la versión que se ve, sale de la lista y el título vuelve', (t) async {
      final e = await abrir(t, [jsonPedido(1, estado: 'listo')]);
      expect(e.titulos.last, 1);
      await tocar(t, find.byKey(const Key('entregar-1')));
      expect(e.cambios.single, (1, EstadoPedido.entregado, 1));
      expect(find.byKey(const Key('recepcion-pedido-1')), findsNothing);
      expect(find.text('Pedido 101 de Ana Prueba entregado.'), findsOneWidget);
      expect(e.titulos.last, 0);
    });

    testWidgets('si se le agregó algo que no se veía (409 PEDIDO_CAMBIADO), avisa y relee', (t) async {
      final e = await abrir(t, [jsonPedido(1, estado: 'listo')]);
      e.responderCambio = (pedido, hacia) async {
        e.pedidos = [jsonPedido(1, estado: 'listo', total: 68)];
        throw const ErrorApi(409, 'PEDIDO_CAMBIADO', 'Al pedido #1 se le agrego algo.', {'version': 2});
      };
      final lecturas = e.lecturas;
      await tocar(t, find.byKey(const Key('entregar-1')));
      expect(find.text('Al Pedido 101 se le agregó algo. Revísalo antes de entregarlo.'), findsOneWidget);
      expect(e.lecturas, lecturas + 1);
      expect(enTarjeta(1, find.text('Bs 68')), findsOneWidget);
    });
  });

  group('cancelar, con motivo (RF-09, D-33)', () {
    testWidgets('con un motivo rápido', (t) async {
      final e = await abrir(t, [jsonPedido(2)]);
      await tocar(t, find.byKey(const Key('cancelar-2')));
      expect(
        t.widget<FilledButton>(find.byKey(const Key('confirmar-cancelacion'))).onPressed,
        isNull,
        reason: 'sin motivo no se cancela',
      );
      await tocar(t, find.byKey(const Key('motivo-0')));
      await tocar(t, find.byKey(const Key('confirmar-cancelacion')));
      expect(e.cancelaciones.single, (2, 'El cliente se fue'));
      expect(find.byKey(const Key('recepcion-pedido-2')), findsNothing);
    });

    testWidgets('con otro motivo escrito; y "Volver" no cancela nada', (t) async {
      final e = await abrir(t, [jsonPedido(2)]);
      await tocar(t, find.byKey(const Key('cancelar-2')));
      await tocar(t, find.text('Volver'));
      expect(e.cancelaciones, isEmpty);
      await tocar(t, find.byKey(const Key('cancelar-2')));
      await t.enterText(find.byKey(const Key('motivo-otro')), 'Pago rechazado');
      await t.pump();
      await tocar(t, find.byKey(const Key('confirmar-cancelacion')));
      expect(e.cancelaciones.single, (2, 'Pago rechazado'));
    });

    testWidgets('si cocina lo empezó justo antes (409), lo dice, relee y ya no ofrece Cancelar (D-41)', (t) async {
      final e = await abrir(t, [jsonPedido(2)]);
      e.responderCancelacion = (pedido, motivo) async {
        e.pedidos = [jsonPedido(2, estado: 'en_preparacion')];
        throw const ErrorApi(409, 'TRANSICION_NO_PERMITIDA', 'El pedido #2 esta en preparacion.', {
          'estadoActual': 'en_preparacion',
        });
      };
      final lecturas = e.lecturas;
      await tocar(t, find.byKey(const Key('cancelar-2')));
      await tocar(t, find.byKey(const Key('motivo-0')));
      await tocar(t, find.byKey(const Key('confirmar-cancelacion')));
      expect(find.text('Cocina ya empezó el Pedido 102: ya no se puede cancelar.'), findsOneWidget);
      expect(e.lecturas, lecturas + 1);
      expect(enTarjeta(2, find.text('En preparación')), findsOneWidget);
      expect(find.byKey(const Key('cancelar-2')), findsNothing);
    });
  });

  group('llamar (D-31)', () {
    testWidgets('muestra el número grande, lo marca o lo copia', (t) async {
      final copiado = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (llamada) async {
        if (llamada.method == 'Clipboard.setData') copiado.add((llamada.arguments as Map)['text'] as String);
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final e = await abrir(t, [jsonPedido(1, estado: 'listo')]);
      await tocar(t, find.byKey(const Key('llamar-1')));
      expect(find.text('Llamar a Ana Prueba'), findsOneWidget);
      expect(find.text('70000001'), findsWidgets);
      await tocar(t, find.byKey(const Key('marcar-numero')));
      expect(e.llamadas, ['70000001']);
      await tocar(t, find.byKey(const Key('llamar-1')));
      await tocar(t, find.byKey(const Key('copiar-numero')));
      expect(copiado, ['70000001']);
    });
  });

  group('agregar a un pedido ya enviado (RF-14, D-37)', () {
    testWidgets('a uno en cocina: una pizza y una bebida, con el cuerpo exacto y el total nuevo', (t) async {
      final e = await abrir(t, [jsonPedido(2, estado: 'en_preparacion')]);
      await tocar(t, find.byKey(const Key('agregar-2')));
      expect(find.text('Agregar al Pedido 102'), findsOneWidget);
      await tocar(t, find.byKey(const Key('agregar-pizza-al-pedido')));
      await tocar(t, find.byKey(const Key('sabor-Salame')));
      await tocar(t, find.byKey(const Key('listo-pizza')));
      await tocar(t, find.byKey(Key('agregar-bebida-${de('Gaseosa 2 L').id}-mas')));
      expect(find.text('Agregar al pedido · Bs 63'), findsOneWidget);
      await tocar(t, find.byKey(const Key('confirmar-agregado')));
      expect(e.agregados.single.$1, 2);
      expect(e.agregados.single.$2, {
        'lineas': [
          {'productoId': de('Salame').id, 'cantidad': 1},
          {'productoId': de('Gaseosa 2 L').id, 'cantidad': 1},
        ],
        'totalEsperado': 63.0,
      });
      expect(find.byKey(const Key('modal-agregar')), findsNothing);
      expect(enTarjeta(2, find.text('Bs 113')), findsOneWidget);
    });

    testWidgets('a uno listo: solo bebidas, y lo dice', (t) async {
      await abrir(t, [jsonPedido(1, estado: 'listo')]);
      await tocar(t, find.byKey(const Key('agregar-1')));
      expect(find.byKey(const Key('sin-pizzas')), findsOneWidget);
      expect(find.byKey(const Key('agregar-pizza-al-pedido')), findsNothing);
      expect(t.widget<FilledButton>(find.byKey(const Key('confirmar-agregado'))).onPressed, isNull);
    });

    testWidgets('si mientras tanto cocina lo marcó listo, lo explica y lo elegido queda', (t) async {
      final e = await abrir(t, [jsonPedido(2)]);
      e.responderAgregado = (pedido, cuerpo) async =>
          throw const ErrorApi(409, 'AGREGADO_NO_PERMITIDO', 'El pedido #2 ya esta listo.', {'estadoActual': 'listo'});
      await tocar(t, find.byKey(const Key('agregar-2')));
      await tocar(t, find.byKey(const Key('agregar-pizza-al-pedido')));
      await tocar(t, find.byKey(const Key('sabor-Peperoni')));
      await tocar(t, find.byKey(const Key('listo-pizza')));
      await tocar(t, find.byKey(const Key('confirmar-agregado')));
      expect(find.textContaining('cocina lo marcó listo'), findsOneWidget);
      expect(find.byKey(const Key('modal-agregar')), findsOneWidget);
      expect(find.text('Agregar al pedido · Bs 50'), findsOneWidget);
    });
  });
}
