import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';

class AuthResult {
  final String token;
  final String userId;
  final String userName;
  final String email;

  AuthResult({
    required this.token,
    required this.userId,
    required this.userName,
    required this.email,
  });

  factory AuthResult.fromJson(Map<String, dynamic> json) {
    return AuthResult(
      token: json['token'] as String,
      userId: json['userId'] as String,
      userName: json['userName'] as String,
      email: json['email'] as String,
    );
  }
}

class AuthApi {
  final String _baseUrl = ApiConfig.baseUrl;

  Future<AuthResult> register({
    required String userName,
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('$_baseUrl/api/auth/register');

    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'userName': userName,
        'email': email,
        'password': password,
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final result = AuthResult.fromJson(data);
      await _storeToken(result.token);
      return result;
    } else {
      throw Exception('Registration failed: ${response.body}');
    }
  }

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('$_baseUrl/api/auth/login');

    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'password': password,
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final result = AuthResult.fromJson(data);
      await _storeToken(result.token);
      return result;
    } else {
      throw Exception('Login failed: ${response.body}');
    }
  }

  Future<AuthResult> socialLogin({
    required String provider,
    required String idToken,
    String? email,
    String? displayName,
  }) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/api/auth/social'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'provider':    provider,
        'idToken':     idToken,
        if (email != null) 'email': email,
        if (displayName != null) 'displayName': displayName,
      }),
    );
    if (response.statusCode == 200) {
      final data   = jsonDecode(response.body) as Map<String, dynamic>;
      final result = AuthResult.fromJson(data);
      await _storeToken(result.token);
      return result;
    } else {
      throw Exception('Social login failed: ${response.body}');
    }
  }

  Future<ProfileData> getProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    final res = await http.get(
      Uri.parse('$_baseUrl/api/auth/profile'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return ProfileData.fromJson(jsonDecode(res.body));
    }
    throw Exception('Failed to load profile: ${res.body}');
  }

  Future<ProfileData> updateProfile({String? displayName, String? bio, String? avatarBase64}) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    final res = await http.put(
      Uri.parse('$_baseUrl/api/auth/profile'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'displayName': displayName,
        'bio': bio,
        if (avatarBase64 != null) 'avatarBase64': avatarBase64,
      }),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return ProfileData.fromJson(jsonDecode(res.body));
    }
    throw Exception('Failed to update profile: ${res.body}');
  }

  Future<void> _storeToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
  }
}

class ProfileData {
  final String userId;
  final String userName;
  final String email;
  final String? displayName;
  final String? bio;
  final String? avatarBase64;
  final DateTime createdAtUtc;

  ProfileData({
    required this.userId,
    required this.userName,
    required this.email,
    this.displayName,
    this.bio,
    this.avatarBase64,
    required this.createdAtUtc,
  });

  factory ProfileData.fromJson(Map<String, dynamic> j) => ProfileData(
        userId: j['userId'] as String,
        userName: j['userName'] as String,
        email: j['email'] as String,
        displayName: j['displayName'] as String?,
        bio: j['bio'] as String?,
        avatarBase64: j['avatarBase64'] as String?,
        createdAtUtc: DateTime.parse(j['createdAtUtc']),
      );
}
