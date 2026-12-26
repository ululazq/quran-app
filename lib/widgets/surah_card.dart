import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/surah_model.dart';
import '../services/audio_player_service.dart';
import '../services/quran_repository.dart';
import '../theme/app_theme.dart';

class SurahCard extends StatelessWidget {
  final Surah surah;
  final VoidCallback onTap;
  final bool showFavorite;

  const SurahCard({super.key, required this.surah, required this.onTap, this.showFavorite = true});

  @override
  Widget build(BuildContext context) {
    final isCurrent = context.select<AudioPlayerService, bool>((p) => p.currentSurah == surah);
    final isFavorite = context.select<QuranRepository, bool>((r) => r.isFavorite(surah.number));

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: isCurrent ? const Color(0xFF17302F) : AppTheme.bgCard,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: isCurrent ? AppTheme.primaryEmerald : AppTheme.divider),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 8, showFavorite ? 4 : 16, 8),
            child: Row(
              children: [
                Container(
                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isCurrent ? AppTheme.primaryEmerald : AppTheme.bgElevated,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  width: 44,
                  child:
                      isCurrent
                          ? const Icon(Icons.graphic_eq_rounded, color: Colors.black, semanticLabel: 'Sedang dipilih')
                          : Text(
                            '${surah.number}',
                            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
                            style: const TextStyle(color: AppTheme.accentGoldLight, fontWeight: FontWeight.bold),
                          ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        surah.name,
                        style: TextStyle(
                          color: isCurrent ? AppTheme.primaryEmeraldLight : AppTheme.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${surah.summary} • ${surah.revelationLabel}',
                        style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Decorative next to the Latin name, so it gives way to large text.
                if (MediaQuery.textScalerOf(context).scale(10) <= 13)
                  ExcludeSemantics(child: SurahNameArabic(surah.nameArabic, fontSize: 18)),
                if (showFavorite)
                  IconButton(
                    tooltip: isFavorite ? 'Hapus dari favorit' : 'Tambah ke favorit',
                    icon: Icon(
                      isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: isFavorite ? Colors.redAccent : AppTheme.textTertiary,
                    ),
                    onPressed: () => context.read<QuranRepository>().toggleFavorite(surah.number),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Surah title in the Quran font without its "سورة" prefix.
class SurahNameArabic extends StatelessWidget {
  final String name;
  final double fontSize;
  final List<Shadow>? shadows;

  const SurahNameArabic(this.name, {super.key, required this.fontSize, this.shadows});

  @override
  Widget build(BuildContext context) {
    final space = name.indexOf(' ');
    return Text(
      space < 0 ? name : name.substring(space + 1),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
      locale: const Locale('ar'),
      style: TextStyle(
        fontFamily: AppTheme.arabicFont,
        color: AppTheme.textPrimary,
        fontSize: fontSize,
        height: 1.9,
        shadows: shadows,
      ),
    );
  }
}
