using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using RunCrown.Api.Data;

namespace RunCrown.Api.Controllers;

[ApiController]
[Route("api/achievements")]
[Authorize]
public class AchievementsController : ControllerBase
{
    private readonly AppDbContext _context;
    public AchievementsController(AppDbContext context) => _context = context;

    // GET: api/achievements
    [HttpGet]
    public async Task<ActionResult<List<AchievementDto>>> GetAchievements()
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var runs = await _context.Runs.AsNoTracking()
            .Where(r => r.UserId == userId)
            .OrderBy(r => r.StartTimeUtc)
            .ToListAsync();

        var crowns = await _context.SegmentEfforts.AsNoTracking()
            .Where(e => e.UserId == userId)
            .ToListAsync();

        // Count segments where this user holds the crown
        var allCrownHolders = await _context.SegmentEfforts.AsNoTracking()
            .GroupBy(e => e.SegmentId)
            .Select(g => g.OrderBy(e => e.DurationSeconds).First())
            .ToListAsync();

        var myCrownsCount = allCrownHolders.Count(e => e.UserId == userId);

        var achievements = new List<AchievementDto>();

        // ── Run count badges ───────────────────────────────────────────────────
        void AddRunBadge(int count, string id, string name, string desc, string icon)
        {
            var unlocked = runs.Count >= count;
            achievements.Add(new AchievementDto
            {
                Id          = id,
                Name        = name,
                Description = desc,
                Icon        = icon,
                IsUnlocked  = unlocked,
                UnlockedAt  = unlocked ? runs.Skip(count - 1).First().StartTimeUtc : null,
            });
        }

        AddRunBadge(1,   "first_run",   "First Steps",      "Complete your first run",           "🏃");
        AddRunBadge(10,  "ten_runs",    "Getting Serious",  "Complete 10 runs",                  "🔥");
        AddRunBadge(50,  "fifty_runs",  "Dedicated Runner", "Complete 50 runs",                  "💪");
        AddRunBadge(100, "century",     "Century Club",     "Complete 100 runs",                 "💯");

        // ── Distance badges ────────────────────────────────────────────────────
        var totalDist = runs.Sum(r => r.DistanceMeters);
        void AddDistBadge(double km, string id, string name, string desc, string icon)
        {
            double accumulated = 0;
            DateTime? unlockedAt = null;
            foreach (var r in runs)
            {
                accumulated += r.DistanceMeters;
                if (accumulated >= km * 1000) { unlockedAt = r.StartTimeUtc; break; }
            }
            achievements.Add(new AchievementDto
            {
                Id          = id,
                Name        = name,
                Description = desc,
                Icon        = icon,
                IsUnlocked  = totalDist >= km * 1000,
                UnlockedAt  = unlockedAt,
            });
        }

        AddDistBadge(100,  "100km",  "Century Kilometers", "Run a total of 100 km",   "📏");
        AddDistBadge(500,  "500km",  "Road Warrior",       "Run a total of 500 km",   "🛣️");
        AddDistBadge(1000, "1000km", "Marathon Legend",    "Run a total of 1,000 km", "🌍");

        // ── Race distance badges ───────────────────────────────────────────────
        bool HasRace(double minM, double maxM) => runs.Any(r => r.DistanceMeters >= minM && r.DistanceMeters <= maxM);
        DateTime? FirstRace(double minM, double maxM) => runs
            .Where(r => r.DistanceMeters >= minM && r.DistanceMeters <= maxM)
            .OrderBy(r => r.StartTimeUtc).FirstOrDefault()?.StartTimeUtc;

        achievements.Add(new AchievementDto { Id = "first_5k",   Name = "5K Finisher",          Description = "Complete a 5K run",         Icon = "5️⃣",  IsUnlocked = HasRace(4_900, 6_000),   UnlockedAt = FirstRace(4_900, 6_000) });
        achievements.Add(new AchievementDto { Id = "first_10k",  Name = "10K Finisher",         Description = "Complete a 10K run",        Icon = "🔟",  IsUnlocked = HasRace(9_500, 11_000),  UnlockedAt = FirstRace(9_500, 11_000) });
        achievements.Add(new AchievementDto { Id = "first_half", Name = "Half Marathon Finisher",Description = "Complete a half marathon",  Icon = "🥈",  IsUnlocked = HasRace(20_000, 23_000), UnlockedAt = FirstRace(20_000, 23_000) });
        achievements.Add(new AchievementDto { Id = "first_full", Name = "Marathon Finisher",    Description = "Complete a marathon",       Icon = "🏅",  IsUnlocked = HasRace(40_000, 45_000), UnlockedAt = FirstRace(40_000, 45_000) });

        // ── Crown badges ───────────────────────────────────────────────────────
        void AddCrownBadge(int count, string id, string name, string desc, string icon)
        {
            achievements.Add(new AchievementDto
            {
                Id          = id,
                Name        = name,
                Description = desc,
                Icon        = icon,
                IsUnlocked  = myCrownsCount >= count,
                UnlockedAt  = null, // crowns are dynamic
            });
        }

        AddCrownBadge(1,  "first_crown",   "Crown Holder",    "Hold your first segment crown",  "👑");
        AddCrownBadge(5,  "five_crowns",   "Crown Collector", "Hold 5 segment crowns at once",  "👑👑");
        AddCrownBadge(10, "ten_crowns",    "Crown King",      "Hold 10 segment crowns at once", "🏆");

        // ── Speed badges ───────────────────────────────────────────────────────
        var fastest5K = runs.Where(r => r.DistanceMeters >= 4900 && r.DistanceMeters <= 6000)
            .OrderBy(r => r.DurationSeconds).FirstOrDefault();
        if (fastest5K != null)
        {
            achievements.Add(new AchievementDto
            {
                Id          = "sub30_5k",
                Name        = "Sub-30 5K",
                Description = "Run a 5K in under 30 minutes",
                Icon        = "⚡",
                IsUnlocked  = fastest5K.DurationSeconds < 1800,
                UnlockedAt  = fastest5K.DurationSeconds < 1800 ? fastest5K.StartTimeUtc : null,
            });
            achievements.Add(new AchievementDto
            {
                Id          = "sub25_5k",
                Name        = "Sub-25 5K",
                Description = "Run a 5K in under 25 minutes",
                Icon        = "🚀",
                IsUnlocked  = fastest5K.DurationSeconds < 1500,
                UnlockedAt  = fastest5K.DurationSeconds < 1500 ? fastest5K.StartTimeUtc : null,
            });
        }

        return achievements.OrderByDescending(a => a.IsUnlocked).ThenBy(a => a.Name).ToList();
    }

    private string? GetUserId()
    {
        var id = User.FindFirstValue(ClaimTypes.NameIdentifier);
        return string.IsNullOrEmpty(id)
            ? User.Claims.FirstOrDefault(c => c.Type == "sub")?.Value
            : id;
    }
}

public class AchievementDto
{
    public string Id          { get; set; } = "";
    public string Name        { get; set; } = "";
    public string Description { get; set; } = "";
    public string Icon        { get; set; } = "";
    public bool   IsUnlocked  { get; set; }
    public DateTime? UnlockedAt { get; set; }
}
