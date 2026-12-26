import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/audio_player_service.dart';

class SleepTimerChips extends StatelessWidget {
  const SleepTimerChips({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<AudioPlayerService>();
    return Wrap(
      spacing: 8,
      children: [
        for (final minutes in const [0, 15, 30, 45, 60, 90])
          ChoiceChip(
            label: Text(minutes == 0 ? 'Mati' : '$minutes menit'),
            selected: player.sleepTimerMinutes == minutes,
            onSelected: (_) => player.setSleepTimer(minutes),
          ),
      ],
    );
  }
}
