import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_colors.dart';
import '../services/run_api.dart';
import '../services/auth_api.dart';
import '../services/social_api.dart';
import '../utils/format.dart';
import '../widgets/shared/app_bottom_nav.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _runApi    = RunApi();
  final _authApi   = AuthApi();
  final _socialApi = SocialApi();
  RunSummary? _summary;
  ProfileData? _profile;
  bool _loading = true;
  String _userName = '';
  int _followerCount = 0;
  int _followingCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('user_name') ?? '';
    try {
      final results = await Future.wait([
        _runApi.getSummary(),
        _authApi.getProfile(),
        _socialApi.getFollowers(),
        _socialApi.getFollowing(),
      ]);
      if (mounted) {
        setState(() {
          _summary        = results[0] as RunSummary;
          _profile        = results[1] as ProfileData;
          _followerCount  = (results[2] as List).length;
          _followingCount = (results[3] as List).length;
          _userName = (_profile?.displayName?.isNotEmpty == true
              ? _profile!.displayName!
              : _profile?.userName ?? name);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() { _userName = name; _loading = false; });
    }
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('user_name');
    if (mounted) Navigator.pushReplacementNamed(context, '/login');
  }

  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 60, maxWidth: 400);
    if (image == null) return;
    final bytes = await File(image.path).readAsBytes();
    final b64 = base64Encode(bytes);
    try {
      final updated = await _authApi.updateProfile(
        displayName: _profile?.displayName,
        bio: _profile?.bio,
        avatarBase64: b64,
      );
      if (mounted) setState(() => _profile = updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to upload avatar: $e')));
      }
    }
  }

  void _showEditProfile() {
    final displayNameCtrl = TextEditingController(text: _profile?.displayName ?? '');
    final bioCtrl = TextEditingController(text: _profile?.bio ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 40, height: 4,
            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 16),
          const Text('Edit Profile',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          TextField(
            controller: displayNameCtrl,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(labelText: 'Display Name'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: bioCtrl,
            style: const TextStyle(color: Colors.white),
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Bio'),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () async {
                final nav = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);
                try {
                  final updated = await _authApi.updateProfile(
                    displayName: displayNameCtrl.text.trim(),
                    bio: bioCtrl.text.trim(),
                  );
                  if (!mounted) return;
                  setState(() {
                    _profile = updated;
                    _userName = updated.displayName?.isNotEmpty == true
                        ? updated.displayName!
                        : updated.userName;
                  });
                  nav.pop();
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Profile updated!'), backgroundColor: Color(0xFF4CAF50)),
                  );
                } catch (e) {
                  messenger.showSnackBar(SnackBar(content: Text('Failed: $e')));
                }
              },
              child: const Text('Save'),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(children: [
          _buildHeader(),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _buildContent(),
          ),
        ]),
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: 4,
        onTabSelected: (i) => _navigate(context, i),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(children: [
        const Text('Profile',
            style: TextStyle(
                color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
        const Spacer(),
        IconButton(
          icon: const Icon(Icons.edit_outlined, color: Colors.white54),
          tooltip: 'Edit profile',
          onPressed: _showEditProfile,
        ),
        IconButton(
          icon: const Icon(Icons.logout, color: Colors.white54),
          tooltip: 'Log out',
          onPressed: _logout,
        ),
      ]),
    );
  }

  Widget _buildContent() {
    final s = _summary;
    final bio = _profile?.bio;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Avatar + name
        Center(
          child: Column(children: [
            GestureDetector(
              onTap: _pickAvatar,
              child: Stack(children: [
                CircleAvatar(
                  radius: 44,
                  backgroundColor: AppColors.accent.withAlpha(40),
                  backgroundImage: _profile?.avatarBase64 != null
                      ? MemoryImage(base64Decode(_profile!.avatarBase64!))
                      : null,
                  child: _profile?.avatarBase64 == null
                      ? Text(
                          _userName.isNotEmpty ? _userName[0].toUpperCase() : '?',
                          style: const TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.bold,
                              color: AppColors.accent),
                        )
                      : null,
                ),
                Positioned(
                  bottom: 0, right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.camera_alt, size: 14, color: Colors.black),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            Text(_userName,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            if (bio != null && bio.isNotEmpty)
              Text(bio, style: const TextStyle(color: Colors.white54, fontSize: 14), textAlign: TextAlign.center)
            else
              const Text('Runner', style: TextStyle(color: Colors.white38, fontSize: 14)),
            const SizedBox(height: 16),
            // Follower / following counts
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _FollowCount(
                count: _followerCount,
                label: 'Followers',
                onTap: () => Navigator.pushNamed(context, '/followers-list',
                    arguments: {'userId': _profile?.userId ?? '', 'mode': 'followers'}),
              ),
              Container(width: 1, height: 32, color: AppColors.border, margin: const EdgeInsets.symmetric(horizontal: 24)),
              _FollowCount(
                count: _followingCount,
                label: 'Following',
                onTap: () => Navigator.pushNamed(context, '/followers-list',
                    arguments: {'userId': _profile?.userId ?? '', 'mode': 'following'}),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 20),

        // Stats grid
        const _SectionTitle('Overall Stats'),
        const SizedBox(height: 12),
        if (s != null)
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.8,
            children: [
              _StatTile('Total Runs', '${s.totalRuns}', Icons.directions_run),
              _StatTile('Total Distance',
                  formatKm(s.totalDistanceMeters), Icons.straighten),
              _StatTile('Total Time',
                  formatDuration(s.totalDurationSeconds), Icons.timer),
              _StatTile('This Week',
                  formatKm(s.weekDistanceMeters), Icons.calendar_today),
            ],
          )
        else
          const _EmptyCard('No runs recorded yet'),

        const SizedBox(height: 24),

        // Personal bests
        const _SectionTitle('Personal Bests'),
        const SizedBox(height: 12),
        if (s != null)
          Column(children: [
            _PBRow('5K',            s.best5K),
            _PBRow('10K',           s.best10K),
            _PBRow('Half Marathon', s.bestHalfMarathon),
            _PBRow('Marathon',      s.bestMarathon),
          ])
        else
          const _EmptyCard('Complete runs to unlock personal bests'),

        const SizedBox(height: 24),

        // Training plan shortcut
        const _SectionTitle('Training'),
        const SizedBox(height: 12),
        _ActionCard(
          icon: Icons.event_note,
          title: 'My Training Plan',
          subtitle: 'View your marathon prep schedule',
          onTap: () => Navigator.pushNamed(context, '/training-plan'),
        ),
        const SizedBox(height: 10),
        _ActionCard(
          icon: Icons.emoji_events,
          title: 'My Crowns',
          subtitle: 'Segments where you hold the record',
          onTap: () => Navigator.pushNamed(context, '/crowns'),
        ),
        const SizedBox(height: 10),
        _ActionCard(
          icon: Icons.military_tech,
          title: 'Achievements',
          subtitle: 'Badges earned from your runs',
          onTap: () => Navigator.pushNamed(context, '/achievements'),
        ),
        const SizedBox(height: 10),
        _ActionCard(
          icon: Icons.settings_outlined,
          title: 'Settings',
          subtitle: 'Units, preferences',
          onTap: () => Navigator.pushNamed(context, '/settings'),
        ),
        const SizedBox(height: 10),
        _ActionCard(
          icon: Icons.person_search_outlined,
          title: 'Find Runners',
          subtitle: 'Search and follow other athletes',
          onTap: () => Navigator.pushNamed(context, '/user-search'),
        ),
      ]),
    );
  }

  void _navigate(BuildContext ctx, int index) {
    const routes = ['/home', '/feed', '/runs', '/crowns', '/profile'];
    if (index != 4) Navigator.pushReplacementNamed(ctx, routes[index]);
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

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _StatTile(this.label, this.value, this.icon);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: AppColors.accent, size: 18),
        const Spacer(),
        Text(value,
            style: const TextStyle(
                color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
        Text(label,
            style: const TextStyle(color: Colors.white38, fontSize: 11)),
      ]),
    );
  }
}

class _PBRow extends StatelessWidget {
  final String label;
  final PersonalBest? pb;
  const _PBRow(this.label, this.pb);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(children: [
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 14)),
        const Spacer(),
        pb != null
            ? Text(formatDuration(pb!.durationSeconds),
                style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 16,
                    fontWeight: FontWeight.bold))
            : const Text('—', style: TextStyle(color: Colors.white38)),
      ]),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  final String message;
  const _EmptyCard(this.message);
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(message,
          style: const TextStyle(color: Colors.white38, fontSize: 13)),
    );
  }
}

class _FollowCount extends StatelessWidget {
  final int count;
  final String label;
  final VoidCallback onTap;
  const _FollowCount({required this.count, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(children: [
        Text('$count',
            style: const TextStyle(
                color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
        Text(label,
            style: const TextStyle(color: Colors.white54, fontSize: 12)),
      ]),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _ActionCard({required this.icon, required this.title,
      required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.accent.withAlpha(30),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppColors.accent, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600)),
              Text(subtitle,
                  style: const TextStyle(color: Colors.white38, fontSize: 12)),
            ]),
          ),
          const Icon(Icons.chevron_right, color: Colors.white38),
        ]),
      ),
    );
  }
}
