import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/player/player_screen.dart';
import '../services/audio_player_service.dart';
import '../theme/app_theme.dart';
import 'player_controls.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<AudioPlayerService>();
    final surah = player.currentSurah;
    if (surah == null) return const SizedBox.shrink();

    final error = player.error;
    final backsound = player.backsound;
    final subtitle = error ?? [player.currentQari.name, if (backsound != null) backsound.name].join(' • ');
    // Below this width five 48dp buttons would leave no room for the title.
    final showModes = MediaQuery.sizeOf(context).width >= 480;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Material(
        color: AppTheme.bgCard,
        elevation: 4,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppTheme.divider),
        ),
        child: InkWell(
          onTap: () => Navigator.push(context, PlayerScreen.route()),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Progress(player: player),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            surah.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: error == null ? AppTheme.textSecondary : AppTheme.accentGoldLight,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (showModes) const ShuffleButton(),
                    const SkipButton(next: false, size: 26),
                    const PlayPauseButton(size: 40),
                    const SkipButton(next: true, size: 26),
                    if (showModes) const LoopButton(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  final AudioPlayerService player;

  const _Progress({required this.player});

  @override
  Widget build(BuildContext context) {
    final total = player.duration.inMilliseconds;
    return ExcludeSemantics(
      child: ValueListenableBuilder(
        valueListenable: player.position,
        builder:
            (context, position, _) => LinearProgressIndicator(
              value: total == 0 ? 0 : (position.inMilliseconds / total).clamp(0, 1).toDouble(),
              minHeight: 3,
              backgroundColor: AppTheme.bgElevated,
              color: AppTheme.primaryEmerald,
            ),
      ),
    );
  }
}
