import 'package:animego/core/source/girigiri/GirigiriParser.dart';
import 'package:flutter_test/flutter_test.dart';

const _search = '''
{"code":1,"info":{"rows":[
  {"vod_id":26109,"vod_pic":"https://jpg.girigirilove.com/a.webp",
   "vod_name":"鬼灭之刃","vod_remarks":"已完结"},
  {"vod_id":26861,"vod_pic":"upload/vod/b.webp",
   "vod_name":"另一部","vod_remarks":"更新至12集"}
]}}
''';

const _detail = '''
{"code":1,"info":{
  "vod_id":26109,"vod_name":"鬼灭之刃 柱训练篇",
  "vod_class":"恐怖,动作,热血","vod_year":"2024","vod_remarks":"已完结",
  "vod_play_url":"01\$https://a.com/01.mp4#02\$https://a.com/02.mp4"
}}
''';

void main() {
  group('GirigiriParser.parseList', () {
    test('maps rows to cards and makes a relative cover absolute', () {
      final cards = GirigiriParser.parseList(_search);

      expect(cards, hasLength(2));
      expect(cards.first.name, '鬼灭之刃');
      expect(cards.first.link, '26109');
      expect(cards.first.detailed, isTrue);
      expect(
        cards[1].coverImage,
        'https://jpg.girigirilove.com/upload/vod/b.webp',
      );
    });

    test('junk json returns empty instead of throwing', () {
      expect(GirigiriParser.parseList('not json'), isEmpty);
      expect(GirigiriParser.parseList('{"code":0}'), isEmpty);
    });

    // AnimeGrid filters the list a source hands back in place. A fixed-length
    // list throws there and the grid spins forever instead of showing cards.
    test('returns a growable list the grid can filter', () {
      final cards = GirigiriParser.parseList(_search);

      expect(() => cards.removeWhere((e) => e.isDUB), returnsNormally);
      // giriGiri never marks anything as dub, so filtering keeps every card.
      expect(cards, hasLength(2));
    });
  });

  group('GirigiriParser.parseDetail', () {
    test('reads name, year and one episode section keyed by vod id', () {
      final detail = GirigiriParser.parseDetail(_detail)!;

      expect(detail.name, '鬼灭之刃 柱训练篇');
      expect(detail.released, '2024');
      expect(detail.category, '恐怖 · 动作 · 热血');
      expect(detail.episodes.single.payload, '26109');
    });

    test('returns null when the payload has no id', () {
      expect(GirigiriParser.parseDetail('{"info":{"vod_name":"x"}}'), isNull);
    });

    // vod_content is the one field that comes back as markup.
    test('strips the html wrapper off the synopsis', () {
      const body = '''
{"code":1,"info":{"vod_id":1,"vod_name":"x",
 "vod_content":"<p><span style=\\"text-wrap: wrap;\\">最强的鬼杀队剑士。</span></p>"}}
''';

      expect(GirigiriParser.parseDetail(body)!.summary, '最强的鬼杀队剑士。');
    });

    test('turns paragraphs into lines and drops leftover tags', () {
      const body = '''
{"code":1,"info":{"vod_id":1,"vod_name":"x",
 "vod_content":"<p>第一段</p><p>第二段<br>换行</p><div>  多余 &amp; 实体 </div>"}}
''';

      expect(
        GirigiriParser.parseDetail(body)!.summary,
        '第一段\n第二段\n换行\n多余 & 实体',
      );
    });

    test('an empty synopsis is null rather than blank', () {
      const body = '{"code":1,"info":{"vod_id":1,"vod_name":"x","vod_content":""}}';

      expect(GirigiriParser.parseDetail(body)!.summary, isNull);
    });
  });

  group('GirigiriParser.parsePlayUrl', () {
    test('splits label and link on the first dollar only', () {
      final episodes =
          GirigiriParser.parsePlayUrl(r'01$https://a.com/x.mp4#02$y.mp4');

      expect(episodes, hasLength(2));
      expect(episodes.first.name, '01');
      expect(episodes.first.link, 'https://a.com/x.mp4');
    });

    test('empty play url yields no episodes', () {
      expect(GirigiriParser.parsePlayUrl(''), isEmpty);
    });
  });
}