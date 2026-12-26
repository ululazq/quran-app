import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/backsound_model.dart';
import '../../services/audio_player_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/sleep_timer_chips.dart';

Future<void> showMixerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppTheme.bgPrimary,
    builder: (_) => const _MixerSheet(),
  );
}

class _MixerSheet extends StatelessWidget {
  const _MixerSheet();

  @override
  Widget build(BuildContext context) {
    final player = context.watch<AudioPlayerService>();
    final titles = Theme.of(context).textTheme.titleLarge;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Volume', style: titles),
            _VolumeRow(
              icon: Icons.record_voice_over_rounded,
              label: 'Tilawah',
              value: player.quranVolume,
              color: AppTheme.primaryEmerald,
              onChanged: player.setQuranVolume,
            ),
            _VolumeRow(
              icon: Icons.spa_rounded,
              label: 'Suara alam',
              value: player.ambientVolume,
              color: AppTheme.accentGoldLight,
              onChanged: player.setAmbientVolume,
            ),
            const SizedBox(height: 16),
            Text('Suara alam', style: titles),
            const Text(
              'Terdengar selama tilawah diputar',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Mati'),
                  selected: player.backsound == null,
                  onSelected: (_) => player.stopBacksound(),
                ),
                for (final b in Backsound.presets)
                  ChoiceChip(
                    avatar: Icon(b.icon, size: 18, color: player.backsound == b ? Colors.black : AppTheme.textPrimary),
                    label: Text(b.name),
                    selected: player.backsound == b,
                    onSelected: (_) => player.toggleBacksound(b),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Sleep timer', style: titles),
            const SizedBox(height: 8),
            const SleepTimerChips(),
          ],
        ),
      ),
    );
  }
}

class _VolumeRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final double value;
  final Color color;
  final ValueChanged<double> onChanged;

  const _VolumeRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final percent = '${(value * 100).round()}%';
    return Row(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 12),
        SizedBox(width: 84, child: Text(label)),
        Expanded(
          child: Slider(
            value: value,
            activeColor: color,
            semanticFormatterCallback: (_) => '$label $percent',
            onChanged: onChanged,
          ),
        ),
        SizedBox(width: 48, child: Text(percent, textAlign: TextAlign.end)),
      ],
    );
  }
}
