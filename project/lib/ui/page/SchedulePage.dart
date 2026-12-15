import 'package:animego/core/model/AiringEntry.dart';
import 'package:animego/core/model/AnimeInfo.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/core/source/anilist/AniListService.dart';
import 'package:animego/ui/page/AnimeDetailPage.dart';
import 'package:animego/ui/page/SearchAnime.dart';
import 'package:animego/ui/widget/SourcePickerButton.dart';
import 'package:flutter/material.dart';

/// Weekly airing schedule, Monday through Sunday, opening on today.
///
/// Data comes from AniList's airing schedule and is grouped by the local
/// weekday. Tapping a show searches the active source for it and opens the
/// detail page, or falls back to search with the title filled in.
class SchedulePage extends StatefulWidget {
  const SchedulePage({
    Key? key,
    this.service,
  }) : super(key: key);

  /// Injectable for widget tests; defaults to the shared AniList client.
  final AniListService? service;

  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  static const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  List<List<AiringEntry>>? _days;
  bool _loading = true;
  bool _failed = false;
  int? _openingMediaId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final service = widget.service ?? AniListService.instance;
    final entries = await service.scheduleWeek();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _failed = entries.isEmpty;
      _days = AiringEntry.groupByWeekday(entries);
    });
  }

  int get _todayIndex => DateTime.now().weekday - 1;

  Future<void> _open(AiringEntry entry) async {
    if (_openingMediaId != null) return;
    setState(() => _openingMediaId = entry.mediaId);

    final source = SourceManager().active;
    AnimeInfo? hit;
    for (final title in entry.searchTitles) {
      try {
        final results = await source.search(title);
        if (results.isNotEmpty) {
          hit = results.first;
          break;
        }
      } catch (_) {
        // Try the next title spelling.
      }
    }

    if (!mounted) return;
    setState(() => _openingMediaId = null);

    if (hit != null) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => AnimeDetailPage(info: hit)),
      );
    } else {
      // Nothing matched automatically; let the user retry on the search page
      // with the title already filled in.
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => SearchAnime(initialQuery: entry.title),
        ),
      );
    }
  }

  String _timeOf(AiringEntry entry) {
    final at = entry.airsAt;
    final h = at.hour.toString().padLeft(2, '0');
    final m = at.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Schedule')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_failed || _days == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Schedule')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Could not load the schedule'),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    final days = _days!;
    return DefaultTabController(
      length: 7,
      initialIndex: _todayIndex,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Schedule'),
          actions: const [
            SourcePickerButton(),
            SizedBox(width: 8),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              for (var i = 0; i < 7; i++) Tab(text: _dayNames[i]),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            for (var i = 0; i < 7; i++) _buildDay(days[i]),
          ],
        ),
      ),
    );
  }

  Widget _buildDay(List<AiringEntry> entries) {
    if (entries.isEmpty) {
      return const Center(child: Text('Nothing airing this day'));
    }
    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (context, index) => _buildTile(entries[index]),
    );
  }

  Widget _buildTile(AiringEntry entry) {
    final opening = _openingMediaId == entry.mediaId;
    final episode = entry.episode;
    final subtitle = [
      _timeOf(entry),
      if (episode != null) 'Ep $episode',
    ].join(' · ');

    return ListTile(
      leading: SizedBox(
        width: 44,
        height: 60,
        child: entry.cover == null
            ? const _CoverPlaceholder()
            : Image.network(
                entry.cover!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const _CoverPlaceholder(),
              ),
      ),
      title: Text(
        entry.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(subtitle),
      trailing: opening
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.play_circle_outline),
      onTap: () => _open(entry),
    );
  }
}

class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Icon(Icons.image_not_supported_outlined),
    );
  }
}
