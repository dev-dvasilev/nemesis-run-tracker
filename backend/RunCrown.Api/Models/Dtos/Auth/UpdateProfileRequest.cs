namespace RunCrown.Api.Models.Dtos.Auth;

public class UpdateProfileRequest
{
    public string? DisplayName { get; set; }
    public string? Bio { get; set; }
    public string? AvatarBase64 { get; set; }
}
