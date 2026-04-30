import 'dart:convert';
import 'dart:math' show min, max;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../theme/app_colors.dart';
import '../services/run_api.dart';
import '../services/training_plan_api.dart';
import '../utils/format.dart';

class RunDetailScreen extends StatefulWidget {
  const RunDetailScreen({super.key});

  @override
  State<RunDetailScreen> createState() => _RunDetailScreenState();
}

class _RunDetailScreenState extends State<RunDetailScreen> {
  final _api     = RunApi();
  final _planApi = TrainingPlanApi();
  RunDetailDto?    _run;
  RunFeedbackDto?  _feedback;
  bool _loading = true;
  String? _error;
  List<LatLng> _routePoints = [];
  List<_Split> _splits = [];

  MapLibreMapController? _mapController;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_run == null && _loading) {
      final runId = ModalRoute.of(context)!.settings.arguments as String;
      _load(runId);
    }
  }

  Future<void> _load(String runId) async {
    try {
      final results = await Future.wait([
        _api.getRunDetail(runId),
        _planApi.getRunFeedback(runId).catchError((_) => null),
      ]);
      final run      = results[0] as RunDetailDto;
      final feedback = results[1] as RunFeedbackDto?;
      final points   = _parseRoute(run.routePointsJson);
      final splits   = _computeSplits(points);
      if (mounted) {
        setState(() {
          _run      = run;
          _feedback = feedback?.hasFeedback == true ? feedback : null;
          _routePoints = points.map((p) => LatLng(p.lat, p.lon)).toList();
          _splits   = splits;
          _loading  = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  void _onMapCreated(MapLibreMapController controller) {
    _mapController = controller;
  }

  Future<void> _onStyleLoaded() async {
    final ctrl = _mapController;
    if (ctrl == null || _routePoints.isEmpty) return;

    await ctrl.addLine(LineOptions(
      geometry: _routePoints,
      lineColor: '#E53935',
      lineWidth: 4.0,
      lineOpacity: 1.0,
    ));

    await ctrl.addCircle(CircleOptions(
      geometry: _routePoints.first,
      circleColor: '#4CAF50',
      circleRadius: 7.0,
      circleStrokeWidth: 2.0,
      circleStrokeColor: '#FFFFFF',
    ));

    await ctrl.addCircle(CircleOptions(
      geometry: _routePoints.last,
      circleColor: '#FF5252',
      circleRadius: 7.0,
      circleStrokeWidth: 2.0,
      circleStrokeColor: '#FFFFFF',
    ));

    if (_routePoints.length > 1) {
      final lats = _routePoints.map((p) => p.latitude);
      final lons = _routePoints.map((p) => p.longitude);
      await ctrl.animateCamera(CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(lats.reduce(min), lons.reduce(min)),
          northeast: LatLng(lats.reduce(max), lons.reduce(max)),
        ),
        left: 40,
        right: 40,
        top: 40,
        bottom: 40,
      ));
    }
  }

  List<_RoutePoint> _parseRoute(String? json) {
    if (json == null || json.isEmpty) return [];
    try {
      final list = jsonDecode(json) as List;
      return list.map((e) => _RoutePoint(
        lat: (e['lat'] as num).toDouble(),
        lon: (e['lon'] as num).toDouble(),
        elapsedSeconds: (e['elapsedSeconds'] as num?)?.toInt() ?? 0,
      )).toList();
    } catch (_) {
      return [];
    }
  }

  List<_Split> _computeSplits(List<_RoutePoint> points) {
    if (points.length < 2) return [];
    final splits = <_Split>[];
    double accumulated = 0;
    int lastSplitIndex = 0;
    int splitKm = 1;

    for (int i = 1; i < points.length; i++) {
      final d = Geolocator.distanceBetween(
        points[i - 1].lat, points[i - 1].lon,
        points[i].lat, points[i].lon,
      );
      accumulated += d;

      if (accumulated >= splitKm * 1000) {
        final elapsed = points[i].elapsedSeconds - points[lastSplitIndex].elapsedSeconds;
        final splitDist = accumulated - (splitKm - 1) * 1000;
        final pace = splitDist > 0 ? elapsed / (splitDist / 1000) : 0.0;
        splits.add(_Split(km: splitKm, paceSecondsPerKm: pace, elapsedSeconds: elapsed));
        lastSplitIndex = i;
        splitKm++;
      }
    }

    // Remaining partial km
    if (points.isNotEmpty && accumulated > (splitKm - 1) * 1000) {
      final remaining = accumulated - (splitKm - 1) * 1000;
      if (remaining > 50) {
        final elapsed = points.last.elapsedSeconds - points[lastSplitIndex].elapsedSeconds;
        final pace = remaining > 0 ? elapsed / (remaining / 1000) : 0.0;
        splits.add(_Split(km: splitKm, paceSecondsPerKm: pace, elapsedSeconds: elapsed, partial: remaining));
      }
    }

    return splits;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _run?.title ?? 'Run Details',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
        actions: [
          if (_run != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined, color: Colors.white54),
              onPressed: () async {
                final nav = Navigator.of(context);
                final runId = ModalRoute.of(context)!.settings.arguments as String;
                final updated = await nav.pushNamed(
                  '/run-edit',
                  arguments: {
                    'id': _run!.id,
                    'title': _run!.title,
                    'notes': _run!.notes,
                  },
                );
                if (updated == true && mounted) {
                  setState(() { _loading = true; });
                  _load(runId);
                }
              },
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
              : _buildContent(),
    );
  }

  Widget _buildContent() {
    final run = _run!;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Date
        Text(
          formatDate(run.startTimeUtc.toLocal()),
          style: const TextStyle(color: Colors.white38, fontSize: 13),
        ),
        const SizedBox(height: 16),

        // Stats row
        Row(children: [
          _BigStat(label: 'Distance', value: formatKm(run.distanceMeters)),
          const SizedBox(width: 16),
          _BigStat(label: 'Time', value: formatDuration(run.durationSeconds)),
          const SizedBox(width: 16),
          _BigStat(
            label: 'Pace',
            value: run.averagePaceSecondsPerKm != null
                ? formatPace(run.averagePaceSecondsPerKm!)
                : '--',
          ),
        ]),
        const SizedBox(height: 12),

        if (run.elevationGainMeters != null || run.notes != null)
          Row(children: [
            if (run.elevationGainMeters != null)
              _SmallStat(label: 'Elevation', value: '${run.elevationGainMeters!.toStringAsFixed(0)} m'),
            if (run.notes != null) ...[
              const SizedBox(width: 16),
              Expanded(
                child: _SmallStat(label: 'Notes', value: run.notes!),
              ),
            ],
          ]),

        const SizedBox(height: 16),

        // Training plan feedback
        if (_feedback != null) _FeedbackCard(feedback: _feedback!),

        const SizedBox(height: 20),

        // Route map
        if (_routePoints.isNotEmpty) ...[
          const Text('Route', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 260,
              child: MapLibreMap(
                styleString: 'https://tiles.openfreemap.org/styles/liberty',
                initialCameraPosition: CameraPosition(
                  target: _routePoints[_routePoints.length ~/ 2],
                  zoom: 15,
                ),
                onMapCreated: _onMapCreated,
                onStyleLoadedCallback: _onStyleLoaded,
                myLocationEnabled: false,
                compassEnabled: false,
                rotateGesturesEnabled: false,
                tiltGesturesEnabled: false,
              ),
            ),
          ),
          const SizedBox(height: 20),
        ] else ...[
          Container(
            height: 120,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: const Center(
              child: Text('No GPS route recorded', style: TextStyle(color: Colors.white38, fontSize: 13)),
            ),
          ),
          const SizedBox(height: 20),
        ],

        // Splits
        if (_splits.isNotEmpty) ...[
          const Text('Splits', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(children: [
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(children: const [
                  SizedBox(width: 50, child: Text('KM', style: TextStyle(color: Colors.white38, fontSize: 11))),
                  Expanded(child: Text('Pace', style: TextStyle(color: Colors.white38, fontSize: 11))),
                  Text('Time', style: TextStyle(color: Colors.white38, fontSize: 11)),
                ]),
              ),
              const Divider(color: AppColors.border, height: 1),
              ..._splits.map((s) => _SplitRow(split: s, avgPace: _run?.averagePaceSecondsPerKm)),
            ]),
          ),
        ],

        const SizedBox(height: 20),

        // Ghost run button
        if (_routePoints.isNotEmpty)
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.pushNamed(context, '/start-run');
              },
              icon: const Icon(Icons.directions_run, size: 18),
              label: const Text('Race This Run as Ghost'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.accent,
                side: const BorderSide(color: AppColors.accent),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
              ),
            ),
          ),
      ]),
    );
  }
}

