namespace RunCrown.Api.Models.Dtos.Segments;

public class CreateSegmentRequest
{
    public string Name { get; set; } = string.Empty;
    public string? Description { get; set; }
    public double DistanceMeters { get; set; }
    public double StartLat { get; set; }
    public double StartLon { get; set; }
    public double EndLat { get; set; }
    public double EndLon { get; set; }
}
