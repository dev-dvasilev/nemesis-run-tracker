import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../services/run_api.dart';
import '../utils/format.dart';

class RacePredictorScreen extends StatefulWidget {
  const RacePredictorScreen({super.key});

  @override
  State<RacePredictorScreen> createState() => _RacePredictorScreenState();
}

class _RacePredictorScreenState extends State<RacePredictorScreen> {
  final _api = RunApi();
  RacePredictor? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await _api.getRacePredictor();
      if (mounted) setState(() => _data = data);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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
        title: const Text('Race Predictor',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _data == null || !_data!.hasEnoughData
              ? _EmptyState(onRetry: _load)
              : _PredictorContent(data: _data!),
    );
  }
}

// ── Empty / not enough data ───────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final VoidCallback onRetry;
  const _EmptyState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.bar_chart, size: 72, color: Colors.white24),
          const SizedBox(height: 16),
          const Text('Not enough data yet',
              style: TextStyle(
                  color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text(
            'Log at least one run of 3 km or more\nto unlock your race predictions.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white54, fontSize: 14, height: 1.5),
          ),
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: () => Navigator.pushReplacementNamed(context, '/start-run'),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.accent),
              foregroundColor: AppColors.accent,
            ),
            child: const Text('Start a Run'),
          ),
        ]),
      ),
    );
  }
}

// ── Main content ──────────────────────────────────────────────────────────────

class _PredictorContent extends StatelessWidget {
  final RacePredictor data;
  const _PredictorContent({required this.data});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // VDOT score hero card
        _VdotCard(vdot: data.vdot, description: data.bestEffortDescription),
        const SizedBox(height: 20),

        // Predicted race times
        const _SectionTitle('Predicted Race Times'),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _PredCard('5K',   data.predicted5KSeconds)),
          const SizedBox(width: 10),
          Expanded(child: _PredCard('10K',  data.predicted10KSeconds)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _PredCard('Half', data.predictedHalfSeconds)),
          const SizedBox(width: 10),
          Expanded(child: _PredCard('Full', data.predictedFullSeconds)),
        ]),
        const SizedBox(height: 20),

        // Training zones
        if (data.zones != null) ...[
          const _SectionTitle('Training Zones'),
          const SizedBox(height: 6),
          const Text(
            'Run in these pace ranges to maximise your fitness gains.',
            style: TextStyle(color: Colors.white38, fontSize: 12),
          ),
          const SizedBox(height: 12),
          _ZoneRow('Easy',       data.zones!.easyMaxPace, data.zones!.easyMinPace,
              const Color(0xFF4CAF50), 'Builds aerobic base — most of your runs'),
          _ZoneRow('Marathon',   data.zones!.marathonPace, null,
              const Color(0xFF2196F3), 'Your goal race pace for long runs'),
          _ZoneRow('Threshold',  data.zones!.thresholdPace, null,
              const Color(0xFFFF9800), 'Comfortably hard — tempo runs & cruise intervals'),
          _ZoneRow('Interval',   data.zones!.intervalPace, null,
              const Color(0xFFE91E63), 'VO₂max efforts — 3–5 min hard reps'),
          _ZoneRow('Repetition', data.zones!.repetitionPace, null,
              AppColors.accent,        'Short fast reps — strides & 200 m repeats'),
        ],
      ]),
    );
  }
}

class _VdotCard extends StatelessWidget {
  final double vdot;
  final String description;
  const _VdotCard({required this.vdot, required this.description});

  String get _fitnessLevel {
    if (vdot >= 60) return 'Elite';
    if (vdot >= 50) return 'Advanced';
    if (vdot >= 40) return 'Intermediate';
    if (vdot >= 30) return 'Beginner';
    return 'Getting Started';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.accent.withAlpha(40), AppColors.card],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.accent.withAlpha(80)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('VDOT Score',
              style: TextStyle(color: Colors.white54, fontSize: 13)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.accent.withAlpha(30),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(_fitnessLevel,
                style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: 6),
        Text(vdot.toStringAsFixed(1),
            style: const TextStyle(
                color: Colors.white,
                fontSize: 52,
                fontWeight: FontWeight.bold,
                height: 1.0)),
        const SizedBox(height: 8),
        Text(description,
            style: const TextStyle(color: Colors.white54, fontSize: 12)),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (vdot - 20) / 65,
            backgroundColor: Colors.white12,
            valueColor: const AlwaysStoppedAnimation(AppColors.accent),
            minHeight: 6,
          ),
        ),
        const SizedBox(height: 4),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('20', style: TextStyle(color: Colors.white24, fontSize: 10)),
            Text('85', style: TextStyle(color: Colors.white24, fontSize: 10)),
          ],
        ),
      ]),
    );
  }
}

class _PredCard extends StatelessWidget {
  final String label;
  final int? seconds;
  const _PredCard(this.label, this.seconds);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: const TextStyle(
                color: Colors.white54, fontSize: 13, fontWeight: FontWeight.w500)),
        const SizedBox(height: 6),
        Text(
          seconds != null ? formatDuration(seconds!) : '—',
          style: const TextStyle(
              color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
        ),
        if (seconds != null)
          Text(_paceLabel(seconds!, label),
              style: const TextStyle(color: Colors.white38, fontSize: 11)),
      ]),
    );
  }

  String _paceLabel(int secs, String dist) {
    final distM = dist == '5K'
        ? 5000.0
        : dist == '10K'
            ? 10000.0
            : dist == 'Half'
                ? 21097.0
                : 42195.0;
    final pace = secs / (distM / 1000);
    return '@ ${formatPace(pace)}';
  }
}

class _ZoneRow extends StatelessWidget {
  final String label;
  final int fastPace;
  final int? slowPace;
  final Color color;
  final String description;
  const _ZoneRow(this.label, this.fastPace, this.slowPace, this.color,
      this.description);

  @override
  Widget build(BuildContext context) {
    final paceStr = slowPace != null
        ? '${formatPace(slowPace!.toDouble())} – ${formatPace(fastPace.toDouble())}'
        : formatPace(fastPace.toDouble());

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(children: [
        Container(
          width: 4,
          height: 40,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                style: TextStyle(
                    color: color, fontSize: 13, fontWeight: FontWeight.w600)),
            Text(description,
                style: const TextStyle(color: Colors.white38, fontSize: 11)),
          ]),
        ),
        Text(paceStr,
            style: const TextStyle(
                color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);
  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(
          color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600));
}
