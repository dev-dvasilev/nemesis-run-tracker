using System.Security.Claims;
using System.Text.Json;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using RunCrown.Api.Data;
using RunCrown.Api.Models;
using RunCrown.Api.Models.Dtos.Training;
using RunCrown.Api.Services;

[ApiController]
[Route("api/training-plans")]
[Authorize]
public class TrainingPlansController : ControllerBase
{
    private readonly AppDbContext _context;
    private readonly TrainingPlanAdaptor _adaptor;

    public TrainingPlansController(AppDbContext context, TrainingPlanAdaptor adaptor)
    {
        _context = context;
        _adaptor = adaptor;
    }

    // GET: api/training-plans/active
    [HttpGet("active")]
    public async Task<ActionResult<TrainingPlanDto>> GetActivePlan()
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var plan = await _context.TrainingPlans
            .Include(p => p.Workouts)
            .AsNoTracking()
            .FirstOrDefaultAsync(p => p.UserId == userId && p.IsActive);

        return plan == null ? NotFound() : ToDto(plan);
    }

    // POST: api/training-plans
    [HttpPost]
    public async Task<ActionResult<TrainingPlanDto>> CreatePlan([FromBody] CreateTrainingPlanRequest req)
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        if (req.RaceDate <= DateTime.UtcNow.AddDays(6))
            return BadRequest("Race date must be at least 1 week from now.");

        // Deactivate existing plans
        var existing = await _context.TrainingPlans
            .Where(p => p.UserId == userId && p.IsActive)
            .ToListAsync();
        existing.ForEach(p => p.IsActive = false);

        var runDays     = (req.RunDays?.Count > 0 ? req.RunDays : new List<int> { 1, 3, 5, 7 })
                           .Where(d => d >= 1 && d <= 7).Distinct().OrderBy(x => x).ToList();
        int daysPerWeek = Math.Clamp(runDays.Count, 3, 6);

        var plan = new TrainingPlan
        {
            Id              = Guid.NewGuid(),
            UserId          = userId,
            GoalType        = req.GoalType,
            RaceDate        = req.RaceDate.ToUniversalTime(),
            StartDate       = DateTime.UtcNow.Date,
            IsActive        = true,
            CreatedAtUtc    = DateTime.UtcNow,
            DaysPerWeek     = daysPerWeek,
            ExperienceLevel = Math.Clamp(req.ExperienceLevel, 0, 2),
            WeeklyBaseKm    = Math.Max(req.WeeklyBaseKm, 0),
            RunDaysJson     = JsonSerializer.Serialize(runDays),
        };

        plan.Workouts = TrainingPlanGenerator.Generate(
            plan.Id, plan.GoalType, plan.StartDate, plan.RaceDate,
            runDays, plan.ExperienceLevel, plan.WeeklyBaseKm);

        _context.TrainingPlans.Add(plan);
        await _context.SaveChangesAsync();

        return CreatedAtAction(nameof(GetActivePlan), ToDto(plan));
    }

    // PUT: api/training-plans/{planId}/workouts/{workoutId}/complete
    [HttpPut("{planId:guid}/workouts/{workoutId:guid}/complete")]
    public async Task<IActionResult> CompleteWorkout(Guid planId, Guid workoutId, [FromBody] CompleteWorkoutRequest req)
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var workout = await _context.PlannedWorkouts
            .Include(w => w.Plan)
            .FirstOrDefaultAsync(w => w.Id == workoutId && w.PlanId == planId && w.Plan!.UserId == userId);

        if (workout == null) return NotFound();

        workout.IsCompleted    = true;
        workout.CompletedRunId = req.RunId;
        workout.CompletedAt    = DateTime.UtcNow;
        workout.FeelingRating  = req.FeelingRating;

        // Apply RPE-based pace adjustment to next quality workouts
        if (req.FeelingRating.HasValue && req.FeelingRating.Value != 3)
        {
            double paceShift = req.FeelingRating.Value switch
            {
                1 =>  0.08,  // Too hard  → ease paces 8%
                2 =>  0.04,  // Hard      → ease paces 4%
                4 => -0.04,  // Easy      → increase paces 4%
                5 => -0.08,  // Too easy  → increase paces 8%
                _ =>  0.0
            };

            if (paceShift != 0)
            {
                // Reload all workouts for this plan (they may not be tracked)
                var allWorkouts = await _context.PlannedWorkouts
                    .Where(w => w.PlanId == planId && !w.IsCompleted
                             && w.TargetPaceSecondsPerKm.HasValue
                             && (w.WorkoutType == WorkoutType.TempoRun
                                 || w.WorkoutType == WorkoutType.Intervals))
                    .OrderBy(w => w.WeekNumber).ThenBy(w => w.DayOfWeek)
                    .Take(3)
                    .ToListAsync();

                foreach (var fw in allWorkouts)
                    fw.TargetPaceSecondsPerKm = (int)Math.Round(
                        fw.TargetPaceSecondsPerKm!.Value * (1.0 + paceShift));
            }
        }

        await _context.SaveChangesAsync();
        return NoContent();
    }

    // GET: api/training-plans/active/run-feedback/{runId}
    [HttpGet("active/run-feedback/{runId:guid}")]
    public async Task<ActionResult<RunFeedbackDto>> GetRunFeedback(Guid runId)
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var run = await _context.Runs.AsNoTracking()
            .FirstOrDefaultAsync(r => r.Id == runId && r.UserId == userId);
        if (run == null) return NotFound();

        var plan = await _context.TrainingPlans
            .Include(p => p.Workouts)
            .AsNoTracking()
            .FirstOrDefaultAsync(p => p.UserId == userId && p.IsActive);

        if (plan == null)
            return Ok(new RunFeedbackDto { HasFeedback = false });

        // Find the best matching incomplete workout from current/recent week
        var now        = DateTime.UtcNow;
        int weeksPassed = (int)Math.Floor((now - plan.StartDate).TotalDays / 7.0);
        int currentWeek = weeksPassed + 1;

        var candidates = plan.Workouts
            .Where(w => !w.IsCompleted
                     && w.WorkoutType != WorkoutType.Race
                     && Math.Abs(w.WeekNumber - currentWeek) <= 1)
            .OrderBy(w => Math.Abs(w.WeekNumber - currentWeek))
            .ThenBy(w => Math.Abs(w.TargetDistanceMeters - run.DistanceMeters))
            .ToList();

        var matched = candidates.FirstOrDefault(w =>
            Math.Abs(w.TargetDistanceMeters - run.DistanceMeters) / w.TargetDistanceMeters <= 0.30);

        if (matched == null)
        {
            // Generic positive feedback even if no match
            return Ok(new RunFeedbackDto
            {
                HasFeedback = true,
                Message = "Run logged! Keep up the consistency — every km counts. 🏃",
                Emoji   = "✅",
            });
        }

        double distanceDelta   = run.DistanceMeters - matched.TargetDistanceMeters;
        double distancePct     = distanceDelta / matched.TargetDistanceMeters;
        bool   hasPace         = run.AveragePaceSecondsPerKm.HasValue && matched.TargetPaceSecondsPerKm.HasValue;
        double paceDelta       = hasPace ? run.AveragePaceSecondsPerKm!.Value - matched.TargetPaceSecondsPerKm!.Value : 0;
        bool   fasterThanTarget = paceDelta < 0; // lower pace = faster
        bool   suggestAdapt    = hasPace && Math.Abs(paceDelta) > matched.TargetPaceSecondsPerKm!.Value * 0.06;

        string message;
        string emoji;

        if (matched.WorkoutType == WorkoutType.LongRun)
        {
            if (distancePct >= -0.05)
            {
                message = $"Long run nailed! {run.DistanceMeters / 1000:F1} km in the legs. " +
                          (hasPace && fasterThanTarget
                              ? "Watch your pace on long runs — easy is the goal, not fast."
                              : "Great endurance work — you're building a strong base 💪");
                emoji   = "🔥";
            }
            else
            {
                message = $"Long run done. You ran {(matched.TargetDistanceMeters - run.DistanceMeters) / 1000:F1} km " +
                          "shorter than planned — totally fine if you felt tired. Listen to your body.";
                emoji   = "✅";
            }
        }
        else if (matched.WorkoutType == WorkoutType.TempoRun || matched.WorkoutType == WorkoutType.Intervals)
        {
            if (hasPace && fasterThanTarget)
            {
                int secFaster = (int)Math.Abs(paceDelta);
                message = $"Quality workout done! You ran {secFaster}s/km faster than target. " +
                          (suggestAdapt
                              ? "Your targets may be too easy — consider adapting your plan."
                              : "Strong session — great fitness signal! 🚀");
                emoji   = "🚀";
            }
            else if (hasPace && !fasterThanTarget)
            {
                int secSlower = (int)Math.Abs(paceDelta);
                message = $"Tough session! {secSlower}s/km slower than target. " +
                          (suggestAdapt
                              ? "Targets may need adjusting — tap Adapt Plan to recalibrate."
                              : "Happens to everyone. Recovery and consistency matters most.");
                emoji   = "💪";
            }
            else
            {
                message = "Quality workout complete! Pace data will help calibrate your targets over time.";
                emoji   = "✅";
            }
        }
        else // EasyRun / StrideRun
        {
            if (hasPace && fasterThanTarget)
            {
                message = "Easy run done — but you ran a bit fast. " +
                          "Easy days should be truly easy (you should be able to hold a full conversation). " +
                          "Slowing down on easy days = faster on hard days 🟡";
                emoji   = "🟡";
            }
            else
            {
                message = "Easy run checked off! Consistent easy miles are the foundation of your training. 👍";
                emoji   = "✅";
            }
        }

        return Ok(new RunFeedbackDto
        {
            HasFeedback            = true,
            WorkoutType            = matched.WorkoutType.ToString(),
            TargetDistanceMeters   = matched.TargetDistanceMeters,
            ActualDistanceMeters   = run.DistanceMeters,
            TargetPaceSecondsPerKm = matched.TargetPaceSecondsPerKm,
            ActualPaceSecondsPerKm = run.AveragePaceSecondsPerKm.HasValue ? (int?)Math.Round(run.AveragePaceSecondsPerKm.Value) : null,
            Message                = message,
            Emoji                  = emoji,
            SuggestAdapt           = suggestAdapt,
        });
    }

    // POST: api/training-plans/active/adapt
    [HttpPost("active/adapt")]
    public async Task<ActionResult> AdaptPlan()
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var plan = await _context.TrainingPlans
            .AsNoTracking()
            .FirstOrDefaultAsync(p => p.UserId == userId && p.IsActive);

        if (plan == null) return NotFound();

        var result = await _adaptor.AdaptAsync(plan.Id, userId);
        return Ok(result);
    }

    // DELETE: api/training-plans/active
    [HttpDelete("active")]
    public async Task<IActionResult> DeleteActivePlan()
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var plan = await _context.TrainingPlans
            .FirstOrDefaultAsync(p => p.UserId == userId && p.IsActive);

        if (plan == null) return NotFound();

        _context.TrainingPlans.Remove(plan);
        await _context.SaveChangesAsync();
        return NoContent();
    }

    private TrainingPlanDto ToDto(TrainingPlan plan)
    {
        var now         = DateTime.UtcNow;
        int weeksPassed = (int)Math.Floor((now - plan.StartDate).TotalDays / 7.0);
        int totalWeeks  = plan.Workouts.Any()
            ? plan.Workouts.Max(w => w.WeekNumber)
            : 0;

        return new TrainingPlanDto
        {
            Id              = plan.Id,
            GoalType        = plan.GoalType.ToString(),
            RaceDate        = plan.RaceDate,
            StartDate       = plan.StartDate,
            TotalWeeks      = totalWeeks,
            CurrentWeek     = Math.Clamp(weeksPassed + 1, 1, Math.Max(1, totalWeeks)),
            IsActive        = plan.IsActive,
            DaysPerWeek     = plan.DaysPerWeek,
            ExperienceLevel = plan.ExperienceLevel,
            Workouts    = plan.Workouts.Select(w => new PlannedWorkoutDto
            {
                Id                    = w.Id,
                WeekNumber            = w.WeekNumber,
                DayOfWeek             = w.DayOfWeek,
                WorkoutType           = w.WorkoutType.ToString(),
                TargetDistanceMeters  = w.TargetDistanceMeters,
                TargetPaceSecondsPerKm = w.TargetPaceSecondsPerKm,
                Description           = w.Description,
                IsCompleted           = w.IsCompleted,
                CompletedRunId        = w.CompletedRunId
            }).OrderBy(w => w.WeekNumber).ThenBy(w => w.DayOfWeek).ToList()
        };
    }

    private string? GetUserId()
    {
        var id = User.FindFirstValue(ClaimTypes.NameIdentifier);
        return string.IsNullOrEmpty(id)
            ? User.Claims.FirstOrDefault(c => c.Type == "sub")?.Value
            : id;
    }
}
