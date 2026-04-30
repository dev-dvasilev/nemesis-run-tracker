import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../theme/app_colors.dart';
import '../services/run_api.dart';
import '../services/training_plan_api.dart';
import '../services/watch_service.dart';
import '../services/offline_queue.dart';
import '../utils/format.dart';

class StartRunScreen extends StatefulWidget {
  const StartRunScreen({super.key});

  @override
  State<StartRunScreen> createState() => _StartRunScreenState();
}

class _StartRunScreenState extends State<StartRunScreen> {
  // ── Timer ──────────────────────────────────────────────────────────────────
  Timer? _timer;
  int _elapsedSeconds = 0;
  bool _isRunning = false;

  // ── GPS ────────────────────────────────────────────────────────────────────
  StreamSubscription<Position>? _positionSub;
  Position? _lastPosition;
  double _distanceMeters = 0.0;
  double _elevationGainMeters = 0.0;
  double? _lastAltitude;
  final List<LatLng> _routePoints = [];
  final List<Map<String, dynamic>> _timedPoints = []; // {lat, lon, elapsedSeconds}
  DateTime? _startTimeUtc;

  // ── Map ────────────────────────────────────────────────────────────────────
  MapLibreMapController? _mapController;
  bool _mapStyleLoaded = false;
  bool _followCamera = true;
  Line? _routeLine;
  Circle? _positionCircle;
  Circle? _ghostCircle;

  // ── Ghost run ──────────────────────────────────────────────────────────────
  List<GhostWaypoint> _ghostWaypoints = [];
  LatLng? _ghostPosition;

  // ── Workout target ─────────────────────────────────────────────────────────
  double? _targetDistanceMeters;
  String? _workoutId;
  String? _planId;
  bool _targetReached = false;

  final _runApi = RunApi();
  final _trainingApi = TrainingPlanApi();

  @override
  void initState() {
    super.initState();
    _setupRun();
    // Listen for watch commands (pause / stop)
    WatchService.setEventHandler((action) async {
      if (!mounted) return;
      switch (action) {
        case 'pauseRun': if (_isRunning) _pauseTimer(); break;
        case 'stopRun':  await _stopRun(); break;
        case 'startRun': if (!_isRunning) _resumeTimer(); break;
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_targetDistanceMeters == null) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map) {
        _targetDistanceMeters = (args['targetDistanceMeters'] as num?)?.toDouble();
        _workoutId            = args['workoutId'] as String?;
        _planId               = args['planId'] as String?;
      }
    }
  }

  Future<void> _setupRun() async {
    final ok = await _initLocationTracking();
    if (!mounted) return;
    if (ok) {
      _startTimeUtc = DateTime.now().toUtc();
      _startTimer();
      setState(() => _isRunning = true);
    }
  }

