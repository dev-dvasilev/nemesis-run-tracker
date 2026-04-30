import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';

class RunApi {
  static final String _base = ApiConfig.baseUrl;
  final http.Client _client;
  RunApi({http.Client? client}) : _client = client ?? http.Client();

  Future<RunDto> createRun({
    required DateTime startTimeUtc,
    required DateTime endTimeUtc,
    required int durationSeconds,
    required double distanceMeters,
    double? averagePaceSecondsPerKm,
    double? elevationGainMeters,
    String? routePointsJson,
    String? title,
  }) async {
    final token = await _token();
    final res = await _client.post(
      Uri.parse('$_base/api/runs'),
      headers: _headers(token),
      body: jsonEncode({
        'startTimeUtc': startTimeUtc.toIso8601String(),
        'endTimeUtc': endTimeUtc.toIso8601String(),
        'durationSeconds': durationSeconds,
        'distanceMeters': distanceMeters,
        'averagePaceSecondsPerKm': averagePaceSecondsPerKm,
        'elevationGainMeters': elevationGainMeters,
        'routePointsJson': routePointsJson,
        'title': title,
      }),
    );
    _check(res);
    return RunDto.fromJson(jsonDecode(res.body));
  }

  Future<List<RunListItem>> getRuns({int page = 1, int pageSize = 20}) async {
    final token = await _token();
    final res = await _client.get(
      Uri.parse('$_base/api/runs?page=$page&pageSize=$pageSize'),
      headers: _headers(token),
    );
    _check(res);
    final list = jsonDecode(res.body) as List;
    return list.map((e) => RunListItem.fromJson(e)).toList();
  }

  Future<RacePredictor> getRacePredictor() async {
    final token = await _token();
    final res = await _client.get(
      Uri.parse('$_base/api/runs/race-predictor'),
      headers: _headers(token),
    );
    _check(res);
    return RacePredictor.fromJson(jsonDecode(res.body));
  }

  Future<List<GhostWaypoint>> getGhostData(String runId) async {
    final token = await _token();
    final res = await _client.get(
      Uri.parse('$_base/api/runs/$runId/ghost'),
      headers: _headers(token),
    );
    _check(res);
    return (jsonDecode(res.body) as List)
        .map((e) => GhostWaypoint.fromJson(e))
        .toList();
  }

  Future<RunSummary> getSummary() async {
    final token = await _token();
    final res = await _client.get(
      Uri.parse('$_base/api/runs/summary'),
      headers: _headers(token),
    );
    _check(res);
    return RunSummary.fromJson(jsonDecode(res.body));
  }

  Future<void> updateRun(String runId, {String? title, String? notes}) async {
    final token = await _token();
    final res = await _client.patch(
      Uri.parse('$_base/api/runs/$runId'),
      headers: _headers(token),
      body: jsonEncode({
        if (title != null) 'title': title,
        if (notes != null) 'notes': notes,
      }),
    );
    _check(res);
  }

  Future<List<AchievementItem>> getAchievements() async {
    final token = await _token();
    final res = await _client.get(
      Uri.parse('$_base/api/achievements'),
      headers: _headers(token),
    );
    _check(res);
    return (jsonDecode(res.body) as List)
        .map((e) => AchievementItem.fromJson(e))
        .toList();
  }

