namespace RunCrown.Api.Models.Dtos.Training;

public class PlannedWorkoutDto
{
    public Guid Id { get; set; }
    public int WeekNumber { get; set; }
    public int DayOfWeek { get; set; }
    public string WorkoutType { get; set; } = string.Empty;
    public double TargetDistanceMeters { get; set; }
    public int? TargetPaceSecondsPerKm { get; set; }
    public string Description { get; set; } = string.Empty;
    public bool IsCompleted { get; set; }
    public Guid? CompletedRunId { get; set; }
}