class _BigStat extends StatelessWidget {
  final String label;
  final String value;
  const _BigStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(children: [
          Text(label, style: const TextStyle(color: Colors.white38, fontSize: 11)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
        ]),
      ),
    );
  }
}

class _SmallStat extends StatelessWidget {
  final String label;
  final String value;
  const _SmallStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.white38, fontSize: 11)),
      const SizedBox(height: 2),
      Text(value, style: const TextStyle(color: Colors.white70, fontSize: 14)),
    ]);
  }
}

class _SplitRow extends StatelessWidget {
  final _Split split;
  final double? avgPace;
  const _SplitRow({required this.split, this.avgPace});

  @override
  Widget build(BuildContext context) {
    final pace = split.paceSecondsPerKm;
    final isPartial = split.partial != null;
    final label = isPartial
        ? '${split.km - 1}.${((split.partial! / 100).round()).toString().padLeft(1, '0')}'
        : '${split.km}';

    Color paceColor = Colors.white70;
    if (avgPace != null && pace > 0) {
      if (pace < avgPace! * 0.97) paceColor = const Color(0xFF4CAF50);
      if (pace > avgPace! * 1.03) paceColor = Colors.redAccent;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        SizedBox(width: 50, child: Text(label, style: const TextStyle(color: Colors.white54, fontSize: 13))),
        Expanded(
          child: Text(
            formatPace(pace),
            style: TextStyle(color: paceColor, fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
        Text(formatDuration(split.elapsedSeconds), style: const TextStyle(color: Colors.white54, fontSize: 13)),
      ]),
    );
  }
}

class _RoutePoint {
  final double lat;
  final double lon;
  final int elapsedSeconds;
  _RoutePoint({required this.lat, required this.lon, required this.elapsedSeconds});
}

class _Split {
  final int km;
  final double paceSecondsPerKm;
  final int elapsedSeconds;
  final double? partial;
  _Split({required this.km, required this.paceSecondsPerKm, required this.elapsedSeconds, this.partial});
}

// ── Training plan feedback card ───────────────────────────────────────────────

class _FeedbackCard extends StatelessWidget {
  final RunFeedbackDto feedback;
  const _FeedbackCard({required this.feedback});

