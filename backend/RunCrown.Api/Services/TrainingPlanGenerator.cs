using RunCrown.Api.Models;

namespace RunCrown.Api.Services;

/// <summary>
/// Builds a fully personalised training plan from race goal, race date,
/// days-per-week availability, experience level and current weekly mileage.
///
/// Key principles (Runna-style):
///   • No artificial week cap — plan fills the entire time until race day.
///   • Volume starts from the user's current base and builds to a goal peak.
///   • 3-week taper (marathon/half) or 1–2 week taper (shorter).
///   • Experience level shifts all target paces up or down.
///   • Days-per-week controls which calendar days get workouts.
/// </summary>
public static class TrainingPlanGenerator
{
    // ── Taper weeks (preserved before race) ──────────────────────────────────

    private static int TaperWeeks(GoalType goal) => goal switch
    {
        GoalType.FullMarathon  => 3,
        GoalType.HalfMarathon  => 2,
        _                      => 1
    };

    // ── Peak weekly volume at the top of training ─────────────────────────────

    private static double PeakWeeklyVolume(GoalType goal, int experienceLevel) => goal switch
    {
        GoalType.FiveK        => 22_000 + experienceLevel * 5_000,   // 22–32 km
        GoalType.TenK         => 35_000 + experienceLevel * 7_000,   // 35–49 km
        GoalType.HalfMarathon => 52_000 + experienceLevel * 8_000,   // 52–68 km
        GoalType.FullMarathon => 65_000 + experienceLevel * 10_000,  // 65–85 km
        _                     => 25_000
    };

    // Max long-run distance per goal (injury prevention cap)
    private static double MaxLongRunMeters(GoalType goal) => goal switch
    {
        GoalType.FiveK        => 12_000,
        GoalType.TenK         => 18_000,
        GoalType.HalfMarathon => 23_000,
        GoalType.FullMarathon => 35_000,
        _                     => 15_000
    };

    // ── Paces adjusted by experience level ───────────────────────────────────
    //  Beginner  (+40 s/km)  Intermediate (±0)  Advanced  (−20 s/km)

    private static int PaceOffset(int experienceLevel) => experienceLevel switch
    {
        0 => 40,   // Beginner
        2 => -20,  // Advanced
        _ => 0     // Intermediate
    };

    private static int EasyPace(GoalType goal, int expLevel) =>
        (goal switch
        {
            GoalType.FiveK        => 420,
            GoalType.TenK         => 405,
            GoalType.HalfMarathon => 390,
            GoalType.FullMarathon => 375,
            _                     => 420
        }) + PaceOffset(expLevel);

    private static int TempoPace(GoalType goal, int expLevel) =>
        (goal switch
        {
            GoalType.FiveK        => 375,
            GoalType.TenK         => 360,
            GoalType.HalfMarathon => 345,
            GoalType.FullMarathon => 330,
            _                     => 375
        }) + PaceOffset(expLevel);

    private static int IntervalPace(GoalType goal, int expLevel) =>
        (goal switch
        {
            GoalType.FiveK        => 330,
            GoalType.TenK         => 315,
            GoalType.HalfMarathon => 300,
            GoalType.FullMarathon => 295,
            _                     => 330
        }) + PaceOffset(expLevel);

    // ── Day schedule ──────────────────────────────────────────────────────────

    private enum Slot { E, Q, L }

    /// Build a slot schedule from the user's chosen days.
    /// Rules:
    ///   • Last day of the week  → Long Run
    ///   • ~2/3 through the list → primary Quality session
    ///   • If 6 days            → second Quality at ~1/3 through
    ///   • Everything else       → Easy
    private static (int day, Slot slot)[] WeekScheduleFromDays(List<int> runDays)
    {
        if (runDays.Count == 0) runDays = new List<int> { 1, 3, 5, 7 };
        var sorted = runDays.Distinct().OrderBy(d => d).ToList();
        int n      = sorted.Count;

        int longRunDay  = sorted[n - 1];
        int qualDay     = sorted[(n - 1) * 2 / 3]; // ~2/3 through
        int? qual2Day   = n >= 6 ? sorted[n / 3] : null; // second quality for 6-day plans

        return sorted.Select(d =>
        {
            Slot slot;
            if      (d == longRunDay)                  slot = Slot.L;
            else if (d == qualDay)                     slot = Slot.Q;
            else if (qual2Day.HasValue && d == qual2Day) slot = Slot.Q;
            else                                       slot = Slot.E;
            return (d, slot);
        }).ToArray();
    }

    // ── Main entry ────────────────────────────────────────────────────────────

