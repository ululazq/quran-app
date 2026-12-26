import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart' show LoopMode;
import 'package:provider/provider.dart';

import '../services/audio_player_service.dart';
import '../theme/app_theme.dart';

class PlayPauseButton extends StatelessWidget {
  final double size;

  const PlayPauseButton({super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    final (isPlaying, isBuffering) = context.select<AudioPlayerService, (bool, bool)>(
      (p) => (p.isPlaying, p.isBuffering),
    );
    return Stack(
      alignment: Alignment.center,
      children: [
        IconButton(
          tooltip: isPlaying ? 'Jeda' : 'Putar',
          padding: EdgeInsets.zero,
          constraints: BoxConstraints(minWidth: size < 48 ? 48 : size, minHeight: size < 48 ? 48 : size),
          iconSize: size,
          color: AppTheme.primaryEmerald,
          icon: Icon(isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_filled_rounded),
          onPressed: context.read<AudioPlayerService>().togglePlay,
        ),
        if (isBuffering)
          IgnorePointer(
            child: SizedBox.square(
              dimension: size,
              child: const CircularProgressIndicator(
                strokeWidth: 3,
                color: AppTheme.accentGoldLight,
                semanticsLabel: 'Memuat audio',
              ),
            ),
          ),
      ],
    );
  }
}

class SkipButton extends StatelessWidget {
  final bool next;
  final double size;

  const SkipButton({super.key, required this.next, required this.size});

  @override
  Widget build(BuildContext context) {
    final player = context.read<AudioPlayerService>();
    return IconButton(
      tooltip: next ? 'Surah berikutnya' : 'Surah sebelumnya',
      iconSize: size,
      color: AppTheme.textPrimary,
      icon: Icon(next ? Icons.skip_next_rounded : Icons.skip_previous_rounded),
      onPressed: next ? player.playNext : player.playPrevious,
    );
  }
}

class ShuffleButton extends StatelessWidget {
  const ShuffleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final on = context.select<AudioPlayerService, bool>((p) => p.isShuffle);
    return IconButton(
      tooltip: on ? 'Acak: aktif' : 'Acak: mati',
      color: on ? AppTheme.primaryEmerald : AppTheme.textSecondary,
      icon: Icon(on ? Icons.shuffle_on_rounded : Icons.shuffle_rounded),
      onPressed: context.read<AudioPlayerService>().toggleShuffle,
    );
  }
}

class LoopButton extends StatelessWidget {
  const LoopButton({super.key});

  @override
  Widget build(BuildContext context) {
    final mode = context.select<AudioPlayerService, LoopMode>((p) => p.loopMode);
    final (icon, label) = switch (mode) {
      LoopMode.all => (Icons.repeat_on_rounded, 'Ulangi semua surah'),
      LoopMode.one => (Icons.repeat_one_on_rounded, 'Ulangi surah ini'),
      LoopMode.off => (Icons.repeat_rounded, 'Ulangi: mati'),
    };
    return IconButton(
      tooltip: label,
      color: mode == LoopMode.off ? AppTheme.textSecondary : AppTheme.primaryEmerald,
      icon: Icon(icon),
      onPressed: context.read<AudioPlayerService>().cycleLoopMode,
    );
  }
}
