namespace RunCrown.Api.Models.Dtos.Social;

public class UserSearchResultDto
{
    public string  UserId       { get; set; } = string.Empty;
    public string  UserName     { get; set; } = string.Empty;
    public string? DisplayName  { get; set; }
    public string? AvatarBase64 { get; set; }
    public bool    IsFollowing  { get; set; }
}
