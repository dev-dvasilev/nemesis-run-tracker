import 'package:flutter/material.dart';
import 'screens/login_screen.dart';
import 'screens/signup_screen.dart';
import 'screens/home_screen.dart';
import 'screens/start_run_screen.dart';
import 'screens/runs_history_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/training_plan_screen.dart';
import 'screens/crowns_screen.dart';
import 'screens/race_predictor_screen.dart';
import 'screens/run_detail_screen.dart';
import 'screens/run_edit_screen.dart';
import 'screens/achievements_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/feed_screen.dart';
import 'screens/user_search_screen.dart';
import 'screens/public_profile_screen.dart';
import 'screens/followers_list_screen.dart';
import 'screens/notifications_screen.dart';

void main() {
  runApp(const NemesisApp());
}

class NemesisApp extends StatelessWidget {
  const NemesisApp({super.key});

  @override
  Widget build(BuildContext context) {
    const red = Color(0xFFE53935);

    return MaterialApp(
      title: 'Nemesis',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF050608),
        colorScheme: const ColorScheme.dark(
          primary: red,
          secondary: red,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF111111),
          border: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(10)),
            borderSide: BorderSide.none,
          ),
          focusedBorder: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(10)),
            borderSide: BorderSide(color: red, width: 1.2),
          ),
          labelStyle: const TextStyle(color: Colors.white70),
          hintStyle: const TextStyle(color: Colors.white38),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: red,
            foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
            minimumSize: const Size(double.infinity, 48),
          ),
        ),
      ),
      initialRoute: '/login',
      routes: {
        '/login':         (_) => const LoginScreen(),
        '/signup':        (_) => const SignUpScreen(),
        '/home':          (_) => const HomeScreen(),
        '/start-run':     (_) => const StartRunScreen(),
        '/runs':          (_) => const RunsHistoryScreen(),
        '/profile':       (_) => const ProfileScreen(),
        '/training-plan': (_) => const TrainingPlanScreen(),
        '/crowns':           (_) => const CrownsScreen(),
        '/race-predictor':  (_) => const RacePredictorScreen(),
        '/run-detail':      (_) => const RunDetailScreen(),
        '/run-edit':        (_) => const RunEditScreen(),
        '/achievements':    (_) => const AchievementsScreen(),
        '/settings':        (_) => const SettingsScreen(),
        '/feed':            (_) => const FeedScreen(),
        '/user-search':     (_) => const UserSearchScreen(),
        '/public-profile':  (_) => const PublicProfileScreen(),
        '/followers-list':  (_) => const FollowersListScreen(),
        '/notifications':   (_) => const NotificationsScreen(),
      },
    );
  }
}
