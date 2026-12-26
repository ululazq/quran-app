import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/qari_model.dart';
import '../../services/audio_player_service.dart';
import '../../services/quran_repository.dart';
import '../../utils/search.dart';
import '../../widgets/qari_card.dart';
import '../../widgets/search_field.dart';

class QariListView extends StatefulWidget {
  const QariListView({super.key});

  @override
  State<QariListView> createState() => _QariListViewState();
}

class _QariListViewState extends State<QariListView> with AutomaticKeepAliveClientMixin {
  static const _filters = ['Semua', 'Populer', 'Hafs', 'Riwayat lain'];

  String _query = '';
  String _filter = _filters.first;

  @override
  bool get wantKeepAlive => true;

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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final active = context.select<AudioPlayerService, Qari>((p) => p.currentQari);
    final qaris = context.select<QuranRepository, List<Qari>>((r) => r.qaris).where(_matches).toList();
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SearchField(hint: 'Cari qari atau riwayat', onChanged: (value) => setState(() => _query = value)),
        ),
        FilterChips(options: _filters, selected: _filter, onSelected: (value) => setState(() => _filter = value)),
        Expanded(
          child:
              qaris.isEmpty
                  ? const EmptyMessage(
                    icon: Icons.search_off_rounded,
                    title: 'Qari tidak ditemukan',
                    message: 'Coba ejaan lain atau pilih filter Semua.',
                  )
                  : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 220,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      mainAxisExtent: 88 + 64 * textScale,
                    ),
                    itemCount: qaris.length,
                    itemBuilder: (context, index) {
                      final qari = qaris[index];
                      return QariCard(
                        qari: qari,
                        isSelected: qari.id == active.id,
                        onTap: () {
                          context.read<AudioPlayerService>().selectQari(qari);
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              SnackBar(content: Text('Qari: ${qari.name}'), duration: const Duration(seconds: 2)),
                            );
                        },
                      );
                    },
                  ),
        ),
      ],
    );
  }
}
