import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';

class NotificationsApi {
  static final _base = ApiConfig.baseUrl;

  Future<Map<String, String>> _headers() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<List<AppNotificationItem>> getNotifications({int pageSize = 30}) async {
    final res = await http.get(
      Uri.parse('$_base/api/notifications?pageSize=$pageSize'),
      headers: await _headers(),
    );
    if (res.statusCode >= 400) throw Exception('Failed: ${res.body}');
    final list = jsonDecode(res.body) as List;
    return list.map((e) => AppNotificationItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<int> getUnreadCount() async {
    final res = await http.get(
      Uri.parse('$_base/api/notifications/unread-count'),
      headers: await _headers(),
    );
    if (res.statusCode >= 400) return 0;
    return jsonDecode(res.body) as int;
  }

  Future<void> markAllRead() async {
    await http.post(
      Uri.parse('$_base/api/notifications/read-all'),
      headers: await _headers(),
    );
  }
}

class AppNotificationItem {
  final String id;
  final String type;
  final String actorId;
  final String actorUserName;
  final String actorDisplayName;
  final String? actorAvatarBase64;
  final String message;
  final bool isRead;
  final DateTime createdAt;
  bool isFollowingActor;

  AppNotificationItem({
    required this.id,
    required this.type,
    required this.actorId,
    required this.actorUserName,
    required this.actorDisplayName,
    this.actorAvatarBase64,
    required this.message,
    required this.isRead,
    required this.createdAt,
    required this.isFollowingActor,
  });

  factory AppNotificationItem.fromJson(Map<String, dynamic> j) => AppNotificationItem(
        id:                j['id'] as String,
        type:              j['type'] as String,
        actorId:           j['actorId'] as String,
        actorUserName:     j['actorUserName'] as String,
        actorDisplayName:  j['actorDisplayName'] as String? ?? '',
        actorAvatarBase64: j['actorAvatarBase64'] as String?,
        message:           j['message'] as String,
        isRead:            j['isRead'] as bool,
        createdAt:         DateTime.parse(j['createdAt'] as String),
        isFollowingActor:  j['isFollowingActor'] as bool? ?? false,
      );
}
