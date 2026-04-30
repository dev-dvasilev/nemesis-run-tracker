using System.Text;
using System.Threading.RateLimiting;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using RunCrown.Api.Data;
using RunCrown.Api.Models;

var builder = WebApplication.CreateBuilder(args);

// ── Rate limiting (auth endpoints only) ──────────────────────────────────────
builder.Services.AddRateLimiter(options =>
{
    options.AddFixedWindowLimiter("auth", limiter =>
    {
        limiter.Window               = TimeSpan.FromMinutes(5);
        limiter.PermitLimit          = 20;
        limiter.QueueProcessingOrder = QueueProcessingOrder.OldestFirst;
        limiter.QueueLimit           = 0;
    });
    options.RejectionStatusCode = 429;
});

// DB connection
var connectionString = builder.Configuration.GetConnectionString("DefaultConnection");

// EF Core + PostgreSQL
builder.Services.AddDbContext<AppDbContext>(options =>
    options.UseNpgsql(connectionString));

// Identity
builder.Services.AddIdentity<User, IdentityRole>()
    .AddEntityFrameworkStores<AppDbContext>()
    .AddDefaultTokenProviders();

// JWT
var jwtSection  = builder.Configuration.GetSection("Jwt");
var jwtKey      = jwtSection["Key"] ?? throw new Exception("Jwt:Key missing");
var jwtIssuer   = jwtSection["Issuer"];
var jwtAudience = jwtSection["Audience"];

builder.Services
    .AddAuthentication(options =>
    {
        options.DefaultAuthenticateScheme = JwtBearerDefaults.AuthenticationScheme;
        options.DefaultChallengeScheme    = JwtBearerDefaults.AuthenticationScheme;
    })
    .AddJwtBearer(options =>
    {
        options.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuerSigningKey = true,
            IssuerSigningKey        = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwtKey)),
            ValidateIssuer          = !string.IsNullOrEmpty(jwtIssuer),
            ValidIssuer             = jwtIssuer,
            ValidateAudience        = !string.IsNullOrEmpty(jwtAudience),
            ValidAudience           = jwtAudience,
            ValidateLifetime        = true
        };
    });

builder.Services.AddAuthorization();

// CORS – open for now
builder.Services.AddCors(options =>
{
    options.AddPolicy("FrontendPolicy", policy =>
    {
        policy.AllowAnyOrigin()
              .AllowAnyHeader()
              .AllowAnyMethod();
    });
});

builder.Services.AddScoped<RunCrown.Api.Services.TrainingPlanAdaptor>();
builder.Services.AddScoped<RunCrown.Api.Services.GarminSyncService>();
builder.Services.AddHttpClient();
builder.Services.AddControllers();

var app = builder.Build();

// Force HTTPS in production (Railway terminates TLS, sets X-Forwarded-Proto)
if (!app.Environment.IsDevelopment())
{
    app.UseForwardedHeaders(new ForwardedHeadersOptions
    {
        ForwardedHeaders = ForwardedHeaders.XForwardedProto
    });
    app.UseHsts();
}

app.UseCors("FrontendPolicy");
app.UseRateLimiter();
app.UseAuthentication();
app.UseAuthorization();

app.MapControllers();

// Auto-apply migrations (will work once we add migrations)
using (var scope = app.Services.CreateScope())
{
    var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
    await db.Database.MigrateAsync();
}

await app.RunAsync();
