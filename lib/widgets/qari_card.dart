import 'package:flutter/material.dart';

import '../models/qari_model.dart';
import '../theme/app_theme.dart';

class QariCard extends StatelessWidget {
  final Qari qari;
  final bool isSelected;
  final VoidCallback onTap;

  const QariCard({super.key, required this.qari, required this.isSelected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected ? const Color(0xFF17302F) : AppTheme.bgCard,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: isSelected ? AppTheme.primaryEmerald : AppTheme.divider),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: isSelected ? AppTheme.primaryEmerald : AppTheme.bgElevated,
                  child: Icon(
                    isSelected ? Icons.check_rounded : Icons.record_voice_over_rounded,
                    color: isSelected ? Colors.black : AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: Text(
                    qari.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isSelected ? AppTheme.primaryEmeraldLight : AppTheme.textPrimary,
                      fontSize: 14,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${qari.riwayah} • ${qari.style}',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: qari.isHafs ? AppTheme.textSecondary : AppTheme.accentGoldLight,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
