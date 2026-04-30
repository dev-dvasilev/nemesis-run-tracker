import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';

class TrainingPlanApi {
  static final String _base = ApiConfig.baseUrl;
  final http.Client _client;
  TrainingPlanApi({http.Client? client}) : _client = client ?? http.Client();

  Future<TrainingPlanDto?> getActivePlan() async {
    final token = await _token();
    final res = await _client.get(
      Uri.parse('$_base/api/training-plans/active'),
      headers: _headers(token),
    );
    if (res.statusCode == 404) return null;
    _check(res);
    return TrainingPlanDto.fromJson(jsonDecode(res.body));
  }

  Future<TrainingPlanDto> createPlan({
    required int goalType,      // 0=5K 1=10K 2=Half 3=Full
    required DateTime raceDate,
    List<int> runDays           = const [1, 3, 5, 7], // 1=Mon … 7=Sun
    int experienceLevel         = 1,    // 0=Beginner 1=Intermediate 2=Advanced
    double weeklyBaseKm         = 0,
  }) async {
    final token = await _token();
    final res = await _client.post(
      Uri.parse('$_base/api/training-plans'),
      headers: _headers(token),
      body: jsonEncode({
        'goalType':        goalType,
        'raceDate':        raceDate.toIso8601String(),
        'runDays':         runDays,
        'experienceLevel': experienceLevel,
        'weeklyBaseKm':    weeklyBaseKm,
      }),
    );
    _check(res);
    return TrainingPlanDto.fromJson(jsonDecode(res.body));
  }

  Future<RunFeedbackDto?> getRunFeedback(String runId) async {
    final token = await _token();
    final res = await _client.get(
      Uri.parse('$_base/api/training-plans/active/run-feedback/$runId'),
      headers: _headers(token),
    );
    if (res.statusCode == 404) return null;
    _check(res);
    return RunFeedbackDto.fromJson(jsonDecode(res.body));
  }

  Future<void> completeWorkout({
    required String planId,
    required String workoutId,
    String? runId,
    int? feelingRating,
  }) async {
    final token = await _token();
    final res = await _client.put(
      Uri.parse('$_base/api/training-plans/$planId/workouts/$workoutId/complete'),
      headers: _headers(token),
      body: jsonEncode({
        'runId': runId,
        if (feelingRating != null) 'feelingRating': feelingRating,
      }),
    );
    _check(res);
  }

  Future<AdaptationResult> adaptPlan() async {
    final token = await _token();
    final res = await _client.post(
      Uri.parse('$_base/api/training-plans/active/adapt'),
      headers: _headers(token),
    );
    _check(res);
    return AdaptationResult.fromJson(jsonDecode(res.body));
  }

