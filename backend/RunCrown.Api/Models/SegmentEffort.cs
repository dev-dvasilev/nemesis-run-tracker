namespace RunCrown.Api.Models;

public class SegmentEffort
{
    public Guid Id { get; set; }

    public Guid SegmentId { get; set; }
    public Segment? Segment { get; set; }

    public Guid? RunId { get; set; }
    public Run? Run { get; set; }

    public string UserId { get; set; } = string.Empty;
    public User? User { get; set; }

    public int DurationSeconds { get; set; }
    public double? AveragePaceSecondsPerKm { get; set; }
    public DateTime RecordedAt { get; set; } = DateTime.UtcNow;
}
