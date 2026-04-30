namespace RunCrown.Api.Models;

public enum WorkoutType { Rest = 0, EasyRun = 1, TempoRun = 2, LongRun = 3, Intervals = 4, StrideRun = 5, Race = 6 }

public class PlannedWorkout
{
    public Guid Id { get; set; }
    public Guid PlanId { get; set; }
    public TrainingPlan? Plan { get; set; }

    public int WeekNumber { get; set; }
    public int DayOfWeek { get; set; } // 1=Mon … 7=Sun
    public WorkoutType WorkoutType { get; set; }

    public double TargetDistanceMeters { get; set; }
    public int? TargetPaceSecondsPerKm { get; set; }
    public string Description { get; set; } = string.Empty;

    public bool IsCompleted { get; set; }
    public Guid? CompletedRunId { get; set; }
    public DateTime? CompletedAt { get; set; }
    public int? FeelingRating { get; set; } // 1=Too hard … 5=Too easy
}
