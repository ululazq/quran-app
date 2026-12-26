import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../models/ayah_model.dart';
import '../../models/qari_model.dart';
import '../../models/surah_model.dart';
import '../../services/audio_player_service.dart';
import '../../theme/app_theme.dart';

class AyahReader extends StatefulWidget {
  final Surah surah;
  final SurahText? text;
  final List<VerseTiming> timings;
  final ValueListenable<int?> activeAyah;

  const AyahReader({
    super.key,
    required this.surah,
    required this.text,
    required this.timings,
    required this.activeAyah,
  });

  @override
  State<AyahReader> createState() => _AyahReaderState();
}

class _AyahReaderState extends State<AyahReader> {
  final _scroll = ItemScrollController();

  /// Turned off when the user scrolls away, back on via the "Ikuti" button.
  bool _follow = true;

  @override
  void initState() {
    super.initState();
    widget.activeAyah.addListener(_scrollToActive);
  }

  @override
  void dispose() {
    widget.activeAyah.removeListener(_scrollToActive);
    super.dispose();
  }

  void _scrollToActive() {
    final ayah = widget.activeAyah.value;
    if (!_follow || ayah == null || !_scroll.isAttached) return;
    // Item 0 is the header, so ayah n is item n.
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(index: ayah, alignment: 0.15);
    } else {
      _scroll.scrollTo(
        index: ayah,
        alignment: 0.15,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _seekTo(int ayah) {
    for (final t in widget.timings) {
      if (t.ayah != ayah) continue;
      setState(() => _follow = true);
      final player = context.read<AudioPlayerService>();
      player.seek(Duration(milliseconds: t.startMs));
      if (!player.isPlaying) player.resume();
      return;
    }
  }

  void _copy(Ayah ayah) {
    Clipboard.setData(
      ClipboardData(text: '${ayah.arabic}\n\n"${ayah.translation}"\n(QS. ${widget.surah.name}: ${ayah.number})'),
    );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Ayat ${ayah.number} disalin'), duration: const Duration(seconds: 1)));
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.text;
    if (text == null) return const Center(child: CircularProgressIndicator());
    final canSync = widget.timings.isNotEmpty;

    return DecoratedBox(
      decoration: const BoxDecoration(color: Color(0xB80D0E15)),
      child: Stack(
        children: [
          NotificationListener<ScrollStartNotification>(
            onNotification: (n) {
              if (n.dragDetails != null && _follow && canSync) setState(() => _follow = false);
              return false;
            },
            child: ValueListenableBuilder(
              valueListenable: widget.activeAyah,
              builder:
                  (context, active, _) => ScrollablePositionedList.builder(
                    itemScrollController: _scroll,
                    initialScrollIndex: active ?? 0,
                    initialAlignment: active == null ? 0 : 0.15,
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 72),
                    itemCount: text.ayahs.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) return _Header(surah: widget.surah, basmalah: text.basmalah, canSync: canSync);
                      final ayah = text.ayahs[index - 1];
                      return _AyahTile(
                        ayah: ayah,
                        isActive: ayah.number == active,
                        onTap: canSync ? () => _seekTo(ayah.number) : null,
                        onCopy: () => _copy(ayah),
                      );
                    },
                  ),
            ),
          ),
          if (canSync && !_follow)
            Positioned(
              bottom: 12,
              left: 0,
              right: 0,
              child: Center(
                child: FilledButton.icon(
                  icon: const Icon(Icons.my_location_rounded, size: 18),
                  label: const Text('Ikuti bacaan'),
                  onPressed: () {
                    setState(() => _follow = true);
                    _scrollToActive();
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final Surah surah;
  final String? basmalah;
  final bool canSync;

  const _Header({required this.surah, required this.basmalah, required this.canSync});

  @override
  Widget build(BuildContext context) {
    final qari = context.select<AudioPlayerService, Qari>((p) => p.currentQari);
    final note =
        !qari.isHafs
            ? 'Teks ini riwayat Hafs, sedangkan qari membaca riwayat ${qari.riwayah}. '
                'Bacaan dan nomor ayat bisa berbeda, jadi penanda ayat dimatikan.'
            : canSync
            ? null
            : 'Penanda ayat otomatis belum tersedia. Teks tetap bisa dibaca.';
    return Column(
      children: [
        Text(
          '${surah.name} • ${surah.verses} ayat',
          style: const TextStyle(color: AppTheme.accentGoldLight, fontWeight: FontWeight.bold),
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              note,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13, height: 1.4),
            ),
          ),
        if (basmalah != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              basmalah!,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.center,
              locale: const Locale('ar'),
              style: const TextStyle(fontFamily: AppTheme.arabicFont, fontSize: 24, height: 2),
            ),
          ),
      ],
    );
  }
}

class _AyahTile extends StatelessWidget {
  final Ayah ayah;
  final bool isActive;
  final VoidCallback? onTap;
  final VoidCallback onCopy;

  const _AyahTile({required this.ayah, required this.isActive, required this.onTap, required this.onCopy});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isActive ? const Color(0x2610B981) : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isActive ? AppTheme.accentGoldLight : AppTheme.bgElevated,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${ayah.number}',
                      semanticsLabel: 'Ayat ${ayah.number}',
                      style: TextStyle(
                        color: isActive ? Colors.black : AppTheme.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Salin ayat ${ayah.number}',
                    icon: const Icon(Icons.copy_rounded, size: 18, color: AppTheme.textSecondary),
                    onPressed: onCopy,
                  ),
                ],
              ),
              Text(
                ayah.arabic,
                textAlign: TextAlign.right,
                textDirection: TextDirection.rtl,
                locale: const Locale('ar'),
                style: TextStyle(
                  fontFamily: AppTheme.arabicFont,
                  color: isActive ? AppTheme.accentGoldLight : AppTheme.textPrimary,
                  fontSize: 26,
                  height: 2.1,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                ayah.translation,
                style: TextStyle(
                  color: isActive ? AppTheme.textPrimary : const Color(0xFFCBD5E1),
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
