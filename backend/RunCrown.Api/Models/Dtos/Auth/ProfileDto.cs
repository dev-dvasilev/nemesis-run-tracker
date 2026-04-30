namespace RunCrown.Api.Models.Dtos.Auth;

public class ProfileDto
{
    public string UserId { get; set; } = "";
    public string UserName { get; set; } = "";
    public string Email { get; set; } = "";
    public string? DisplayName { get; set; }
    public string? Bio { get; set; }
    public string? AvatarBase64 { get; set; }
    public DateTime CreatedAtUtc { get; set; }
}
