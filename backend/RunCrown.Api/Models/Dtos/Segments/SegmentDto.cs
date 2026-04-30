namespace RunCrown.Api.Models.Dtos.Segments;

public class SegmentDto
{
    public Guid Id { get; set; }
    public string Name { get; set; } = string.Empty;
    public string? Description { get; set; }
    public double DistanceMeters { get; set; }
    public double StartLat { get; set; }
    public double StartLon { get; set; }
    public double EndLat { get; set; }
    public double EndLon { get; set; }
    public SegmentLeaderEntryDto? CrownHolder { get; set; }
    public int EffortCount { get; set; }
    public bool IsMySegment { get; set; }
}