    public static List<PlannedWorkout> Generate(
        Guid planId, GoalType goal, DateTime startDate, DateTime raceDate,
        List<int>? runDays = null, int experienceLevel = 1, double weeklyBaseKm = 0)
    {
        runDays        = (runDays == null || runDays.Count == 0)
                         ? new List<int> { 1, 3, 5, 7 }
                         : runDays.Where(d => d >= 1 && d <= 7).Distinct().OrderBy(x => x).ToList();
        int daysPerWeek = Math.Clamp(runDays.Count, 3, 6);
        experienceLevel = Math.Clamp(experienceLevel, 0, 2);

        int totalWeeks = (int)Math.Floor((raceDate - startDate).TotalDays / 7.0);
        totalWeeks     = Math.Clamp(totalWeeks, 1, 60); // never exceed 60 weeks

        var workouts   = new List<PlannedWorkout>();
        var schedule   = WeekScheduleFromDays(runDays);
        int taperWeeks = TaperWeeks(goal);
        int buildWeeks = Math.Max(1, totalWeeks - taperWeeks - 1); // -1 for race week

        double peakVolume = PeakWeeklyVolume(goal, experienceLevel);

        // Start volume = higher of user's current base or 40% of peak
        double startFactor = Math.Max(
            weeklyBaseKm > 0 ? (weeklyBaseKm * 1000.0) / peakVolume : 0.0,
            0.40);
        startFactor = Math.Min(startFactor, 0.85);

        for (int week = 1; week <= totalWeeks; week++)
        {
            bool isRaceWeek = week == totalWeeks;
            bool isTaper    = !isRaceWeek && week > buildWeeks;

            double factor;
            if (isRaceWeek)
                factor = 0.25;
            else if (isTaper)
            {
                int taperPos = week - buildWeeks; // 1 = first taper week
                factor = 0.70 - taperPos * 0.08;
            }
            else
            {
                // Progressive overload with 10% back-off every 4th week
                bool isBackOff = week % 4 == 0 && week < buildWeeks;
                double linear  = buildWeeks > 1
                    ? (double)(week - 1) / (buildWeeks - 1)
                    : 1.0;
                factor = isBackOff
                    ? startFactor + (1.0 - startFactor) * linear * 0.85
                    : startFactor + (1.0 - startFactor) * linear;
            }

            double weekVolume = peakVolume * factor;
            workouts.AddRange(BuildWeek(planId, goal, week, weekVolume,
                isRaceWeek, isTaper, schedule, experienceLevel));
        }

        return workouts;
    }

    // ── Build one week of workouts ────────────────────────────────────────────

    private static List<PlannedWorkout> BuildWeek(
        Guid planId, GoalType goal, int weekNumber,
        double weekVolume, bool isRaceWeek, bool isTaper,
        (int day, Slot slot)[] schedule, int expLevel)
    {
        if (isRaceWeek)
            return BuildRaceWeek(planId, goal, weekNumber, expLevel);

        var list         = new List<PlannedWorkout>();
        int qualityIndex = 0; // alternates Tempo / Intervals

        // Count slots
        int easyCount = schedule.Count(s => s.slot == Slot.E);
        int qualCount = schedule.Count(s => s.slot == Slot.Q);

        // Volume allocation: 35% long, 20% per quality, rest easy
        double longShare  = 0.35;
        double qualShare  = qualCount > 0 ? 0.20 : 0.0;
        double easyTotal  = 1.0 - longShare - qualShare * qualCount;
        double easyEach   = easyCount > 0 ? easyTotal / easyCount : 0;

        foreach (var (day, slot) in schedule)
        {
            switch (slot)
            {
                case Slot.L:
                    double longDist = Math.Min(weekVolume * longShare, MaxLongRunMeters(goal));
                    list.Add(Workout(planId, weekNumber, day,
                        isTaper ? WorkoutType.EasyRun : WorkoutType.LongRun,
                        isTaper ? longDist * 0.65 : longDist,
                        EasyPace(goal, expLevel) + 30,
                        isTaper ? "Easy taper long run — legs should feel fresh"
                                : LongRunDescription(goal)));
                    break;

                case Slot.Q:
                    if (isTaper)
                    {
                        list.Add(Workout(planId, weekNumber, day, WorkoutType.EasyRun,
                            weekVolume * qualShare, EasyPace(goal, expLevel),
                            "Taper easy run — short, light effort to stay sharp"));
                    }
                    else
                    {
                        bool doIntervals = (weekNumber + qualityIndex) % 2 == 0;
                        qualityIndex++;
                        list.Add(doIntervals
                            ? Workout(planId, weekNumber, day, WorkoutType.Intervals,
                                weekVolume * qualShare, IntervalPace(goal, expLevel),
                                IntervalsDescription(goal))
                            : Workout(planId, weekNumber, day, WorkoutType.TempoRun,
                                weekVolume * qualShare, TempoPace(goal, expLevel),
                                TempoDescription(goal)));
                    }
                    break;

                case Slot.E:
                    list.Add(Workout(planId, weekNumber, day, WorkoutType.EasyRun,
                        weekVolume * easyEach, EasyPace(goal, expLevel),
                        EasyDescription(weekNumber)));
                    break;
            }
        }

        return list;
    }

