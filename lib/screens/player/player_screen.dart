import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/ayah_model.dart';
import '../../models/surah_model.dart';
import '../../services/audio_player_service.dart';
import '../../services/quran_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ambient_background.dart';
import '../../widgets/player_controls.dart';
import '../../widgets/qari_button.dart';
import '../../widgets/surah_card.dart';
import 'ayah_reader.dart';
import 'live_ayah.dart';
import 'mixer_sheet.dart';
import 'playlist_sheet.dart';

const _shadows = [Shadow(color: Colors.black87, blurRadius: 12, offset: Offset(0, 2))];

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  static Route<void> route() => PageRouteBuilder(
    pageBuilder: (_, __, ___) => const PlayerScreen(),
    transitionDuration: const Duration(milliseconds: 350),
    reverseTransitionDuration: const Duration(milliseconds: 250),
    transitionsBuilder:
        (_, animation, __, child) => SlideTransition(
          position: Tween(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)),
          child: child,
        ),
  );

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late final AudioPlayerService _player = context.read<AudioPlayerService>();
  late final QuranRepository _repository = context.read<QuranRepository>();

  /// Pages repeat without end in both directions, like the skip buttons.
  late final PageController _pages = PageController(initialPage: _targetPage);

  /// Where [_pages] is or is animating to. Animations stand still while the
  /// screen is off, so the current offset can be outdated.
  late int _targetPage = _surahCount * 1000 + _orderPosition;
  final _activeAyah = ValueNotifier<int?>(null);

  bool _showReader = false;
  bool _dragging = false;
  (int, int)? _loadedKey;
  SurahText? _text;
  List<VerseTiming> _timings = const [];

  late bool _shuffled = _player.isShuffle;

  int get _surahCount => _repository.surahs.length;
  int get _orderPosition => _player.playOrder.indexOf((_player.currentSurah?.number ?? 1) - 1);
  Surah _surahAt(int page) => _repository.surahs[_player.playOrder[page % _surahCount]];

  @override
  void initState() {
    super.initState();
    _player.addListener(_onPlayerChanged);
    _player.position.addListener(_updateActiveAyah);
    _loadContent();
  }

  @override
  void dispose() {
    _player.removeListener(_onPlayerChanged);
    _player.position.removeListener(_updateActiveAyah);
    _pages.dispose();
    _activeAyah.dispose();
    super.dispose();
  }

  void _onPlayerChanged() {
    _loadContent();
    final reordered = _shuffled != _player.isShuffle;
    _shuffled = _player.isShuffle;
    if (_dragging || !_pages.hasClients) return;
    var step = (_orderPosition - _targetPage) % _surahCount;
    if (step > _surahCount ~/ 2) step -= _surahCount;
    if (step == 0) return;
    _targetPage += step;
    if (step.abs() == 1 && !reordered && !MediaQuery.disableAnimationsOf(context)) {
      _pages.animateToPage(_targetPage, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
    } else {
      _pages.jumpToPage(_targetPage);
    }
  }

  Future<void> _loadContent() async {
    final surah = _player.currentSurah;
    if (surah == null) return;
    final qari = _player.currentQari;
    final key = (surah.number, qari.moshafId);
    if (key == _loadedKey) return;
    final surahChanged = _loadedKey?.$1 != surah.number;
    _loadedKey = key;

    // Never leave the previous surah's text under the new surah's name.
    _timings = const [];
    if (surahChanged) _text = null;
    _activeAyah.value = null;
    if (mounted && surahChanged) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? setState(() {}) : null);

    final text = await _repository.loadText(surah.number);
    if (!mounted || key != _loadedKey) return;
    setState(() => _text = text);

    final timings = await _repository.loadTimings(surah, qari);
    if (!mounted || key != _loadedKey) return;
    setState(() => _timings = timings);
    _updateActiveAyah();
  }

  void _updateActiveAyah() {
    if (_timings.isEmpty) return;
    _activeAyah.value = activeAyahAt(_timings, _player.position.value.inMilliseconds);
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification && notification.dragDetails != null) {
      _dragging = true;
    } else if (notification is ScrollEndNotification && _dragging) {
      _dragging = false;
      _targetPage = _pages.page!.round();
      final surah = _surahAt(_targetPage);
      if (surah != _player.currentSurah) {
        HapticFeedback.lightImpact();
        _player.play(surah);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<AudioPlayerService>();
    final surah = player.currentSurah;
    if (surah == null) return const Scaffold(body: SizedBox.shrink());
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    // In phone landscape the ayahs need the room more than the favorite button.
    final showBottomRow = !_showReader || MediaQuery.sizeOf(context).height >= 480;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          AmbientBackground(
            backsoundId: player.backsound?.id,
            isPlaying: player.isPlaying,
            showVideo: player.videoBackground && !reduceMotion,
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  children: [
                    _buildAppBar(),
                    if (player.error != null) _ErrorBanner(message: player.error!, onRetry: player.resume),
                    Expanded(child: _buildCanvas(surah, reduceMotion)),
                    const _SeekBar(),
                    const _Controls(),
                    if (showBottomRow) _BottomRow(surah: surah),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCanvas(Surah surah, bool reduceMotion) {
    final duration = reduceMotion ? Duration.zero : const Duration(milliseconds: 300);
    return Stack(
      fit: StackFit.expand,
      children: [
        // Stays mounted so the page position survives opening the reader.
        IgnorePointer(
          ignoring: _showReader,
          child: ExcludeSemantics(
            excluding: _showReader,
            child: AnimatedOpacity(
              opacity: _showReader ? 0 : 1,
              duration: duration,
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: PageView.builder(controller: _pages, itemBuilder: (context, page) => _buildPage(_surahAt(page))),
              ),
            ),
          ),
        ),
        AnimatedSwitcher(
          duration: duration,
          child:
              _showReader
                  ? AyahReader(
                    key: ValueKey(surah.number),
                    surah: surah,
                    text: _text,
                    timings: _timings,
                    activeAyah: _activeAyah,
                  )
                  : const SizedBox.shrink(),
        ),
      ],
    );
  }

  /// The recited ayah when it is known, otherwise the surah title.
  Widget _buildPage(Surah surah) {
    final text = _text;
    if (surah != _player.currentSurah || text == null || _timings.isEmpty) return _SurahPage(surah: surah);
    return LiveAyah(
      surah: surah,
      text: text,
      timings: _timings,
      activeAyah: _activeAyah,
      position: _player.position,
      onOpenReader: () => setState(() => _showReader = true),
    );
  }

  Widget _buildAppBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Tutup pemutar',
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32, shadows: _shadows),
            onPressed: () => Navigator.pop(context),
          ),
          const Spacer(),
          IconButton(
            tooltip: _showReader ? 'Tutup teks ayat' : 'Buka teks ayat',
            color: _showReader ? AppTheme.primaryEmeraldLight : AppTheme.textPrimary,
            icon: const Icon(Icons.menu_book_rounded, shadows: _shadows),
            onPressed: () => setState(() => _showReader = !_showReader),
          ),
          IconButton(
            tooltip: 'Daftar surah',
            icon: const Icon(Icons.queue_music_rounded, shadows: _shadows),
            onPressed: () => showPlaylistSheet(context),
          ),
          IconButton(
            tooltip: 'Volume dan suara alam',
            icon: const Icon(Icons.tune_rounded, shadows: _shadows),
            onPressed: () => showMixerSheet(context),
          ),
        ],
      ),
    );
  }
}

