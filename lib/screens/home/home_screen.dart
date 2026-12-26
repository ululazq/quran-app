import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/audio_player_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/mini_player.dart';
import 'favorites_view.dart';
import 'qari_list_view.dart';
import 'settings_view.dart';
import 'surah_list_view.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _headers = [
    ('Al-Quran Digital', 'Dengarkan tilawah dengan suara alam'),
    ('Surah Favorit', 'Surah yang kamu tandai'),
    ('Pengaturan', 'Pemutaran, tampilan, dan penyimpanan'),
  ];

  int _tab = 0;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    final player = context.read<AudioPlayerService>();
    _lifecycle = AppLifecycleListener(onHide: player.onAppBackgrounded);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  static const _destinations = [
    (Icons.home_outlined, Icons.home_rounded, 'Beranda'),
    (Icons.favorite_border_rounded, Icons.favorite_rounded, 'Favorit'),
    (Icons.settings_outlined, Icons.settings_rounded, 'Pengaturan'),
  ];

  void _select(int index) => setState(() => _tab = index);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 600;
    // In phone landscape the header would leave hardly any room for the list.
    final showHeader = size.height >= 480;

    final content = Column(
      children: [
        if (showHeader) _buildHeader(),
        Expanded(
          child: IndexedStack(
            index: _tab,
            children: [_MainTabs(compact: !showHeader), const FavoritesView(), const SettingsView()],
          ),
        ),
      ],
    );

    if (wide) {
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              NavigationRail(
                backgroundColor: AppTheme.bgSurface,
                indicatorColor: AppTheme.primaryEmerald.withValues(alpha: 0.2),
                labelType: NavigationRailLabelType.all,
                selectedIndex: _tab,
                onDestinationSelected: _select,
                destinations: [
                  for (final (icon, activeIcon, label) in _destinations)
                    NavigationRailDestination(
                      icon: Icon(icon),
                      selectedIcon: Icon(activeIcon, color: AppTheme.primaryEmerald),
                      label: Text(label),
                    ),
                ],
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 960),
                    child: Column(children: [Expanded(child: content), const MiniPlayer()]),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(bottom: false, child: content),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(),
          BottomNavigationBar(
            currentIndex: _tab,
            onTap: _select,
            items: [
              for (final (icon, activeIcon, label) in _destinations)
                BottomNavigationBarItem(icon: Icon(icon), activeIcon: Icon(activeIcon), label: label),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final (title, subtitle) = _headers[_tab];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(gradient: AppTheme.emeraldGradient, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.auto_stories_rounded, size: 24, color: Colors.black),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(header: true, child: Text(title, style: Theme.of(context).textTheme.headlineMedium)),
                Text(subtitle, style: AppTheme.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MainTabs extends StatelessWidget {
  final bool compact;

  const _MainTabs({required this.compact});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Container(
            margin: EdgeInsets.symmetric(horizontal: 16, vertical: compact ? 4 : 8),
            padding: EdgeInsets.all(compact ? 0 : 4),
            decoration: BoxDecoration(
              color: AppTheme.bgSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.divider),
            ),
            child: TabBar(
              indicator: BoxDecoration(gradient: AppTheme.emeraldGradient, borderRadius: BorderRadius.circular(10)),
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              labelColor: Colors.black,
              unselectedLabelColor: AppTheme.textSecondary,
              labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              tabs: const [Tab(text: 'Surah'), Tab(text: 'Qari')],
            ),
          ),
          const Expanded(child: TabBarView(children: [SurahListView(), QariListView()])),
        ],
      ),
    );
  }
}
