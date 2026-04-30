namespace RunCrown.Api.Models;

public enum GoalType { FiveK = 0, TenK = 1, HalfMarathon = 2, FullMarathon = 3 }

public class TrainingPlan
{
    public Guid Id { get; set; }
    public string UserId { get; set; } = default!;
    public User? User { get; set; }

    public GoalType GoalType { get; set; }
    public DateTime RaceDate { get; set; }
    public DateTime StartDate { get; set; }
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;

    // Personalisation fields
    public int DaysPerWeek     { get; set; } = 4;   // 3-6 (derived from RunDaysJson)
    public int ExperienceLevel  { get; set; } = 1;  // 0=Beginner, 1=Intermediate, 2=Advanced
    public double WeeklyBaseKm  { get; set; } = 0;  // Current weekly km when plan starts
    public string RunDaysJson   { get; set; } = "[1,3,5,7]"; // Which weekdays to run (1=Mon…7=Sun)

    public ICollection<PlannedWorkout> Workouts { get; set; } = new List<PlannedWorkout>();
}
