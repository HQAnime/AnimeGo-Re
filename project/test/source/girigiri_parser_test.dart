import 'dart:convert';

import 'package:animego/core/model/BasicAnime.dart';
import 'package:animego/core/source/girigiri/GirigiriParser.dart';
import 'package:animego/core/source/girigiri/GirigiriSource.dart';
import 'package:animego/core/model/WatchEntry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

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
  TestWidgetsFlutterBinding.ensureInitialized();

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
      expect(
        detail.genre.map((g) => g.getAnimeGenreName()),
        ['恐怖', '动作', '热血'],
      );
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

  group('GirigiriSource.episode', () {
    // The chip row renders from the server list. An empty one left the
    // episode unplayable, so this has to hand back a real server.
    test('offers the direct link as a non embed server', () async {
      SharedPreferences.setMockInitialValues({});
      final source = GirigiriSource();

      final info = await source.episode(
        BasicAnime('01', 'https://a.com/01.mp4'),
      );

      expect(info, isNotNull);
      expect(info!.servers, hasLength(1));
      expect(info.servers.single.link, 'https://a.com/01.mp4');
      // Not an embed page, so a native player can open it as-is.
      expect(info.servers.single.isEmbed, isFalse);
    });

    test('no link means no episode', () async {
      SharedPreferences.setMockInitialValues({});
      final source = GirigiriSource();

      expect(await source.episode(BasicAnime('01', null)), isNull);
    });

    // The app bar title reads currentEpisode. Leaving it null showed "??".
    test('carries the parsed label as currentEpisode', () async {
      SharedPreferences.setMockInitialValues({});
      final source = GirigiriSource();

      final info = await source.episode(
        BasicAnime('07', 'https://a.com/Anime/07.mp4'),
      );

      expect(info!.currentEpisode, '07');
    });

    test('falls back to the filename when no label came through', () async {
      SharedPreferences.setMockInitialValues({});
      final source = GirigiriSource();

      // History and some callers pass a bare link with no name.
      final info = await source.episode(
        BasicAnime(null, 'https://a.com/Anime/Kimetsu 12.mp4'),
      );

      expect(info!.currentEpisode, '12');
    });

    // History showed "3" as the whole title because nothing ever put the show
    // name on the entry. The video url carries no name, so it is looked up.
    test('resolves the show title and puts it on the entry', () async {
      SharedPreferences.setMockInitialValues({});
      final source = _stubbed((url) {
        if (url.contains('get_list')) return _search;
        if (url.contains('vod_id=26109')) return _detail;
        return null;
      });

      final info = await source.episode(
        BasicAnime('01', 'https://a.com/01.mp4'),
      );

      expect(info!.animeName, '鬼灭之刃');
      expect(info.episodeName, '[01] 鬼灭之刃');
      // The player writes this straight into history, so it has to carry the
      // number too. A bare title here is what dropped the episode from the row.
      expect(info.servers.single.episodeName, '[01] 鬼灭之刃');
    });

    // The neighbours come off the ordered play list, which is all the player
    // needs to keep going without sending anyone back to the episode list.
    test('offers the episodes either side of this one', () async {
      SharedPreferences.setMockInitialValues({});
      final source = _stubbed((url) {
        if (url.contains('get_list')) return _search;
        if (url.contains('vod_id=26109')) return _detail;
        return null;
      });

      final info = await source.episode(
        BasicAnime('02', 'https://a.com/02.mp4'),
      );

      expect(info!.prevEpisodeLink, 'https://a.com/01.mp4');
      // Nothing after the last one, so the button hides instead of dead-ending.
      expect(info.nextEpisodeLink, isNull);
    });

    test('the first episode has no previous', () async {
      SharedPreferences.setMockInitialValues({});
      final source = _stubbed((url) {
        if (url.contains('get_list')) return _search;
        if (url.contains('vod_id=26109')) return _detail;
        return null;
      });

      final info = await source.episode(
        BasicAnime('01', 'https://a.com/01.mp4'),
      );

      expect(info!.prevEpisodeLink, isNull);
      expect(info.nextEpisodeLink, 'https://a.com/02.mp4');
    });

    // The player saves a null show name without this and history groups the
    // episode under its own title instead of the show.
    test('the server carries enough identity to group history', () async {
      SharedPreferences.setMockInitialValues({});
      final source = _stubbed((url) {
        if (url.contains('get_list')) return _search;
        if (url.contains('vod_id=26109')) return _detail;
        return null;
      });

      final info = await source.episode(
        BasicAnime('01', 'https://a.com/01.mp4'),
      );

      final server = info!.servers.single;
      expect(server.animeName, '鬼灭之刃');
      expect(server.episodeLink, 'https://a.com/01.mp4');
    });

    // A title that is not among the newest pages must not hang or throw.
    test('an unresolvable title leaves animeName null', () async {
      SharedPreferences.setMockInitialValues({});
      final source = _stubbed((url) => url.contains('get_list') ? _search : null);

      final info = await source.episode(
        BasicAnime('01', 'https://a.com/nowhere.mp4'),
      );

      expect(info, isNotNull);
      expect(info!.animeName, isNull);
      // Shows the episode number alone rather than a bracketed empty title.
      expect(info.episodeName, '01');
    });

    // The lookup must stop after a bounded number of pages instead of walking
    // the whole catalogue on every open.
    test('the title lookup is bounded', () async {
      SharedPreferences.setMockInitialValues({});
      var listCalls = 0;
      final source = _stubbed((url) {
        if (url.contains('get_list')) {
          listCalls++;
          return _search;
        }
        return null;
      });

      await source.episode(BasicAnime('01', 'https://a.com/x.mp4'));

      expect(listCalls, lessThanOrEqualTo(3));
    });

    // Reopening an episode from history used to double the title into
    // "[[02] SAO] SAO": History handed back the finished title as if it were
    // the episode number, and the source wrapped it again. This walks that
    // round trip the way the app does.
    test('reopening from history keeps the title stable', () async {
      SharedPreferences.setMockInitialValues({});
      final source = _stubbed((url) {
        if (url.contains('get_list')) return _search;
        if (url.contains('vod_id=26109')) return _detail;
        return null;
      });

      var title = '[01] 鬼灭之刃';

      for (var i = 0; i < 3; i++) {
        // History hands back the number, not the whole title.
        final label = WatchEntry.episodeNumber(title);
        final info = await source.episode(
          BasicAnime(label, 'https://a.com/01.mp4'),
        );
        title = info!.episodeName;
      }

      expect(title, '[01] 鬼灭之刃');
    });
  });

  group('GirigiriSource.genre', () {
    test('maps the English genre to the Chinese vod_class filter', () async {
      SharedPreferences.setMockInitialValues({});
      String? seenUrl;
      final source = GirigiriSource(
        client: _FakeClient((url) {
          seenUrl = url;
          return _search;
        }),
      );

      final results = await source.genre('Action');

      expect(results, hasLength(2));
      expect(seenUrl, isNotNull);
      expect(
        Uri.parse(seenUrl!).queryParameters['vod_class'],
        '动作',
      );
    });

    test('an unknown genre does not hit the network', () async {
      SharedPreferences.setMockInitialValues({});
      var calls = 0;
      final source = GirigiriSource(
        client: _FakeClient((url) {
          calls++;
          return _search;
        }),
      );

      final results = await source.genre('Not A Genre');

      expect(results, isEmpty);
      expect(calls, 0);
    });

    test('chinese genre tags from detail pages work directly', () async {
      SharedPreferences.setMockInitialValues({});
      String? seenUrl;
      final source = GirigiriSource(
        client: _FakeClient((url) {
          seenUrl = url;
          return _search;
        }),
      );

      final results = await source.genre('动作');

      expect(results, hasLength(2));
      expect(Uri.parse(seenUrl!).queryParameters['vod_class'], '动作');
    });
  });
}

/// Builds a giriGiri source whose http calls are answered by [handler].
GirigiriSource _stubbed(String? Function(String url) handler) {
  return GirigiriSource(
    client: _FakeClient(handler),
  );
}

class _FakeClient extends http.BaseClient {
  _FakeClient(this.handler);

  final String? Function(String url) handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = handler(request.url.toString());
    if (body == null) return http.StreamedResponse(const Stream.empty(), 404);
    return http.StreamedResponse(
      Stream.value(utf8.encode(body)),
      200,
      // Without this the bytes decode as latin1 and CJK names turn to mojibake.
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}
