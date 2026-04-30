import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

class HomeStatsRow extends StatelessWidget {
  final String today;
  final String thisWeek;
  final String crowns;

  const HomeStatsRow({
    super.key,
    required this.today,
    required this.thisWeek,
    required this.crowns,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _StatCard(title: 'Today',     value: today)),
        const SizedBox(width: 8),
        Expanded(child: _StatCard(title: 'This Week', value: thisWeek)),
        const SizedBox(width: 8),
        Expanded(child: _StatCard(title: 'Crowns',    value: crowns)),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  const _StatCard({required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 6),
          Text(value,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
