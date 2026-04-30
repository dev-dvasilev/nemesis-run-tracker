using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using RunCrown.Api.Data;
using RunCrown.Api.Models;

namespace RunCrown.Api.Services;

/// <summary>
/// Garmin Health API integration using OAuth 1.0a.
/// Requires a Garmin developer account at https://developer.garmin.com/health-api/
/// Set "Garmin:ConsumerKey" and "Garmin:ConsumerSecret" in appsettings.json.
/// </summary>
public class GarminSyncService
{
    private readonly string _consumerKey;
    private readonly string _consumerSecret;
    private readonly IHttpClientFactory _http;
    private readonly AppDbContext _context;

    private const string RequestTokenUrl = "https://connectapi.garmin.com/oauth-service/oauth/request_token";
    private const string AuthorizeUrl    = "https://connect.garmin.com/oauthConfirm";
    private const string AccessTokenUrl  = "https://connectapi.garmin.com/oauth-service/oauth/access_token";
    private const string WorkoutsUrl     = "https://apis.garmin.com/wellness-api/rest/workouts";

    public GarminSyncService(IConfiguration config, IHttpClientFactory http, AppDbContext context)
    {
        _consumerKey    = config["Garmin:ConsumerKey"]    ?? "";
        _consumerSecret = config["Garmin:ConsumerSecret"] ?? "";
        _http           = http;
        _context        = context;
    }

    public bool IsConfigured => !string.IsNullOrEmpty(_consumerKey);

    // ── Step 1: Get request token, return Garmin auth URL ────────────────────

    public async Task<string> GetAuthorizationUrlAsync(string userId)
    {
        if (!IsConfigured) throw new InvalidOperationException("Garmin API keys not configured.");

        var client    = _http.CreateClient();
        var nonce     = Guid.NewGuid().ToString("N")[..16];
        var timestamp = DateTimeOffset.UtcNow.ToUnixTimeSeconds().ToString();
        const string callback = "nemesis://garmin-callback";

        var oauthParams = new SortedDictionary<string, string>
        {
            ["oauth_callback"]         = callback,
            ["oauth_consumer_key"]     = _consumerKey,
            ["oauth_nonce"]            = nonce,
            ["oauth_signature_method"] = "HMAC-SHA1",
            ["oauth_timestamp"]        = timestamp,
            ["oauth_version"]          = "1.0",
        };

        oauthParams["oauth_signature"] = BuildSignature("POST", RequestTokenUrl, oauthParams, "");

        var req = new HttpRequestMessage(HttpMethod.Post, RequestTokenUrl);
        req.Headers.Add("Authorization", BuildAuthHeader(oauthParams));
        var res  = await client.SendAsync(req);
        var body = await res.Content.ReadAsStringAsync();
        var qs   = ParseQs(body);

        // Store request token pending user authorization
        var row = await _context.GarminIntegrations.FindAsync(userId);
        if (row == null) { row = new GarminIntegration { UserId = userId }; _context.GarminIntegrations.Add(row); }
        row.RequestToken  = qs.GetValueOrDefault("oauth_token");
        row.RequestSecret = qs.GetValueOrDefault("oauth_token_secret");
        await _context.SaveChangesAsync();

        return $"{AuthorizeUrl}?oauth_token={row.RequestToken}";
    }

    // ── Step 2: Exchange verifier for access token ────────────────────────────

    public async Task ExchangeVerifierAsync(string userId, string oauthToken, string verifier)
    {
        var row = await _context.GarminIntegrations.FindAsync(userId)
            ?? throw new InvalidOperationException("No pending Garmin auth.");

        var client    = _http.CreateClient();
        var nonce     = Guid.NewGuid().ToString("N")[..16];
        var timestamp = DateTimeOffset.UtcNow.ToUnixTimeSeconds().ToString();

        var oauthParams = new SortedDictionary<string, string>
        {
            ["oauth_consumer_key"]     = _consumerKey,
            ["oauth_nonce"]            = nonce,
            ["oauth_signature_method"] = "HMAC-SHA1",
            ["oauth_timestamp"]        = timestamp,
            ["oauth_token"]            = oauthToken,
            ["oauth_verifier"]         = verifier,
            ["oauth_version"]          = "1.0",
        };

        oauthParams["oauth_signature"] = BuildSignature("POST", AccessTokenUrl, oauthParams, row.RequestSecret ?? "");

        var req = new HttpRequestMessage(HttpMethod.Post, AccessTokenUrl);
        req.Headers.Add("Authorization", BuildAuthHeader(oauthParams));
        var res  = await client.SendAsync(req);
        var body = await res.Content.ReadAsStringAsync();
        var qs   = ParseQs(body);

        row.AccessToken    = qs.GetValueOrDefault("oauth_token");
        row.AccessSecret   = qs.GetValueOrDefault("oauth_token_secret");
        row.RequestToken   = null;
        row.RequestSecret  = null;
        row.ConnectedAtUtc = DateTime.UtcNow;
        await _context.SaveChangesAsync();
    }

    // ── Step 3: Push upcoming workouts to Garmin Connect ─────────────────────

