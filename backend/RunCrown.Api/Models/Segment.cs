namespace RunCrown.Api.Models;

public class Segment
{
    public Guid Id { get; set; }
    public string Name { get; set; } = string.Empty;
    public string? Description { get; set; }
    public double DistanceMeters { get; set; }

    public double StartLat { get; set; }
    public double StartLon { get; set; }
    public double EndLat { get; set; }
    public double EndLon { get; set; }

    public string CreatedByUserId { get; set; } = string.Empty;
    public User? CreatedByUser { get; set; }
    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;

    public ICollection<SegmentEffort> Efforts { get; set; } = new List<SegmentEffort>();
}
