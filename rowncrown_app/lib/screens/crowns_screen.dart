import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../theme/app_colors.dart';
import '../services/segments_api.dart';
import '../utils/format.dart';
import '../widgets/shared/app_bottom_nav.dart';

class CrownsScreen extends StatefulWidget {
  const CrownsScreen({super.key});

  @override
  State<CrownsScreen> createState() => _CrownsScreenState();
}

class _CrownsScreenState extends State<CrownsScreen>
    with SingleTickerProviderStateMixin {
  final _api = SegmentsApi();
  List<SegmentDto> _segments = [];
  List<SegmentDto> _myCrowns = [];
  bool _loading = true;
  late TabController _tabs;
  SeasonStandings? _season;

  MapLibreMapController? _mapController;
  bool _mapStyleLoaded = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _api.getSegments(),
        _api.getMyCrowns(),
        _api.getSeasonStandings(),
      ]);
      setState(() {
        _segments = results[0] as List<SegmentDto>;
        _myCrowns = results[1] as List<SegmentDto>;
        _season   = results[2] as SeasonStandings;
      });
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _loading = false);
        if (_mapStyleLoaded) _addSegmentCircles();
      }
    }
  }

  void _onMapCreated(MapLibreMapController controller) {
    _mapController = controller;
    controller.onCircleTapped.add((circle) {
      final idx = circle.data?['index'] as int?;
      if (idx != null && idx < _segments.length) {
        _showLeaderboard(_segments[idx]);
      }
    });
  }

  void _onStyleLoaded() {
    _mapStyleLoaded = true;
    if (!_loading) _addSegmentCircles();
    // Move camera to first segment if already loaded
    if (_segments.isNotEmpty) {
      _mapController?.animateCamera(CameraUpdate.newLatLng(
        LatLng(_segments.first.startLat, _segments.first.startLon),
      ));
    }
  }

  Future<void> _addSegmentCircles() async {
    final ctrl = _mapController;
    if (ctrl == null || !_mapStyleLoaded) return;
    await ctrl.clearCircles();
    for (int i = 0; i < _segments.length; i++) {
      final s = _segments[i];
      final isCrown = s.crownHolder?.isCurrentUser == true;
      await ctrl.addCircle(
        CircleOptions(
          geometry: LatLng(s.startLat, s.startLon),
          circleColor: isCrown ? '#E53935' : '#0D0F11',
          circleRadius: 12.0,
          circleStrokeWidth: 2.0,
          circleStrokeColor: isCrown ? '#E53935' : '#555555',
        ),
        {'index': i},
      );
    }
  }

  void _showCreateDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _CreateSegmentSheet(
        onCreated: (s) {
          Navigator.pop(context);
          _load();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Segment "${s.name}" created!'),
              backgroundColor: const Color(0xFF4CAF50),
            ),
          );
        },
        api: _api,
      ),
    );
  }

  void _showLeaderboard(SegmentDto segment) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _LeaderboardSheet(segment: segment, api: _api),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(children: [
          _buildHeader(),
          _buildMap(),
          TabBar(
            controller: _tabs,
            indicatorColor: AppColors.accent,
            labelColor: AppColors.accent,
            unselectedLabelColor: Colors.white38,
            tabs: [
              Tab(text: 'All (${_segments.length})'),
              Tab(text: 'My Crowns (${_myCrowns.length})'),
              const Tab(text: 'Season'),
            ],
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabs,
                    children: [
                      _SegmentList(
                          segments: _segments, onTap: _showLeaderboard),
                      _SegmentList(
                          segments: _myCrowns,
                          onTap: _showLeaderboard,
                          emptyMessage: 'No crowns yet — run a segment faster than anyone!'),
                      _SeasonTab(season: _season),
                    ],
                  ),
          ),
        ]),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showCreateDialog,
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.black,
        child: const Icon(Icons.add),
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: 3,
        onTabSelected: (i) {
          const routes = ['/home', '/feed', '/runs', '/crowns', '/profile'];
          if (i != 3) Navigator.pushReplacementNamed(context, routes[i]);
        },
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(children: [
        const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Crowns',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold)),
          Text('Compete for segment records',
              style: TextStyle(color: Colors.white38, fontSize: 12)),
        ]),
        const Spacer(),
        IconButton(
          icon: const Icon(Icons.refresh, color: Colors.white54),
          onPressed: _load,
        ),
      ]),
    );
  }

  Widget _buildMap() {
    final centre = _segments.isNotEmpty
        ? LatLng(_segments.first.startLat, _segments.first.startLon)
        : const LatLng(51.505, -0.09);

    return SizedBox(
      height: 180,
      child: MapLibreMap(
        styleString: 'https://tiles.openfreemap.org/styles/liberty',
        initialCameraPosition: CameraPosition(target: centre, zoom: 13),
        onMapCreated: _onMapCreated,
        onStyleLoadedCallback: _onStyleLoaded,
        myLocationEnabled: false,
        compassEnabled: false,
        rotateGesturesEnabled: false,
        tiltGesturesEnabled: false,
      ),
    );
  }
}