    private static List<PlannedWorkout> BuildRaceWeek(
        Guid planId, GoalType goal, int weekNumber, int expLevel)
    {
        var list = new List<PlannedWorkout>();
        list.Add(Workout(planId, weekNumber, 1, WorkoutType.EasyRun,
            4000, EasyPace(goal, expLevel),
            "Easy shakeout — just keep the legs moving, no effort"));
        list.Add(Workout(planId, weekNumber, 3, WorkoutType.StrideRun,
            2500, EasyPace(goal, expLevel),
            "Easy run with 4×80m strides — stay sharp, minimal fatigue"));
        list.Add(Workout(planId, weekNumber, 6, WorkoutType.Race,
            RaceDistance(goal), 0,
            $"Race day! {GoalLabel(goal)} — trust your training. " +
            "Start conservatively, finish strong. You've earned this!"));
        return list;
    }

    // ── Descriptions ─────────────────────────────────────────────────────────

    private static string EasyDescription(int week) => week switch
    {
        <= 3  => "Easy run — conversational pace. If you can't hold a conversation, slow down.",
        <= 8  => "Easy aerobic run — building your base. Heart rate should stay low.",
        <= 14 => "Easy recovery run — let your body absorb last session's work.",
        _     => "Easy run — maintain aerobic base. Form over pace today.",
    };

    private static string LongRunDescription(GoalType goal) => goal switch
    {
        GoalType.FullMarathon => "Long run — the most important workout of the week. Stay easy, fuel every 45 min, walk breaks are fine.",
        GoalType.HalfMarathon => "Long run — build endurance at easy effort. Last 20% can be at goal race pace.",
        GoalType.TenK         => "Long run — easy and aerobic. Build your ability to handle distance.",
        _                     => "Long easy run — build aerobic base, no pressure on pace.",
    };

    private static string TempoDescription(GoalType goal) => goal switch
    {
        GoalType.FullMarathon => "Tempo run — marathon pace effort. Comfortably hard, 6/10 effort. Focus on form.",
        GoalType.HalfMarathon => "Tempo run — half marathon pace. Should feel controlled but challenging.",
        _                     => "Tempo run — comfortably hard effort. 3–4 km at sustained pace.",
    };

    private static string IntervalsDescription(GoalType goal) => goal switch
    {
        GoalType.FullMarathon or GoalType.HalfMarathon =>
            "Intervals — 5×1 km at 5K effort, 90s recovery jog. Develops speed and running economy.",
        GoalType.TenK =>
            "Intervals — 6×800m at hard effort, 2 min recovery. Push yourself but maintain form.",
        _ =>
            "Intervals — 8×400m at hard effort, 90s recovery. Run fast, recover fully.",
    };

    // ── Helpers ───────────────────────────────────────────────────────────────

    private static double RaceDistance(GoalType goal) => goal switch
    {
        GoalType.FiveK        => 5_000,
        GoalType.TenK         => 10_000,
        GoalType.HalfMarathon => 21_097,
        GoalType.FullMarathon => 42_195,
        _                     => 5_000
    };

    private static string GoalLabel(GoalType goal) => goal switch
    {
        GoalType.FiveK        => "5K",
        GoalType.TenK         => "10K",
        GoalType.HalfMarathon => "Half Marathon",
        GoalType.FullMarathon => "Full Marathon",
        _                     => "Race"
    };

    private static PlannedWorkout Workout(
        Guid planId, int week, int day,
        WorkoutType type, double distanceMeters,
        int paceSecondsPerKm, string description)
    {
        return new PlannedWorkout
        {
            Id                     = Guid.NewGuid(),
            PlanId                 = planId,
            WeekNumber             = week,
            DayOfWeek              = day,
            WorkoutType            = type,
            TargetDistanceMeters   = Math.Round(Math.Max(distanceMeters, 1000), 0),
            TargetPaceSecondsPerKm = paceSecondsPerKm == 0 ? null : paceSecondsPerKm,
            Description            = description
        };
    }
}
