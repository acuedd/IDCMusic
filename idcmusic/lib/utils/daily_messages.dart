/// Contenido del «Mensaje de hoy» (Inicio y notificación diaria). Todo vive en
/// el dispositivo: no se pide nada al backend.
///
/// Más de 365 mensajes: con la rotación anual, cada día del año recibe uno
/// distinto. Versículos: Reina-Valera 1909 (dominio público). Se transcribieron con la
/// ortografía actual (la edición de 1909 acentúa «á», «é», «ó» sueltas) y, en
/// algunos casos, solo la parte central del versículo. REVISAR CADA TEXTO
/// CONTRA UNA EDICIÓN IMPRESA DE LA RVR1909 ANTES DE PUBLICAR.
///
/// Frases de ánimo: autoría propia de Acaplayer (`source` = «Acaplayer»).
///
/// `keywords`: 1–3 palabras en minúsculas y sin acentos; sirven para sugerir
/// una canción cuyo título, álbum o temas las contengan.
library;

import 'daily_messages_phrases.dart';
import 'daily_messages_verses.dart';
import 'devotionals.dart';
import 'devotionals_themes.dart';

class DailyMessage {
  final String text;
  final String source;
  final List<String> keywords;

  const DailyMessage(this.text, this.source, this.keywords);

  /// Las frases propias llevan la firma de la app; el resto son versículos.
  bool get isVerse => source != kOwnMessageSource;

  /// Devocional del versículo y, si no tiene uno escrito, el de su tema.
  Devotional get devotional => kDevotionals[source] ?? _themeFallbacks[text] ?? kThemeDevotionals[theme]!.first;

  /// Tema de la primera palabra clave que pertenezca a alguno.
  String get theme {
    for (final k in keywords) {
      for (final e in kThemeKeywords.entries) {
        if (e.value.contains(k)) return e.key;
      }
    }
    return kGeneralTheme;
  }
}

/// Reparte las reflexiones de cada tema por turnos entre sus mensajes: un mismo
/// mensaje muestra siempre la misma.
final Map<String, Devotional> _themeFallbacks = () {
  final used = <String, int>{};
  final result = <String, Devotional>{};
  for (final m in kDailyMessages) {
    if (kDevotionals.containsKey(m.source)) continue;
    final theme = m.theme;
    final turn = used.update(theme, (n) => n + 1, ifAbsent: () => 0);
    result[m.text] = kThemeDevotionals[theme]![turn % kThemeDevotionals[theme]!.length];
  }
  return result;
}();

const kOwnMessageSource = 'Acaplayer';

const List<DailyMessage> kDailyMessages = [...kVerseMessages, ...kPhraseMessages];
