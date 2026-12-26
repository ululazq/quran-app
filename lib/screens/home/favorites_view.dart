import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/quran_repository.dart';
import '../../widgets/search_field.dart';
import '../../widgets/surah_card.dart';
import 'surah_list_view.dart';

class FavoritesView extends StatelessWidget {
  const FavoritesView({super.key});

  @override
  Widget build(BuildContext context) {
    final surahs = context.watch<QuranRepository>().favoriteSurahs;
    if (surahs.isEmpty) {
      return const EmptyMessage(
        icon: Icons.favorite_border_rounded,
        title: 'Belum ada surah favorit',
        message: 'Ketuk ikon hati di daftar surah atau di pemutar untuk menyimpannya di sini.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: surahs.length,
      itemBuilder:
          (context, index) => SurahCard(surah: surahs[index], onTap: () => playAndOpen(context, surahs[index])),
    );
  }
}
