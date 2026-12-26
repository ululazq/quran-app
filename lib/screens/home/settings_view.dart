import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app_info.dart';
import '../../services/audio_player_service.dart';
import '../../services/quran_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/sleep_timer_chips.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  static const _contact = '085645567856';

  void _toast(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 2)));
  }

  Future<void> _clearCache(BuildContext context) async {
    final freed = await context.read<QuranRepository>().clearCache();
    PaintingBinding.instance.imageCache.clear();
    if (!context.mounted) return;
    _toast(context, freed == 0 ? 'Cache sudah kosong' : '${(freed / 1024).ceil()} KB cache dihapus');
  }

  void _showSleepTimer(BuildContext context) {
    showDialog<void>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Sleep timer', style: TextStyle(fontSize: 18)),
            content: const SleepTimerChips(),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Selesai'))],
          ),
    );
  }

  void _showAbout(BuildContext context) {
    showDialog<void>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Tentang Quranizer', style: TextStyle(fontSize: 18)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Pemutar murattal Al-Quran dengan teks Arab, terjemahan Indonesia, dan suara alam. '
                    'Teks dan terjemahan dapat dibaca tanpa internet; audio diputar secara online.',
                    style: TextStyle(color: AppTheme.textSecondary, height: 1.5),
                  ),
                  const SizedBox(height: 16),
                  const Text('Sumber data', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  const Text(
                    'Teks Al-Quran: Tanzil Project (tanzil.net), riwayat Hafs, melalui AlQuran.cloud\n'
                    'Terjemahan: Kementerian Agama RI, melalui AlQuran.cloud\n'
                    'Nama dan arti surah: equran.id\n'
                    'Audio dan waktu ayat: MP3Quran.net\n'
                    'Suara sungai, air terjun, tenda, dan katak: BigSoundBank (CC0)\n'
                    'Video suasana baru: Mixkit (Stock Video Free License)\n'
                    'Font: Amiri Quran (SIL OFL 1.1)',
                    style: TextStyle(color: AppTheme.textSecondary, fontSize: 13, height: 1.6),
                  ),
                  const SizedBox(height: 16),
                  const Text('Dibuat oleh ululazq', style: TextStyle(fontWeight: FontWeight.bold)),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Kritik, saran, dan GoPay'),
                    subtitle: const Text(_contact, style: TextStyle(color: AppTheme.textSecondary)),
                    trailing: const Icon(Icons.copy_rounded, size: 20),
                    onTap: () {
                      Clipboard.setData(const ClipboardData(text: _contact));
                      Navigator.pop(dialogContext);
                      _toast(context, 'Nomor disalin');
                    },
                  ),
                  const Text(
                    'Versi $appVersion (build $appBuild)',
                    style: TextStyle(color: AppTheme.textTertiary, fontSize: 13),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed:
                    () => showLicensePage(
                      context: dialogContext,
                      applicationName: 'Quranizer',
                      applicationVersion: appVersion,
                    ),
                child: const Text('Lisensi'),
              ),
              TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Tutup')),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<AudioPlayerService>();
    final minutesLeft = player.sleepMinutesLeft;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const _SectionTitle('Pemutaran'),
        _Tile(
          child: SwitchListTile(
            secondary: const Icon(Icons.headset_rounded, color: AppTheme.primaryEmerald),
            title: const Text('Putar di latar belakang'),
            subtitle: const Text('Audio tetap berjalan saat layar mati atau membuka aplikasi lain'),
            value: player.backgroundPlay,
            onChanged: player.setBackgroundPlay,
          ),
        ),
        _Tile(
          child: ListTile(
            leading: const Icon(Icons.timer_outlined, color: AppTheme.primaryEmerald),
            title: const Text('Sleep timer'),
            subtitle: Text(minutesLeft > 0 ? 'Berhenti dalam $minutesLeft menit' : 'Tidak aktif'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _showSleepTimer(context),
          ),
        ),
        const _SectionTitle('Tampilan'),
        _Tile(
          child: SwitchListTile(
            secondary: const Icon(Icons.movie_filter_rounded, color: AppTheme.primaryEmerald),
            title: const Text('Video latar pemutar'),
            subtitle: const Text('Matikan untuk menghemat baterai'),
            value: player.videoBackground,
            onChanged: player.setVideoBackground,
          ),
        ),
        const _SectionTitle('Lainnya'),
        _Tile(
          child: ListTile(
            leading: const Icon(Icons.cleaning_services_rounded, color: AppTheme.primaryEmerald),
            title: const Text('Bersihkan cache'),
            subtitle: const Text('Hapus data waktu ayat yang tersimpan. Favorit tidak terhapus.'),
            onTap: () => _clearCache(context),
          ),
        ),
        _Tile(
          child: ListTile(
            leading: const Icon(Icons.info_outline_rounded, color: AppTheme.primaryEmerald),
            title: const Text('Tentang aplikasi'),
            subtitle: const Text('Sumber data, lisensi, dan kontak'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _showAbout(context),
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: const TextStyle(color: AppTheme.primaryEmerald, fontSize: 14, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final Widget child;

  const _Tile({required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppTheme.bgCard,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppTheme.divider),
        ),
        child: ListTileTheme.merge(
          subtitleTextStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          child: child,
        ),
      ),
    );
  }
}
