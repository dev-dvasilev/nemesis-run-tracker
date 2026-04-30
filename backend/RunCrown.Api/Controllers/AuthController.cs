using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using System.Text.Json;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.IdentityModel.Tokens;
using RunCrown.Api.Models;
using RunCrown.Api.Models.Dtos.Auth;
using LoginRequest = RunCrown.Api.Models.Dtos.Auth.LoginRequest;
using RegisterRequest = RunCrown.Api.Models.Dtos.Auth.RegisterRequest;

namespace RunCrown.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
[EnableRateLimiting("auth")]
public class AuthController : ControllerBase
{
    private readonly UserManager<User> _userManager;
    private readonly SignInManager<User> _signInManager;
    private readonly IConfiguration _configuration;

    public AuthController(
        UserManager<User> userManager,
        SignInManager<User> signInManager,
        IConfiguration configuration)
    {
        _userManager    = userManager;
        _signInManager  = signInManager;
        _configuration  = configuration;
    }

    // POST: api/auth/register
    [HttpPost("register")]
    public async Task<ActionResult<AuthResponse>> Register([FromBody] RegisterRequest model)
    {
        if (!ModelState.IsValid)
            return BadRequest(ModelState);

        var existing = await _userManager.FindByEmailAsync(model.Email);
        if (existing != null)
            return BadRequest(new { message = "Email already in use" });

        var user = new User
        {
            UserName = model.UserName,
            Email    = model.Email
        };

        var result = await _userManager.CreateAsync(user, model.Password);
        if (!result.Succeeded)
        {
            return BadRequest(new
            {
                message = "Registration failed",
                errors  = result.Errors.Select(e => e.Description)
            });
        }

        var token = GenerateJwtToken(user);

        return Ok(new AuthResponse
        {
            Token    = token,
            UserId   = user.Id,
            UserName = user.UserName!,
            Email    = user.Email!
        });
    }

    // POST: api/auth/login
    [HttpPost("login")]
    public async Task<ActionResult<AuthResponse>> Login([FromBody] LoginRequest model)
    {
        if (!ModelState.IsValid)
            return BadRequest(ModelState);

        var user = await _userManager.FindByEmailAsync(model.Email);
        if (user == null)
            return Unauthorized(new { message = "Invalid email or password" });

        var result = await _signInManager.CheckPasswordSignInAsync(user, model.Password, false);
        if (!result.Succeeded)
            return Unauthorized(new { message = "Invalid email or password" });

        var token = GenerateJwtToken(user);

        return Ok(new AuthResponse
        {
            Token    = token,
            UserId   = user.Id,
            UserName = user.UserName!,
            Email    = user.Email!
        });
    }

    // POST: api/auth/social
    [HttpPost("social")]
    public async Task<ActionResult<AuthResponse>> SocialLogin([FromBody] SocialLoginRequest req)
    {
        string? email       = null;
        string? displayName = null;

        if (req.Provider == "google")
        {
            var info = await ValidateGoogleToken(req.IdToken);
            if (info == null) return Unauthorized(new { message = "Invalid Google token" });
            email       = info.Value.email;
            displayName = info.Value.name;
        }
        else if (req.Provider == "apple")
        {
            var info = await ValidateAppleToken(req.IdToken);
            if (info == null) return Unauthorized(new { message = "Invalid Apple token" });
            // Apple only returns email on first sign-in; subsequent logins pass null
            email       = info.Value.email ?? req.Email;
            displayName = req.DisplayName;
        }
        else
        {
            return BadRequest(new { message = "Unknown provider" });
        }

        if (string.IsNullOrEmpty(email))
            return BadRequest(new { message = "Could not retrieve email from provider" });

        var user = await _userManager.FindByEmailAsync(email);
        if (user == null)
        {
            // Auto-create account from social provider
            var baseUsername = email.Split('@')[0].ToLower().Replace(".", "_");
            var userName     = baseUsername + "_" + Random.Shared.Next(1000, 9999);
            user = new User
            {
                UserName       = userName,
                Email          = email,
                DisplayName    = displayName,
                EmailConfirmed = true,
            };
            var result = await _userManager.CreateAsync(user);
            if (!result.Succeeded)
                return BadRequest(new
                {
                    message = "Failed to create account",
                    errors  = result.Errors.Select(e => e.Description)
                });
        }

        var token = GenerateJwtToken(user);
        return Ok(new AuthResponse { Token = token, UserId = user.Id, UserName = user.UserName!, Email = user.Email! });
    }

