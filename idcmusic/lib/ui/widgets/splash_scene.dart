import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Escena del splash: emblema, nombre, lema, barras de voz y línea de
/// progreso. La usan `SplashPage` (animada) y el puente `AfterFist`
/// (quieta, en su estado final) para que no haya salto entre ambas.
///
/// Las imágenes se eligen por el brillo del tema: en oscuro, los trazos
/// negros del logo pasan a crema y la cruz y la paloma quedan caladas.
class SplashScene extends StatelessWidget {
  static const String slogan = 'A capela, para la gloria de Dios';

  /// Progreso de la entrada (0 = nada visible, 1 = todo en su sitio).
  final Animation<double> intro;

  /// Latido de las barras de voz (0..1, ida y vuelta).
  final Animation<double> pulse;

  /// Avance de la línea de progreso (0..1).
  final Animation<double> progress;

  const SplashScene({
    super.key,
    required this.intro,
    required this.pulse,
    required this.progress,
  });

  /// Escena quieta en su estado final.
  const SplashScene.still({super.key})
      : intro = const AlwaysStoppedAnimation(1),
        pulse = const AlwaysStoppedAnimation(0.6),
        progress = const AlwaysStoppedAnimation(1);

  static String emblemAsset(bool dark) =>
      dark ? 'assets/icons/splash/emblema_oscuro.png' : 'assets/icons/splash/emblema_claro.png';
  static String nameAsset(bool dark) =>
      dark ? 'assets/icons/splash/nombre_oscuro.png' : 'assets/icons/splash/nombre_claro.png';

  @override
  Widget build(BuildContext context) {
    final dark = AppPalette.isDark(context);
    final bg = dark ? AppPalette.bg : AppPalette.bgLight;
    final accent = dark ? AppPalette.accent : AppPalette.accentLight;
    final muted = dark ? AppPalette.muted : AppPalette.mutedLight;
    final track = dark ? AppPalette.divider : AppPalette.dividerLight;

    // Tramos de la entrada, en fracciones de [intro] (1,4 s en total).
    final emblem = CurvedAnimation(parent: intro, curve: const Interval(0.0, 0.6, curve: Curves.easeOutCubic));
    final name = CurvedAnimation(parent: intro, curve: const Interval(0.4, 0.8, curve: Curves.easeOutCubic));
    final tag = CurvedAnimation(parent: intro, curve: const Interval(0.6, 1.0, curve: Curves.easeOutCubic));

    return ColoredBox(
      color: bg,
      child: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          // Proporciones del diseño (390×844); se escalan al alto disponible.
          final k = (box.maxHeight / 844).clamp(0.6, 1.4);
          return Column(
            children: [
              Spacer(flex: 208),
              _Reveal(
                animation: emblem,
                scaleFrom: 0.9,
                child: SizedBox(
                  height: 220 * k,
                  child: Stack(alignment: Alignment.center, children: [
                    Container(
                      width: 300 * k,
                      height: 300 * k,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(colors: [
                          accent.withValues(alpha: dark ? 0.20 : 0.14),
                          accent.withValues(alpha: 0),
                        ]),
                      ),
                    ),
                    Semantics(
                      image: true,
                      label: 'Emblema de Acaplayer: audífonos con clave de sol',
                      child: Image.asset(emblemAsset(dark), width: 230 * k, height: 220 * k, fit: BoxFit.contain),
                    ),
                  ]),
                ),
              ),
              SizedBox(height: 48 * k),
              _Reveal(
                animation: name,
                child: Semantics(
                  label: 'AcaPlayer',
                  child: Image.asset(nameAsset(dark), width: 220 * k, height: 45 * k, fit: BoxFit.contain),
                ),
              ),
              SizedBox(height: 19 * k),
              _Reveal(
                animation: tag,
                child: Text(
                  slogan.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: muted, fontSize: 13, letterSpacing: 3.0, height: 18 / 13),
                ),
              ),
              SizedBox(height: 46 * k),
              _VoiceBars(pulse: pulse, color: accent),
              const Spacer(flex: 134),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 135),
                child: AnimatedBuilder(
                  animation: progress,
                  builder: (_, __) => Semantics(
                    label: 'Cargando',
                    value: '${(progress.value * 100).round()} %',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(1),
                      child: LinearProgressIndicator(
                        value: progress.value,
                        minHeight: 2,
                        backgroundColor: track,
                        color: accent,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(height: 82 * k),
            ],
          );
        }),
      ),
    );
  }
}

/// Fundido con subida (y escala opcional) gobernado por [animation].
class _Reveal extends StatelessWidget {
  final Animation<double> animation;
  final double scaleFrom;
  final Widget child;
  const _Reveal({required this.animation, required this.child, this.scaleFrom = 1});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (_, child) {
        final t = animation.value;
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - t)),
            child: Transform.scale(scale: scaleFrom + (1 - scaleFrom) * t, child: child),
          ),
        );
      },
    );
  }
}

/// Cinco barras que laten en cascada mientras carga.
class _VoiceBars extends StatelessWidget {
  final Animation<double> pulse;
  final Color color;
  const _VoiceBars({required this.pulse, required this.color});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: 22,
        child: AnimatedBuilder(
          animation: pulse,
          builder: (_, __) => Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(5, (i) {
              // Cada barra va 0,15 por detrás de la anterior; la onda es un
              // triángulo 0→1→0 para que el latido sea continuo.
              final phase = (pulse.value - i * 0.15) % 1.0;
              final wave = phase < 0.5 ? phase * 2 : (1 - phase) * 2;
              final h = 22 * (0.3 + 0.7 * wave);
              return Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                child: Container(
                  width: 3,
                  height: h,
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
