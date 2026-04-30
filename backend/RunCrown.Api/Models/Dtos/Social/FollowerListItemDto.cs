namespace RunCrown.Api.Models.Dtos.Social;

public class FollowerListItemDto
{
    public string  UserId       { get; set; } = string.Empty;
    public string  UserName     { get; set; } = string.Empty;
    public string? DisplayName  { get; set; }
    public string? AvatarBase64 { get; set; }
    /// <summary>Does the current user follow this person back?</summary>
    public bool    IsFollowing  { get; set; }
}
