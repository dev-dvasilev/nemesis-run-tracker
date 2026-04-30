namespace RunCrown.Api.Models.Dtos.Segments;

public class SegmentLeaderEntryDto
{
    public int Rank { get; set; }
    public string UserId { get; set; } = string.Empty;
    public string UserName { get; set; } = string.Empty;
    public int DurationSeconds { get; set; }
    public double? AveragePaceSecondsPerKm { get; set; }
    public DateTime RecordedAt { get; set; }
    public bool IsCurrentUser { get; set; }
}
