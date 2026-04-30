using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using RunCrown.Api.Data;
using RunCrown.Api.Models;
using RunCrown.Api.Models.Dtos.Social;

namespace RunCrown.Api.Controllers;

[ApiController]
[Route("api/social")]
[Authorize]
public class SocialController : ControllerBase
{
    private readonly AppDbContext      _context;
    private readonly UserManager<User> _userManager;

    public SocialController(AppDbContext context, UserManager<User> userManager)
    {
        _context     = context;
        _userManager = userManager;
    }

    // ── Follow / Unfollow ────────────────────────────────────────────────────

    // POST api/social/follow/{userId}
    [HttpPost("follow/{targetUserId}")]
    public async Task<IActionResult> Follow(string targetUserId)
    {
        var currentUserId = GetUserId();
        if (currentUserId == null) return Unauthorized();
        if (currentUserId == targetUserId) return BadRequest("Cannot follow yourself.");

        var target = await _userManager.FindByIdAsync(targetUserId);
        if (target == null) return NotFound("User not found.");

        var exists = await _context.UserFollows.AnyAsync(
            f => f.FollowerId == currentUserId && f.FolloweeId == targetUserId);
        if (exists) return Conflict("Already following.");

        _context.UserFollows.Add(new UserFollow
        {
            FollowerId = currentUserId,
            FolloweeId = targetUserId,
            CreatedAt  = DateTime.UtcNow
        });

        // Notify the person being followed
        _context.Notifications.Add(new AppNotification
        {
            RecipientId = targetUserId,
            ActorId     = currentUserId,
            Type        = "follow",
            CreatedAt   = DateTime.UtcNow
        });

        await _context.SaveChangesAsync();
        return NoContent();
    }

    // DELETE api/social/follow/{userId}
    [HttpDelete("follow/{targetUserId}")]
    public async Task<IActionResult> Unfollow(string targetUserId)
    {
        var currentUserId = GetUserId();
        if (currentUserId == null) return Unauthorized();

        var follow = await _context.UserFollows.FirstOrDefaultAsync(
            f => f.FollowerId == currentUserId && f.FolloweeId == targetUserId);

        if (follow == null) return NotFound("Not following this user.");

        _context.UserFollows.Remove(follow);
        await _context.SaveChangesAsync();
        return NoContent();
    }

    // ── Feed ─────────────────────────────────────────────────────────────────

