using RunCrown.Api.Models;

namespace RunCrown.Api.Models.Dtos.Training;

public class CreateTrainingPlanRequest
{
    public GoalType    GoalType       { get; set; }
    public DateTime    RaceDate       { get; set; }
    public List<int>   RunDays        { get; set; } = new() { 1, 3, 5, 7 }; // 1=Mon…7=Sun
    public int         ExperienceLevel { get; set; } = 1;  // 0=Beginner, 1=Intermediate, 2=Advanced
    public double      WeeklyBaseKm   { get; set; } = 0;   // Current weekly km
}
