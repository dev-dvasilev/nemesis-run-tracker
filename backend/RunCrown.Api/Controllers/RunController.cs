using System.Security.Claims;
using System.Text.Json;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using RunCrown.Api.Data;
using RunCrown.Api.Models;
using RunCrown.Api.Models.Dtos.Runs;
using RunCrown.Api.Services;
using RunCrown.Api.Models;

namespace RunCrown.Api.Controllers;

[ApiController]
[Route("api/runs")]
[Authorize]
public class RunsController : ControllerBase
{
    private readonly AppDbContext _context;

    public RunsController(AppDbContext context) => _context = context;

    // POST: api/runs
    [HttpPost]
    public async Task<ActionResult<RunDto>> CreateRun([FromBody] RunCreateDto dto)
    {
        if (!ModelState.IsValid) return BadRequest(ModelState);
        if (dto.DurationSeconds <= 0)
            return BadRequest("Duration must be greater than zero.");

        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var run = new Run
        {
            Id                     = Guid.NewGuid(),
            UserId                 = userId,
            StartTimeUtc           = dto.StartTimeUtc,
            EndTimeUtc             = dto.EndTimeUtc,
            DurationSeconds        = dto.DurationSeconds,
            DistanceMeters         = dto.DistanceMeters,
            AveragePaceSecondsPerKm = dto.AveragePaceSecondsPerKm,
            ElevationGainMeters    = dto.ElevationGainMeters,
            RoutePointsJson        = dto.RoutePointsJson,
            Title                  = dto.Title,
            Notes                  = dto.Notes,
            CreatedAtUtc           = DateTime.UtcNow
        };

        _context.Runs.Add(run);
        await _context.SaveChangesAsync();

        return CreatedAtAction(nameof(GetRunById), new { id = run.Id }, ToDto(run));
    }

    // GET: api/runs/{id}
    [HttpGet("{id:guid}")]
    public async Task<ActionResult<RunDto>> GetRunById(Guid id)
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var run = await _context.Runs.AsNoTracking()
            .FirstOrDefaultAsync(r => r.Id == id && r.UserId == userId);

