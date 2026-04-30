import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../services/social_api.dart';
import '../services/notifications_api.dart';
import '../utils/format.dart';
import '../widgets/shared/app_bottom_nav.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final _api    = SocialApi();
  final _notifApi = NotificationsApi();
  final List<FeedItem> _items = [];
  final _scroll = ScrollController();
  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _loadPage();
    _loadUnreadCount();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 200 &&
        !_loading && _hasMore) {
      _page++;
      _loadPage();
    }
  }

  Future<void> _loadPage() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final items = await _api.getFeed(page: _page, pageSize: 20);
      if (mounted) {
        setState(() {
          if (_page == 1) _items.clear();
          _items.addAll(items);
          _hasMore = items.length == 20;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    _page = 1;
    _hasMore = true;
    await _loadPage();
    _loadUnreadCount();
  }

  Future<void> _loadUnreadCount() async {
    try {
      final count = await _notifApi.getUnreadCount();
      if (mounted) setState(() => _unreadCount = count);
    } catch (_) {}
  }

  Future<void> _openNotifications() async {
    await Navigator.pushNamed(context, '/notifications');
    // Refresh badge after returning from notifications screen
    _loadUnreadCount();
  }

  void _handleReact(FeedItem item, String emoji) async {
    final prev = item.currentUserReaction;
    final isSame = prev == emoji;
    // Optimistic update
    setState(() => item.currentUserReaction = isSame ? null : emoji);
    try {
      if (isSame) {
        await _api.removeReaction(item.runId);
      } else {
        await _api.reactToRun(item.runId, emoji);
      }
    } catch (_) {
      if (mounted) setState(() => item.currentUserReaction = prev);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(children: [
          _buildHeader(),
          Expanded(child: _buildBody()),
        ]),
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: 1,
        onTabSelected: (i) {
          const routes = ['/home', '/feed', '/runs', '/crowns', '/profile'];
          if (i != 1) Navigator.pushReplacementNamed(context, routes[i]);
        },
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(children: [
        const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Feed',
              style: TextStyle(
                  color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
          Text('Runners you follow', style: TextStyle(color: Colors.white38, fontSize: 12)),
        ]),
        const Spacer(),
        IconButton(
          icon: const Icon(Icons.person_search_outlined, color: Colors.white54),
          tooltip: 'Find runners',
          onPressed: () => Navigator.pushNamed(context, '/user-search'),
        ),
        // Notification bell with badge
        Stack(
          clipBehavior: Clip.none,
          children: [
            IconButton(
              icon: const Icon(Icons.notifications_outlined, color: Colors.white54),
              tooltip: 'Notifications',
              onPressed: _openNotifications,
            ),
            if (_unreadCount > 0)
              Positioned(
                top: 6, right: 6,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                  decoration: const BoxDecoration(
                    color: Colors.redAccent,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    _unreadCount > 99 ? '99+' : '$_unreadCount',
                    style: const TextStyle(
                        color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        ),
      ]),
    );
  }

  Widget _buildBody() {
    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!_loading && _items.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.people_outline, size: 64, color: Colors.white24),
          const SizedBox(height: 12),
          const Text('No activity yet',
              style: TextStyle(color: Colors.white54, fontSize: 18)),
          const SizedBox(height: 4),
          const Text('Follow some runners to see their runs here',
              style: TextStyle(color: Colors.white38, fontSize: 13)),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => Navigator.pushNamed(context, '/user-search'),
            icon: const Icon(Icons.search, size: 16),
            label: const Text('Find Runners'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.accent,
              side: const BorderSide(color: AppColors.accent),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
            ),
          ),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      color: AppColors.accent,
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
        itemCount: _items.length + (_loading ? 1 : 0),
        itemBuilder: (ctx, i) {
          if (i == _items.length) {
            return const Center(
                child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
          }
          final item = _items[i];
          return item.type == 'crown'
              ? _CrownEventCard(item: item, onReact: _handleReact)
              : _RunCard(item: item, onReact: _handleReact);
        },
      ),
    );
  }
}

// ── Author header ─────────────────────────────────────────────────────────────

class _AuthorRow extends StatelessWidget {
  final FeedItem item;
  const _AuthorRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final name = item.authorDisplayName.isNotEmpty
        ? item.authorDisplayName
        : item.authorUserName;
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, '/public-profile',
          arguments: item.authorUserId),
      child: Row(children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: AppColors.accent.withAlpha(40),
          backgroundImage: item.authorAvatarBase64 != null
              ? MemoryImage(base64Decode(item.authorAvatarBase64!))
              : null,
          child: item.authorAvatarBase64 == null
              ? Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: const TextStyle(
                      color: AppColors.accent,
                      fontSize: 14,
                      fontWeight: FontWeight.bold))
              : null,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name,
                style: const TextStyle(
                    color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
            Text('@${item.authorUserName}',
                style: const TextStyle(color: Colors.white38, fontSize: 11)),
          ]),
        ),
        Text(_relativeTime(item.timestamp),
            style: const TextStyle(color: Colors.white38, fontSize: 11)),
      ]),
    );
  }

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}

