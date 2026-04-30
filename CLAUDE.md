# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

RunCrown is a next-generation marathon training app (Strava-inspired) with a Crown/segment leaderboard system. Stack:
- **Backend**: ASP.NET Core 9.0 Web API (`backend/RunCrown.Api/`)
- **Frontend**: Flutter mobile/desktop app (`rowncrown_app/`)
- **Database**: PostgreSQL via Entity Framework Core 8.0

## Commands

### Backend (.NET)
```bash
cd backend/RunCrown.Api
dotnet build
dotnet run           # Starts on http://0.0.0.0:5172
dotnet ef migrations add <Name>   # Add new migration
```
Migrations auto-apply on startup via `Program.cs`.

### Frontend (Flutter)
```bash
cd rowncrown_app
flutter pub get
flutter run          # Run on connected device/emulator
flutter test
```

## Architecture

### Backend

```
Controllers/
├── AuthController.cs        — POST /api/auth/register, /login
├── RunController.cs         — POST /api/runs, GET /api/runs, GET /api/runs/{id}, GET /api/runs/summary
├── TrainingPlansController.cs — GET/POST/DELETE /api/training-plans/active, PUT .../workouts/{id}/complete
└── SegmentsController.cs    — GET/POST /api/segments, GET /api/segments/{id}/leaderboard,
                                POST /api/segments/{id}/efforts, GET /api/segments/my-crowns

Models/
├── User.cs          — extends IdentityUser (+ DisplayName, Bio, CreatedAtUtc)
├── Run.cs           — run session (+ Title, Notes, ElevationGainMeters, RoutePointsJson)
├── TrainingPlan.cs  — GoalType enum (FiveK/TenK/HalfMarathon/FullMarathon), RaceDate
├── PlannedWorkout.cs — WorkoutType enum, per-workout target pace/distance/description
├── Segment.cs       — named route segment with GPS start/end points
└── SegmentEffort.cs — a user's timed run on a segment (Crown = fastest effort per segment)

Services/
└── TrainingPlanGenerator.cs — generates week-by-week workouts based on goal + race date
```

**Crown concept**: A `Segment` is a named route. Any user can log a `SegmentEffort` (duration + pace). The crown holder is the user with the lowest `DurationSeconds` on that segment. Crowns are computed dynamically — no separate Crown table.

**Training plans**: The generator creates structured workouts (Easy, Tempo, LongRun, Intervals, Race) across 8/10/14/18 weeks depending on goal type. Volume builds progressively and tapers before race day.

### Frontend

```
lib/
├── main.dart              — Routes: /login /signup /home /start-run /runs /profile /training-plan /crowns
├── config/api_config.dart — Backend base URL (update for your network)
├── theme/app_colors.dart  — Dark theme constants
├── utils/format.dart      — formatDuration, formatPace, formatKm, formatDate
├── services/
│   ├── auth_api.dart          — /api/auth, stores JWT + username in SharedPreferences
│   ├── run_api.dart           — /api/runs (create, list, summary) + DTOs
│   ├── training_plan_api.dart — /api/training-plans + DTOs
│   └── segments_api.dart      — /api/segments + DTOs
├── screens/
│   ├── login_screen.dart
│   ├── signup_screen.dart
│   ├── home_screen.dart        — real stats, training card, bottom nav wired
│   ├── start_run_screen.dart   — GPS tracking, timer, saves run to API
│   ├── runs_history_screen.dart — paginated run list with pull-to-refresh
│   ├── profile_screen.dart     — stats grid, personal bests, logout
│   ├── training_plan_screen.dart — goal selector → week-by-week plan view
│   └── crowns_screen.dart      — flutter_map + segment leaderboards + create segment
└── widgets/
    ├── auth_scaffold.dart
    ├── home/ (HomeHeader, HomeStatsRow, StartRunCard, NearbyCrownsSection)
    └── shared/app_bottom_nav.dart  — 4 tabs: Home(0) Runs(1) Crowns(2) Profile(3)
```

**Bottom nav index mapping**: 0=Home, 1=Runs, 2=Crowns, 3=Profile. Each screen navigates with `pushReplacementNamed`.

## Key Configuration

- **Backend API URL** (Flutter): `rowncrown_app/lib/config/api_config.dart` — update `baseUrl` to the machine running the backend (e.g., `http://192.168.x.x:5172` for LAN dev)
- **JWT**: `appsettings.json` → `Jwt:Secret/Issuer/Audience`
- **Database**: `appsettings.json` → `ConnectionStrings:DefaultConnection` (PostgreSQL `runcrown_dev`)
- **Maps**: `crowns_screen.dart` uses OpenStreetMap via `flutter_map` — no API key needed
