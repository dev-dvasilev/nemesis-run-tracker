import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../services/run_api.dart';
import '../utils/format.dart';
import '../widgets/shared/app_bottom_nav.dart';

class RunsHistoryScreen extends StatefulWidget {
  const RunsHistoryScreen({super.key});

  @override
  State<RunsHistoryScreen> createState() => _RunsHistoryScreenState();
}

class _RunsHistoryScreenState extends State<RunsHistoryScreen> {
  final _api = RunApi();
  List<RunListItem> _runs = [];
  bool _loading = true;
  String? _error;
  int _page = 1;
  bool _hasMore = true;
  bool _loadingMore = false;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _load();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200 &&
          !_loadingMore && _hasMore) {
        _loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final runs = await _api.getRuns(page: 1, pageSize: 20);
      setState(() { _runs = runs; _page = 1; _hasMore = runs.length == 20; });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    setState(() => _loadingMore = true);
    try {
      final more = await _api.getRuns(page: _page + 1, pageSize: 20);
      setState(() {
        _runs.addAll(more);
        _page++;
        _hasMore = more.length == 20;
      });
    } finally {
      setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(children: [
          _Header(),
          Expanded(child: _body()),
        ]),
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: 2,
        onTabSelected: (i) => _navigate(context, i),
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          const SizedBox(height: 12),
          TextButton(onPressed: _load, child: const Text('Retry')),
        ]),
      );
    }
    if (_runs.isEmpty) {
      return const Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.directions_run, size: 64, color: Colors.white24),
          SizedBox(height: 12),
          Text('No runs yet', style: TextStyle(color: Colors.white54, fontSize: 18)),
          SizedBox(height: 4),
          Text('Start your first run from the home screen',
              style: TextStyle(color: Colors.white38, fontSize: 13)),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.accent,
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
        itemCount: _runs.length + (_loadingMore ? 1 : 0),
        itemBuilder: (ctx, i) {
          if (i == _runs.length) {
            return const Center(
                child: Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(),
            ));
          }
          return _RunCard(
            run: _runs[i],
            onTap: () => Navigator.pushNamed(context, '/run-detail', arguments: _runs[i].id),
          );
        },
      ),
    );
  }

  void _navigate(BuildContext ctx, int index) {
    const routes = ['/home', '/feed', '/runs', '/crowns', '/profile'];
    if (index != 2) Navigator.pushReplacementNamed(ctx, routes[index]);
  }
}

class _Header extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(children: [
        const Text('My Runs',
            style: TextStyle(
                color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
        const Spacer(),
        IconButton(
          icon: const Icon(Icons.filter_list, color: Colors.white54),
          onPressed: () {},
        ),
      ]),
    );
  }
}

class _RunCard extends StatelessWidget {
  final RunListItem run;
  final VoidCallback? onTap;
  const _RunCard({required this.run, this.onTap});

  @override
  Widget build(BuildContext context) {
    final distKm = run.distanceMeters / 1000;
    final pace = run.averagePaceSecondsPerKm;

    return GestureDetector(
      onTap: onTap,
      child: Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.accent.withAlpha(30),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              formatDate(run.startTimeUtc.toLocal()),
              style: const TextStyle(color: AppColors.accent, fontSize: 12),
            ),
          ),
          const Spacer(),
          if (run.title != null)
            Text(run.title!,
                style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          _Stat(
            label: 'Distance',
            value: distKm >= 10
                ? '${distKm.toStringAsFixed(1)} km'
                : '${distKm.toStringAsFixed(2)} km',
            highlight: true,
          ),
          const SizedBox(width: 24),
          _Stat(
            label: 'Time',
            value: formatDuration(run.durationSeconds),
          ),
          const SizedBox(width: 24),
          _Stat(
            label: 'Pace',
            value: pace != null ? formatPace(pace) : '—',
          ),
          if (run.elevationGainMeters != null) ...[
            const SizedBox(width: 24),
            _Stat(
              label: 'Elev',
              value: '${run.elevationGainMeters!.toStringAsFixed(0)} m',
            ),
          ],
        ]),
      ]),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;
  const _Stat({required this.label, required this.value, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label,
          style: const TextStyle(color: Colors.white38, fontSize: 11)),
      const SizedBox(height: 2),
      Text(value,
          style: TextStyle(
            color: highlight ? Colors.white : Colors.white70,
            fontSize: highlight ? 20 : 15,
            fontWeight: highlight ? FontWeight.bold : FontWeight.normal,
          )),
    ]);
  }
}
