import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/home/home_screen.dart';
import 'services/audio_player_service.dart';
import 'services/quran_repository.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Amiri Quran',
    ], await rootBundle.loadString('assets/fonts/AmiriQuran-OFL.txt'));
  });

  final prefs = await SharedPreferences.getInstance();
  final repository = QuranRepository(prefs);
  await Future.wait([repository.loadBundled(), AudioPlayerService.initBackground()]);
  final player = AudioPlayerService(prefs: prefs, surahs: repository.surahs, loadTimings: repository.loadTimings);
  await player.initialize();

  runApp(QuranApp(repository: repository, player: player));
  repository.refreshQaris();
}

class QuranApp extends StatelessWidget {
  final QuranRepository repository;
  final AudioPlayerService player;

  const QuranApp({super.key, required this.repository, required this.player});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [ChangeNotifierProvider.value(value: repository), ChangeNotifierProvider.value(value: player)],
      child: MaterialApp(
        title: 'Quranizer',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: const HomeScreen(),
      ),
    );
  }
}