// ── Segment List ──────────────────────────────────────────────────────────────

class _SegmentList extends StatelessWidget {
  final List<SegmentDto> segments;
  final ValueChanged<SegmentDto> onTap;
  final String emptyMessage;

  const _SegmentList({
    required this.segments,
    required this.onTap,
    this.emptyMessage = 'No segments yet — tap + to create one',
  });

  @override
  Widget build(BuildContext context) {
    if (segments.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.emoji_events, size: 56, color: Colors.white24),
          const SizedBox(height: 12),
          Text(emptyMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white38, fontSize: 13)),
        ]),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
      itemCount: segments.length,
      itemBuilder: (_, i) => _SegmentCard(
        segment: segments[i],
        onTap: () => onTap(segments[i]),
      ),
    );
  }
}

class _SegmentCard extends StatelessWidget {
  final SegmentDto segment;
  final VoidCallback onTap;
  const _SegmentCard({required this.segment, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final crown = segment.crownHolder;
    final iMine = crown?.isCurrentUser == true;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: iMine ? AppColors.accent.withAlpha(120) : AppColors.border),
        ),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iMine
                  ? AppColors.accent.withAlpha(30)
                  : Colors.white.withAlpha(10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.emoji_events,
                color: iMine ? AppColors.accent : Colors.white38,
                size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(segment.name,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600)),
                ),
                if (iMine)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withAlpha(30),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text('CROWN',
                        style: TextStyle(
                            color: AppColors.accent,
                            fontSize: 10,
                            fontWeight: FontWeight.bold)),
                  ),
              ]),
              const SizedBox(height: 3),
              Row(children: [
                Text(segment.distanceLabel,
                    style: const TextStyle(
                        color: Colors.white54, fontSize: 12)),
                const SizedBox(width: 10),
                Text('${segment.effortCount} efforts',
                    style: const TextStyle(
                        color: Colors.white38, fontSize: 12)),
              ]),
              if (crown != null) ...[
                const SizedBox(height: 4),
                Row(children: [
                  const Icon(Icons.person, size: 12, color: Colors.white38),
                  const SizedBox(width: 4),
                  Text(crown.userName,
                      style: const TextStyle(
                          color: Colors.white38, fontSize: 12)),
                  const SizedBox(width: 8),
                  Text(crown.durationLabel,
                      style: const TextStyle(
                          color: AppColors.accent, fontSize: 12,
                          fontWeight: FontWeight.w600)),
                ]),
              ],
            ]),
          ),
          const Icon(Icons.chevron_right, color: Colors.white24, size: 18),
        ]),
      ),
    );
  }
}

// ── Leaderboard Sheet ─────────────────────────────────────────────────────────

class _LeaderboardSheet extends StatefulWidget {
  final SegmentDto segment;
  final SegmentsApi api;
  const _LeaderboardSheet({required this.segment, required this.api});

  @override
  State<_LeaderboardSheet> createState() => _LeaderboardSheetState();
}

