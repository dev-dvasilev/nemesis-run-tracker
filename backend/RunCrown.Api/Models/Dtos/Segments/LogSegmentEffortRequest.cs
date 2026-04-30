namespace RunCrown.Api.Models.Dtos.Segments;

public class LogSegmentEffortRequest
{
    public Guid? RunId { get; set; }
    public int DurationSeconds { get; set; }
    public double? AveragePaceSecondsPerKm { get; set; }
}