  String? _paceLabel(int? secs) {
    if (secs == null) return null;
    return '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}/km';
  }

  String? _distLabel(double? m) {
    if (m == null) return null;
    return '${(m / 1000).toStringAsFixed(1)} km';
  }

  @override
  Widget build(BuildContext context) {
    final hasPaceComparison = feedback.targetPaceSecondsPerKm != null &&
        feedback.actualPaceSecondsPerKm != null;
    final hasDistComparison = feedback.targetDistanceMeters != null &&
        feedback.actualDistanceMeters != null;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.accent.withAlpha(14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.accent.withAlpha(60)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.auto_fix_high, color: AppColors.accent, size: 16),
          const SizedBox(width: 6),
          const Text('Training Plan Feedback',
              style: TextStyle(
                  color: AppColors.accent, fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 10),

        // Message
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(feedback.emoji, style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(feedback.message,
                style: const TextStyle(color: Colors.white70, fontSize: 13)),
          ),
        ]),

        // Comparison row
        if (hasPaceComparison || hasDistComparison) ...[
          const SizedBox(height: 12),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 10),
          Row(children: [
            if (hasDistComparison) ...[
              _CompareChip(
                label: 'Distance',
                target: _distLabel(feedback.targetDistanceMeters)!,
                actual: _distLabel(feedback.actualDistanceMeters)!,
                better: feedback.actualDistanceMeters! >= feedback.targetDistanceMeters! * 0.95,
              ),
              const SizedBox(width: 12),
            ],
            if (hasPaceComparison)
              _CompareChip(
                label: 'Pace',
                target: _paceLabel(feedback.targetPaceSecondsPerKm)!,
                actual: _paceLabel(feedback.actualPaceSecondsPerKm)!,
                // For pace, lower is better
                better: feedback.actualPaceSecondsPerKm! <= feedback.targetPaceSecondsPerKm!,
              ),
          ]),
        ],

        if (feedback.suggestAdapt) ...[
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () => Navigator.pushNamed(context, '/training-plan'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.accent.withAlpha(22),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.accent.withAlpha(80)),
              ),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.tune, color: AppColors.accent, size: 14),
                SizedBox(width: 6),
                Text('Adapt Plan', style: TextStyle(
                    color: AppColors.accent, fontSize: 12, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}

class _CompareChip extends StatelessWidget {
  final String label;
  final String target;
  final String actual;
  final bool better;
  const _CompareChip({
    required this.label,
    required this.target,
    required this.actual,
    required this.better,
  });

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.white38, fontSize: 10)),
      const SizedBox(height: 2),
      Row(children: [
        Text(actual,
            style: TextStyle(
                color: better ? const Color(0xFF4CAF50) : const Color(0xFFFF7043),
                fontSize: 13,
                fontWeight: FontWeight.w600)),
        const SizedBox(width: 4),
        Text('/ $target',
            style: const TextStyle(color: Colors.white38, fontSize: 12)),
      ]),
    ]);
  }
}