  // ── Timer ──────────────────────────────────────────────────────────────────

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _elapsedSeconds++);
      _updateGhostPosition();
      _pushWatchStats(isRunning: true);
    });
  }

  void _pauseTimer() {
    _timer?.cancel();
    _positionSub?.pause();
    setState(() => _isRunning = false);
    _pushWatchStats(isRunning: false);
  }

  void _resumeTimer() {
    _startTimer();
    _positionSub?.resume();
    setState(() => _isRunning = true);
  }

  void _pushWatchStats({required bool isRunning}) {
    WatchService.sendLiveStats(
      elapsedSeconds: _elapsedSeconds,
      distanceKm:     _distanceMeters / 1000.0,
      pace:           _formattedPace.replaceAll(' /km', ''),
      isRunning:      isRunning,
    );
  }

  Future<void> _stopRun() async {
    _timer?.cancel();
    await _positionSub?.cancel();

    final endTime  = DateTime.now().toUtc();
    final startTime =
        _startTimeUtc ?? endTime.subtract(Duration(seconds: _elapsedSeconds));

    double? pace;
    if (_distanceMeters > 0 && _elapsedSeconds > 0) {
      pace = _elapsedSeconds / (_distanceMeters / 1000.0);
    }

    final routeJson = _timedPoints.isNotEmpty ? jsonEncode(_timedPoints) : null;

    String? savedRunId;
    try {
      final run = await _runApi.createRun(
        startTimeUtc: startTime,
        endTimeUtc: endTime,
        durationSeconds: _elapsedSeconds,
        distanceMeters: _distanceMeters,
        averagePaceSecondsPerKm: pace,
        elevationGainMeters: _elevationGainMeters > 0 ? _elevationGainMeters : null,
        routePointsJson: routeJson,
      );
      savedRunId = run.id;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Run saved!'),
          backgroundColor: Color(0xFF4CAF50),
        ),
      );
    } catch (e) {
      await OfflineQueue.enqueue({
        'startTimeUtc': startTime.toIso8601String(),
        'endTimeUtc': endTime.toIso8601String(),
        'durationSeconds': _elapsedSeconds,
        'distanceMeters': _distanceMeters,
        'averagePaceSecondsPerKm': pace,
        'elevationGainMeters': _elevationGainMeters > 0 ? _elevationGainMeters : null,
        'routePointsJson': routeJson,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No connection — run saved offline, will sync later.'),
          backgroundColor: Color(0xFFFF9800),
          duration: Duration(seconds: 4),
        ),
      );
    }

    // If launched from a training plan workout, ask RPE and complete it
    if (!mounted) return;
    final workoutId = _workoutId;
    final planId    = _planId;
    if (workoutId != null && planId != null && savedRunId != null) {
      final rating = await showModalBottomSheet<int>(
        context: context,
        backgroundColor: const Color(0xFF1E1E2A),
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (_) => _RpeSheet(),
      );
      if (!mounted) return;
      try {
        await _trainingApi.completeWorkout(
          planId: planId,
          workoutId: workoutId,
          runId: savedRunId,
          feelingRating: rating,
        );
      } catch (_) {}
    }

    if (!mounted) return;
    Navigator.of(context).pop();
  }

  // ── GPS ────────────────────────────────────────────────────────────────────

  Future<bool> _initLocationTracking() async {
    final perm = await _ensurePermission();
    if (!perm) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location permission required.')),
      );
      return false;
    }

    if (!await Geolocator.isLocationServiceEnabled()) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enable location services.')),
      );
      return false;
    }

    const settings = LocationSettings(
      accuracy: LocationAccuracy.best,
      distanceFilter: 5,
    );

    _positionSub =
        Geolocator.getPositionStream(locationSettings: settings).listen((pos) {
      if (_lastPosition != null) {
        final delta = Geolocator.distanceBetween(
          _lastPosition!.latitude, _lastPosition!.longitude,
          pos.latitude, pos.longitude,
        );
        if (delta > 0 && delta < 100) _distanceMeters += delta;
      }
      _lastPosition = pos;

      // Elevation gain tracking
      if (pos.altitude != 0) {
        if (_lastAltitude != null) {
          final altDelta = pos.altitude - _lastAltitude!;
          if (altDelta > 0.5) _elevationGainMeters += altDelta;
        }
        _lastAltitude = pos.altitude;
      }

      final pt = LatLng(pos.latitude, pos.longitude);
      _routePoints.add(pt);
      _timedPoints.add({
        'lat': pos.latitude,
        'lon': pos.longitude,
        'elapsedSeconds': _elapsedSeconds,
      });

      _updateMapOverlays(pt);

      // Target distance reached?
      final target = _targetDistanceMeters;
      if (!_targetReached && target != null && _distanceMeters >= target * 0.98) {
        _targetReached = true;
        HapticFeedback.heavyImpact();
      }

      if (mounted) setState(() {});
    });

    return true;
  }

  Future<bool> _ensurePermission() async {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    return perm == LocationPermission.always ||
        perm == LocationPermission.whileInUse;
  }

  // ── Map overlays ──────────────────────────────────────────────────────────

  void _onMapCreated(MapLibreMapController controller) {
    _mapController = controller;
  }

  void _onStyleLoaded() {
    _mapStyleLoaded = true;
  }

  Future<void> _updateMapOverlays(LatLng pt) async {
    final ctrl = _mapController;
    if (ctrl == null || !_mapStyleLoaded) return;

    if (_routePoints.length > 1) {
      if (_routeLine == null) {
        _routeLine = await ctrl.addLine(LineOptions(
          geometry: List.of(_routePoints),
          lineColor: '#E53935',
          lineWidth: 4.0,
        ));
      } else {
        await ctrl.updateLine(_routeLine!, LineOptions(geometry: List.of(_routePoints)));
      }
    }

    if (_positionCircle == null) {
      _positionCircle = await ctrl.addCircle(CircleOptions(
        geometry: pt,
        circleColor: '#E53935',
        circleRadius: 8.0,
        circleStrokeWidth: 2.5,
        circleStrokeColor: '#FFFFFF',
      ));
    } else {
      await ctrl.updateCircle(_positionCircle!, CircleOptions(geometry: pt));
    }

    if (_followCamera) {
      ctrl.moveCamera(CameraUpdate.newLatLng(pt));
    }
  }

  // ── Ghost run ──────────────────────────────────────────────────────────────

  void _updateGhostPosition() {
    if (_ghostWaypoints.isEmpty) return;

    final t = _elapsedSeconds;

    GhostWaypoint? before, after;
    for (int i = 0; i < _ghostWaypoints.length - 1; i++) {
      if (_ghostWaypoints[i].elapsedSeconds <= t &&
          _ghostWaypoints[i + 1].elapsedSeconds >= t) {
        before = _ghostWaypoints[i];
        after = _ghostWaypoints[i + 1];
        break;
      }
    }

    if (before == null) {
      if (t <= _ghostWaypoints.first.elapsedSeconds) {
        _ghostPosition =
            LatLng(_ghostWaypoints.first.lat, _ghostWaypoints.first.lon);
      } else {
        _ghostPosition =
            LatLng(_ghostWaypoints.last.lat, _ghostWaypoints.last.lon);
      }
    } else {
      final span = after!.elapsedSeconds - before.elapsedSeconds;
      final frac = span == 0 ? 0.0 : (t - before.elapsedSeconds) / span;
      _ghostPosition = LatLng(
        before.lat + (after.lat - before.lat) * frac,
        before.lon + (after.lon - before.lon) * frac,
      );
    }

    _updateGhostCircle();
  }

  Future<void> _updateGhostCircle() async {
    final ctrl = _mapController;
    final pos = _ghostPosition;
    if (ctrl == null || !_mapStyleLoaded || pos == null) return;

    if (_ghostCircle == null) {
      _ghostCircle = await ctrl.addCircle(CircleOptions(
        geometry: pos,
        circleColor: '#FFFFFF',
        circleRadius: 7.0,
        circleOpacity: 0.4,
        circleStrokeWidth: 2.0,
        circleStrokeColor: '#FFFFFF',
        circleStrokeOpacity: 0.6,
      ));
    } else {
      await ctrl.updateCircle(_ghostCircle!, CircleOptions(geometry: pos));
    }
  }

  int get _ghostDelta {
    if (_ghostWaypoints.isEmpty) return 0;
    final ourDist = _distanceMeters;
    double ghostDist = 0;
    for (int i = 1; i < _ghostWaypoints.length; i++) {
      final d = Geolocator.distanceBetween(
        _ghostWaypoints[i - 1].lat, _ghostWaypoints[i - 1].lon,
        _ghostWaypoints[i].lat, _ghostWaypoints[i].lon,
      );
      ghostDist += d;
      if (ghostDist >= ourDist) {
        return _ghostWaypoints[i].elapsedSeconds - _elapsedSeconds;
      }
    }
    return 0;
  }

  void _loadGhostFromRun(String runId) async {
    try {
      final pts = await _runApi.getGhostData(runId);
      setState(() => _ghostWaypoints = pts);
      _addGhostToMap();
    } catch (_) {}
  }

  Future<void> _addGhostToMap() async {
    final ctrl = _mapController;
    if (ctrl == null || !_mapStyleLoaded) return;
    final pts = _ghostWaypoints.map((w) => LatLng(w.lat, w.lon)).toList();
    if (pts.length > 1) {
      await ctrl.addLine(LineOptions(
        geometry: pts,
        lineColor: '#FFFFFF',
        lineWidth: 3.0,
        lineOpacity: 0.3,
      ));
    }
  }

  // ── Formatters ─────────────────────────────────────────────────────────────

  String get _formattedTime => formatDuration(_elapsedSeconds);
  double get _distanceKm => _distanceMeters / 1000.0;
  String get _formattedDistance => '${_distanceKm.toStringAsFixed(2)} km';
  String get _formattedPace {
    if (_distanceMeters <= 0 || _elapsedSeconds == 0) return '--:-- /km';
    return formatPace(_elapsedSeconds / _distanceKm);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _positionSub?.cancel();
    _mapController = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disabled =
        !_isRunning && _elapsedSeconds == 0 && _distanceMeters == 0;
    final currentPos = _lastPosition != null
        ? LatLng(_lastPosition!.latitude, _lastPosition!.longitude)
        : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: _stopRun,
        ),
        title: const Text('Live Run',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              Icons.directions_run,
              color: _ghostWaypoints.isNotEmpty
                  ? AppColors.accent
                  : Colors.white38,
            ),
            tooltip: 'Load ghost run',
            onPressed: () => _showGhostPicker(),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          // ── Stats row ──────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(children: [
              Expanded(
                child: _MetricCard(
                  label: 'Time',
                  value: _formattedTime,
                  large: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: _MetricCard(label: 'Distance', value: _formattedDistance)),
              const SizedBox(width: 10),
              Expanded(child: _MetricCard(label: 'Pace', value: _formattedPace)),
            ]),
          ),

          // ── Target progress bar ───────────────────────────────────────────
          if (_targetDistanceMeters != null)
            _TargetProgressBar(
              current: _distanceMeters,
              target: _targetDistanceMeters!,
              reached: _targetReached,
            ),

          // ── Ghost delta banner ────────────────────────────────────────────
          if (_ghostWaypoints.isNotEmpty && _elapsedSeconds > 0)
            _GhostDeltaBanner(deltaSeconds: _ghostDelta),

          // ── Live map ──────────────────────────────────────────────────────
          Expanded(
            child: Stack(children: [
              currentPos != null
                  ? MapLibreMap(
                      styleString: 'https://tiles.openfreemap.org/styles/liberty',
                      initialCameraPosition: CameraPosition(
                        target: currentPos,
                        zoom: 16,
                      ),
                      onMapCreated: _onMapCreated,
                      onStyleLoadedCallback: _onStyleLoaded,
                      onMapClick: (_, latLng) => setState(() => _followCamera = false),
                      myLocationEnabled: false,
                      compassEnabled: false,
                      rotateGesturesEnabled: false,
                      tiltGesturesEnabled: false,
                    )
                  : Container(
                      color: const Color(0xFF111318),
                      child: const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 12),
                            Text('Acquiring GPS…',
                                style: TextStyle(
                                    color: Colors.white54, fontSize: 13)),
                          ],
                        ),
                      ),
                    ),

              // Re-centre button
              if (!_followCamera && currentPos != null)
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: FloatingActionButton.small(
                    backgroundColor: AppColors.card,
                    onPressed: () {
                      setState(() => _followCamera = true);
                      _mapController?.animateCamera(
                        CameraUpdate.newLatLng(currentPos),
                      );
                    },
                    child: const Icon(Icons.my_location,
                        color: AppColors.accent, size: 18),
                  ),
                ),
            ]),
          ),

          // ── Controls ──────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: disabled
                      ? null
                      : (_isRunning ? _pauseTimer : _resumeTimer),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.white24),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999)),
                  ),
                  child: Text(_isRunning ? 'Pause' : 'Resume',
                      style:
                          const TextStyle(fontWeight: FontWeight.w500)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: disabled ? null : _stopRun,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999)),
                  ),
                  child: const Text('Stop & Save',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  void _showGhostPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _GhostPickerSheet(
        api: _runApi,
        onSelected: (runId) {
          Navigator.pop(context);
          _loadGhostFromRun(runId);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Ghost loaded — race your past self! 👻'),
              backgroundColor: Color(0xFF9C27B0),
            ),
          );
        },
      ),
    );
  }
}

