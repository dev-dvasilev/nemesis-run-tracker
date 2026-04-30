import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../services/social_api.dart';

class UserSearchScreen extends StatefulWidget {
  const UserSearchScreen({super.key});

  @override
  State<UserSearchScreen> createState() => _UserSearchScreenState();
}

class _UserSearchScreenState extends State<UserSearchScreen> {
  final _api = SocialApi();
  final _ctrl = TextEditingController();
  List<UserSearchResult> _results = [];
  bool _loading = false;
  Timer? _debounce;

  @override
  void dispose() {
    _ctrl.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String q) {
    _debounce?.cancel();
    if (q.trim().isEmpty) {
      setState(() => _results = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(q.trim()));
  }

  Future<void> _search(String q) async {
    setState(() => _loading = true);
    try {
      final results = await _api.searchUsers(q);
      if (mounted) setState(() => _results = results);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleFollow(UserSearchResult user) async {
    final wasFollowing = user.isFollowing;
    setState(() => user.isFollowing = !wasFollowing);
    try {
      if (wasFollowing) {
        await _api.unfollow(user.userId);
      } else {
        await _api.follow(user.userId);
      }
    } catch (_) {
      if (mounted) setState(() => user.isFollowing = wasFollowing);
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
        title: const Text('Find Runners',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        centerTitle: true,
      ),
      body: Column(children: [
        // Search field
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            controller: _ctrl,
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            onChanged: _onChanged,
            decoration: InputDecoration(
              hintText: 'Search by username or name…',
              prefixIcon: const Icon(Icons.search, color: Colors.white38, size: 20),
              suffixIcon: _ctrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, color: Colors.white38, size: 18),
                      onPressed: () {
                        _ctrl.clear();
                        setState(() => _results = []);
                      },
                    )
                  : null,
            ),
          ),
        ),
        // Results
        Expanded(child: _buildResults()),
      ]),
    );
  }

  Widget _buildResults() {
    if (_loading) return const Center(child: CircularProgressIndicator());

    if (_results.isEmpty && _ctrl.text.isNotEmpty) {
      return const Center(
        child: Text('No runners found', style: TextStyle(color: Colors.white38)),
      );
    }

    if (_results.isEmpty) {
      return const Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.search, size: 56, color: Colors.white24),
          SizedBox(height: 12),
          Text('Search for runners by username',
              style: TextStyle(color: Colors.white38, fontSize: 13)),
        ]),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      itemCount: _results.length,
      itemBuilder: (_, i) => _UserTile(
        user: _results[i],
        onFollowToggle: () => _toggleFollow(_results[i]),
        onTap: () => Navigator.pushNamed(context, '/public-profile',
            arguments: _results[i].userId),
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  final UserSearchResult user;
  final VoidCallback onFollowToggle;
  final VoidCallback onTap;
  const _UserTile({required this.user, required this.onFollowToggle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final name = user.displayName?.isNotEmpty == true ? user.displayName! : user.userName;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.accent.withAlpha(40),
            backgroundImage: user.avatarBase64 != null
                ? MemoryImage(base64Decode(user.avatarBase64!))
                : null,
            child: user.avatarBase64 == null
                ? Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: const TextStyle(
                        color: AppColors.accent,
                        fontSize: 16,
                        fontWeight: FontWeight.bold))
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
              Text('@${user.userName}',
                  style: const TextStyle(color: Colors.white38, fontSize: 12)),
            ]),
          ),
          const SizedBox(width: 10),
          _FollowButton(isFollowing: user.isFollowing, onTap: onFollowToggle),
        ]),
      ),
    );
  }
}

class _FollowButton extends StatelessWidget {
  final bool isFollowing;
  final VoidCallback onTap;
  const _FollowButton({required this.isFollowing, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isFollowing ? Colors.transparent : AppColors.accent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isFollowing ? Colors.white24 : AppColors.accent,
          ),
        ),
        child: Text(
          isFollowing ? 'Following' : 'Follow',
          style: TextStyle(
            color: isFollowing ? Colors.white54 : Colors.black,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
