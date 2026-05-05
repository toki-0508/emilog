import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/tag_management_screen.dart';
import 'state/app_state.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final appState = AppState();
  await appState.load();

  runApp(MyApp(appState: appState));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppState>.value(
      value: appState,
      child: MaterialApp(
        title: 'Emilog',
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
          appBarTheme: const AppBarTheme(
            elevation: 0,
            centerTitle: true,
          ),
          cardTheme: const CardThemeData(
            elevation: 2,
          ),
        ),
        home: const MainScaffold(),
      ),
    );
  }
}

class MainScaffold extends StatefulWidget {
  const MainScaffold({super.key});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;
  String? _lastReportCheckDateKey;
  bool _isCheckingYesterdayReport = false;
  Timer? _midnightTimer;

  static const List<Widget> _screens = <Widget>[
    HomeScreen(),
    TagManagementScreen(),
    HistoryScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnightTimer();
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _scheduleMidnightTimer();
      _scheduleYesterdayReportCheck();
    }
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    _scheduleYesterdayReportCheck();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Emilog'),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.account_circle),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => const ProfileScreen()),
              );
            },
          ),
        ],
      ),
      body: SafeArea(child: _screens[_selectedIndex]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _onItemTapped,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'ホーム'),
          NavigationDestination(icon: Icon(Icons.label), label: 'タグ'),
          NavigationDestination(icon: Icon(Icons.history), label: '履歴'),
        ],
      ),
    );
  }

  void _scheduleYesterdayReportCheck() {
    if (!mounted || _isCheckingYesterdayReport) return;
    final state = context.read<AppState>();

    final today = DateTime.now();
    final todayKey = '${today.year}-${today.month}-${today.day}';
    if (_lastReportCheckDateKey == todayKey) return;

    _lastReportCheckDateKey = todayKey;
    _isCheckingYesterdayReport = true;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        if (!mounted) return;
        await state.rolloverActiveEntryIfNeeded();
        if (!mounted) return;
        await _showYesterdayAchievementReportIfNeeded(context);
      } finally {
        _isCheckingYesterdayReport = false;
      }
    });
  }

  void _scheduleMidnightTimer() {
    _midnightTimer?.cancel();
    final now = DateTime.now();
    final nextMidnight =
        DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    final delay = nextMidnight.difference(now) + const Duration(seconds: 1);
    _midnightTimer = Timer(delay, () {
      if (!mounted) return;
      _scheduleYesterdayReportCheck();
      _scheduleMidnightTimer();
    });
  }

  Future<void> _showYesterdayAchievementReportIfNeeded(
      BuildContext context) async {
    final state = context.read<AppState>();
    final report = state.pendingYesterdayAchievementReport();
    if (report == null) return;
    if (!mounted) return;

    String durationStr(int minutes) {
      final h = minutes ~/ 60;
      final m = minutes % 60;
      if (h > 0) {
        return m > 0 ? '${h}h${m.toString().padLeft(2, '0')}m' : '${h}h';
      }
      return '${m}m';
    }

    final percent = (report.achievementRate * 100).round();
    final dateLabel = state.formatDate(report.date);

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('昨日の達成度'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(dateLabel, style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 8),
              Text(
                '$percent% 達成',
                style:
                    const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                '理想 ${durationStr(report.idealTotalMinutes)} / 実績 ${durationStr(report.actualTotalMinutes)}',
                style: const TextStyle(color: Colors.black87),
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.35,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: report.byTag.length,
                  separatorBuilder: (_, __) => const Divider(height: 12),
                  itemBuilder: (context, index) {
                    final item = report.byTag[index];
                    if (item.idealMinutes == 0 && item.actualMinutes == 0) {
                      return const SizedBox.shrink();
                    }
                    final ideal = durationStr(item.idealMinutes);
                    final actual = durationStr(item.actualMinutes);
                    return Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: item.color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item.tagName,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          '$actual / $ideal',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );

    await state.markAchievementReportShown(report.date);
  }
}
