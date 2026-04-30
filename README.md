# Nemesis

A run tracking app with a segment leaderboard system — think Strava, but with a **Crown** mechanic where you challenge rivals on named route segments.

## Features

- **GPS Run Tracking** — record runs with live pace, distance, and elevation
- **Crown / Segment Leaderboards** — create named segments; the fastest runner holds the Crown
- **Structured Training Plans** — auto-generated week-by-week plans for 5K → Full Marathon with VDOT-based pacing
- **Race Predictor** — predict finish times based on recent performances
- **Social Feed** — follow athletes, react to runs, view public profiles
- **Garmin Sync** — push training plan workouts to Garmin Connect via OAuth
- **Achievements** — milestone badges for distance, pace, and streaks
- **Notifications** — in-app alerts when someone steals your Crown

## Stack

| Layer | Technology |
|---|---|
| Backend API | ASP.NET Core 9, EF Core 8, PostgreSQL |
| Mobile App | Flutter 3.x (iOS, Android, macOS, Linux, Windows) |
| Auth | JWT + ASP.NET Identity |
| Maps | OpenStreetMap via `flutter_map` / MapLibre |

## Setup

### Prerequisites

- [.NET 9 SDK](https://dotnet.microsoft.com/download)
- [Flutter 3.10+](https://docs.flutter.dev/get-started/install)
- PostgreSQL 15+

### Backend

```bash
cd backend/RunCrown.Api

# Copy the config template and fill in your values
cp appsettings.json appsettings.Development.json
# Edit appsettings.Development.json:
#   ConnectionStrings.DefaultConnection  → your PostgreSQL connection string
#   Jwt.Key                              → a strong random secret (32+ chars)

dotnet restore
dotnet run
# API starts on http://0.0.0.0:5172
# Migrations apply automatically on first run
```

#### Environment variables (alternative to appsettings.Development.json)

```
DB_PASSWORD=<postgres password>
JWT_KEY=<jwt secret>
```

See `.env.example` for the full list.

### Flutter App

```bash
cd rowncrown_app

# Point the app at your running backend
# Edit lib/config/api_config.dart → baseUrl
# e.g. http://192.168.1.x:5172  for LAN dev
#      http://localhost:5172     for desktop/emulator on the same machine

flutter pub get
flutter run
```

#### iOS — extra step

```bash
cd rowncrown_app/ios
pod install
```

## Project Structure

```
RunCrown/
├── backend/
│   └── RunCrown.Api/          # ASP.NET Core Web API
│       ├── Controllers/       # Auth, Runs, Segments, Training, Social, etc.
│       ├── Models/            # EF Core entities + DTOs
│       ├── Services/          # Training plan generator, Garmin sync, VDOT calc
│       └── Migrations/        # EF Core migrations (auto-applied)
└── rowncrown_app/             # Flutter app
    └── lib/
        ├── screens/           # 18 screens (home, run tracking, crowns, social…)
        ├── services/          # API clients + device services
        ├── widgets/           # Reusable UI components
        ├── theme/             # Dark theme constants
        └── utils/             # formatDuration, formatPace, formatKm, formatDate
```

## Key Concepts

**Crown**: The user with the lowest recorded `DurationSeconds` on a `Segment` holds its Crown. Crowns are computed dynamically — there is no separate crown table.

**Training Plans**: The generator builds structured workouts (Easy, Tempo, Long Run, Intervals, Race) over 8–18 weeks depending on goal type (5K / 10K / Half / Full Marathon), with progressive volume and a pre-race taper.

**VDOT**: Target paces for each workout are derived from the athlete's VDOT score (based on a recent race or time trial result), ensuring appropriate intensity.

## API Overview

| Method | Endpoint | Description |
|---|---|---|
| POST | `/api/auth/register` | Register |
| POST | `/api/auth/login` | Login → JWT |
| POST | `/api/runs` | Log a run |
| GET | `/api/runs` | List runs (paginated) |
| GET | `/api/runs/summary` | Aggregate stats |
| GET | `/api/segments` | List segments |
| POST | `/api/segments` | Create segment |
| GET | `/api/segments/{id}/leaderboard` | Segment leaderboard |
| POST | `/api/segments/{id}/efforts` | Log a segment effort |
| GET | `/api/segments/my-crowns` | Crowns held by current user |
| GET | `/api/training-plans/active` | Active training plan |
| POST | `/api/training-plans/active` | Generate training plan |
| PUT | `/api/training-plans/workouts/{id}/complete` | Mark workout done |

## License

MIT
