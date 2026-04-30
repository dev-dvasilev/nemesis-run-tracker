namespace RunCrown.Api.Models.Dtos.Runs;

public class RunListItemDto
{
    public Guid Id { get; set; }
    public string? Title { get; set; }
    public DateTime StartTimeUtc { get; set; }
    public int DurationSeconds { get; set; }
    public double DistanceMeters { get; set; }
    public double? AveragePaceSecondsPerKm { get; set; }
    public double? ElevationGainMeters { get; set; }
}
