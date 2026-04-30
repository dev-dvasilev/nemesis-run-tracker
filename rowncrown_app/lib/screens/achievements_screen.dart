import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../services/run_api.dart';
import '../utils/format.dart';

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  final _api = RunApi();
  List<AchievementItem> _achievements = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await _api.getAchievements();
      if (mounted) setState(() { _achievements = items; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final unlocked = _achievements.where((a) => a.isUnlocked).length;
    final total    = _achievements.length;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
              const Text('Achievements',
                  style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
            ]),
          ),

          if (!_loading && _error == null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(children: [
                Text('$unlocked / $total unlocked',
                    style: const TextStyle(color: Colors.white54, fontSize: 13)),
                const SizedBox(width: 12),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: total > 0 ? unlocked / total : 0,
                      backgroundColor: AppColors.border,
                      color: AppColors.accent,
                      minHeight: 6,
                    ),
                  ),
                ),
              ]),
            ),
          ],

          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
                    : RefreshIndicator(
                        onRefresh: _load,
                        color: AppColors.accent,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                          itemCount: _achievements.length,
                          itemBuilder: (_, i) => _AchievementCard(item: _achievements[i]),
                        ),
                      ),
          ),
        ]),
      ),
    );
  }
}

class _AchievementCard extends StatelessWidget {
  final AchievementItem item;
  const _AchievementCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final locked = !item.isUnlocked;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: locked ? AppColors.border : AppColors.accent.withAlpha(80),
        ),
      ),
      child: Row(children: [
        // Icon badge
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: locked
                ? AppColors.border.withAlpha(80)
                : AppColors.accent.withAlpha(25),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Center(
            child: Text(
              locked ? '🔒' : item.icon,
              style: const TextStyle(fontSize: 26),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              item.name,
              style: TextStyle(
                color: locked ? Colors.white38 : Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              item.description,
              style: TextStyle(
                color: locked ? Colors.white24 : Colors.white54,
                fontSize: 12,
              ),
            ),
            if (item.isUnlocked && item.unlockedAt != null) ...[
              const SizedBox(height: 4),
              Text(
                'Earned ${formatDate(item.unlockedAt!.toLocal())}',
                style: const TextStyle(color: AppColors.accent, fontSize: 11),
              ),
            ],
          ]),
        ),
        if (item.isUnlocked)
          const Icon(Icons.check_circle, color: AppColors.accent, size: 20),
      ]),
    );
  }
}
