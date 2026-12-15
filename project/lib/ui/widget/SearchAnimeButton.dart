import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// Links out to services that can tell you more about an anime.
class SearchAnimeButton extends StatelessWidget {
  const SearchAnimeButton({
    Key? key,
    required this.name,
    this.compact = false,
  }) : super(key: key);

  final String? name;

  /// Tighter padding for the app bar.
  final bool compact;

  /// English-only prompt so the answer always comes back in one language.
  static const _chatGptPrompt =
      'Tell me about the anime "{name}". Identify its genres and original '
      'release year, and whether it is based on a manga, light novel, game, or '
      'another work, or is an original anime. Give a short spoiler-free story '
      'summary so I can decide whether it suits me. Reply in English. If '
      'details are uncertain, say so.';

  @override
  Widget build(BuildContext context) {
    final query = name ?? '';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _button(
          'Google',
          () => _open('https://www.google.com/search', {'q': query}),
        ),
        _button(
          'ChatGPT',
          () => _open(
            'https://chatgpt.com/',
            {'q': _chatGptPrompt.replaceAll('{name}', query)},
          ),
        ),
      ],
    );
  }

  Widget _button(String label, VoidCallback onPressed) {
    return TextButton(
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12),
        minimumSize: const Size(0, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: onPressed,
      child: Text(label),
    );
  }

  /// Open [base] in the browser with the given query parameters.
  void _open(String base, Map<String, String> query) {
    final uri = Uri.parse(base).replace(queryParameters: query);
    launchUrlString(uri.toString());
  }
}