class _SurahPage extends StatelessWidget {
  final Surah surah;

  const _SurahPage({required this.surah});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).height < 480) return _buildCompact();
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SurahNameArabic(surah.nameArabic, fontSize: 52, shadows: _shadows),
            const SizedBox(height: 8),
            Text(
              surah.name,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, shadows: _shadows),
            ),
            const SizedBox(height: 4),
            Text(surah.summary, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, shadows: _shadows)),
            const SizedBox(height: 4),
            const QariButton(),
          ],
        ),
      ),
    );
  }

  /// Side by side, because phone landscape leaves about 100dp of height.
  Widget _buildCompact() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(child: SurahNameArabic(surah.nameArabic, fontSize: 36, shadows: _shadows)),
            const SizedBox(width: 24),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    surah.name,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, shadows: _shadows),
                  ),
                  Text(surah.summary, style: const TextStyle(fontSize: 14, shadows: _shadows)),
                  const QariButton(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorBanner({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
        decoration: BoxDecoration(
          color: AppTheme.bgCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.accentGold),
        ),
        child: Row(
          children: [
            Expanded(child: Text(message, style: const TextStyle(fontSize: 13))),
            TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}

class _SeekBar extends StatefulWidget {
  const _SeekBar();

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  double? _dragValue;

  static String _format(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final tail = '${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
    return d.inHours > 0 ? '${d.inHours}:$tail' : tail;
  }

  @override
  Widget build(BuildContext context) {
    final player = context.read<AudioPlayerService>();
    final duration = context.select<AudioPlayerService, Duration>((p) => p.duration);
    final max = duration.inMilliseconds.toDouble();

    return ValueListenableBuilder(
      valueListenable: player.position,
      builder: (context, position, _) {
        final value = (_dragValue ?? position.inMilliseconds.toDouble()).clamp(0.0, max > 0 ? max : 0.0).toDouble();
        final shown = max > 0 ? Duration(milliseconds: value.round()) : position;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              Slider(
                value: value,
                max: max > 0 ? max : 1,
                semanticFormatterCallback: (v) => _format(Duration(milliseconds: v.round())),
                // Never null: disabling a Slider behind a bottom sheet corrupts the
                // semantics tree in Flutter 3.47.
                onChanged: (v) {
                  if (max > 0) setState(() => _dragValue = v);
                },
                // Seeking only on release avoids a network request per pixel.
                onChangeEnd: (v) {
                  _dragValue = null;
                  if (max > 0) player.seek(Duration(milliseconds: v.round()));
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_format(shown), style: const TextStyle(fontSize: 13, shadows: _shadows)),
                    Text(
                      max > 0 ? _format(duration) : '--:--',
                      style: const TextStyle(fontSize: 13, shadows: _shadows),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          ShuffleButton(),
          SkipButton(next: false, size: 36),
          PlayPauseButton(size: 68),
          SkipButton(next: true, size: 36),
          LoopButton(),
        ],
      ),
    );
  }
}

class _BottomRow extends StatelessWidget {
  final Surah surah;

  const _BottomRow({required this.surah});

  @override
  Widget build(BuildContext context) {
    final isFavorite = context.select<QuranRepository, bool>((r) => r.isFavorite(surah.number));
    final minutesLeft = context.select<AudioPlayerService, int>((p) => p.sleepMinutesLeft);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: AppTheme.textPrimary),
            icon: Icon(
              isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: isFavorite ? Colors.redAccent : AppTheme.textPrimary,
            ),
            label: Text(isFavorite ? 'Favorit' : 'Tambah favorit'),
            onPressed: () => context.read<QuranRepository>().toggleFavorite(surah.number),
          ),
          if (minutesLeft > 0)
            TextButton.icon(
              icon: const Icon(Icons.timer_rounded),
              label: Text('$minutesLeft menit lagi'),
              onPressed: () => showMixerSheet(context),
            ),
        ],
      ),
    );
  }
}
