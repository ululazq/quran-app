import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/surah_model.dart';
import '../../services/audio_player_service.dart';
import '../../services/quran_repository.dart';
import '../../utils/search.dart';
import '../../widgets/search_field.dart';
import '../../widgets/surah_card.dart';
import '../player/player_screen.dart';

void openPlayer(BuildContext context) {
  // Otherwise closing the player hands focus back to the search field and the
  // keyboard pops up.
  FocusManager.instance.primaryFocus?.unfocus();
  Navigator.push(context, PlayerScreen.route());
}

void playAndOpen(BuildContext context, Surah surah) {
  final player = context.read<AudioPlayerService>();
  // Reopening the surah that is already on must not restart it.
  if (player.currentSurah != surah) {
    player.play(surah);
  } else if (!player.isPlaying) {
    player.resume();
  }
  openPlayer(context);
}

class SurahListView extends StatefulWidget {
  const SurahListView({super.key});

  @override
  State<SurahListView> createState() => _SurahListViewState();
}

class _SurahListViewState extends State<SurahListView> with AutomaticKeepAliveClientMixin {
  static const _filters = ['Semua', 'Makkiyah', 'Madaniyah', "Juz 'Amma"];

  String _query = '';
  String _filter = _filters.first;

  @override
  bool get wantKeepAlive => true;

  bool _matchesFilter(Surah s) => switch (_filter) {
    'Makkiyah' => s.isMeccan,
    'Madaniyah' => !s.isMeccan,
    "Juz 'Amma" => s.number >= 78,
    _ => true,
  };

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final surahs =
        context
            .select<QuranRepository, List<Surah>>((r) => r.surahs)
            .where((s) => _matchesFilter(s) && surahMatches(s, _query))
            .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SearchField(
            hint: 'Cari surah, arti, atau nomor',
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        FilterChips(options: _filters, selected: _filter, onSelected: (value) => setState(() => _filter = value)),
        Expanded(
          child:
              surahs.isEmpty
                  ? const EmptyMessage(
                    icon: Icons.search_off_rounded,
                    title: 'Surah tidak ditemukan',
                    message: 'Coba nama lain, artinya, atau nomor surah.',
                  )
                  : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    itemCount: surahs.length,
                    itemBuilder:
                        (context, index) =>
                            SurahCard(surah: surahs[index], onTap: () => playAndOpen(context, surahs[index])),
                  ),
        ),
      ],
    );
  }
}
