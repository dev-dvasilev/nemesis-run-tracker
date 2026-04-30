namespace RunCrown.Api.Models.Dtos.Training;

public class TrainingPlanDto
{
    public Guid Id { get; set; }
    public string GoalType { get; set; } = string.Empty;
    public DateTime RaceDate { get; set; }
    public DateTime StartDate { get; set; }
    public int TotalWeeks { get; set; }
    public int CurrentWeek { get; set; }
    public bool IsActive { get; set; }
    public int DaysPerWeek { get; set; }
    public int ExperienceLevel { get; set; }
    public List<PlannedWorkoutDto> Workouts { get; set; } = new();
}
