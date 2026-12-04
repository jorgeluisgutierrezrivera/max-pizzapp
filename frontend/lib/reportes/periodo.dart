import 'package:flutter/foundation.dart';

/// Lo más largo que se puede consultar de una vez: un trimestre. El servidor pone el mismo
/// tope (reportes/filtros.js); la app lo controla antes, para decirlo sin ir a preguntar.
const maximoDeDias = 92;

/// Un día del calendario, sin hora: el de Bolivia, que es el del dispositivo del local.
DateTime soloElDia(DateTime momento) => DateTime(momento.year, momento.month, momento.day);

String _dos(int n) => n.toString().padLeft(2, '0');

/// "2026-12-03", como la API lee las fechas.
String fechaApi(DateTime dia) => '${dia.year}-${_dos(dia.month)}-${_dos(dia.day)}';

/// "03/12/2026", como se escribe en el local.
String fechaCorta(DateTime dia) => '${_dos(dia.day)}/${_dos(dia.month)}/${dia.year}';

const _diasDeLaSemana = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];

/// "jue 03/12", para el eje de los gráficos por día.
String diaConSemana(DateTime dia) => '${_diasDeLaSemana[dia.weekday - 1]} ${_dos(dia.day)}/${_dos(dia.month)}';

/// Lee "2026-12-03" (la API) o "03/12/2026" (lo que escribe la persona). Nulo si no es una
/// fecha del calendario: "31/02/2026" no existe.
DateTime? leerFecha(String texto) {
  final limpio = texto.trim();
  final api = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(limpio);
  final local = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(limpio);
  final (int anio, int mes, int dia) = switch ((api, local)) {
    (final RegExpMatch a, _) => (int.parse(a[1]!), int.parse(a[2]!), int.parse(a[3]!)),
    (_, final RegExpMatch l) => (int.parse(l[3]!), int.parse(l[2]!), int.parse(l[1]!)),
    _ => (0, 0, 0),
  };
  if (anio < 2000) return null;
  final fecha = DateTime(anio, mes, dia);
  // DateTime corre los desbordes (31/02 pasa a marzo): si cambió, la fecha no existe.
  return fecha.year == anio && fecha.month == mes && fecha.day == dia ? fecha : null;
}

/// Desde y hasta, los dos incluidos, en días de Bolivia.
@immutable
class Periodo {
  Periodo(DateTime desde, DateTime hasta) : desde = soloElDia(desde), hasta = soloElDia(hasta);

  /// Un solo día.
  Periodo.delDia(DateTime dia) : this(dia, dia);

  final DateTime desde;
  final DateTime hasta;

  /// Cuántos días abarca, los dos extremos incluidos. Con días del calendario y no con
  /// horas: así un cambio de horario no le quita ni le suma uno.
  int get dias =>
      DateTime.utc(hasta.year, hasta.month, hasta.day).difference(DateTime.utc(desde.year, desde.month, desde.day)).inDays + 1;

  /// Qué tiene de malo, o nulo si se puede consultar. Las mismas reglas que el servidor.
  String? get problema {
    if (hasta.isBefore(desde)) return 'La fecha «desde» no puede ser posterior a «hasta».';
    if (dias > maximoDeDias) return 'Se pueden consultar hasta $maximoDeDias días de una vez; este periodo tiene $dias.';
    return null;
  }

  Map<String, String> get consulta => {'desde': fechaApi(desde), 'hasta': fechaApi(hasta)};

  /// "03/12/2026" o "01/12/2026 al 03/12/2026".
  String get texto => dias == 1 ? fechaCorta(desde) : '${fechaCorta(desde)} al ${fechaCorta(hasta)}';

  /// Los días del periodo, en orden.
  List<DateTime> get cadaDia => [for (var i = 0; i < dias; i++) DateTime(desde.year, desde.month, desde.day + i)];

  @override
  bool operator ==(Object other) => other is Periodo && other.desde == desde && other.hasta == hasta;

  @override
  int get hashCode => Object.hash(desde, hasta);

  @override
  String toString() => 'Periodo($texto)';
}

/// Los periodos que la dueña consulta seguido, a un toque.
enum Atajo {
  hoy('Hoy'),
  ayer('Ayer'),
  ultimos7('Últimos 7 días'),
  esteMes('Este mes'),
  mesAnterior('Mes anterior');

  const Atajo(this.etiqueta);
  final String etiqueta;

  Periodo desde(DateTime ahora) {
    final hoy = soloElDia(ahora);
    return switch (this) {
      Atajo.hoy => Periodo.delDia(hoy),
      Atajo.ayer => Periodo.delDia(DateTime(hoy.year, hoy.month, hoy.day - 1)),
      Atajo.ultimos7 => Periodo(DateTime(hoy.year, hoy.month, hoy.day - 6), hoy),
      Atajo.esteMes => Periodo(DateTime(hoy.year, hoy.month), hoy),
      // El día 0 de este mes es el último del anterior.
      Atajo.mesAnterior => Periodo(DateTime(hoy.year, hoy.month - 1), DateTime(hoy.year, hoy.month, 0)),
    };
  }
}
