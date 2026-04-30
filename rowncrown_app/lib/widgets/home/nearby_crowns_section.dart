import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../services/segments_api.dart';

class NearbyCrownsSection extends StatefulWidget {
  const NearbyCrownsSection({super.key});

  @override
  State<NearbyCrownsSection> createState() => _NearbyCrownsSectionState();
}

class _NearbyCrownsSectionState extends State<NearbyCrownsSection> {
  final _api = SegmentsApi();
  List<SegmentDto> _segments = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final segments = await _api.getSegments();
      if (mounted) setState(() { _segments = segments.take(5).toList(); _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Nearby Crowns',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_segments.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('No segments yet', style: TextStyle(color: Colors.white38, fontSize: 13)),
            )
          else
            ..._segments.map((s) => _CrownItem(segment: s)),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => Navigator.pushReplacementNamed(context, '/crowns'),
            child: const Text(
              'View all segments \u2192',
              style: TextStyle(
                color: AppColors.accent,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CrownItem extends StatelessWidget {
  final SegmentDto segment;
  const _CrownItem({required this.segment});

  @override
  Widget build(BuildContext context) {
    final holder = segment.crownHolder;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  segment.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${segment.distanceLabel} \u00b7 ${segment.effortCount} efforts',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
          ),
          if (holder != null) ...[
            const Icon(Icons.emoji_events_outlined, color: AppColors.accent, size: 18),
            const SizedBox(width: 4),
            Text(
              holder.userName,
              style: const TextStyle(color: AppColors.accent, fontSize: 12),
            ),
          ] else
            const Text('No crown', style: TextStyle(color: Colors.white38, fontSize: 12)),
        ],
      ),
    );
  }
}
