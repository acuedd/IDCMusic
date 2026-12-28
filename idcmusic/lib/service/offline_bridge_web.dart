import 'dart:async';
import 'dart:js_interop';

import 'offline_bridge.dart';

OfflineBridge createOfflineBridge() => _WebOfflineBridge();

@JS('acaplayerOffline')
external _JsBridge? get _global;

extension type _JsBridge._(JSObject _) implements JSObject {
  external bool supported();
  external JSPromise<JSAny?> download(String url, JSFunction onProgress);
  external JSPromise<JSAny?> remove(String url);
  external JSPromise<JSArray<_JsEntry>> entries();
  external JSPromise<_JsEstimate> estimate();
  external JSPromise<JSBoolean> requestPersistence();
  external String installState();
  external JSPromise<JSAny?> promptInstall();
  external JSPromise<JSAny?> onUpdateReady(JSFunction callback);
  external JSPromise<JSAny?> applyUpdate();
}

extension type _JsEntry._(JSObject _) implements JSObject {
  external String get url;
  external double get bytes;
}

extension type _JsEstimate._(JSObject _) implements JSObject {
  external double get usage;
  external double get quota;
  external bool get persisted;
}

/// Traduce `window.acaplayerOffline` (web/offline_bridge.js) a Dart.
class _WebOfflineBridge implements OfflineBridge {
  _JsBridge get _js => _global ?? (throw UnsupportedError('Falta offline_bridge.js en la página'));

  @override
  bool get supported => _global?.supported() ?? false;

  @override
  Future<void> download(String url, void Function(double) onProgress) async {
    try {
      await _js.download(url, ((double p) => onProgress(p)).toJS).toDart;
    } catch (e) {
      // El rechazo llega como objeto JS: su texto empieza por el nombre.
      if ('$e'.contains('QuotaExceededError')) throw const OfflineQuotaExceeded();
      rethrow;
    }
  }

  @override
  Future<void> remove(String url) => _js.remove(url).toDart;

  @override
  Future<Map<String, int>> entries() async =>
      {for (final e in (await _js.entries().toDart).toDart) e.url: e.bytes.toInt()};

  @override
  Future<StorageEstimate> estimate() async {
    final e = await _js.estimate().toDart;
    return StorageEstimate(usage: e.usage.toInt(), quota: e.quota.toInt(), persisted: e.persisted);
  }

  @override
  Future<bool> requestPersistence() async => (await _js.requestPersistence().toDart).toDart;

  @override
  InstallState get installState =>
      InstallState.values.asNameMap()[_global?.installState()] ?? InstallState.none;

  @override
  Future<void> promptInstall() => _js.promptInstall().toDart;

  @override
  Stream<void> get updateReady {
    late final StreamController<void> ready;
    ready = StreamController<void>(
        onListen: () => _global?.onUpdateReady((() => ready.add(null)).toJS));
    return ready.stream;
  }

  @override
  Future<void> applyUpdate() => _js.applyUpdate().toDart;
}
