/// Una versión del CHANGELOG, separada en lo que muestra «Novedades».
class ChangelogVersion {
  final String title;

  /// Vacía en lo que aún no tiene versión.
  final String date;

  /// Primer párrafo; vacío si la versión empieza directamente con la lista.
  final String summary;

  /// Títulos de los apartados («Inicio», «Reproductor»…).
  final List<String> sections;

  /// El resto, en Markdown.
  final String details;

  const ChangelogVersion({
    required this.title,
    this.date = '',
    this.summary = '',
    this.sections = const [],
    this.details = '',
  });
}

final _numbered = RegExp(r'^\[(.+?)\](?:\s*-\s*(.+))?$');

/// Versiones de [markdown] en su orden, la más reciente primero. Espera el
/// texto de `ChangelogSource.forDisplay`; lo anterior al primer `## ` se ignora.
List<ChangelogVersion> parseChangelog(String markdown) {
  final blocks = <List<String>>[];
  for (final line in markdown.split('\n')) {
    if (line.startsWith('## ')) {
      blocks.add([line.substring(3).trim()]);
    } else if (blocks.isNotEmpty) {
      blocks.last.add(line.trimRight());
    }
  }
  return [for (final block in blocks) _version(block.first, block.sublist(1).join('\n').trim())];
}

ChangelogVersion _version(String heading, String body) {
  final match = _numbered.firstMatch(heading);
  final firstBreak = body.indexOf('\n\n');
  final paragraph = firstBreak < 0 ? body : body.substring(0, firstBreak);
  final hasSummary = !RegExp(r'^([*-] |#)').hasMatch(paragraph);
  return ChangelogVersion(
    title: match == null ? heading : 'Versión ${match.group(1)}',
    date: match?.group(2)?.trim() ?? '',
    summary: hasSummary ? paragraph : '',
    sections: [
      for (final line in body.split('\n'))
        if (line.startsWith('### ')) line.substring(4).trim(),
    ],
    details: hasSummary ? body.substring(paragraph.length).trim() : body,
  );
}
