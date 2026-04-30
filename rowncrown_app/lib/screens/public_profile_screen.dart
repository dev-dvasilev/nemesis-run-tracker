import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../services/social_api.dart';
import '../utils/format.dart';

class PublicProfileScreen extends StatefulWidget {
  const PublicProfileScreen({super.key});

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  final _api = SocialApi();
  PublicProfile? _profile;
  List<Map<String, dynamic>> _runs = [];
  bool _loading = true;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_profile == null && _loading) {
      final userId = ModalRoute.of(context)!.settings.arguments as String;
      _load(userId);
    }
  }

  Future<void> _load(String userId) async {
    try {
      final results = await Future.wait([
        _api.getPublicProfile(userId),
        _api.getUserRuns(userId),
      ]);
      if (mounted) {
        setState(() {
          _profile = results[0] as PublicProfile;
          _runs    = results[1] as List<Map<String, dynamic>>;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _toggleFollow() async {
    final p = _profile;
    if (p == null) return;
    final wasFollowing = p.isFollowedByCurrentUser;
    setState(() => p.isFollowedByCurrentUser = !wasFollowing);
    try {
      if (wasFollowing) {
        await _api.unfollow(p.userId);
        if (mounted) setState(() { p.followerCount = p.followerCount - 1; });
      } else {
        await _api.follow(p.userId);
        if (mounted) setState(() { p.followerCount = p.followerCount + 1; });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          p.isFollowedByCurrentUser = wasFollowing;
          p.followerCount = wasFollowing ? p.followerCount + 1 : p.followerCount - 1;
        });
      }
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
        title: Text(
          _profile != null
              ? (_profile!.displayName?.isNotEmpty == true
                  ? _profile!.displayName!
                  : _profile!.userName)
              : 'Profile',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
              : _buildContent(),
    );
  }

  Widget _buildContent() {
    final p = _profile!;
    final name = p.displayName?.isNotEmpty == true ? p.displayName! : p.userName;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Avatar + name + bio + follow button
        Center(
          child: Column(children: [
            CircleAvatar(
              radius: 44,
              backgroundColor: AppColors.accent.withAlpha(40),
              backgroundImage: p.avatarBase64 != null
                  ? MemoryImage(base64Decode(p.avatarBase64!))
                  : null,
              child: p.avatarBase64 == null
                  ? Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                      style: const TextStyle(
                          color: AppColors.accent, fontSize: 36, fontWeight: FontWeight.bold))
                  : null,
            ),
            const SizedBox(height: 12),
            Text(name,
                style: const TextStyle(
                    color: Colors.white, fontSize: 22, fontWeight: FontWeight.w600)),
            Text('@${p.userName}',
                style: const TextStyle(color: Colors.white38, fontSize: 13)),
            if (p.bio != null && p.bio!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(p.bio!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white54, fontSize: 13)),
            ],
            const SizedBox(height: 16),

            // Follow button
            GestureDetector(
              onTap: _toggleFollow,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 10),
                decoration: BoxDecoration(
                  color: p.isFollowedByCurrentUser ? Colors.transparent : AppColors.accent,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: p.isFollowedByCurrentUser ? Colors.white24 : AppColors.accent,
                  ),
                ),
                child: Text(
                  p.isFollowedByCurrentUser ? 'Following' : 'Follow',
                  style: TextStyle(
                    color: p.isFollowedByCurrentUser ? Colors.white54 : Colors.black,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Follower / following counts
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _FollowCount(
                count: p.followerCount,
                label: 'Followers',
                onTap: () => Navigator.pushNamed(context, '/followers-list',
                    arguments: {'userId': p.userId, 'mode': 'followers'}),
              ),
              Container(
                  width: 1, height: 32, color: AppColors.border,
                  margin: const EdgeInsets.symmetric(horizontal: 24)),
              _FollowCount(
                count: p.followingCount,
                label: 'Following',
                onTap: () => Navigator.pushNamed(context, '/followers-list',
                    arguments: {'userId': p.userId, 'mode': 'following'}),
              ),
            ]),
          ]),
        ),

        const SizedBox(height: 24),

        // Stats row
        Row(children: [
          _StatCard('${p.runCount}', 'Runs'),
          const SizedBox(width: 10),
          _StatCard(formatKm(p.totalDistanceMeters), 'Total'),
          const SizedBox(width: 10),
          _StatCard('${p.crownCount}', 'Crowns'),
        ]),

        if (_runs.isNotEmpty) ...[
          const SizedBox(height: 24),
          const Text('Recent Runs',
              style: TextStyle(
                  color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          ..._runs.map((r) => _RunRow(run: r)),
        ],
      ]),
    );
  }
}

class _FollowCount extends StatelessWidget {
  final int count;
  final String label;
  final VoidCallback onTap;
  const _FollowCount({required this.count, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Column(children: [
          Text('$count',
              style: const TextStyle(
                  color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
          Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12)),
        ]),
      );
}

class _StatCard extends StatelessWidget {
  final String value;
  final String label;
  const _StatCard(this.value, this.label);

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(children: [
            Text(value,
                style: const TextStyle(
                    color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(color: Colors.white38, fontSize: 11)),
          ]),
        ),
      );
}

class _RunRow extends StatelessWidget {
  final Map<String, dynamic> run;
  const _RunRow({required this.run});

  @override
  Widget build(BuildContext context) {
    final dist = (run['distanceMeters'] as num?)?.toDouble() ?? 0;
    final dur  = run['durationSeconds'] as int? ?? 0;
    final pace = (run['averagePaceSecondsPerKm'] as num?)?.toDouble();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (run['title'] != null)
              Text(run['title'] as String,
                  style: const TextStyle(color: Colors.white, fontSize: 13,
                      fontWeight: FontWeight.w500)),
            Text(formatDate(DateTime.parse(run['startTimeUtc'] as String).toLocal()),
                style: const TextStyle(color: Colors.white38, fontSize: 11)),
          ]),
        ),
        Text(formatKm(dist),
            style: const TextStyle(
                color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
        const SizedBox(width: 16),
        Text(formatDuration(dur),
            style: const TextStyle(color: Colors.white54, fontSize: 13)),
        if (pace != null) ...[
          const SizedBox(width: 16),
          Text(formatPace(pace),
              style: const TextStyle(color: AppColors.accent, fontSize: 13)),
        ],
      ]),
    );
  }
}