  Future<void> deleteActivePlan() async {
    final token = await _token();
    final res = await _client.delete(
      Uri.parse('$_base/api/training-plans/active'),
      headers: _headers(token),
    );
    _check(res);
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

class TrainingPlanDto {
  final String id;
  final String goalType;
  final DateTime raceDate;
  final DateTime startDate;
  final int totalWeeks;
  final int currentWeek;
  final bool isActive;
  final int daysPerWeek;
  final int experienceLevel;
  final List<PlannedWorkoutDto> workouts;

  TrainingPlanDto({
    required this.id,
    required this.goalType,
    required this.raceDate,
    required this.startDate,
    required this.totalWeeks,
    required this.currentWeek,
    required this.isActive,
    required this.daysPerWeek,
    required this.experienceLevel,
    required this.workouts,
  });

  factory TrainingPlanDto.fromJson(Map<String, dynamic> j) => TrainingPlanDto(
        id:              j['id'] as String,
        goalType:        j['goalType'] as String,
        raceDate:        DateTime.parse(j['raceDate']),
        startDate:       DateTime.parse(j['startDate']),
        totalWeeks:      j['totalWeeks'] as int,
        currentWeek:     j['currentWeek'] as int,
        isActive:        j['isActive'] as bool,
        daysPerWeek:     j['daysPerWeek'] as int? ?? 4,
        experienceLevel: j['experienceLevel'] as int? ?? 1,
        workouts:        (j['workouts'] as List)
            .map((e) => PlannedWorkoutDto.fromJson(e))
            .toList(),
      );

  String get goalLabel {
    switch (goalType) {
      case 'FiveK':        return '5K';
      case 'TenK':         return '10K';
      case 'HalfMarathon': return 'Half Marathon';
      case 'FullMarathon': return 'Full Marathon';
      default:             return goalType;
    }
  }

  List<PlannedWorkoutDto> workoutsForWeek(int week) =>
      workouts.where((w) => w.weekNumber == week).toList()
        ..sort((a, b) => a.dayOfWeek.compareTo(b.dayOfWeek));
}

class PlannedWorkoutDto {
  final String id;
  final int weekNumber;
  final int dayOfWeek; // 1=Mon … 7=Sun
  final String workoutType;
  final double targetDistanceMeters;
  final int? targetPaceSecondsPerKm;
  final String description;
  final bool isCompleted;
  final String? completedRunId;

  PlannedWorkoutDto({
    required this.id,
    required this.weekNumber,
    required this.dayOfWeek,
    required this.workoutType,
    required this.targetDistanceMeters,
    this.targetPaceSecondsPerKm,
    required this.description,
    required this.isCompleted,
    this.completedRunId,
  });

  factory PlannedWorkoutDto.fromJson(Map<String, dynamic> j) => PlannedWorkoutDto(
        id: j['id'] as String,
        weekNumber: j['weekNumber'] as int,
        dayOfWeek: j['dayOfWeek'] as int,
        workoutType: j['workoutType'] as String,
        targetDistanceMeters: (j['targetDistanceMeters'] as num).toDouble(),
        targetPaceSecondsPerKm: j['targetPaceSecondsPerKm'] as int?,
        description: j['description'] as String? ?? '',
        isCompleted: j['isCompleted'] as bool,
        completedRunId: j['completedRunId'] as String?,
      );

  String get dayName {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return dayOfWeek >= 1 && dayOfWeek <= 7 ? days[dayOfWeek - 1] : '?';
  }

  String get distanceLabel {
    final km = targetDistanceMeters / 1000;
    return '${km.toStringAsFixed(km >= 10 ? 1 : 1)} km';
  }

  String? get paceLabel {
    if (targetPaceSecondsPerKm == null) return null;
    final min = targetPaceSecondsPerKm! ~/ 60;
    final sec = targetPaceSecondsPerKm! % 60;
    return "$min:${sec.toString().padLeft(2, '0')}/km";
  }
}

class RunFeedbackDto {
  final bool hasFeedback;
  final String? workoutType;
  final double? targetDistanceMeters;
  final double? actualDistanceMeters;
  final int? targetPaceSecondsPerKm;
  final int? actualPaceSecondsPerKm;
  final String message;
  final String emoji;
  final bool suggestAdapt;

  RunFeedbackDto({
    required this.hasFeedback,
    this.workoutType,
    this.targetDistanceMeters,
    this.actualDistanceMeters,
    this.targetPaceSecondsPerKm,
    this.actualPaceSecondsPerKm,
    required this.message,
    required this.emoji,
    required this.suggestAdapt,
  });

  factory RunFeedbackDto.fromJson(Map<String, dynamic> j) => RunFeedbackDto(
        hasFeedback:            j['hasFeedback'] as bool? ?? false,
        workoutType:            j['workoutType'] as String?,
        targetDistanceMeters:   (j['targetDistanceMeters'] as num?)?.toDouble(),
        actualDistanceMeters:   (j['actualDistanceMeters'] as num?)?.toDouble(),
        targetPaceSecondsPerKm: j['targetPaceSecondsPerKm'] as int?,
        actualPaceSecondsPerKm: j['actualPaceSecondsPerKm'] as int?,
        message:                j['message'] as String? ?? '',
        emoji:                  j['emoji'] as String? ?? '',
        suggestAdapt:           j['suggestAdapt'] as bool? ?? false,
      );
}

class AdaptationResult {
  final bool changed;
  final double adjustment;
  final String message;

  AdaptationResult({
    required this.changed,
    required this.adjustment,
    required this.message,
  });

  factory AdaptationResult.fromJson(Map<String, dynamic> j) => AdaptationResult(
        changed: j['changed'] as bool,
        adjustment: (j['adjustment'] as num).toDouble(),
        message: j['message'] as String,
      );
}
