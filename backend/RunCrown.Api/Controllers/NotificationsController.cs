using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using RunCrown.Api.Data;
using RunCrown.Api.Models.Dtos.Social;

namespace RunCrown.Api.Controllers;

[ApiController]
[Route("api/notifications")]
[Authorize]
public class NotificationsController : ControllerBase
{
    private readonly AppDbContext _context;
    public NotificationsController(AppDbContext context) => _context = context;

    // GET api/notifications?pageSize=30
    [HttpGet]
    public async Task<ActionResult<List<NotificationDto>>> GetNotifications(
        [FromQuery] int pageSize = 30)
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        pageSize = Math.Clamp(pageSize, 1, 50);

        var notifications = await _context.Notifications
            .Where(n => n.RecipientId == userId)
            .Include(n => n.Actor)
            .OrderByDescending(n => n.CreatedAt)
            .Take(pageSize)
            .ToListAsync();

        // Which actors does current user follow?
        var actorIds = notifications.Select(n => n.ActorId).Distinct().ToList();
        var followingIds = await _context.UserFollows
            .Where(f => f.FollowerId == userId && actorIds.Contains(f.FolloweeId))
            .Select(f => f.FolloweeId)
            .ToListAsync();

        var result = notifications.Select(n =>
        {
            var actorName = n.Actor?.DisplayName?.Length > 0
                ? n.Actor.DisplayName
                : n.Actor?.UserName ?? "Someone";

            var message = n.Type switch
            {
                "follow" => $"{actorName} started following you",
                _        => "New activity"
            };

            return new NotificationDto
            {
                Id               = n.Id,
                Type             = n.Type,
                ActorId          = n.ActorId,
                ActorUserName    = n.Actor?.UserName ?? "",
                ActorDisplayName = n.Actor?.DisplayName ?? n.Actor?.UserName ?? "",
                ActorAvatarBase64 = n.Actor?.AvatarBase64,
                Message          = message,
                IsRead           = n.IsRead,
                CreatedAt        = n.CreatedAt,
                IsFollowingActor = followingIds.Contains(n.ActorId),
            };
        }).ToList();

        return Ok(result);
    }

    // GET api/notifications/unread-count
    [HttpGet("unread-count")]
    public async Task<ActionResult<int>> GetUnreadCount()
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var count = await _context.Notifications
            .CountAsync(n => n.RecipientId == userId && !n.IsRead);

        return Ok(count);
    }

    // POST api/notifications/read-all
    [HttpPost("read-all")]
    public async Task<IActionResult> MarkAllRead()
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        await _context.Notifications
            .Where(n => n.RecipientId == userId && !n.IsRead)
            .ExecuteUpdateAsync(s => s.SetProperty(n => n.IsRead, true));

        return NoContent();
    }

    private string? GetUserId()
    {
        var id = User.FindFirstValue(ClaimTypes.NameIdentifier);
        return string.IsNullOrEmpty(id)
            ? User.Claims.FirstOrDefault(c => c.Type == "sub")?.Value
            : id;
    }
}
