import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/qari_model.dart';
import '../services/audio_player_service.dart';
import '../services/quran_repository.dart';
import '../theme/app_theme.dart';
import '../utils/search.dart';
import '../widgets/qari_card.dart';
import '../widgets/search_field.dart';

Future<void> showQariSheet(BuildContext context) {
  // Otherwise closing the sheet hands focus back to the search field below it.
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppTheme.bgPrimary,
    builder: (_) => const FractionallySizedBox(heightFactor: 0.9, child: _QariSheet()),
  );
}

class _QariSheet extends StatefulWidget {
  const _QariSheet();

  @override
  State<_QariSheet> createState() => _QariSheetState();
}

class _QariSheetState extends State<_QariSheet> {
  static const _filters = ['Semua', 'Populer', 'Hafs', 'Riwayat lain'];

  String _query = '';
  String _filter = _filters.first;

  bool _matches(Qari q) {
    final inFilter = switch (_filter) {
      'Populer' => Qari.popularIds.contains(q.id),
      'Hafs' => q.isHafs,
      'Riwayat lain' => !q.isHafs,
      _ => true,
    };
    if (!inFilter) return false;
    final query = normalizeForSearch(_query);
    return normalizeForSearch(q.name).contains(query) || normalizeForSearch(q.riwayah).contains(query);
  }

  void _pick(Qari qari) {
    Navigator.pop(context);
    context.read<AudioPlayerService>().selectQari(qari);
  }

  @override
  Widget build(BuildContext context) {
    final player = context.read<AudioPlayerService>();
    final all = context.select<QuranRepository, List<Qari>>((r) => r.qaris);
    final unfiltered = _query.isEmpty && _filter == _filters.first;
    final recent = [
      if (unfiltered)
        for (final id in player.recentQariIds) ...all.where((q) => q.id == id),
    ];
    final others = all.where((q) => _matches(q) && !recent.contains(q)).toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SearchField(hint: 'Cari qari atau riwayat', onChanged: (value) => setState(() => _query = value)),
          ),
          FilterChips(options: _filters, selected: _filter, onSelected: (value) => setState(() => _filter = value)),
          Expanded(
            child:
                recent.isEmpty && others.isEmpty
                    ? const EmptyMessage(
                      icon: Icons.search_off_rounded,
                      title: 'Qari tidak ditemukan',
                      message: 'Coba ejaan lain atau pilih filter Semua.',
                    )
                    : CustomScrollView(
                      // A new key returns to the top when the results change.
                      key: ValueKey((_query, _filter)),
                      slivers: [
                        if (recent.isNotEmpty) ...[
                          const _Heading('Terakhir dipakai'),
                          _grid(recent, player.currentQari),
                          const _Heading('Qari lainnya'),
                        ],
                        _grid(others, player.currentQari),
                      ],
                    ),
          ),
        ],
      ),
    );
  }

  Widget _grid(List<Qari> qaris, Qari active) {
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 220,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          mainAxisExtent: 88 + 64 * textScale,
        ),
        itemCount: qaris.length,
        itemBuilder:
            (context, index) => QariCard(
              qari: qaris[index],
              isSelected: qaris[index].id == active.id,
              onTap: () => _pick(qaris[index]),
            ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;

  const _Heading(this.text);

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      sliver: SliverToBoxAdapter(
        child: Semantics(
          header: true,
          child: Text(text, style: AppTheme.caption.copyWith(fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }
}