// ── Ghost delta banner ────────────────────────────────────────────────────────

class _GhostDeltaBanner extends StatelessWidget {
  final int deltaSeconds; // positive = you're SLOWER than ghost
  const _GhostDeltaBanner({required this.deltaSeconds});

  @override
  Widget build(BuildContext context) {
    final ahead = deltaSeconds > 0;
    final abs = deltaSeconds.abs();
    final label = ahead
        ? '${abs}s behind ghost 👻'
        : abs == 0
            ? 'Tied with ghost! 👻'
            : '${abs}s ahead of ghost 🔥';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      color: ahead
          ? const Color(0xFF9C27B0).withAlpha(40)
          : const Color(0xFF4CAF50).withAlpha(40),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: ahead ? const Color(0xFFCE93D8) : const Color(0xFF81C784),
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ── Ghost run picker bottom sheet ─────────────────────────────────────────────

class _GhostPickerSheet extends StatefulWidget {
  final RunApi api;
  final ValueChanged<String> onSelected;
  const _GhostPickerSheet({required this.api, required this.onSelected});

  @override
  State<_GhostPickerSheet> createState() => _GhostPickerSheetState();
}

class _GhostPickerSheetState extends State<_GhostPickerSheet> {
  List<RunListItem> _runs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    widget.api.getRuns(pageSize: 10).then((runs) {
      if (mounted) {
        setState(() {
          _runs = runs;
          _loading = false;
        });
      }
    }).catchError((_) {
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 40, height: 4,
          decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(height: 16),
        const Text('Race a Ghost 👻',
            style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('Choose a past run to race against',
            style: TextStyle(color: Colors.white38, fontSize: 13)),
        const SizedBox(height: 16),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(),
          )
        else if (_runs.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('No past runs with GPS data yet.',
                style: TextStyle(color: Colors.white38)),
          )
        else
          ...(_runs.map((r) => ListTile(
                onTap: () => widget.onSelected(r.id),
                leading: const Icon(Icons.directions_run, color: AppColors.accent),
                title: Text(
                  r.title ?? formatDate(r.startTimeUtc.toLocal()),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
                subtitle: Text(
                  '${(r.distanceMeters / 1000).toStringAsFixed(2)} km · '
                  '${formatDuration(r.durationSeconds)}',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                trailing:
                    const Icon(Icons.chevron_right, color: Colors.white38),
              ))),
      ]),
    );
  }
}

// ── Metric card ───────────────────────────────────────────────────────────────

class _MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final bool large;
  const _MetricCard({required this.label, required this.value, this.large = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(children: [
        Text(label,
            style: const TextStyle(color: Colors.white54, fontSize: 11)),
        const SizedBox(height: 4),
        Text(value,
            style: TextStyle(
              color: Colors.white,
              fontSize: large ? 22 : 15,
              fontWeight: FontWeight.bold,
            )),
      ]),
    );
  }
}

// ── Target distance progress bar ──────────────────────────────────────────────

class _TargetProgressBar extends StatelessWidget {
  final double current;
  final double target;
  final bool reached;
  const _TargetProgressBar({
    required this.current,
    required this.target,
    required this.reached,
  });

