part of 'song_model.dart';

const _retryHint = 'Sin conexión o el servidor tarda: toca Reintentar';

/// Qué hacer cuando una pista no carga: esperar, reintentar, marcarla, avisar y saltar.
extension _SongModelFailures on SongModel {
  static bool _isPermanent(EngineFailureKind kind) =>
      kind == EngineFailureKind.notFound || kind == EngineFailureKind.localMissing;

  void _cancelRetry() {
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  void _cancelLoadTimer() {
    _loadTimer?.cancel();
    _loadTimer = null;
    _loadTimerIndex = null;
  }

  /// Con red otra vez, lo que falló por no tenerla merece otro intento.
  void _onConnectivity(List<ConnectivityResult> now) {
    if (now.every((r) => r == ConnectivityResult.none)) return;
    if (_failed.clearTransient()) _notify();
  }

  void _armLoadTimer(int index) {
    if (_loadTimer != null && _loadTimerIndex == index) return;
    _cancelLoadTimer();
    _loadTimerIndex = index;
    _loadTimer = Timer(_loadMargin, () {
      if (_disposed) return;
      if (_isBuffering && _currentSongIndex == index) {
        _onEngineFailed(const EngineFailure('tarda demasiado en cargar', kind: EngineFailureKind.timeout));
      }
    });
  }

  /// Un corte breve de red no merece aviso: la pista sigue "cargando" y se
  /// vuelve a abrir una sola vez, donde iba.
  void _retrySilently(Song song) {
    final gen = _generation;
    final position = _position;
    _isPlaying = false;
    _isBuffering = true;
    _retryTimer = Timer(SongModel.silentRetryDelay, () {
      _retryTimer = null;
      final cur = currentSongOrNull;
      if (gen != _generation || cur == null || SongModel._idOf(cur) != SongModel._idOf(song)) return;
      _openAt(_currentSongIndex,
          position: position > Duration.zero ? position : null, autoplay: _autoplay, silent: true);
    });
    _notify();
  }

  Future<void> _onEngineFailed(EngineFailure failure) async {
    if (_disposed) return;
    // Error repetido de la misma pista (stream + rechazo de play()) o error
    // que llega mientras ya se gestiona un fallo.
    if (_handlingFailure || _mustReopen) return;
    _cancelLoadTimer();
    final cur = currentSongOrNull;
    if (cur == null) {
      _error = failure.message;
      _isPlaying = false;
      _isBuffering = false;
      _notify();
      return;
    }
    if (failure.kind == EngineFailureKind.network && !_silentRetried) {
      _retrySilently(cur);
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
      // No queda nada que abrir: se suelta la intención de sonar para que la
      // sesión deje el primer plano.
      await _guard(engine.pause);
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
