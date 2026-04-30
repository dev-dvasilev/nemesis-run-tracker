namespace RunCrown.Api.Models.Dtos.Social;

public class FeedItemDto
{
    /// <summary>"run" or "crown"</summary>
    public string   Type      { get; set; } = "run";
    public DateTime Timestamp { get; set; }

    // Author
    public string  AuthorUserId      { get; set; } = string.Empty;
    public string  AuthorDisplayName { get; set; } = string.Empty;
    public string  AuthorUserName    { get; set; } = string.Empty;
    public string? AuthorAvatarBase64 { get; set; }

    // Run data (always present)
    public Guid   RunId          { get; set; }
    public string? RunTitle       { get; set; }
    public double  DistanceMeters { get; set; }
    public int     DurationSeconds { get; set; }
    public double? AveragePaceSecondsPerKm { get; set; }
    public double? ElevationGainMeters     { get; set; }

    // Crown data (present when Type == "crown")
    public Guid?   SegmentId            { get; set; }
    public string? SegmentName          { get; set; }
    public double? SegmentDistanceMeters { get; set; }

    // Reactions
    public List<ReactionSummaryDto> Reactions         { get; set; } = new();
    public string?                  CurrentUserReaction { get; set; }
}

public class ReactionSummaryDto
{
    public string Emoji { get; set; } = string.Empty;
    public int    Count { get; set; }
}
