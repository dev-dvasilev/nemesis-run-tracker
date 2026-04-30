using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using RunCrown.Api.Data;
using RunCrown.Api.Models;
using RunCrown.Api.Models.Dtos.Segments;

namespace RunCrown.Api.Controllers;

[ApiController]
[Route("api/segments")]
[Authorize]
public class SegmentsController : ControllerBase
{
    private readonly AppDbContext _context;
    public SegmentsController(AppDbContext context) => _context = context;

    // GET: api/segments?page=1&pageSize=20
    [HttpGet]
    public async Task<ActionResult<List<SegmentDto>>> GetSegments(
        [FromQuery] int page = 1, [FromQuery] int pageSize = 20)
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        pageSize = Math.Clamp(pageSize, 1, 50);

        var segments = await _context.Segments
            .Include(s => s.Efforts).ThenInclude(e => e.User)
            .AsNoTracking()
            .OrderBy(s => s.Name)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .ToListAsync();

        return segments.Select(s => ToDto(s, userId)).ToList();
    }

    // GET: api/segments/{id}/leaderboard?season=current
    [HttpGet("{id:guid}/leaderboard")]
    public async Task<ActionResult<List<SegmentLeaderEntryDto>>> GetLeaderboard(
        Guid id, [FromQuery] string? season = null)
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var now         = DateTime.UtcNow;
        var seasonStart = season == "current"
            ? new DateTime(now.Year, now.Month, 1, 0, 0, 0, DateTimeKind.Utc)
            : (DateTime?)null;

        var query = _context.SegmentEfforts
            .Include(e => e.User)
            .AsNoTracking()
            .Where(e => e.SegmentId == id);

        if (seasonStart.HasValue)
            query = query.Where(e => e.RecordedAt >= seasonStart.Value);

        var efforts = await query.OrderBy(e => e.DurationSeconds).ToListAsync();

        // Best effort per user
        var leaderboard = efforts
            .GroupBy(e => e.UserId)
            .Select(g => g.First())
            .OrderBy(e => e.DurationSeconds)
            .Select((e, i) => new SegmentLeaderEntryDto
            {
                Rank                   = i + 1,
                UserId                 = e.UserId,
                UserName               = e.User?.UserName ?? "Unknown",
                DurationSeconds        = e.DurationSeconds,
                AveragePaceSecondsPerKm = e.AveragePaceSecondsPerKm,
                RecordedAt             = e.RecordedAt,
                IsCurrentUser          = e.UserId == userId
            })
            .ToList();

        return leaderboard;
    }

    // GET: api/segments/season  — current month season standings
    [HttpGet("season")]
    public async Task<ActionResult<SeasonStandingsDto>> GetSeasonStandings()
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var now          = DateTime.UtcNow;
        var seasonStart  = new DateTime(now.Year, now.Month, 1, 0, 0, 0, DateTimeKind.Utc);
        var seasonEnd    = seasonStart.AddMonths(1);
        var daysRemaining = (int)(seasonEnd - now).TotalDays;

        var segments = await _context.Segments
            .Include(s => s.Efforts).ThenInclude(e => e.User)
            .AsNoTracking()
            .ToListAsync();

        // For each segment, find the season crown holder (fastest effort this month)
        var seasonCrowns = new Dictionary<string, int>(); // userId → crown count

        foreach (var seg in segments)
        {
            var seasonEfforts = seg.Efforts
                .Where(e => e.RecordedAt >= seasonStart)
                .GroupBy(e => e.UserId)
                .Select(g => g.OrderBy(e => e.DurationSeconds).First())
                .OrderBy(e => e.DurationSeconds)
                .FirstOrDefault();

            if (seasonEfforts != null)
            {
                seasonCrowns.TryGetValue(seasonEfforts.UserId, out var existing);
                seasonCrowns[seasonEfforts.UserId] = existing + 1;
            }
        }

        // Build leaderboard
        var allUsers = segments
            .SelectMany(s => s.Efforts.Where(e => e.RecordedAt >= seasonStart))
            .Select(e => e.User)
            .Where(u => u != null)
            .DistinctBy(u => u!.Id)
            .ToDictionary(u => u!.Id, u => u!.UserName ?? "Unknown");

        var leaderboard = seasonCrowns
            .OrderByDescending(kv => kv.Value)
            .Select((kv, i) => new SeasonRankerDto
            {
                Rank          = i + 1,
                UserId        = kv.Key,
                UserName      = allUsers.TryGetValue(kv.Key, out var n) ? n ?? "Unknown" : "Unknown",
                CrownsHeld    = kv.Value,
                IsCurrentUser = kv.Key == userId
            })
            .ToList();

        return Ok(new SeasonStandingsDto
        {
            SeasonName    = seasonStart.ToString("MMMM yyyy"),
            SeasonStart   = seasonStart,
            SeasonEnd     = seasonEnd,
            DaysRemaining = daysRemaining,
            TotalSegments = segments.Count,
            Leaderboard   = leaderboard
        });
    }

    // GET: api/segments?season=current  (existing endpoint extended with season filter)
    // GET: api/segments/my-crowns
    [HttpGet("my-crowns")]
    public async Task<ActionResult<List<SegmentDto>>> GetMyCrowns()
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var segments = await _context.Segments
            .Include(s => s.Efforts).ThenInclude(e => e.User)
            .AsNoTracking()
            .ToListAsync();

        var myCrowns = segments.Where(s =>
        {
            var bestEffort = s.Efforts
                .GroupBy(e => e.UserId)
                .Select(g => g.OrderBy(e => e.DurationSeconds).First())
                .OrderBy(e => e.DurationSeconds)
                .FirstOrDefault();
            return bestEffort?.UserId == userId;
        }).ToList();

        return myCrowns.Select(s => ToDto(s, userId)).ToList();
    }

    // POST: api/segments
    [HttpPost]
    public async Task<ActionResult<SegmentDto>> CreateSegment([FromBody] CreateSegmentRequest req)
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        if (string.IsNullOrWhiteSpace(req.Name))
            return BadRequest("Segment name is required.");

        var segment = new Segment
        {
            Id               = Guid.NewGuid(),
            Name             = req.Name,
            Description      = req.Description,
            DistanceMeters   = req.DistanceMeters,
            StartLat         = req.StartLat,
            StartLon         = req.StartLon,
            EndLat           = req.EndLat,
            EndLon           = req.EndLon,
            CreatedByUserId  = userId,
            CreatedAtUtc     = DateTime.UtcNow
        };

        _context.Segments.Add(segment);
        await _context.SaveChangesAsync();

        return CreatedAtAction(nameof(GetSegments), ToDto(segment, userId));
    }

    // POST: api/segments/{id}/efforts
    [HttpPost("{id:guid}/efforts")]
    public async Task<IActionResult> LogEffort(Guid id, [FromBody] LogSegmentEffortRequest req)
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        if (req.DurationSeconds <= 0)
            return BadRequest("Duration must be greater than zero.");

        var segmentExists = await _context.Segments.AnyAsync(s => s.Id == id);
        if (!segmentExists) return NotFound("Segment not found.");

        var effort = new SegmentEffort
        {
            Id                     = Guid.NewGuid(),
            SegmentId              = id,
            RunId                  = req.RunId,
            UserId                 = userId,
            DurationSeconds        = req.DurationSeconds,
            AveragePaceSecondsPerKm = req.AveragePaceSecondsPerKm,
            RecordedAt             = DateTime.UtcNow
        };

        _context.SegmentEfforts.Add(effort);
        await _context.SaveChangesAsync();

        return Ok(new { effort.Id, IsNewCrown = await IsNewCrown(id, effort.Id) });
    }

    private async Task<bool> IsNewCrown(Guid segmentId, Guid effortId)
    {
        var efforts = await _context.SegmentEfforts.AsNoTracking()
            .Where(e => e.SegmentId == segmentId)
            .OrderBy(e => e.DurationSeconds)
            .ToListAsync();

        var best = efforts
            .GroupBy(e => e.UserId)
            .Select(g => g.First())
            .OrderBy(e => e.DurationSeconds)
            .FirstOrDefault();

        return best?.Id == effortId;
    }

    private static SegmentDto ToDto(Segment s, string currentUserId)
    {
        var bestEfforts = s.Efforts
            .GroupBy(e => e.UserId)
            .Select(g => g.OrderBy(e => e.DurationSeconds).First())
            .OrderBy(e => e.DurationSeconds)
            .ToList();

        var crown = bestEfforts.FirstOrDefault();

        return new SegmentDto
        {
            Id             = s.Id,
            Name           = s.Name,
            Description    = s.Description,
            DistanceMeters = s.DistanceMeters,
            StartLat       = s.StartLat,
            StartLon       = s.StartLon,
            EndLat         = s.EndLat,
            EndLon         = s.EndLon,
            EffortCount    = s.Efforts.Count,
            IsMySegment    = s.CreatedByUserId == currentUserId,
            CrownHolder    = crown == null ? null : new SegmentLeaderEntryDto
            {
                Rank                   = 1,
                UserId                 = crown.UserId,
                UserName               = crown.User?.UserName ?? "Unknown",
                DurationSeconds        = crown.DurationSeconds,
                AveragePaceSecondsPerKm = crown.AveragePaceSecondsPerKm,
                RecordedAt             = crown.RecordedAt,
                IsCurrentUser          = crown.UserId == currentUserId
            }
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
