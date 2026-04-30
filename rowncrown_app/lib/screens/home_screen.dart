import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../services/run_api.dart';
import '../services/segments_api.dart';
import '../utils/format.dart';
import '../widgets/home/home_header.dart';
import '../widgets/home/home_stats_row.dart';
import '../widgets/home/start_run_card.dart';
import '../widgets/home/nearby_crowns_section.dart';
import '../widgets/shared/app_bottom_nav.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _runApi      = RunApi();
  final _segmentsApi = SegmentsApi();

  RunSummary? _summary;
  int _myCrownsCount = 0;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    try {
      final results = await Future.wait([
        _runApi.getSummary(),
        _segmentsApi.getMyCrowns(),
      ]);
      if (mounted) {
        setState(() {
          _summary = results[0] as RunSummary;
          _myCrownsCount = (results[1] as List).length;
        });
      }
    } catch (_) {
      // Stats fail silently — user still sees the screen
    }
  }

  String get _todayLabel {
    if (_summary == null) return '—';
    final km = _summary!.todayDistanceMeters / 1000;
    return km < 0.01 ? '0 km' : formatKm(_summary!.todayDistanceMeters);
  }

  String get _weekLabel {
    if (_summary == null) return '—';
    return formatKm(_summary!.weekDistanceMeters);
  }

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    final userName = (args is String && args.isNotEmpty) ? args : 'runner';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadStats,
              color: AppColors.accent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      HomeHeader(userName: userName),
                      const SizedBox(height: 16),
                      HomeStatsRow(
                        today: _todayLabel,
                        thisWeek: _weekLabel,
                        crowns: '$_myCrownsCount',
                      ),
                      const SizedBox(height: 16),
                      StartRunCard(
                        onStartRun: () =>
                            Navigator.pushNamed(context, '/start-run'),
                        onPlanRoute: () =>
                            Navigator.pushNamed(context, '/training-plan'),
                      ),
                      const SizedBox(height: 16),
                      // Training plan quick-access card
                      _TrainingCard(
                        onTap: () =>
                            Navigator.pushNamed(context, '/training-plan'),
                      ),
                      const SizedBox(height: 16),
                      _RacePredictorCard(
                        onTap: () => Navigator.pushNamed(
                            context, '/race-predictor'),
                      ),
                      const SizedBox(height: 16),
                      const NearbyCrownsSection(),
                    ]),
              ),
            ),
          ),
        ]),
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: 0,
        onTabSelected: (i) {
          const routes = ['/home', '/feed', '/runs', '/crowns', '/profile'];
          if (i != 0) Navigator.pushReplacementNamed(context, routes[i]);
        },
      ),
    );
  }
}

class _RacePredictorCard extends StatelessWidget {
  final VoidCallback onTap;
  const _RacePredictorCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE91E63).withAlpha(60)),
          gradient: LinearGradient(
            colors: [AppColors.card, const Color(0xFFE91E63).withAlpha(15)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFE91E63).withAlpha(30),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.bar_chart,
                color: Color(0xFFE91E63), size: 24),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Race Predictor',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600)),
                  SizedBox(height: 2),
                  Text('VDOT · Predicted times · Training zones',
                      style: TextStyle(color: Colors.white38, fontSize: 12)),
                ]),
          ),
          const Icon(Icons.arrow_forward_ios,
              color: Colors.white38, size: 14),
        ]),
      ),
    );
  }
}

class _TrainingCard extends StatelessWidget {
  final VoidCallback onTap;
  const _TrainingCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.accent.withAlpha(60)),
          gradient: LinearGradient(
            colors: [AppColors.card, AppColors.accent.withAlpha(15)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.accent.withAlpha(30),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.event_note,
                color: AppColors.accent, size: 24),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Training Plan',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600)),
                  SizedBox(height: 2),
                  Text('5K · 10K · Half · Full Marathon',
                      style:
                          TextStyle(color: Colors.white38, fontSize: 12)),
                ]),
          ),
          const Icon(Icons.arrow_forward_ios,
              color: Colors.white38, size: 14),
        ]),
      ),
    );
  }
}