  @override
  Widget build(BuildContext context) {
    final progress = (current / target).clamp(0.0, 1.0);
    final pct = (progress * 100).round();
    final remainingKm = ((target - current) / 1000).clamp(0.0, 99.9);

    if (reached) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        color: const Color(0xFF4CAF50).withAlpha(40),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.flag_rounded, color: Color(0xFF81C784), size: 16),
            SizedBox(width: 8),
            Text('Target reached! Great work 🎯',
                style: TextStyle(
                    color: Color(0xFF81C784),
                    fontSize: 13,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.flag_outlined, color: AppColors.accent, size: 13),
          const SizedBox(width: 4),
          Text('Target: ${(target / 1000).toStringAsFixed(1)} km',
              style: const TextStyle(color: Colors.white54, fontSize: 11)),
          const Spacer(),
          Text('$pct%  •  ${remainingKm.toStringAsFixed(1)} km to go',
              style: const TextStyle(color: AppColors.accent, fontSize: 11)),
        ]),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: progress,
            backgroundColor: AppColors.border,
            valueColor: const AlwaysStoppedAnimation(AppColors.accent),
            minHeight: 4,
          ),
        ),
      ]),
    );
  }
}

// ── RPE rating sheet ──────────────────────────────────────────────────────────

class _RpeSheet extends StatelessWidget {
  const _RpeSheet();