        return run == null ? NotFound() : ToDto(run);
    }

    // GET: api/runs?page=1&pageSize=20
    [HttpGet]
    public async Task<ActionResult<List<RunListItemDto>>> GetRuns([FromQuery] int page = 1, [FromQuery] int pageSize = 20)
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        pageSize = Math.Clamp(pageSize, 1, 50);

        var runs = await _context.Runs.AsNoTracking()
            .Where(r => r.UserId == userId)
            .OrderByDescending(r => r.StartTimeUtc)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .Select(r => new RunListItemDto
            {
                Id                     = r.Id,
                Title                  = r.Title,
                StartTimeUtc           = r.StartTimeUtc,
                DurationSeconds        = r.DurationSeconds,
                DistanceMeters         = r.DistanceMeters,
                AveragePaceSecondsPerKm = r.AveragePaceSecondsPerKm,
                ElevationGainMeters    = r.ElevationGainMeters
            })
            .ToListAsync();

        return runs;
    }

    // GET: api/runs/summary
    [HttpGet("summary")]
    public async Task<ActionResult<RunSummaryDto>> GetSummary()
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var now        = DateTime.UtcNow;
        var todayStart = now.Date;
        var weekStart  = todayStart.AddDays(-(int)now.DayOfWeek == 0 ? 6 : (int)now.DayOfWeek - 1);
        var monthStart = new DateTime(now.Year, now.Month, 1, 0, 0, 0, DateTimeKind.Utc);

        var runs = await _context.Runs.AsNoTracking()
            .Where(r => r.UserId == userId)
            .ToListAsync();

        var summary = new RunSummaryDto
        {
            TotalRuns            = runs.Count,
            TotalDistanceMeters  = runs.Sum(r => r.DistanceMeters),
            TotalDurationSeconds = runs.Sum(r => r.DurationSeconds),
            TodayDistanceMeters  = runs.Where(r => r.StartTimeUtc >= todayStart).Sum(r => r.DistanceMeters),
            WeekDistanceMeters   = runs.Where(r => r.StartTimeUtc >= weekStart).Sum(r => r.DistanceMeters),
            MonthDistanceMeters  = runs.Where(r => r.StartTimeUtc >= monthStart).Sum(r => r.DistanceMeters),
        };

        // Personal bests — best time for a run of at least that distance
        summary.Best5K           = PersonalBest(runs, 4_900,  6_000);
        summary.Best10K          = PersonalBest(runs, 9_500,  11_000);
        summary.BestHalfMarathon = PersonalBest(runs, 20_000, 23_000);
        summary.BestMarathon     = PersonalBest(runs, 40_000, 45_000);

        return summary;
    }

    private static PersonalBestDto? PersonalBest(List<Run> runs, double minDist, double maxDist)
    {
        var best = runs
            .Where(r => r.DistanceMeters >= minDist && r.DistanceMeters <= maxDist)
            .OrderBy(r => r.DurationSeconds)
            .FirstOrDefault();

        return best == null ? null : new PersonalBestDto
        {
            DurationSeconds = best.DurationSeconds,
            AchievedAt      = best.StartTimeUtc
        };
    }

    // PATCH: api/runs/{id}
    [HttpPatch("{id:guid}")]
    public async Task<ActionResult<RunDto>> UpdateRun(Guid id, [FromBody] RunUpdateDto dto)
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var run = await _context.Runs.FirstOrDefaultAsync(r => r.Id == id && r.UserId == userId);
        if (run == null) return NotFound();

        if (dto.Title != null) run.Title = dto.Title;
        if (dto.Notes != null) run.Notes = dto.Notes;

        await _context.SaveChangesAsync();
        return ToDto(run);
    }

    // GET: api/runs/race-predictor
    [HttpGet("race-predictor")]
    public async Task<ActionResult<RacePredictorDto>> GetRacePredictor()
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        // Use all runs ≥ 3 km — find the one that gives the highest VDOT (best fitness signal)
        var runs = await _context.Runs.AsNoTracking()
            .Where(r => r.UserId == userId && r.DistanceMeters >= 3000 && r.DurationSeconds > 0)
            .ToListAsync();

        if (runs.Count == 0)
            return Ok(new RacePredictorDto { HasEnoughData = false });

        var best = runs
            .Select(r => new { Run = r, Vdot = VdotCalculator.Calculate(r.DistanceMeters, r.DurationSeconds) })
            .OrderByDescending(x => x.Vdot)
            .First();

        var vdot  = best.Vdot;
        var zones = VdotCalculator.GetZones(vdot);
        var km    = best.Run.DistanceMeters / 1000.0;
        var date  = best.Run.StartTimeUtc.ToLocalTime().ToString("MMM d");

        return Ok(new RacePredictorDto
        {
            HasEnoughData   = true,
            Vdot            = Math.Round(vdot, 1),
            BestEffortDescription = $"Based on your {km:F1} km run on {date}",
            Predicted5KSeconds   = VdotCalculator.PredictTime(vdot, 5_000),
            Predicted10KSeconds  = VdotCalculator.PredictTime(vdot, 10_000),
            PredictedHalfSeconds = VdotCalculator.PredictTime(vdot, 21_097),
            PredictedFullSeconds = VdotCalculator.PredictTime(vdot, 42_195),
            Zones = new TrainingZonesDto
            {
                EasyMinPaceSecondsPerKm    = zones.EasyMinPaceSecondsPerKm,
                EasyMaxPaceSecondsPerKm    = zones.EasyMaxPaceSecondsPerKm,
                MarathonPaceSecondsPerKm   = zones.MarathonPaceSecondsPerKm,
                ThresholdPaceSecondsPerKm  = zones.ThresholdPaceSecondsPerKm,
                IntervalPaceSecondsPerKm   = zones.IntervalPaceSecondsPerKm,
                RepetitionPaceSecondsPerKm = zones.RepetitionPaceSecondsPerKm,
            }
        });
    }

    // GET: api/runs/{id}/ghost
    // Returns waypoints with elapsed-second timestamps for Ghost Run replay.
    [HttpGet("{id:guid}/ghost")]
    public async Task<ActionResult<List<GhostWaypointDto>>> GetGhostData(Guid id)
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var run = await _context.Runs.AsNoTracking()
            .FirstOrDefaultAsync(r => r.Id == id && r.UserId == userId);

        if (run == null || string.IsNullOrEmpty(run.RoutePointsJson))
            return NotFound();

        try
        {
            var pts = JsonSerializer.Deserialize<List<GhostWaypointDto>>(run.RoutePointsJson,
                new JsonSerializerOptions { PropertyNameCaseInsensitive = true });
            return Ok(pts ?? new List<GhostWaypointDto>());
        }
        catch
        {
            return Ok(new List<GhostWaypointDto>());
        }
    }

    // POST: api/runs/{id}/react
    [HttpPost("{id:guid}/react")]
    public async Task<IActionResult> ReactToRun(Guid id, [FromBody] ReactDto dto)
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var allowed = new[] { "🔥", "❤️", "👏" };
        if (!allowed.Contains(dto.Emoji)) return BadRequest("Invalid emoji.");

        var run = await _context.Runs.AsNoTracking()
            .FirstOrDefaultAsync(r => r.Id == id);
        if (run == null) return NotFound();

        var existing = await _context.RunReactions
            .FirstOrDefaultAsync(r => r.RunId == id && r.UserId == userId);

        if (existing != null)
        {
            existing.Emoji = dto.Emoji;
        }
        else
        {
            _context.RunReactions.Add(new RunReaction
            {
                RunId     = id,
                UserId    = userId,
                Emoji     = dto.Emoji,
                CreatedAt = DateTime.UtcNow,
            });
        }

        await _context.SaveChangesAsync();
        return NoContent();
    }

    // DELETE: api/runs/{id}/react
    [HttpDelete("{id:guid}/react")]
    public async Task<IActionResult> RemoveReaction(Guid id)
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var reaction = await _context.RunReactions
            .FirstOrDefaultAsync(r => r.RunId == id && r.UserId == userId);

        if (reaction == null) return NotFound();

        _context.RunReactions.Remove(reaction);
        await _context.SaveChangesAsync();
        return NoContent();
    }

    private static RunDto ToDto(Run r) => new()
    {
        Id                     = r.Id,
        StartTimeUtc           = r.StartTimeUtc,
        EndTimeUtc             = r.EndTimeUtc,
        DurationSeconds        = r.DurationSeconds,
        DistanceMeters         = r.DistanceMeters,
        AveragePaceSecondsPerKm = r.AveragePaceSecondsPerKm,
        Title                  = r.Title,
        Notes                  = r.Notes,
        ElevationGainMeters    = r.ElevationGainMeters,
        RoutePointsJson        = r.RoutePointsJson,
        CreatedAtUtc           = r.CreatedAtUtc
    };

    private string? GetUserId()
    {
        var id = User.FindFirstValue(ClaimTypes.NameIdentifier);
        return string.IsNullOrEmpty(id)
            ? User.Claims.FirstOrDefault(c => c.Type == "sub")?.Value
            : id;
    }
}
