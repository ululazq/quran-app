import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/ayah_model.dart';
import '../../models/surah_model.dart';
import '../../theme/app_theme.dart';

/// Shows only the ayah being recited, with its translation. Tapping it opens
/// the full text.
class LiveAyah extends StatelessWidget {
  final Surah surah;
  final String qari;
  final SurahText text;
  final List<VerseTiming> timings;
  final ValueListenable<int?> activeAyah;
  final ValueListenable<Duration> position;
  final VoidCallback onOpenReader;

  const LiveAyah({
    super.key,
    required this.surah,
    required this.qari,
    required this.text,
    required this.timings,
    required this.activeAyah,
    required this.position,
    required this.onOpenReader,
  });

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 480;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: compact ? 0 : 8),
      child: ValueListenableBuilder(
        valueListenable: activeAyah,
        builder: (context, number, _) {
          final ayah = number == null ? null : text.ayahs[number - 1];
          final where = ayah == null ? '${surah.verses} ayat' : 'Ayat ${ayah.number} dari ${surah.verses}';
          return Column(
            children: [
              if (compact)
                Text('${surah.name} • $where', maxLines: 1, overflow: TextOverflow.ellipsis, style: _whereStyle)
              else ...[
                Text(
                  surah.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, shadows: _shadows),
                ),
                Text(
                  qari,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppTheme.primaryEmeraldLight, fontSize: 14, shadows: _shadows),
                ),
                const SizedBox(height: 4),
                Text(where, style: _whereStyle),
              ],
              SizedBox(height: compact ? 4 : 8),
              Expanded(
                child: Center(
                  child: AnimatedSwitcher(
                    duration:
                        MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 300),
                    // One after the other: two overlapping Arabic texts are unreadable.
                    switchInCurve: const Interval(0.5, 1),
                    switchOutCurve: const Interval(0.5, 1),
                    child: _AyahPanel(
                      key: ValueKey(number),
                      arabic: ayah?.arabic ?? text.basmalah ?? text.ayahs.first.arabic,
                      translation: ayah?.translation ?? (text.basmalah == null ? text.ayahs.first.translation : null),
                      timing: number == null ? null : timings.firstWhere((t) => t.ayah == number),
                      position: position,
                      onTap: onOpenReader,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

const _shadows = [Shadow(color: Colors.black87, blurRadius: 12, offset: Offset(0, 2))];
const _whereStyle = TextStyle(
  color: AppTheme.accentGoldLight,
  fontSize: 13,
  fontWeight: FontWeight.bold,
  shadows: _shadows,
);

class _AyahPanel extends StatefulWidget {
  final String arabic;
  final String? translation;
  final VerseTiming? timing;
  final ValueListenable<Duration> position;
  final VoidCallback onTap;

  const _AyahPanel({
    super.key,
    required this.arabic,
    required this.translation,
    required this.timing,
    required this.position,
    required this.onTap,
  });

  @override
  State<_AyahPanel> createState() => _AyahPanelState();
}

class _AyahPanelState extends State<_AyahPanel> {
  final _scroll = ScrollController();
  final _arabicKey = GlobalKey();

  /// The user is reading at their own pace; resumes with the next ayah.
  bool _manual = false;

  @override
  void initState() {
    super.initState();
    widget.position.addListener(_followRecitation);
  }

  @override
  void dispose() {
    widget.position.removeListener(_followRecitation);
    _scroll.dispose();
    super.dispose();
  }

  /// Long ayahs do not fit, so the Arabic text moves up as it is recited.
  void _followRecitation() {
    final timing = widget.timing;
    if (_manual || timing == null || !_scroll.hasClients) return;
    final view = _scroll.position;
    final arabicHeight = _arabicKey.currentContext?.size?.height ?? 0;
    if (view.maxScrollExtent <= 0 || timing.endMs <= timing.startMs) return;
    final elapsed = widget.position.value.inMilliseconds - timing.startMs;
    // The switcher keeps the previous ayah alive while it fades out.
    if (elapsed < 0 || elapsed > timing.endMs - timing.startMs) return;
    final reading = arabicHeight * elapsed / (timing.endMs - timing.startMs);
    final target = (reading - view.viewportDimension * 0.4).clamp(0.0, view.maxScrollExtent);
    if ((target - view.pixels).abs() < 8) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(target);
    } else {
      _scroll.animateTo(target, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final translation = widget.translation;
    return Material(
      color: const Color(0xA60D0E15),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        onTapHint: 'membuka teks lengkap',
        child: InkWell(
          onTap: widget.onTap,
          child: NotificationListener<ScrollStartNotification>(
            onNotification: (n) {
              if (n.dragDetails != null) _manual = true;
              return false;
            },
            child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.arabic,
                    key: _arabicKey,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    locale: const Locale('ar'),
                    style: const TextStyle(
                      fontFamily: AppTheme.arabicFont,
                      color: AppTheme.textPrimary,
                      fontSize: 28,
                      height: 2.1,
                    ),
                  ),
                  if (translation != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      translation,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 15, height: 1.5),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