  static const _ratings = [
    (value: 1, emoji: '😰', label: 'Too hard',   sub: 'Struggled'),
    (value: 2, emoji: '😤', label: 'Hard',        sub: 'Tough but done'),
    (value: 3, emoji: '😊', label: 'Just right',  sub: 'Felt perfect'),
    (value: 4, emoji: '😄', label: 'Easy',        sub: 'Could do more'),
    (value: 5, emoji: '😎', label: 'Too easy',    sub: 'Barely felt it'),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 40, height: 4,
          decoration: BoxDecoration(
              color: Colors.white24, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(height: 16),
        const Text('How did it go?',
            style: TextStyle(
                color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('Rate the workout effort to adapt your next session',
            style: TextStyle(color: Colors.white38, fontSize: 12),
            textAlign: TextAlign.center),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: _ratings.map((r) => GestureDetector(
            onTap: () => Navigator.pop(context, r.value),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(r.emoji, style: const TextStyle(fontSize: 30)),
              const SizedBox(height: 6),
              Text(r.label,
                  style: const TextStyle(
                      color: Colors.white70, fontSize: 11,
                      fontWeight: FontWeight.w600)),
              Text(r.sub,
                  style: const TextStyle(color: Colors.white38, fontSize: 9),
                  textAlign: TextAlign.center),
            ]),
          )).toList(),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          child: const Text('Skip', style: TextStyle(color: Colors.white38)),
        ),
      ]),
    );
  }
}
