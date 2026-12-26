import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../services/audio_player_service.dart';
import '../../services/quran_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/search.dart';
import '../../widgets/search_field.dart';
import '../../widgets/surah_card.dart';

Future<void> showPlaylistSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppTheme.bgPrimary,
    builder: (_) => const FractionallySizedBox(heightFactor: 0.9, child: _PlaylistSheet()),
  );
}

class _PlaylistSheet extends StatefulWidget {
  const _PlaylistSheet();

  @override
  State<_PlaylistSheet> createState() => _PlaylistSheetState();
}

class _PlaylistSheetState extends State<_PlaylistSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final player = context.read<AudioPlayerService>();
    final all = context.read<QuranRepository>().surahs;
    final surahs = all.where((s) => surahMatches(s, _query)).toList();
    final current = player.currentSurah;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SearchField(
              hint: 'Cari surah, arti, atau nomor',
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          Expanded(
            child:
                surahs.isEmpty
                    ? const EmptyMessage(
                      icon: Icons.search_off_rounded,
                      title: 'Surah tidak ditemukan',
                      message: 'Coba nama lain, artinya, atau nomor surah.',
                    )
                    : ScrollablePositionedList.builder(
                      // A new key resets the offset when switching between search and full list.
                      key: ValueKey(_query.isEmpty),
                      initialScrollIndex: _query.isEmpty && current != null ? current.number - 1 : 0,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: surahs.length,
                      itemBuilder:
                          (context, index) => SurahCard(
                            surah: surahs[index],
                            showFavorite: false,
                            onTap: () {
                              Navigator.pop(context);
                              player.play(surahs[index]);
                            },
                          ),
                    ),
          ),
        ],
      ),
    );
  }
}