    public async Task SyncWorkoutsAsync(string userId)
    {
        var row = await _context.GarminIntegrations.FindAsync(userId);
        if (row?.AccessToken == null) throw new InvalidOperationException("Garmin not connected.");

        var plan = await _context.TrainingPlans
            .Include(p => p.Workouts)
            .AsNoTracking()
            .FirstOrDefaultAsync(p => p.UserId == userId && p.IsActive);

        if (plan == null) return;

        int weeksPassed = (int)Math.Floor((DateTime.UtcNow - plan.StartDate).TotalDays / 7.0);
        var workouts = plan.Workouts
            .Where(w => !w.IsCompleted &&
                        w.WeekNumber >= weeksPassed + 1 &&
                        w.WeekNumber <= weeksPassed + 2 &&
                        w.WorkoutType != WorkoutType.Race)
            .OrderBy(w => w.WeekNumber).ThenBy(w => w.DayOfWeek);

        foreach (var w in workouts)
            await PostWorkoutAsync(w, row.AccessToken, row.AccessSecret ?? "");
    }

    // ── Build Garmin structured workout payload ───────────────────────────────

    private static object BuildPayload(PlannedWorkout w)
    {
        object target = w.TargetPaceSecondsPerKm.HasValue
            ? new
            {
                workoutTargetTypeId  = 6,
                workoutTargetTypeKey = "pace.zone",
                // Garmin pace zone: micros/meter = 1_000_000 / (sec/km)
                targetValueOne       = 1_000_000.0 / (w.TargetPaceSecondsPerKm.Value * 1.10),
                targetValueTwo       = 1_000_000.0 / (w.TargetPaceSecondsPerKm.Value * 0.90),
            }
            : (object)new
            {
                workoutTargetTypeId  = 1,
                workoutTargetTypeKey = "no.target",
                targetValueOne       = 0.0,
                targetValueTwo       = 0.0,
            };

        return new
        {
            workoutName = $"{w.WorkoutType} — {w.TargetDistanceMeters / 1000:F1} km",
            description = w.Description,
            sportType   = new { sportTypeId = 1, sportTypeKey = "running" },
            segments    = new[]
            {
                new
                {
                    segmentType = new { segmentTypeId = 4, segmentTypeKey = "target" },
                    orderIndex  = 0,
                    steps       = new[]
                    {
                        new
                        {
                            type         = "ExecutableStepDTO",
                            stepId       = 1,
                            stepOrder    = 1,
                            stepType     = new { stepTypeId = 3, stepTypeKey = "interval" },
                            endCondition = new
                            {
                                conditionTypeId  = 3,
                                conditionTypeKey = "distance",
                                conditionValue   = w.TargetDistanceMeters,
                            },
                            targetType = target,
                        }
                    }
                }
            }
        };
    }

    private async Task PostWorkoutAsync(PlannedWorkout w, string accessToken, string accessSecret)
    {
        var client    = _http.CreateClient();
        var nonce     = Guid.NewGuid().ToString("N")[..16];
        var timestamp = DateTimeOffset.UtcNow.ToUnixTimeSeconds().ToString();

        var oauthParams = new SortedDictionary<string, string>
        {
            ["oauth_consumer_key"]     = _consumerKey,
            ["oauth_nonce"]            = nonce,
            ["oauth_signature_method"] = "HMAC-SHA1",
            ["oauth_timestamp"]        = timestamp,
            ["oauth_token"]            = accessToken,
            ["oauth_version"]          = "1.0",
        };

        oauthParams["oauth_signature"] = BuildSignature("POST", WorkoutsUrl, oauthParams, accessSecret);

        var req = new HttpRequestMessage(HttpMethod.Post, WorkoutsUrl);
        req.Headers.Add("Authorization", BuildAuthHeader(oauthParams));
        req.Content = new StringContent(
            JsonSerializer.Serialize(BuildPayload(w)), Encoding.UTF8, "application/json");

        await client.SendAsync(req);
    }

    // ── OAuth 1.0a helpers ────────────────────────────────────────────────────

    private string BuildSignature(string method, string url,
        SortedDictionary<string, string> oauthParams, string tokenSecret)
    {
        var paramString = string.Join("&", oauthParams
            .OrderBy(p => p.Key)
            .Select(p => $"{Encode(p.Key)}={Encode(p.Value)}"));

        var baseString = $"{method.ToUpper()}&{Encode(url)}&{Encode(paramString)}";
        var signingKey = $"{Encode(_consumerSecret)}&{Encode(tokenSecret)}";

        using var hmac = new HMACSHA1(Encoding.ASCII.GetBytes(signingKey));
        return Convert.ToBase64String(hmac.ComputeHash(Encoding.ASCII.GetBytes(baseString)));
    }

    private static string BuildAuthHeader(SortedDictionary<string, string> p) =>
        "OAuth " + string.Join(", ", p.Select(kv => $"{kv.Key}=\"{Encode(kv.Value)}\""));

    private static string Encode(string s) =>
        Uri.EscapeDataString(s).Replace("+", "%20");

    private static Dictionary<string, string> ParseQs(string qs) =>
        qs.Split('&')
          .Select(p => p.Split('=', 2))
          .Where(p => p.Length == 2)
          .ToDictionary(p => Uri.UnescapeDataString(p[0]), p => Uri.UnescapeDataString(p[1]));
}
