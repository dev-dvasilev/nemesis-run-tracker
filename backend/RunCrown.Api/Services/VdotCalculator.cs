namespace RunCrown.Api.Services;

/// <summary>
/// Jack Daniels VDOT calculation — the gold standard formula used by
/// elite running coaches to determine fitness and predict race times.
/// </summary>
public static class VdotCalculator
{
    // ── Core formulas ────────────────────────────────────────────────────────

    /// VO2 consumed at a given running velocity (meters per minute)
    private static double VelocityToVO2(double vMetersPerMin)
        => -4.60 + 0.182258 * vMetersPerMin + 0.000104 * vMetersPerMin * vMetersPerMin;

    /// Fraction of VO2max that can be sustained for a given race duration (minutes)
    private static double FractionVO2Max(double timeMins)
        => 0.8 + 0.1894393 * Math.Exp(-0.012778 * timeMins)
              + 0.2989558 * Math.Exp(-0.1932605 * timeMins);

    // ── Public API ───────────────────────────────────────────────────────────

    /// Calculate VDOT score from a known performance.
    public static double Calculate(double distanceMeters, int durationSeconds)
    {
        double timeMins = durationSeconds / 60.0;
        double velocity = distanceMeters / timeMins;
        return VelocityToVO2(velocity) / FractionVO2Max(timeMins);
    }

    /// Predict race time (seconds) for a target distance given a VDOT score.
    /// Uses binary search to solve the VDOT equation numerically.
    public static int PredictTime(double vdot, double targetDistanceMeters)
    {
        double lo = 0.5, hi = 700.0; // minutes
        for (int i = 0; i < 120; i++)
        {
            double mid  = (lo + hi) / 2.0;
            double v    = targetDistanceMeters / mid;
            double pred = VelocityToVO2(v) / FractionVO2Max(mid);
            if (pred > vdot) lo = mid;
            else             hi = mid;
        }
        return (int)Math.Round((lo + hi) / 2.0 * 60.0);
    }

    /// Convert VDOT to a velocity (m/min) at the given fraction of VO2max.
    private static double VdotToVelocity(double vdot, double fractionVO2Max)
    {
        double targetVO2 = vdot * fractionVO2Max;
        // Solve quadratic: 0.000104v² + 0.182258v − (vo2 + 4.60) = 0
        double a = 0.000104, b = 0.182258, c = -(targetVO2 + 4.60);
        return (-b + Math.Sqrt(b * b - 4 * a * c)) / (2 * a);
    }

    /// Convert velocity (m/min) to pace in seconds per km.
    public static int ToPaceSecondsPerKm(double velocityMPerMin)
        => (int)Math.Round(60_000.0 / velocityMPerMin);

    /// Build the full training-zone pace table from a VDOT score.
    public static TrainingZones GetZones(double vdot)
    {
        // Fractions of VO2max per zone — Jack Daniels' Running Formula
        double easyMinV  = VdotToVelocity(vdot, 0.59); // slower bound (easier)
        double easyMaxV  = VdotToVelocity(vdot, 0.74);
        double mPaceV    = VdotToVelocity(vdot, 0.80); // marathon-race pace
        double tempoV    = VdotToVelocity(vdot, 0.88); // threshold / comfortably-hard
        double intervalV = VdotToVelocity(vdot, 0.98); // VO2max intervals
        double repV      = VdotToVelocity(vdot, 1.10); // short fast reps

        return new TrainingZones
        {
            EasyMinPaceSecondsPerKm      = ToPaceSecondsPerKm(easyMinV),
            EasyMaxPaceSecondsPerKm      = ToPaceSecondsPerKm(easyMaxV),
            MarathonPaceSecondsPerKm     = ToPaceSecondsPerKm(mPaceV),
            ThresholdPaceSecondsPerKm    = ToPaceSecondsPerKm(tempoV),
            IntervalPaceSecondsPerKm     = ToPaceSecondsPerKm(intervalV),
            RepetitionPaceSecondsPerKm   = ToPaceSecondsPerKm(repV),
        };
    }
}

public record TrainingZones
{
    public int EasyMinPaceSecondsPerKm    { get; init; }
    public int EasyMaxPaceSecondsPerKm    { get; init; }
    public int MarathonPaceSecondsPerKm   { get; init; }
    public int ThresholdPaceSecondsPerKm  { get; init; }
    public int IntervalPaceSecondsPerKm   { get; init; }
    public int RepetitionPaceSecondsPerKm { get; init; }
}
