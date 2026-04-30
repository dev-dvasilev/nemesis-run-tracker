import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';

class SegmentsApi {
  static final String _base = ApiConfig.baseUrl;
  final http.Client _client;
  SegmentsApi({http.Client? client}) : _client = client ?? http.Client();

  Future<List<SegmentDto>> getSegments() async {
    final token = await _token();
    final res = await _client.get(
      Uri.parse('$_base/api/segments'),
      headers: _headers(token),
    );
    _check(res);
    return (jsonDecode(res.body) as List).map((e) => SegmentDto.fromJson(e)).toList();
  }


  Future<SeasonStandings> getSeasonStandings() async {
    final token = await _token();
    final res = await _client.get(
      Uri.parse('$_base/api/segments/season'),
      headers: _headers(token),
    );
    _check(res);
    return SeasonStandings.fromJson(jsonDecode(res.body));
  }

  Future<List<SegmentLeaderEntry>> getLeaderboard(String segmentId,
      {bool seasonOnly = false}) async {
    final token = await _token();
    final url = seasonOnly
        ? '$_base/api/segments/$segmentId/leaderboard?season=current'
        : '$_base/api/segments/$segmentId/leaderboard';
    final res = await _client.get(Uri.parse(url), headers: _headers(token));
    _check(res);
    return (jsonDecode(res.body) as List)
        .map((e) => SegmentLeaderEntry.fromJson(e))
        .toList();
  }

  Future<List<SegmentDto>> getMyCrowns() async {
    final token = await _token();
    final res = await _client.get(
      Uri.parse('$_base/api/segments/my-crowns'),
      headers: _headers(token),
    );
    _check(res);
    return (jsonDecode(res.body) as List).map((e) => SegmentDto.fromJson(e)).toList();
  }

  Future<SegmentDto> createSegment({
    required String name,
    String? description,
    required double distanceMeters,
    required double startLat,
    required double startLon,
    required double endLat,
    required double endLon,
  }) async {
    final token = await _token();
    final res = await _client.post(
      Uri.parse('$_base/api/segments'),
      headers: _headers(token),
      body: jsonEncode({
        'name': name,
        'description': description,
        'distanceMeters': distanceMeters,
        'startLat': startLat,
        'startLon': startLon,
        'endLat': endLat,
        'endLon': endLon,
      }),
    );
    _check(res);
    return SegmentDto.fromJson(jsonDecode(res.body));
  }

  Future<bool> logEffort({
    required String segmentId,
    String? runId,
    required int durationSeconds,
    double? averagePaceSecondsPerKm,
  }) async {
    final token = await _token();
    final res = await _client.post(
      Uri.parse('$_base/api/segments/$segmentId/efforts'),
      headers: _headers(token),
      body: jsonEncode({
        'runId': runId,
        'durationSeconds': durationSeconds,
        'averagePaceSecondsPerKm': averagePaceSecondsPerKm,
      }),
    );
    _check(res);
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    return json['isNewCrown'] as bool? ?? false;
  }

  Future<String?> _token() async {
    final p = await SharedPreferences.getInstance();
    return p.getString('auth_token');
  }

  Map<String, String> _headers(String? token) => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  void _check(http.Response res) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('HTTP ${res.statusCode}: ${res.body}');
    }
  }
}

// ── DTOs ──────────────────────────────────────────────────────────────────────

class SegmentDto {
  final String id;
  final String name;
  final String? description;
  final double distanceMeters;
  final double startLat;
  final double startLon;
  final double endLat;
  final double endLon;
  final SegmentLeaderEntry? crownHolder;
  final int effortCount;
  final bool isMySegment;

  SegmentDto({
    required this.id,
    required this.name,
    this.description,
    required this.distanceMeters,
    required this.startLat,
    required this.startLon,
    required this.endLat,
    required this.endLon,
    this.crownHolder,
    required this.effortCount,
    required this.isMySegment,
  });

  factory SegmentDto.fromJson(Map<String, dynamic> j) => SegmentDto(
        id: j['id'] as String,
        name: j['name'] as String,
        description: j['description'] as String?,
        distanceMeters: (j['distanceMeters'] as num).toDouble(),
        startLat: (j['startLat'] as num).toDouble(),
        startLon: (j['startLon'] as num).toDouble(),
        endLat: (j['endLat'] as num).toDouble(),
        endLon: (j['endLon'] as num).toDouble(),
        crownHolder: j['crownHolder'] != null
            ? SegmentLeaderEntry.fromJson(j['crownHolder'])
            : null,
        effortCount: j['effortCount'] as int,
        isMySegment: j['isMySegment'] as bool,
      );

  String get distanceLabel {
    final km = distanceMeters / 1000;
    return '${km.toStringAsFixed(1)} km';
  }
}

class SegmentLeaderEntry {
  final int rank;
  final String userId;
  final String userName;
  final int durationSeconds;
  final double? averagePaceSecondsPerKm;
  final DateTime recordedAt;
  final bool isCurrentUser;

  SegmentLeaderEntry({
    required this.rank,
    required this.userId,
    required this.userName,
    required this.durationSeconds,
    this.averagePaceSecondsPerKm,
    required this.recordedAt,
    required this.isCurrentUser,
  });

  factory SegmentLeaderEntry.fromJson(Map<String, dynamic> j) => SegmentLeaderEntry(
        rank: j['rank'] as int,
        userId: j['userId'] as String,
        userName: j['userName'] as String,
        durationSeconds: j['durationSeconds'] as int,
        averagePaceSecondsPerKm: j['averagePaceSecondsPerKm'] != null
            ? (j['averagePaceSecondsPerKm'] as num).toDouble()
            : null,
        recordedAt: DateTime.parse(j['recordedAt']),
        isCurrentUser: j['isCurrentUser'] as bool,
      );

  String get durationLabel {
    final h = durationSeconds ~/ 3600;
    final m = (durationSeconds % 3600) ~/ 60;
    final s = durationSeconds % 60;
    if (h > 0) return '${h}h ${m}m ${s}s';
    if (m > 0) return '${m}m ${s}s';
    return '${s}s';
  }
}

class SeasonStandings {
  final String seasonName;
  final DateTime seasonStart;
  final DateTime seasonEnd;
  final int daysRemaining;
  final int totalSegments;
  final List<SeasonRanker> leaderboard;

  SeasonStandings({
    required this.seasonName,
    required this.seasonStart,
    required this.seasonEnd,
    required this.daysRemaining,
    required this.totalSegments,
    required this.leaderboard,
  });

  factory SeasonStandings.fromJson(Map<String, dynamic> j) => SeasonStandings(
        seasonName: j['seasonName'] as String,
        seasonStart: DateTime.parse(j['seasonStart']),
        seasonEnd: DateTime.parse(j['seasonEnd']),
        daysRemaining: j['daysRemaining'] as int,
        totalSegments: j['totalSegments'] as int,
        leaderboard: (j['leaderboard'] as List)
            .map((e) => SeasonRanker.fromJson(e))
            .toList(),
      );
}

class SeasonRanker {
  final int rank;
  final String userId;
  final String userName;
  final int crownsHeld;
  final bool isCurrentUser;

  SeasonRanker({
    required this.rank,
    required this.userId,
    required this.userName,
    required this.crownsHeld,
    required this.isCurrentUser,
  });

  factory SeasonRanker.fromJson(Map<String, dynamic> j) => SeasonRanker(
        rank: j['rank'] as int,
        userId: j['userId'] as String,
        userName: j['userName'] as String,
        crownsHeld: j['crownsHeld'] as int,
        isCurrentUser: j['isCurrentUser'] as bool,
      );
}