// ── Reaction bar ──────────────────────────────────────────────────────────────

class _ReactionBar extends StatelessWidget {
  final FeedItem item;
  final void Function(FeedItem, String) onReact;
  const _ReactionBar({required this.item, required this.onReact});

  @override
  Widget build(BuildContext context) {
    return Row(children: ['🔥', '❤️', '👏'].map((emoji) {
      final count = item.reactions
          .where((r) => r.emoji == emoji)
          .fold(0, (sum, r) => sum + r.count);
      final selected = item.currentUserReaction == emoji;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: () => onReact(item, emoji),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.accent.withAlpha(30)
                  : Colors.white.withAlpha(8),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? AppColors.accent.withAlpha(120) : Colors.white12,
              ),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(emoji, style: const TextStyle(fontSize: 14)),
              if (count > 0) ...[
                const SizedBox(width: 4),
                Text('$count',
                    style: TextStyle(
                        color: selected ? AppColors.accent : Colors.white54,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ],
            ]),
          ),
        ),
      );
    }).toList());
  }
}

// ── Run card ──────────────────────────────────────────────────────────────────

class _RunCard extends StatelessWidget {
  final FeedItem item;
  final void Function(FeedItem, String) onReact;
  const _RunCard({required this.item, required this.onReact});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _AuthorRow(item: item),
        const SizedBox(height: 14),
        if (item.runTitle != null) ...[
          Text(item.runTitle!,
              style: const TextStyle(
                  color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
        ],
        Row(children: [
          _Stat('Distance', formatKm(item.distanceMeters), highlight: true),
          const SizedBox(width: 20),
          _Stat('Time', formatDuration(item.durationSeconds)),
          if (item.averagePaceSecondsPerKm != null) ...[
            const SizedBox(width: 20),
            _Stat('Pace', formatPace(item.averagePaceSecondsPerKm!)),
          ],
          if (item.elevationGainMeters != null) ...[
            const SizedBox(width: 20),
            _Stat('Elev', '${item.elevationGainMeters!.toStringAsFixed(0)} m'),
          ],
        ]),
        const SizedBox(height: 12),
        _ReactionBar(item: item, onReact: onReact),
      ]),
    );
  }
}

// ── Crown event card ──────────────────────────────────────────────────────────

class _CrownEventCard extends StatelessWidget {
  final FeedItem item;
  final void Function(FeedItem, String) onReact;
  const _CrownEventCard({required this.item, required this.onReact});

  @override
  Widget build(BuildContext context) {
    final segKm = item.segmentDistanceMeters != null
        ? ' · ${(item.segmentDistanceMeters! / 1000).toStringAsFixed(2)} km'
        : '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.accent.withAlpha(80)),
        gradient: LinearGradient(
          colors: [AppColors.card, AppColors.accent.withAlpha(12)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _AuthorRow(item: item),
        const SizedBox(height: 14),
        Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.accent.withAlpha(25),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.emoji_events, color: AppColors.accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Took the Crown!',
                  style: TextStyle(
                      color: AppColors.accent,
                      fontSize: 13,
                      fontWeight: FontWeight.bold)),
              Text('${item.segmentName ?? 'a segment'}$segKm',
                  style: const TextStyle(color: Colors.white70, fontSize: 13)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          _Stat('Distance', formatKm(item.distanceMeters), highlight: true),
          const SizedBox(width: 20),
          _Stat('Time', formatDuration(item.durationSeconds)),
          if (item.averagePaceSecondsPerKm != null) ...[
            const SizedBox(width: 20),
            _Stat('Pace', formatPace(item.averagePaceSecondsPerKm!)),
          ],
        ]),
        const SizedBox(height: 12),
        _ReactionBar(item: item, onReact: onReact),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;
  const _Stat(this.label, this.value, {this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.white38, fontSize: 11)),
      const SizedBox(height: 2),
      Text(value,
          style: TextStyle(
              color: highlight ? Colors.white : Colors.white70,
              fontSize: highlight ? 19 : 14,
              fontWeight: highlight ? FontWeight.bold : FontWeight.normal)),
    ]);
  }
}
