using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using RunCrown.Api.Data;
using RunCrown.Api.Services;

[ApiController]
[Route("api/integrations")]
[Authorize]
public class IntegrationsController : ControllerBase
{
    private readonly GarminSyncService _garmin;
    private readonly AppDbContext _context;

    public IntegrationsController(GarminSyncService garmin, AppDbContext context)
    {
        _garmin  = garmin;
        _context = context;
    }

    // GET: api/integrations/garmin/auth-url
    [HttpGet("garmin/auth-url")]
    public async Task<ActionResult> GetGarminAuthUrl()
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();
        if (!_garmin.IsConfigured)
            return StatusCode(503, new { message = "Garmin API keys not configured on this server." });

        var url = await _garmin.GetAuthorizationUrlAsync(userId);
        return Ok(new { url });
    }

    // POST: api/integrations/garmin/callback
    [HttpPost("garmin/callback")]
    public async Task<ActionResult> GarminCallback([FromBody] GarminCallbackRequest req)
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        await _garmin.ExchangeVerifierAsync(userId, req.OauthToken, req.OauthVerifier);
        return Ok(new { message = "Garmin connected successfully." });
    }

    // POST: api/integrations/garmin/sync
    [HttpPost("garmin/sync")]
    public async Task<ActionResult> SyncGarmin()
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        await _garmin.SyncWorkoutsAsync(userId);
        return Ok(new { message = "Upcoming workouts pushed to Garmin Connect." });
    }

    // GET: api/integrations/garmin/status
    [HttpGet("garmin/status")]
    public async Task<ActionResult> GarminStatus()
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var row = await _context.GarminIntegrations.FindAsync(userId);
        return Ok(new
        {
            connected   = row?.AccessToken != null,
            connectedAt = row?.ConnectedAtUtc,
        });
    }

    // DELETE: api/integrations/garmin
    [HttpDelete("garmin")]
    public async Task<IActionResult> DisconnectGarmin()
    {
        var userId = GetUserId();
        if (userId == null) return Unauthorized();

        var row = await _context.GarminIntegrations.FindAsync(userId);
        if (row != null) _context.GarminIntegrations.Remove(row);
        await _context.SaveChangesAsync();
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

public record GarminCallbackRequest(string OauthToken, string OauthVerifier);
