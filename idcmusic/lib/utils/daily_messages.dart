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

class DailyMessage {
  final String text;
  final String source;
  final List<String> keywords;

  const DailyMessage(this.text, this.source, this.keywords);

  /// Las frases propias llevan la firma de la app; el resto son versículos.
  bool get isVerse => source != kOwnMessageSource;

  /// Devocional del versículo, si tiene uno escrito.
  Devotional? get devotional => kDevotionals[source];
}

const kOwnMessageSource = 'Acaplayer';

const List<DailyMessage> kDailyMessages = [...kVerseMessages, ...kPhraseMessages];
