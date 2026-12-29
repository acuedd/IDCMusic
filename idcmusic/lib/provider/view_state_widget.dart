import 'package:church_of_christ/provider/view_state.dart';
import 'package:church_of_christ/ui/widgets/loader.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Estado «cargando» de una pantalla: indicador centrado con un texto corto.
class ViewStateBusyWidget extends StatelessWidget {
  const ViewStateBusyWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Loader(),
          const SizedBox(height: 12),
          Text('Cargando…', style: TextStyle(color: AppPalette.mutedOf(context), fontSize: 14)),
        ],
      ),
    );
  }
}

/// Pantalla de estado (error, vacío, sin conexión) con el estilo de la app:
/// icono en un círculo con el acento, título, explicación corta y un botón
/// principal; [secondary] añade una acción alternativa debajo (p. ej. ir a
/// lo que sí está disponible sin conexión).
class ViewStateWidget extends StatelessWidget {
  final String? title;
  final String? message;

  /// Icono del círculo; se ignora si se da [image].
  final IconData? icon;
  final Widget? image;
  final Widget? buttonText;
  final String? buttonTextData;
  final VoidCallback onPressed;
  final Widget? secondary;

  const ViewStateWidget({
    super.key,
    this.image,
    this.icon,
    this.title,
    this.message,
    this.buttonText,
    required this.onPressed,
    this.buttonTextData,
    this.secondary,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppPalette.accentOnOf(context);
    final muted = mutedOnAmbientOf(context);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final text = message?.trim() ?? '';
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 24, 32, 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              image ??
                  Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.secondary.withAlpha(AppPalette.isDark(context) ? 40 : 28),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon ?? Icons.error_outline_rounded, size: 48, color: accent),
                  ),
              const SizedBox(height: 24),
              Text(
                title ?? 'No se pudo cargar',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: onSurface, height: 1.2),
              ),
              if (text.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: muted, height: 1.45)),
              ],
              const SizedBox(height: 28),
              ViewStateButton(textData: buttonTextData, onPressed: onPressed, child: buttonText),
              if (secondary != null) ...[const SizedBox(height: 6), secondary!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Error de carga. Sin red muestra «Sin conexión» y recuerda que las
/// descargas, listas y canciones propias siguen disponibles.
class ViewStateErrorWidget extends StatelessWidget {
  final ViewStateError error;
  final String? title;
  final String? message;
  final Widget? image;
  final Widget? buttonText;
  final String? buttonTextData;
  final VoidCallback onPressed;
  final Widget? secondary;

  /// Si es `false`, sin red no se añade la frase sobre lo que sigue
  /// disponible (para pantallas que no son el catálogo).
  final bool offlineHint;

  const ViewStateErrorWidget({
    super.key,
    required this.error,
    this.image,
    this.title,
    this.message,
    this.buttonText,
    this.buttonTextData,
    required this.onPressed,
    this.secondary,
    this.offlineHint = true,
  });

  static const offlineTitle = 'Sin conexión';
  static const offlineMessage = 'No pudimos cargar el catálogo. Revisa el wifi o los datos y vuelve a intentarlo.';
  static const offlineAvailable = 'Tus descargas, listas y canciones propias siguen disponibles en Biblioteca.';
  static const genericTitle = 'No se pudo cargar';
  static const genericMessage = 'Algo salió mal al cargar. Inténtalo de nuevo en un momento.';

  @override
  Widget build(BuildContext context) {
    final offline = error.isNetworkError;
    final String defaultMessage;
    if (offline) {
      defaultMessage = offlineHint ? '$offlineMessage\n\n$offlineAvailable' : offlineMessage;
    } else {
      // El mensaje del servidor solo si es corto y legible; una excepción
      // volcada entera no ayuda a nadie.
      final m = (error.message ?? '').trim();
      final readable = m.isNotEmpty && m.length <= 140 && !m.contains('Exception') && !m.contains('Error:');
      defaultMessage = readable ? m : genericMessage;
    }
    return ViewStateWidget(
      onPressed: onPressed,
      image: image,
      icon: offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
      title: title ?? (offline ? offlineTitle : genericTitle),
      message: message ?? defaultMessage,
      buttonTextData: buttonTextData ?? 'Reintentar',
      buttonText: buttonText,
      secondary: secondary,
    );
  }
}

/// Lista sin elementos.
class ViewStateEmptyWidget extends StatelessWidget {
  final String? message;
  final Widget? image;
  final Widget? buttonText;
  final VoidCallback onPressed;

  const ViewStateEmptyWidget({
    super.key,
    this.image,
    this.message,
    this.buttonText,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ViewStateWidget(
      onPressed: onPressed,
      image: image,
      icon: Icons.library_music_outlined,
      title: message ?? 'No hay nada por aquí',
      message: 'Desliza hacia abajo o toca el botón para volver a cargar.',
      buttonText: buttonText,
      buttonTextData: 'Actualizar',
    );
  }
}

/// Botón principal de las pantallas de estado: relleno con el acento.
class ViewStateButton extends StatelessWidget {
  final VoidCallback onPressed;
  final Widget? child;
  final String? textData;

  const ViewStateButton({super.key, required this.onPressed, this.child, this.textData})
      : assert(child == null || textData == null);

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
      onPressed: onPressed,
      icon: const Icon(Icons.refresh_rounded, size: 20),
      label: child ?? Text(textData ?? 'Reintentar'),
    );
  }
}