    // GET: api/auth/profile
    [HttpGet("profile")]
    [Microsoft.AspNetCore.Authorization.Authorize]
    public async Task<ActionResult<ProfileDto>> GetProfile()
    {
        var userId = User.FindFirstValue(System.IdentityModel.Tokens.Jwt.JwtRegisteredClaimNames.Sub)
                     ?? User.FindFirstValue(ClaimTypes.NameIdentifier);
        if (userId == null) return Unauthorized();

        var user = await _userManager.FindByIdAsync(userId);
        if (user == null) return NotFound();

        return Ok(ToProfileDto(user));
    }

    // PUT: api/auth/profile
    [HttpPut("profile")]
    [Microsoft.AspNetCore.Authorization.Authorize]
    public async Task<ActionResult<ProfileDto>> UpdateProfile([FromBody] UpdateProfileRequest dto)
    {
        var userId = User.FindFirstValue(System.IdentityModel.Tokens.Jwt.JwtRegisteredClaimNames.Sub)
                     ?? User.FindFirstValue(ClaimTypes.NameIdentifier);
        if (userId == null) return Unauthorized();

        var user = await _userManager.FindByIdAsync(userId);
        if (user == null) return NotFound();

        user.DisplayName  = dto.DisplayName;
        user.Bio          = dto.Bio;
        if (dto.AvatarBase64 != null)
            user.AvatarBase64 = dto.AvatarBase64;

        await _userManager.UpdateAsync(user);

        return Ok(ToProfileDto(user));
    }

    private static ProfileDto ToProfileDto(User user) => new()
    {
        UserId       = user.Id,
        UserName     = user.UserName ?? "",
        Email        = user.Email ?? "",
        DisplayName  = user.DisplayName,
        Bio          = user.Bio,
        AvatarBase64 = user.AvatarBase64,
        CreatedAtUtc = user.CreatedAtUtc,
    };

    private string GenerateJwtToken(User user)
    {
        var jwtSection  = _configuration.GetSection("Jwt");
        var key         = jwtSection["Key"] ?? throw new Exception("Jwt:Key missing");
        var issuer      = jwtSection["Issuer"];
        var audience    = jwtSection["Audience"];

        var authClaims = new List<Claim>
        {
            new(JwtRegisteredClaimNames.Sub, user.Id),
            new(JwtRegisteredClaimNames.Email, user.Email ?? ""),
            new(JwtRegisteredClaimNames.Jti, Guid.NewGuid().ToString())
        };

        var signingKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(key));
        var creds      = new SigningCredentials(signingKey, SecurityAlgorithms.HmacSha256);

        var token = new JwtSecurityToken(
            issuer: issuer,
            audience: audience,
            claims: authClaims,
            expires: DateTime.UtcNow.AddDays(30),
            signingCredentials: creds);

        return new JwtSecurityTokenHandler().WriteToken(token);
    }

    // ── Social token validators ───────────────────────────────────────────────

    private static async Task<(string email, string name)?> ValidateGoogleToken(string idToken)
    {
        try
        {
            using var client = new HttpClient();
            var url      = $"https://oauth2.googleapis.com/tokeninfo?id_token={Uri.EscapeDataString(idToken)}";
            var response = await client.GetAsync(url);
            if (!response.IsSuccessStatusCode) return null;

            var json = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
            var root = json.RootElement;

            // Verify the token is from Google (not tampered)
            if (!root.TryGetProperty("email", out var emailEl)) return null;
            var email = emailEl.GetString() ?? "";
            var name  = root.TryGetProperty("name", out var nameEl) ? nameEl.GetString() ?? "" : "";

            return (email, name);
        }
        catch
        {
            return null;
        }
    }

    private static async Task<(string? email, string sub)?> ValidateAppleToken(string idToken)
    {
        try
        {
            // Fetch Apple's public keys
            using var client = new HttpClient();
            var keysJson = await client.GetStringAsync("https://appleid.apple.com/auth/keys");
            var keySet   = new JsonWebKeySet(keysJson);

            var handler  = new JwtSecurityTokenHandler();
            var validationParams = new TokenValidationParameters
            {
                ValidIssuer        = "https://appleid.apple.com",
                ValidateIssuer     = true,
                ValidateAudience   = false, // bundle ID varies by app; skip here
                ValidateLifetime   = true,
                IssuerSigningKeys  = keySet.Keys,
            };

            var principal = handler.ValidateToken(idToken, validationParams, out _);
            var email     = principal.FindFirst("email")?.Value;
            var sub       = principal.FindFirst(JwtRegisteredClaimNames.Sub)?.Value
                            ?? principal.FindFirst(ClaimTypes.NameIdentifier)?.Value ?? "";

            return (email, sub);
        }
        catch
        {
            return null;
        }
    }
}
