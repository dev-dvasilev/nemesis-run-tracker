using Microsoft.AspNetCore.Identity;

namespace RunCrown.Api.Models;

public class User : IdentityUser
{
    public string? DisplayName { get; set; }
    public string? Bio { get; set; }
    public string? AvatarBase64 { get; set; }
    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;
}