class _LeaderboardSheetState extends State<_LeaderboardSheet> {
  List<SegmentLeaderEntry> _entries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    widget.api.getLeaderboard(widget.segment.id).then((e) {
      if (mounted) setState(() { _entries = e; _loading = false; });
    }).catchError((_) {
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      maxChildSize: 0.9,
      builder: (_, ctrl) => Column(children: [
        const SizedBox(height: 12),
        Container(width: 40, height: 4,
            decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.segment.name,
                style: const TextStyle(
                    color: Colors.white, fontSize: 18,
                    fontWeight: FontWeight.bold)),
            Text('${widget.segment.distanceLabel} · ${widget.segment.effortCount} efforts',
                style: const TextStyle(color: Colors.white38, fontSize: 13)),
          ]),
        ),
        const SizedBox(height: 12),
        const Divider(color: Color(0xFF1A1D21)),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _entries.isEmpty
                  ? const Center(
                      child: Text('No efforts yet — be the first!',
                          style: TextStyle(color: Colors.white38)))
                  : ListView.builder(
                      controller: ctrl,
                      itemCount: _entries.length,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemBuilder: (_, i) => _LeaderRow(entry: _entries[i]),
                    ),
        ),
      ]),
    );
  }
}

class _LeaderRow extends StatelessWidget {
  final SegmentLeaderEntry entry;
  const _LeaderRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    final isCrown = entry.rank == 1;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: entry.isCurrentUser
            ? AppColors.accent.withAlpha(20)
            : AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: entry.isCurrentUser ? AppColors.accent.withAlpha(80) : Colors.transparent),
      ),
      child: Row(children: [
        SizedBox(
          width: 28,
          child: isCrown
              ? const Icon(Icons.emoji_events,
                  color: AppColors.accent, size: 20)
              : Text('#${entry.rank}',
                  style: const TextStyle(
                      color: Colors.white38, fontSize: 13)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            entry.isCurrentUser ? 'You (${entry.userName})' : entry.userName,
            style: TextStyle(
                color: entry.isCurrentUser ? Colors.white : Colors.white70,
                fontSize: 14,
                fontWeight: entry.isCurrentUser
                    ? FontWeight.w600
                    : FontWeight.normal),
          ),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(entry.durationLabel,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold)),
          if (entry.averagePaceSecondsPerKm != null)
            Text(formatPace(entry.averagePaceSecondsPerKm!),
                style: const TextStyle(
                    color: Colors.white38, fontSize: 11)),
        ]),
      ]),
    );
  }
}

// ── Create Segment Sheet ──────────────────────────────────────────────────────

class _CreateSegmentSheet extends StatefulWidget {
  final ValueChanged<SegmentDto> onCreated;
  final SegmentsApi api;
  const _CreateSegmentSheet({required this.onCreated, required this.api});

  @override
  State<_CreateSegmentSheet> createState() => _CreateSegmentSheetState();
}

class _CreateSegmentSheetState extends State<_CreateSegmentSheet> {
  final _name        = TextEditingController();
  final _description = TextEditingController();
  final _distance    = TextEditingController();
  final _startLat    = TextEditingController();
  final _startLon    = TextEditingController();
  final _endLat      = TextEditingController();
  final _endLon      = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _description, _distance, _startLat, _startLon, _endLat, _endLon]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _distance.text.isEmpty) return;
    setState(() => _saving = true);
    try {
      final seg = await widget.api.createSegment(
        name: _name.text.trim(),
        description: _description.text.trim().isEmpty ? null : _description.text.trim(),
        distanceMeters: double.parse(_distance.text),
        startLat: double.tryParse(_startLat.text) ?? 0,
        startLon: double.tryParse(_startLon.text) ?? 0,
        endLat: double.tryParse(_endLat.text) ?? 0,
        endLon: double.tryParse(_endLon.text) ?? 0,
      );
      widget.onCreated(seg);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Create Segment',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          _Field(_name, 'Segment name', TextInputType.text),
          const SizedBox(height: 10),
          _Field(_description, 'Description (optional)', TextInputType.text),
          const SizedBox(height: 10),
          _Field(_distance, 'Distance (meters)', TextInputType.number),
          const SizedBox(height: 12),
          const Text('Start Point',
              style: TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: _Field(_startLat, 'Latitude', TextInputType.number)),
            const SizedBox(width: 8),
            Expanded(child: _Field(_startLon, 'Longitude', TextInputType.number)),
          ]),
          const SizedBox(height: 10),
          const Text('End Point',
              style: TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: _Field(_endLat, 'Latitude', TextInputType.number)),
            const SizedBox(width: 8),
            Expanded(child: _Field(_endLon, 'Longitude', TextInputType.number)),
          ]),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 20, width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Create Segment',
                    style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ]),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController ctrl;
  final String hint;
  final TextInputType type;
  const _Field(this.ctrl, this.hint, this.type);

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: ctrl,
      keyboardType: type,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(hintText: hint),
    );
  }
}

