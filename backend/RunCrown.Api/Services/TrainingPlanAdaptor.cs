using Microsoft.EntityFrameworkCore;
using RunCrown.Api.Data;
using RunCrown.Api.Models;

namespace RunCrown.Api.Services;

public class TrainingPlanAdaptor
{
    private readonly AppDbContext _context;
    public TrainingPlanAdaptor(AppDbContext context) => _context = context;

    /// <summary>
    /// Analyses completed workouts vs. actual run data and adjusts the pace
    /// targets of all future uncompleted workouts accordingly.
    /// Returns a human-readable description of what changed.
    /// </summary>
    public async Task<AdaptationResult> AdaptAsync(Guid planId, string userId)
    {
        var plan = await _context.TrainingPlans
            .Include(p => p.Workouts)
            .FirstOrDefaultAsync(p => p.Id == planId && p.UserId == userId);

        if (plan == null)
            return new AdaptationResult { Changed = false, Message = "Plan not found." };

        // Find completed workouts that have a linked run AND a target pace
        var completedWithRun = plan.Workouts
            .Where(w => w.IsCompleted && w.CompletedRunId.HasValue && w.TargetPaceSecondsPerKm.HasValue)
            .ToList();

        if (completedWithRun.Count < 2)
            return new AdaptationResult
            {
                Changed = false,
                Message = "Complete at least 2 paced workouts before adapting."
            };

        // Load the linked runs
        var runIds = completedWithRun.Select(w => w.CompletedRunId!.Value).ToList();
        var runs = await _context.Runs.AsNoTracking()
            .Where(r => runIds.Contains(r.Id))
            .ToDictionaryAsync(r => r.Id);

        // Compute performance ratios (actual pace / target pace)
        // ratio < 1 → ran faster than target (good)
        // ratio > 1 → ran slower than target (struggled)
        var ratios = completedWithRun
            .Where(w => runs.ContainsKey(w.CompletedRunId!.Value)
                     && runs[w.CompletedRunId!.Value].AveragePaceSecondsPerKm.HasValue)
            .Select(w => runs[w.CompletedRunId!.Value].AveragePaceSecondsPerKm!.Value
                         / (double)w.TargetPaceSecondsPerKm!)
            .ToList();

        if (ratios.Count < 2)
            return new AdaptationResult
            {
                Changed = false,
                Message = "Not enough pace data linked to completed workouts."
            };

        double avgRatio = ratios.Average();

        // Dead-zone: ±4% → no change needed
        if (avgRatio >= 0.96 && avgRatio <= 1.04)
            return new AdaptationResult
            {
                Changed = false,
                Message = "Your performance is right on target — no adjustments needed! 🎯"
            };

        // Adjustment factor — cap at ±8% per adaptation
        double adjustment = Math.Clamp(1.0 - avgRatio, -0.08, 0.08);

        // Apply to all future uncompleted workouts that have a target pace
        var futureWorkouts = plan.Workouts
            .Where(w => !w.IsCompleted && w.TargetPaceSecondsPerKm.HasValue)
            .ToList();

        foreach (var w in futureWorkouts)
            w.TargetPaceSecondsPerKm = (int)Math.Round(
                w.TargetPaceSecondsPerKm!.Value * (1.0 - adjustment));

        await _context.SaveChangesAsync();

        bool improved = avgRatio < 1.0;
        int pctChange  = (int)Math.Abs(Math.Round(adjustment * 100));

        return new AdaptationResult
        {
            Changed    = true,
            Adjustment = adjustment,
            Message    = improved
                ? $"You're running {(int)Math.Round((1.0 - avgRatio) * 100)}% faster than target! " +
                  $"Targets increased by {pctChange}% — keep pushing 🚀"
                : $"Targets were a bit too aggressive. " +
                  $"Paces eased by {pctChange}% so you can train sustainably 💪"
        };
    }
}

public class AdaptationResult
{
    public bool   Changed    { get; set; }
    public double Adjustment { get; set; }
    public string Message    { get; set; } = string.Empty;
}
