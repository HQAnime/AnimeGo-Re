/// Turns a summary or description from a source into readable plain text.
///
/// Sources disagree on how they send synopses: some send real HTML, some send
/// escaped markup (`&lt;br&gt;`), and AniList can leave tags in its plain text.
/// `<br>` and block tags become line breaks, other tags are dropped, and
/// entities are decoded. Two passes catch tags that were escaped once.
String? plainTextFromHtml(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;

  var text = raw;
  for (var pass = 0; pass < 2; pass++) {
    text = text
        .replaceAllMapped(
          RegExp(r'<\s*br\s*/?\s*>', caseSensitive: false),
          (_) => '\n',
        )
        .replaceAllMapped(
          RegExp(
            r'</?\s*(?:p|div|li|h[1-6]|tr)\b[^>]*>',
            caseSensitive: false,
          ),
          (_) => '\n',
        )
        .replaceAll(RegExp(r'<[^>]*>'), ' ');
    text = _decodeEntities(text);
  }

  text = text
      .split('\n')
      .map((line) => line.replaceAll(RegExp(r'[ \t]+'), ' ').trim())
      .where((line) => line.isNotEmpty)
      .join('\n');

  return text.isEmpty ? null : text;
}

String _decodeEntities(String text) {
  return text
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAllMapped(
        RegExp(r'&#x([0-9a-fA-F]+);'),
        (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)),
      )
      .replaceAllMapped(
        RegExp(r'&#(\d+);'),
        (m) => String.fromCharCode(int.parse(m.group(1)!)),
      );
}
