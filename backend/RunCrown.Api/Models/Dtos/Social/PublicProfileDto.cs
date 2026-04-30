namespace RunCrown.Api.Models.Dtos.Social;

public class PublicProfileDto
{
    public string  UserId       { get; set; } = string.Empty;
    public string  UserName     { get; set; } = string.Empty;
    public string? DisplayName  { get; set; }
    public string? Bio          { get; set; }
    public string? AvatarBase64 { get; set; }

    public int    RunCount            { get; set; }
    public double TotalDistanceMeters { get; set; }
    public int    CrownCount          { get; set; }
    public int    FollowerCount       { get; set; }
    public int    FollowingCount      { get; set; }
    public bool   IsFollowedByCurrentUser { get; set; }
}
