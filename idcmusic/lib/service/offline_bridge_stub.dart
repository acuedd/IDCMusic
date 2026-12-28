import 'offline_bridge.dart';

OfflineBridge createOfflineBridge() => const _NoOfflineBridge();

/// Fuera de web: sin soporte.
class _NoOfflineBridge implements OfflineBridge {
  const _NoOfflineBridge();

  @override
  bool get supported => false;

  @override
  InstallState get installState => InstallState.none;

  @override
  Stream<void> get updateReady => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('OfflineBridge solo existe en web: ${invocation.memberName}');
}
