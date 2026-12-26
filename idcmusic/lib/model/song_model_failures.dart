part of 'song_model.dart';

const _retryHint = 'Sin conexión o el servidor tarda: toca Reintentar';

/// Qué hacer cuando una pista no carga: marcarla, avisar y saltar.
extension _SongModelFailures on SongModel {
  static bool _isPermanent(EngineFailureKind kind) =>
      kind == EngineFailureKind.notFound || kind == EngineFailureKind.localMissing;

  Future<void> _onEngineFailed(EngineFailure failure) async {
    if (_disposed) return;
    // Error repetido de la misma pista (stream + rechazo de play()) o error
    // que llega mientras ya se gestiona un fallo.
    if (_handlingFailure || currentFailed) return;
    _cancelLoadTimer();
    final cur = currentSongOrNull;
    if (cur == null) {
      _error = failure.message;
      _isPlaying = false;
      _isBuffering = false;
      _notify();
      return;
    }
    _failed.add(SongModel._idOf(cur), permanent: _isPermanent(failure.kind));
    _stoppedId = SongModel._idOf(cur);
    if (_localPathOf?.call(cur) != null) onLocalSourceFailed?.call();
    final next = _practiceLock ? null : _nextPlayable(_currentSongIndex);
    final transient = failure.kind == EngineFailureKind.network || failure.kind == EngineFailureKind.timeout;
    final message = transient ? 'sin conexión o el servidor tarda' : failure.message;
    final title = (cur.title ?? '').isEmpty ? 'esta pista' : cur.title!;

    _isPlaying = false;
    _isBuffering = false;
    if (next == null) {
      _error = transient ? 'No se pudo reproducir "$title". $_retryHint.' : 'No se pudo reproducir "$title": $message.';
      debugPrint('SongModel: $_error');
      _notify();
      return;
    }

    _handlingFailure = true;
    final gen = _generation;
    try {
      _error = 'No se pudo reproducir "$title" ($message). Pasando a la siguiente…';
      debugPrint('SongModel: $_error');
      _notices.add('No se pudo reproducir "$title": $message. Saltando a la siguiente.');
      _notify();
      await Future<void>.delayed(SongModel.autoSkipDelay);
      if (_disposed) return;
      // Si mientras tanto el usuario eligió otra cosa, no interferimos.
      if (gen != _generation || currentSongOrNull != cur) return;
      await _openAt(next);
    } finally {
      _handlingFailure = false;
    }
  }
}