  Future<RunDetailDto> getRunDetail(String runId) async {
    final token = await _token();
    final res = await _client.get(
      Uri.parse('$_base/api/runs/$runId'),
      headers: _headers(token),
    );
    _check(res);
    return RunDetailDto.fromJson(jsonDecode(res.body));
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

class RunDto {
  final String id;
  final DateTime startTimeUtc;
  final DateTime endTimeUtc;
  final int durationSeconds;
  final double distanceMeters;
  final double? averagePaceSecondsPerKm;
  final DateTime createdAtUtc;

  RunDto({
    required this.id,
    required this.startTimeUtc,
    required this.endTimeUtc,
    required this.durationSeconds,
    required this.distanceMeters,
    required this.averagePaceSecondsPerKm,
    required this.createdAtUtc,
  });

  factory RunDto.fromJson(Map<String, dynamic> j) => RunDto(
        id: j['id'] as String,
        startTimeUtc: DateTime.parse(j['startTimeUtc']),
        endTimeUtc: DateTime.parse(j['endTimeUtc']),
        durationSeconds: j['durationSeconds'] as int,
        distanceMeters: (j['distanceMeters'] as num).toDouble(),
        averagePaceSecondsPerKm: j['averagePaceSecondsPerKm'] != null
            ? (j['averagePaceSecondsPerKm'] as num).toDouble()
            : null,
        createdAtUtc: DateTime.parse(j['createdAtUtc']),
      );
}

class RunListItem {
  final String id;
  final String? title;
  final DateTime startTimeUtc;
  final int durationSeconds;
  final double distanceMeters;
  final double? averagePaceSecondsPerKm;
  final double? elevationGainMeters;

  RunListItem({
    required this.id,
    this.title,
    required this.startTimeUtc,
    required this.durationSeconds,
    required this.distanceMeters,
    this.averagePaceSecondsPerKm,
    this.elevationGainMeters,
  });

  factory RunListItem.fromJson(Map<String, dynamic> j) => RunListItem(
        id: j['id'] as String,
        title: j['title'] as String?,
        startTimeUtc: DateTime.parse(j['startTimeUtc']),
        durationSeconds: j['durationSeconds'] as int,
        distanceMeters: (j['distanceMeters'] as num).toDouble(),
        averagePaceSecondsPerKm: j['averagePaceSecondsPerKm'] != null
            ? (j['averagePaceSecondsPerKm'] as num).toDouble()
            : null,
        elevationGainMeters: j['elevationGainMeters'] != null
            ? (j['elevationGainMeters'] as num).toDouble()
            : null,
      );
}

class RunSummary {
  final double todayDistanceMeters;
  final double weekDistanceMeters;
  final double monthDistanceMeters;
  final int totalRuns;
  final double totalDistanceMeters;
  final int totalDurationSeconds;
  final PersonalBest? best5K;
  final PersonalBest? best10K;
  final PersonalBest? bestHalfMarathon;
  final PersonalBest? bestMarathon;

  RunSummary({
    required this.todayDistanceMeters,
    required this.weekDistanceMeters,
    required this.monthDistanceMeters,
    required this.totalRuns,
    required this.totalDistanceMeters,
    required this.totalDurationSeconds,
    this.best5K,
    this.best10K,
    this.bestHalfMarathon,
    this.bestMarathon,
  });

  factory RunSummary.fromJson(Map<String, dynamic> j) => RunSummary(
        todayDistanceMeters: (j['todayDistanceMeters'] as num).toDouble(),
        weekDistanceMeters: (j['weekDistanceMeters'] as num).toDouble(),
        monthDistanceMeters: (j['monthDistanceMeters'] as num).toDouble(),
        totalRuns: j['totalRuns'] as int,
        totalDistanceMeters: (j['totalDistanceMeters'] as num).toDouble(),
        totalDurationSeconds: j['totalDurationSeconds'] as int,
        best5K: j['best5K'] != null ? PersonalBest.fromJson(j['best5K']) : null,
        best10K: j['best10K'] != null ? PersonalBest.fromJson(j['best10K']) : null,
        bestHalfMarathon: j['bestHalfMarathon'] != null
            ? PersonalBest.fromJson(j['bestHalfMarathon'])
            : null,
        bestMarathon: j['bestMarathon'] != null
            ? PersonalBest.fromJson(j['bestMarathon'])
            : null,
      );
}

class RacePredictor {
  final bool hasEnoughData;
  final double vdot;
  final String bestEffortDescription;
  final int? predicted5KSeconds;
  final int? predicted10KSeconds;
  final int? predictedHalfSeconds;
  final int? predictedFullSeconds;
  final TrainingZones? zones;

  RacePredictor({
    required this.hasEnoughData,
    required this.vdot,
    required this.bestEffortDescription,
    this.predicted5KSeconds,
    this.predicted10KSeconds,
    this.predictedHalfSeconds,
    this.predictedFullSeconds,
    this.zones,
  });

  factory RacePredictor.fromJson(Map<String, dynamic> j) => RacePredictor(
        hasEnoughData: j['hasEnoughData'] as bool,
        vdot: (j['vdot'] as num?)?.toDouble() ?? 0,
        bestEffortDescription: j['bestEffortDescription'] as String? ?? '',
        predicted5KSeconds: j['predicted5KSeconds'] as int?,
        predicted10KSeconds: j['predicted10KSeconds'] as int?,
        predictedHalfSeconds: j['predictedHalfSeconds'] as int?,
        predictedFullSeconds: j['predictedFullSeconds'] as int?,
        zones: j['zones'] != null ? TrainingZones.fromJson(j['zones']) : null,
      );
}

class TrainingZones {
  final int easyMinPace;
  final int easyMaxPace;
  final int marathonPace;
  final int thresholdPace;
  final int intervalPace;
  final int repetitionPace;

  TrainingZones({
    required this.easyMinPace,
    required this.easyMaxPace,
    required this.marathonPace,
    required this.thresholdPace,
    required this.intervalPace,
    required this.repetitionPace,
  });

  factory TrainingZones.fromJson(Map<String, dynamic> j) => TrainingZones(
        easyMinPace: j['easyMinPaceSecondsPerKm'] as int,
        easyMaxPace: j['easyMaxPaceSecondsPerKm'] as int,
        marathonPace: j['marathonPaceSecondsPerKm'] as int,
        thresholdPace: j['thresholdPaceSecondsPerKm'] as int,
        intervalPace: j['intervalPaceSecondsPerKm'] as int,
        repetitionPace: j['repetitionPaceSecondsPerKm'] as int,
      );
}

class GhostWaypoint {
  final double lat;
  final double lon;
  final int elapsedSeconds;

  GhostWaypoint({
    required this.lat,
    required this.lon,
    required this.elapsedSeconds,
  });

  factory GhostWaypoint.fromJson(Map<String, dynamic> j) => GhostWaypoint(
        lat: (j['lat'] as num).toDouble(),
        lon: (j['lon'] as num).toDouble(),
        elapsedSeconds: j['elapsedSeconds'] as int,
      );
}

class AchievementItem {
  final String id;
  final String name;
  final String description;
  final String icon;
  final bool isUnlocked;
  final DateTime? unlockedAt;

  AchievementItem({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.isUnlocked,
    this.unlockedAt,
  });

  factory AchievementItem.fromJson(Map<String, dynamic> j) => AchievementItem(
        id: j['id'] as String,
        name: j['name'] as String,
        description: j['description'] as String,
        icon: j['icon'] as String,
        isUnlocked: j['isUnlocked'] as bool,
        unlockedAt: j['unlockedAt'] != null ? DateTime.parse(j['unlockedAt']) : null,
      );
}

class RunDetailDto {
  final String id;
  final DateTime startTimeUtc;
  final DateTime endTimeUtc;
  final int durationSeconds;
  final double distanceMeters;
  final double? averagePaceSecondsPerKm;
  final String? title;
  final String? notes;
  final double? elevationGainMeters;
  final String? routePointsJson;
  final DateTime createdAtUtc;

  RunDetailDto({
    required this.id,
    required this.startTimeUtc,
    required this.endTimeUtc,
    required this.durationSeconds,
    required this.distanceMeters,
    this.averagePaceSecondsPerKm,
    this.title,
    this.notes,
    this.elevationGainMeters,
    this.routePointsJson,
    required this.createdAtUtc,
  });

  factory RunDetailDto.fromJson(Map<String, dynamic> j) => RunDetailDto(
        id: j['id'] as String,
        startTimeUtc: DateTime.parse(j['startTimeUtc']),
        endTimeUtc: DateTime.parse(j['endTimeUtc']),
        durationSeconds: j['durationSeconds'] as int,
        distanceMeters: (j['distanceMeters'] as num).toDouble(),
        averagePaceSecondsPerKm: j['averagePaceSecondsPerKm'] != null
            ? (j['averagePaceSecondsPerKm'] as num).toDouble()
            : null,
        title: j['title'] as String?,
        notes: j['notes'] as String?,
        elevationGainMeters: j['elevationGainMeters'] != null
            ? (j['elevationGainMeters'] as num).toDouble()
            : null,
        routePointsJson: j['routePointsJson'] as String?,
        createdAtUtc: DateTime.parse(j['createdAtUtc']),
      );
}

class PersonalBest {
  final int durationSeconds;
  final DateTime achievedAt;
  PersonalBest({required this.durationSeconds, required this.achievedAt});
  factory PersonalBest.fromJson(Map<String, dynamic> j) => PersonalBest(
        durationSeconds: j['durationSeconds'] as int,
        achievedAt: DateTime.parse(j['achievedAt']),
      );
}