    // GET api/social/feed?page=1&pageSize=20
    [HttpGet("feed")]
    public async Task<ActionResult<List<FeedItemDto>>> GetFeed(
        [FromQuery] int page = 1, [FromQuery] int pageSize = 20)
    {
        var currentUserId = GetUserId();
        if (currentUserId == null) return Unauthorized();

        pageSize = Math.Clamp(pageSize, 1, 50);

        var followedIds = await _context.UserFollows
            .Where(f => f.FollowerId == currentUserId)
            .Select(f => f.FolloweeId)
            .ToListAsync();

        if (!followedIds.Any()) return Ok(new List<FeedItemDto>());

        // Load paginated runs from followed users
        var runs = await _context.Runs.AsNoTracking()
            .Where(r => followedIds.Contains(r.UserId))
            .Include(r => r.User)
            .OrderByDescending(r => r.StartTimeUtc)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .ToListAsync();

        if (!runs.Any()) return Ok(new List<FeedItemDto>());

        var runIds = runs.Select(r => r.Id).ToList();

        // Load segment efforts linked to these runs (to detect crown events)
        var linkedEfforts = await _context.SegmentEfforts.AsNoTracking()
            .Where(e => e.RunId.HasValue && runIds.Contains(e.RunId!.Value))
            .Include(e => e.Segment)
            .ToListAsync();

        // For each affected segment, find the best (lowest) duration globally
        var crownSegmentIds = linkedEfforts.Select(e => e.SegmentId).Distinct().ToList();
        var bestPerSegment  = new Dictionary<Guid, int>();
        if (crownSegmentIds.Any())
        {
            var allEfforts = await _context.SegmentEfforts.AsNoTracking()
                .Where(e => crownSegmentIds.Contains(e.SegmentId))
                .ToListAsync();

            bestPerSegment = allEfforts
                .GroupBy(e => e.SegmentId)
                .ToDictionary(g => g.Key, g => g.Min(e => e.DurationSeconds));
        }

        // Load reactions for these runs
        var reactions = await _context.RunReactions.AsNoTracking()
            .Where(r => runIds.Contains(r.RunId))
            .ToListAsync();

        // Build feed items
        var result = runs.Select(run =>
        {
            var runReactions = reactions.Where(r => r.RunId == run.Id).ToList();

            var reactionSummary = runReactions
                .GroupBy(r => r.Emoji)
                .Select(g => new ReactionSummaryDto { Emoji = g.Key, Count = g.Count() })
                .ToList();

            var myReaction = runReactions
                .FirstOrDefault(r => r.UserId == currentUserId)?.Emoji;

            // Is this run a crown run?
            var crownEffort = linkedEfforts.FirstOrDefault(e =>
                e.RunId == run.Id &&
                bestPerSegment.TryGetValue(e.SegmentId, out var best) &&
                e.DurationSeconds == best);

            return new FeedItemDto
            {
                Type                   = crownEffort != null ? "crown" : "run",
                Timestamp              = run.StartTimeUtc,
                AuthorUserId           = run.UserId,
                AuthorDisplayName      = run.User?.DisplayName ?? run.User?.UserName ?? "",
                AuthorUserName         = run.User?.UserName ?? "",
                AuthorAvatarBase64     = run.User?.AvatarBase64,
                RunId                  = run.Id,
                RunTitle               = run.Title,
                DistanceMeters         = run.DistanceMeters,
                DurationSeconds        = run.DurationSeconds,
                AveragePaceSecondsPerKm = run.AveragePaceSecondsPerKm,
                ElevationGainMeters    = run.ElevationGainMeters,
                SegmentId              = crownEffort?.SegmentId,
                SegmentName            = crownEffort?.Segment?.Name,
                SegmentDistanceMeters  = crownEffort?.Segment?.DistanceMeters,
                Reactions              = reactionSummary,
                CurrentUserReaction    = myReaction,
            };
        }).ToList();

        return Ok(result);
    }

    // ── User search ──────────────────────────────────────────────────────────

    // GET api/social/users/search?q=
    [HttpGet("users/search")]
    public async Task<ActionResult<List<UserSearchResultDto>>> SearchUsers(
        [FromQuery] string q = "")
    {
        var currentUserId = GetUserId();
        if (currentUserId == null) return Unauthorized();

        if (string.IsNullOrWhiteSpace(q)) return Ok(new List<UserSearchResultDto>());

        var lower = q.ToLower();

        var users = await _userManager.Users
            .Where(u => u.Id != currentUserId &&
                        (u.UserName!.ToLower().Contains(lower) ||
                         (u.DisplayName != null && u.DisplayName.ToLower().Contains(lower))))
            .Take(30)
            .ToListAsync();

        var myFollowingIds = await _context.UserFollows
            .Where(f => f.FollowerId == currentUserId)
            .Select(f => f.FolloweeId)
            .ToListAsync();

        var result = users.Select(u => new UserSearchResultDto
        {
            UserId       = u.Id,
            UserName     = u.UserName ?? "",
            DisplayName  = u.DisplayName,
            AvatarBase64 = u.AvatarBase64,
            IsFollowing  = myFollowingIds.Contains(u.Id),
        }).ToList();

        return Ok(result);
    }

    // ── Public profile ───────────────────────────────────────────────────────

