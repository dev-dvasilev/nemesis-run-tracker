import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../services/notifications_api.dart';
import '../services/social_api.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _api       = NotificationsApi();
  final _socialApi = SocialApi();
  List<AppNotificationItem> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final items = await _api.getNotifications();
      if (mounted) setState(() { _items = items; _loading = false; });
      // Mark all as read in background
      _api.markAllRead();
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleFollow(AppNotificationItem n) async {
    final was = n.isFollowingActor;
    setState(() => n.isFollowingActor = !was);
    try {
      if (was) {
        await _socialApi.unfollow(n.actorId);
      } else {
        await _socialApi.follow(n.actorId);
      }
    } catch (_) {
      if (mounted) setState(() => n.isFollowingActor = was);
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
        title: const Text('Notifications',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? const Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.notifications_none, size: 64, color: Colors.white24),
                    SizedBox(height: 12),
                    Text('No notifications yet',
                        style: TextStyle(color: Colors.white54, fontSize: 16)),
                    SizedBox(height: 4),
                    Text('When someone follows you, you\'ll see it here',
                        style: TextStyle(color: Colors.white38, fontSize: 13)),
                  ]),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  color: AppColors.accent,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    itemCount: _items.length,
                    itemBuilder: (_, i) => _NotificationTile(
                      item: _items[i],
                      onFollowToggle: () => _toggleFollow(_items[i]),
                      onTap: () => Navigator.pushNamed(
                          context, '/public-profile',
                          arguments: _items[i].actorId),
                    ),
                  ),
                ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final AppNotificationItem item;
  final VoidCallback onFollowToggle;
  final VoidCallback onTap;
  const _NotificationTile({
    required this.item,
    required this.onFollowToggle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final name = item.actorDisplayName.isNotEmpty
        ? item.actorDisplayName
        : item.actorUserName;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: item.isRead ? AppColors.card : AppColors.accent.withAlpha(12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: item.isRead ? AppColors.border : AppColors.accent.withAlpha(60),
          ),
        ),
        child: Row(children: [
          // Avatar
          Stack(children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: AppColors.accent.withAlpha(40),
              backgroundImage: item.actorAvatarBase64 != null
                  ? MemoryImage(base64Decode(item.actorAvatarBase64!))
                  : null,
              child: item.actorAvatarBase64 == null
                  ? Text(
                      name.isNotEmpty ? name[0].toUpperCase() : '?',
                      style: const TextStyle(
                          color: AppColors.accent,
                          fontSize: 16,
                          fontWeight: FontWeight.bold),
                    )
                  : null,
            ),
            // Type badge
            Positioned(
              bottom: 0, right: 0,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.person_add, size: 10, color: Colors.black),
              ),
            ),
          ]),

          const SizedBox(width: 12),

          // Message + time
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.message,
                  style: TextStyle(
                      color: item.isRead ? Colors.white70 : Colors.white,
                      fontSize: 13,
                      fontWeight: item.isRead ? FontWeight.normal : FontWeight.w600)),
              const SizedBox(height: 3),
              Text(_relativeTime(item.createdAt),
                  style: const TextStyle(color: Colors.white38, fontSize: 11)),
            ]),
          ),

          const SizedBox(width: 10),

          // Follow back button (only for follow notifications)
          if (item.type == 'follow')
            GestureDetector(
              onTap: onFollowToggle,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: item.isFollowingActor ? Colors.transparent : AppColors.accent,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: item.isFollowingActor ? Colors.white24 : AppColors.accent,
                  ),
                ),
                child: Text(
                  item.isFollowingActor ? 'Following' : 'Follow',
                  style: TextStyle(
                    color: item.isFollowingActor ? Colors.white54 : Colors.black,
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

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}
