import 'dart:async';

import 'package:church_of_christ/player/pitch/pitch_tracker.dart';
import 'package:church_of_christ/service/mic_permission.dart';

/// Seguimiento falso: anota las órdenes y emite las lecturas que se le den.
/// Como el real, `stop` cierra el flujo y hay que volver a pedirlo.
class FakePitchTracker implements PitchTracker {
  FakePitchTracker({this.log});

  final calls = <String>[];

  /// Registro compartido con otros dobles, para comprobar el orden.
  final List<String>? log;
  MicStatus answer = MicStatus.granted;
  Object? startError;

  /// Mientras no se complete, el arranque sigue en curso.
  Future<void>? starting;
  StreamController<PitchReading>? _out;

  StreamController<PitchReading> get _output => _out ??= StreamController.broadcast(sync: true);

  int get stops => calls.where((c) => c == 'stop').length;
  bool get listened => _out?.hasListener ?? false;

  void emit(double? hz, int ms) =>
      _output.add(PitchReading(hz: hz, level: hz == null ? 0 : .3, at: Duration(milliseconds: ms)));

  void fail(Object error) {
    _output.addError(error);
    stop();
  }

  @override
  Stream<PitchReading> get readings => _output.stream;

  @override
  Future<MicStatus> start() async {
    calls.add('start');
    log?.add('start');
    if (starting case final starting?) await starting;
    if (startError case final error?) throw error;
    return answer;
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    final out = _out;
    _out = null;
    // Puede llegar desde el propio aviso del flujo, que aún está emitiendo.
    scheduleMicrotask(() => out?.close());
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Permiso falso: [current] es el estado y [answer] lo que responde el diálogo.
class FakeMicPermission implements MicPermission {
  FakeMicPermission([this.current = MicStatus.granted, this.answer]);

  MicStatus current;
  MicStatus? answer;
  int requests = 0;
  int settings = 0;

  @override
  Future<MicStatus> status() async => current;

  @override
  Future<MicStatus> request() async {
    requests++;
    return current = answer ?? current;
  }

  @override
  Future<void> openSettings() async => settings++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
