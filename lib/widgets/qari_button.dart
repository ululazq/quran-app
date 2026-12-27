import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/qari_model.dart';
import '../screens/qari_sheet.dart';
import '../services/audio_player_service.dart';
import '../theme/app_theme.dart';

/// Shows on the home screen who will recite the surahs listed below it.
class QariBar extends StatelessWidget {
  const QariBar({super.key});

  @override
  Widget build(BuildContext context) {
    final qari = context.select<AudioPlayerService, Qari>((p) => p.currentQari);
    final compact = MediaQuery.sizeOf(context).height < 480;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Semantics(
        button: true,
        child: Material(
          color: AppTheme.bgSurface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppTheme.divider),
          ),
          child: InkWell(
            onTap: () => showQariSheet(context),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: compact ? 4 : 12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: Row(
                  children: [
                    const Icon(Icons.record_voice_over_rounded, color: AppTheme.primaryEmerald),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            qari.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'Qari • ${qari.riwayah} • ${qari.style}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.caption,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      'Ganti',
                      style: TextStyle(color: AppTheme.primaryEmeraldLight, fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The reciter's name in the player; tapping it changes the reciter. The dark
/// backing keeps it readable over bright scenery.
class QariButton extends StatelessWidget {
  const QariButton({super.key});

  @override
  Widget build(BuildContext context) {
    final name = context.select<AudioPlayerService, String>((p) => p.currentQari.name);
    return Semantics(
      onTapHint: 'mengganti qari',
      child: TextButton(
        style: TextButton.styleFrom(
          backgroundColor: const Color(0xA60D0E15),
          foregroundColor: AppTheme.primaryEmeraldLight,
          minimumSize: const Size(48, 32),
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          shape: const StadiumBorder(),
          tapTargetSize: MaterialTapTargetSize.padded,
          visualDensity: VisualDensity.standard,
        ),
        onPressed: () => showQariSheet(context),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
            const Icon(Icons.arrow_drop_down_rounded, size: 24),
          ],
        ),
      ),
    );
  }
}
