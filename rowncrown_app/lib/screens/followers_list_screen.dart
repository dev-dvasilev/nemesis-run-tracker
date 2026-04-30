import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../services/social_api.dart';

class FollowersListScreen extends StatefulWidget {
  const FollowersListScreen({super.key});

  @override
  State<FollowersListScreen> createState() => _FollowersListScreenState();
}

class _FollowersListScreenState extends State<FollowersListScreen> {
  final _api = SocialApi();
  List<FollowerItem> _items = [];
  bool _loading = true;
  late String _mode;   // 'followers' | 'following'

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading) {
      final args = ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>;
      _mode = args['mode'] as String;
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final items = _mode == 'followers'
          ? await _api.getFollowers()
          : await _api.getFollowing();
      if (mounted) setState(() { _items = items; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleFollow(FollowerItem item) async {
    final was = item.isFollowing;
    setState(() => item.isFollowing = !was);
    try {
      if (was) {
        await _api.unfollow(item.userId);
      } else {
        await _api.follow(item.userId);
      }
    } catch (_) {
      if (mounted) setState(() => item.isFollowing = was);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _mode == 'followers' ? 'Followers' : 'Following';
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(title,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Center(
                  child: Text(
                    _mode == 'followers' ? 'No followers yet' : 'Not following anyone yet',
                    style: const TextStyle(color: Colors.white38),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  itemCount: _items.length,
                  itemBuilder: (_, i) => _FollowerTile(
                    item: _items[i],
                    onFollowToggle: () => _toggleFollow(_items[i]),
                    onTap: () => Navigator.pushNamed(
                        context, '/public-profile', arguments: _items[i].userId),
                  ),
                ),
    );
  }
}

class _FollowerTile extends StatelessWidget {
  final FollowerItem item;
  final VoidCallback onFollowToggle;
  final VoidCallback onTap;
  const _FollowerTile({required this.item, required this.onFollowToggle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final name = item.displayName?.isNotEmpty == true ? item.displayName! : item.userName;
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
            backgroundImage: item.avatarBase64 != null
                ? MemoryImage(base64Decode(item.avatarBase64!))
                : null,
            child: item.avatarBase64 == null
                ? Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: const TextStyle(
                        color: AppColors.accent, fontSize: 16, fontWeight: FontWeight.bold))
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
              Text('@${item.userName}',
                  style: const TextStyle(color: Colors.white38, fontSize: 12)),
            ]),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: onFollowToggle,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: item.isFollowing ? Colors.transparent : AppColors.accent,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: item.isFollowing ? Colors.white24 : AppColors.accent,
                ),
              ),
              child: Text(
                item.isFollowing ? 'Following' : 'Follow',
                style: TextStyle(
                  color: item.isFollowing ? Colors.white54 : Colors.black,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
