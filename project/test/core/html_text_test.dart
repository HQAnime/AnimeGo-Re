import 'package:animego/core/HtmlText.dart';
import 'package:animego/core/model/CanonicalInfo.dart';
import 'package:animego/core/source/hianime/HianimeParser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('turns br tags and escaped markup into plain lines', () {
    expect(
      plainTextFromHtml('Line one<br>Line two<br/>Line &lt;br&gt; three'),
      'Line one\nLine two\nLine\nthree',
    );
  });

  test('drops other tags and decodes entities', () {
    expect(
      plainTextFromHtml('<p>A &amp; B</p><div>1 &lt; 2&nbsp;&nbsp;ok</div>'),
      'A & B\n1 < 2 ok',
    );
  });

  test('cleans AniList descriptions that contain html', () {
    final info = CanonicalInfo.fromAniList({
      'id': 1,
      'description': 'First line<br>Second line &amp; more',
    });

    expect(info.summary, 'First line\nSecond line & more');
  });

  test('cleans plain text br tags scraped from HiAnime', () {
    const html = '''
<meta name="hi-anime-id" content="1335">
<div class="anisc-info">
  <div class="item w-hide"><span class="text">First<br>Second &lt;br&gt; Third</span></div>
</div>
''';

    final detail = HianimeParser.parseDetail(html);

    expect(detail, isNotNull);
    expect(detail!.summary, 'First\nSecond\nThird');
  });
}
