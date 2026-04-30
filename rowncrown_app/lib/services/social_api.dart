import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';

class SocialApi {
  static final _base = ApiConfig.baseUrl;

  Future<Map<String, String>> _headers() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  // ── Follow / Unfollow ────────────────────────────────────────────────────

  Future<void> follow(String userId) async {
    final res = await http.post(
      Uri.parse('$_base/api/social/follow/$userId'),
      headers: await _headers(),
    );
    if (res.statusCode >= 400) throw Exception('Failed to follow: ${res.body}');
  }

  Future<void> unfollow(String userId) async {
    final res = await http.delete(
      Uri.parse('$_base/api/social/follow/$userId'),
      headers: await _headers(),
    );
    if (res.statusCode >= 400) throw Exception('Failed to unfollow: ${res.body}');
  }

  // ── Feed ─────────────────────────────────────────────────────────────────

  Future<List<FeedItem>> getFeed({int page = 1, int pageSize = 20}) async {
    final res = await http.get(
      Uri.parse('$_base/api/social/feed?page=$page&pageSize=$pageSize'),
      headers: await _headers(),
    );
    if (res.statusCode >= 400) throw Exception('Failed to load feed: ${res.body}');
    final list = jsonDecode(res.body) as List;
    return list.map((e) => FeedItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  // ── User search ──────────────────────────────────────────────────────────

  Future<List<UserSearchResult>> searchUsers(String q) async {
    final res = await http.get(
      Uri.parse('$_base/api/social/users/search?q=${Uri.encodeComponent(q)}'),
      headers: await _headers(),
    );
    if (res.statusCode >= 400) throw Exception('Search failed: ${res.body}');
    final list = jsonDecode(res.body) as List;
    return list.map((e) => UserSearchResult.fromJson(e as Map<String, dynamic>)).toList();
  }

  // ── Public profile ───────────────────────────────────────────────────────

  Future<PublicProfile> getPublicProfile(String userId) async {
    final res = await http.get(
      Uri.parse('$_base/api/social/profile/$userId'),
      headers: await _headers(),
    );
    if (res.statusCode >= 400) throw Exception('Failed to load profile: ${res.body}');
    return PublicProfile.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<List<Map<String, dynamic>>> getUserRuns(String userId, {int page = 1, int pageSize = 10}) async {
    final res = await http.get(
      Uri.parse('$_base/api/social/profile/$userId/runs?page=$page&pageSize=$pageSize'),
      headers: await _headers(),
    );
    if (res.statusCode >= 400) throw Exception('Failed to load runs: ${res.body}');
    return (jsonDecode(res.body) as List).cast<Map<String, dynamic>>();
  }

  // ── Followers / Following ────────────────────────────────────────────────

  Future<List<FollowerItem>> getFollowers() async {
    final res = await http.get(
      Uri.parse('$_base/api/social/followers'),
      headers: await _headers(),
    );
    if (res.statusCode >= 400) throw Exception('Failed: ${res.body}');
    final list = jsonDecode(res.body) as List;
    return list.map((e) => FollowerItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<FollowerItem>> getFollowing() async {
    final res = await http.get(
      Uri.parse('$_base/api/social/following'),
      headers: await _headers(),
    );
    if (res.statusCode >= 400) throw Exception('Failed: ${res.body}');
    final list = jsonDecode(res.body) as List;
    return list.map((e) => FollowerItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  // ── Reactions ────────────────────────────────────────────────────────────

  Future<void> reactToRun(String runId, String emoji) async {
    final res = await http.post(
      Uri.parse('$_base/api/runs/$runId/react'),
      headers: await _headers(),
      body: jsonEncode({'emoji': emoji}),
    );
    if (res.statusCode >= 400) throw Exception('Failed to react: ${res.body}');
  }

  Future<void> removeReaction(String runId) async {
    final res = await http.delete(
      Uri.parse('$_base/api/runs/$runId/react'),
      headers: await _headers(),
    );
    if (res.statusCode >= 400) throw Exception('Failed to remove reaction: ${res.body}');
  }
}

// ── DTOs ──────────────────────────────────────────────────────────────────────

class FeedItem {
  final String type; // "run" | "crown"
  final DateTime timestamp;
  final String authorUserId;
  final String authorDisplayName;
  final String authorUserName;
  final String? authorAvatarBase64;
  final String runId;
  final String? runTitle;
  final double distanceMeters;
  final int durationSeconds;
  final double? averagePaceSecondsPerKm;
  final double? elevationGainMeters;
  final String? segmentId;
  final String? segmentName;
  final double? segmentDistanceMeters;
  final List<ReactionSummary> reactions;
  String? currentUserReaction;

  FeedItem({
    required this.type,
    required this.timestamp,
    required this.authorUserId,
    required this.authorDisplayName,
    required this.authorUserName,
    this.authorAvatarBase64,
    required this.runId,
    this.runTitle,
    required this.distanceMeters,
    required this.durationSeconds,
    this.averagePaceSecondsPerKm,
    this.elevationGainMeters,
    this.segmentId,
    this.segmentName,
    this.segmentDistanceMeters,
    required this.reactions,
    this.currentUserReaction,
  });

  factory FeedItem.fromJson(Map<String, dynamic> j) => FeedItem(
        type:                    j['type'] as String? ?? 'run',
        timestamp:               DateTime.parse(j['timestamp'] as String),
        authorUserId:            j['authorUserId'] as String,
        authorDisplayName:       j['authorDisplayName'] as String? ?? '',
        authorUserName:          j['authorUserName'] as String? ?? '',
        authorAvatarBase64:      j['authorAvatarBase64'] as String?,
        runId:                   j['runId'] as String,
        runTitle:                j['runTitle'] as String?,
        distanceMeters:          (j['distanceMeters'] as num).toDouble(),
        durationSeconds:         j['durationSeconds'] as int,
        averagePaceSecondsPerKm: (j['averagePaceSecondsPerKm'] as num?)?.toDouble(),
        elevationGainMeters:     (j['elevationGainMeters'] as num?)?.toDouble(),
        segmentId:               j['segmentId'] as String?,
        segmentName:             j['segmentName'] as String?,
        segmentDistanceMeters:   (j['segmentDistanceMeters'] as num?)?.toDouble(),
        reactions: (j['reactions'] as List? ?? [])
            .map((e) => ReactionSummary.fromJson(e as Map<String, dynamic>))
            .toList(),
        currentUserReaction: j['currentUserReaction'] as String?,
      );
}

class ReactionSummary {
  final String emoji;
  final int count;
  ReactionSummary({required this.emoji, required this.count});
  factory ReactionSummary.fromJson(Map<String, dynamic> j) =>
      ReactionSummary(emoji: j['emoji'] as String, count: j['count'] as int);
}

class UserSearchResult {
  final String userId;
  final String userName;
  final String? displayName;
  final String? avatarBase64;
  bool isFollowing;

  UserSearchResult({
    required this.userId,
    required this.userName,
    this.displayName,
    this.avatarBase64,
    required this.isFollowing,
  });

  factory UserSearchResult.fromJson(Map<String, dynamic> j) => UserSearchResult(
        userId:       j['userId'] as String,
        userName:     j['userName'] as String,
        displayName:  j['displayName'] as String?,
        avatarBase64: j['avatarBase64'] as String?,
        isFollowing:  j['isFollowing'] as bool? ?? false,
      );
}

class PublicProfile {
  final String userId;
  final String userName;
  final String? displayName;
  final String? bio;
  final String? avatarBase64;
  final int runCount;
  final double totalDistanceMeters;
  final int crownCount;
  int followerCount;
  int followingCount;
  bool isFollowedByCurrentUser;

  PublicProfile({
    required this.userId,
    required this.userName,
    this.displayName,
    this.bio,
    this.avatarBase64,
    required this.runCount,
    required this.totalDistanceMeters,
    required this.crownCount,
    required this.followerCount,
    required this.followingCount,
    required this.isFollowedByCurrentUser,
  });

  factory PublicProfile.fromJson(Map<String, dynamic> j) => PublicProfile(
        userId:                   j['userId'] as String,
        userName:                 j['userName'] as String,
        displayName:              j['displayName'] as String?,
        bio:                      j['bio'] as String?,
        avatarBase64:             j['avatarBase64'] as String?,
        runCount:                 j['runCount'] as int,
        totalDistanceMeters:      (j['totalDistanceMeters'] as num).toDouble(),
        crownCount:               j['crownCount'] as int,
        followerCount:            j['followerCount'] as int,
        followingCount:           j['followingCount'] as int,
        isFollowedByCurrentUser:  j['isFollowedByCurrentUser'] as bool? ?? false,
      );
}

class FollowerItem {
  final String userId;
  final String userName;
  final String? displayName;
  final String? avatarBase64;
  bool isFollowing;

  FollowerItem({
    required this.userId,
    required this.userName,
    this.displayName,
    this.avatarBase64,
    required this.isFollowing,
  });

  factory FollowerItem.fromJson(Map<String, dynamic> j) => FollowerItem(
        userId:       j['userId'] as String,
        userName:     j['userName'] as String,
        displayName:  j['displayName'] as String?,
        avatarBase64: j['avatarBase64'] as String?,
        isFollowing:  j['isFollowing'] as bool? ?? false,
      );
}