    // GET api/social/profile/{userId}
    [HttpGet("profile/{targetUserId}")]
    public async Task<ActionResult<PublicProfileDto>> GetPublicProfile(string targetUserId)
    {
        var currentUserId = GetUserId();
        if (currentUserId == null) return Unauthorized();

        var user = await _userManager.FindByIdAsync(targetUserId);
        if (user == null) return NotFound();

        var runs = await _context.Runs.AsNoTracking()
            .Where(r => r.UserId == targetUserId)
            .ToListAsync();

        // Crown count: segments where this user holds rank #1
        var allEfforts = await _context.SegmentEfforts.AsNoTracking()
            .Where(e => e.UserId == targetUserId)
            .ToListAsync();

        var allSegmentBests = await _context.SegmentEfforts.AsNoTracking()
            .GroupBy(e => e.SegmentId)
            .Select(g => new { SegmentId = g.Key, Best = g.Min(e => e.DurationSeconds) })
            .ToListAsync();

        var crownCount = allEfforts.Count(myEffort =>
        {
            var seg = allSegmentBests.FirstOrDefault(s => s.SegmentId == myEffort.SegmentId);
            return seg != null && myEffort.DurationSeconds == seg.Best;
        });

        var followerCount = await _context.UserFollows
            .CountAsync(f => f.FolloweeId == targetUserId);

        var followingCount = await _context.UserFollows
            .CountAsync(f => f.FollowerId == targetUserId);

        var isFollowed = await _context.UserFollows
            .AnyAsync(f => f.FollowerId == currentUserId && f.FolloweeId == targetUserId);

        return Ok(new PublicProfileDto
        {
            UserId                  = user.Id,
            UserName                = user.UserName ?? "",
            DisplayName             = user.DisplayName,
            Bio                     = user.Bio,
            AvatarBase64            = user.AvatarBase64,
            RunCount                = runs.Count,
            TotalDistanceMeters     = runs.Sum(r => r.DistanceMeters),
            CrownCount              = crownCount,
            FollowerCount           = followerCount,
            FollowingCount          = followingCount,
            IsFollowedByCurrentUser = isFollowed,
        });
    }

    // GET api/social/profile/{userId}/runs?page=1&pageSize=10
    [HttpGet("profile/{targetUserId}/runs")]
    public async Task<ActionResult<List<object>>> GetUserRuns(
        string targetUserId, [FromQuery] int page = 1, [FromQuery] int pageSize = 10)
    {
        var currentUserId = GetUserId();
        if (currentUserId == null) return Unauthorized();

        pageSize = Math.Clamp(pageSize, 1, 50);

        var runs = await _context.Runs.AsNoTracking()
            .Where(r => r.UserId == targetUserId)
            .OrderByDescending(r => r.StartTimeUtc)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .Select(r => new
            {
                r.Id,
                r.Title,
                r.StartTimeUtc,
                r.DurationSeconds,
                r.DistanceMeters,
                r.AveragePaceSecondsPerKm,
                r.ElevationGainMeters,
            })
            .ToListAsync();

        return Ok(runs);
    }

    // ── Followers / Following ────────────────────────────────────────────────

    // GET api/social/followers
    [HttpGet("followers")]
    public async Task<ActionResult<List<FollowerListItemDto>>> GetFollowers()
    {
        var currentUserId = GetUserId();
        if (currentUserId == null) return Unauthorized();

        var followers = await _context.UserFollows
            .Where(f => f.FolloweeId == currentUserId)
            .Include(f => f.Follower)
            .ToListAsync();

        var myFollowingIds = await _context.UserFollows
            .Where(f => f.FollowerId == currentUserId)
            .Select(f => f.FolloweeId)
            .ToListAsync();

        var result = followers.Select(f => new FollowerListItemDto
        {
            UserId       = f.FollowerId,
            UserName     = f.Follower?.UserName ?? "",
            DisplayName  = f.Follower?.DisplayName,
            AvatarBase64 = f.Follower?.AvatarBase64,
            IsFollowing  = myFollowingIds.Contains(f.FollowerId),
        }).ToList();

        return Ok(result);
    }

    // GET api/social/following
    [HttpGet("following")]
    public async Task<ActionResult<List<FollowerListItemDto>>> GetFollowing()
    {
        var currentUserId = GetUserId();
        if (currentUserId == null) return Unauthorized();

        var following = await _context.UserFollows
            .Where(f => f.FollowerId == currentUserId)
            .Include(f => f.Followee)
            .ToListAsync();

        var result = following.Select(f => new FollowerListItemDto
        {
            UserId       = f.FolloweeId,
            UserName     = f.Followee?.UserName ?? "",
            DisplayName  = f.Followee?.DisplayName,
            AvatarBase64 = f.Followee?.AvatarBase64,
            IsFollowing  = true,
        }).ToList();

        return Ok(result);
    }

    // ── Helpers ──────────────────────────────────────────────────────────────

    private string? GetUserId()
    {
        var id = User.FindFirstValue(ClaimTypes.NameIdentifier);
        return string.IsNullOrEmpty(id)
            ? User.Claims.FirstOrDefault(c => c.Type == "sub")?.Value
            : id;
    }
}