// ── Season standings tab ──────────────────────────────────────────────────────

class _SeasonTab extends StatelessWidget {
  final SeasonStandings? season;
  const _SeasonTab({required this.season});

  @override
  Widget build(BuildContext context) {
    if (season == null) {
      return const Center(
        child: Text('No season data yet',
            style: TextStyle(color: Colors.white38)),
      );
    }

    final s = season!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
      children: [
        // Season header card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.accent.withAlpha(40), AppColors.card],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.accent.withAlpha(80)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.emoji_events, color: AppColors.accent, size: 20),
              const SizedBox(width: 8),
              Text(s.seasonName,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              _SeasonStat('${s.daysRemaining}', 'days left'),
              const SizedBox(width: 24),
              _SeasonStat('${s.totalSegments}', 'segments'),
              const SizedBox(width: 24),
              _SeasonStat('${s.leaderboard.length}', 'competitors'),
            ]),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: 1.0 - (s.daysRemaining / 31.0).clamp(0.0, 1.0),
                backgroundColor: Colors.white12,
                valueColor: const AlwaysStoppedAnimation(AppColors.accent),
                minHeight: 5,
              ),
            ),
          ]),
        ),
        const SizedBox(height: 16),

        const Text('Crown Hunters',
            style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text('Who holds the most crowns in ${s.seasonName}',
            style: const TextStyle(color: Colors.white38, fontSize: 12)),
        const SizedBox(height: 12),

        if (s.leaderboard.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: const Text('No crowns claimed yet this season.\nBe the first!',
                style: TextStyle(color: Colors.white38, fontSize: 13)),
          )
        else
          ...s.leaderboard.map((r) => _SeasonRow(ranker: r)),
      ],
    );
  }
}

class _SeasonStat extends StatelessWidget {
  final String value;
  final String label;
  const _SeasonStat(this.value, this.label);

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold)),
          Text(label,
              style: const TextStyle(color: Colors.white54, fontSize: 11)),
        ],
      );
}

class _SeasonRow extends StatelessWidget {
  final SeasonRanker ranker;
  const _SeasonRow({required this.ranker});

  @override
  Widget build(BuildContext context) {
    final isFirst = ranker.rank == 1;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: ranker.isCurrentUser
            ? AppColors.accent.withAlpha(20)
            : AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: ranker.isCurrentUser
              ? AppColors.accent.withAlpha(80)
              : AppColors.border,
        ),
      ),
      child: Row(children: [
        SizedBox(
          width: 32,
          child: isFirst
              ? const Icon(Icons.emoji_events,
                  color: AppColors.accent, size: 20)
              : Text('#${ranker.rank}',
                  style: const TextStyle(
                      color: Colors.white38, fontSize: 13)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            ranker.isCurrentUser
                ? 'You (${ranker.userName})'
                : ranker.userName,
            style: TextStyle(
              color: ranker.isCurrentUser ? Colors.white : Colors.white70,
              fontSize: 14,
              fontWeight: ranker.isCurrentUser
                  ? FontWeight.w600
                  : FontWeight.normal,
            ),
          ),
        ),
        Row(children: [
          Text('${ranker.crownsHeld}',
              style: const TextStyle(
                  color: AppColors.accent,
                  fontSize: 18,
                  fontWeight: FontWeight.bold)),
          const SizedBox(width: 4),
          const Icon(Icons.emoji_events,
              color: AppColors.accent, size: 14),
        ]),
      ]),
    );
  }
}
