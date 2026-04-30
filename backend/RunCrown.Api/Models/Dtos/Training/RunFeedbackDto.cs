namespace RunCrown.Api.Models.Dtos.Training;

public class RunFeedbackDto
{
    public bool    HasFeedback             { get; set; }
    public string? WorkoutType             { get; set; }
    public double? TargetDistanceMeters    { get; set; }
    public double? ActualDistanceMeters    { get; set; }
    public int?    TargetPaceSecondsPerKm  { get; set; }
    public int?    ActualPaceSecondsPerKm  { get; set; }
    public string  Message                 { get; set; } = string.Empty;
    public string  Emoji                   { get; set; } = string.Empty;
    public bool    SuggestAdapt            { get; set; }
}
