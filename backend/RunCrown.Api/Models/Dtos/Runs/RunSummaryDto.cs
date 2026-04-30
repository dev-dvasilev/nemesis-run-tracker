namespace RunCrown.Api.Models.Dtos.Runs;

public class RunSummaryDto
{
    public double TodayDistanceMeters { get; set; }
    public double WeekDistanceMeters { get; set; }
    public double MonthDistanceMeters { get; set; }
    public int TotalRuns { get; set; }
    public double TotalDistanceMeters { get; set; }
    public int TotalDurationSeconds { get; set; }
    public PersonalBestDto? Best5K { get; set; }
    public PersonalBestDto? Best10K { get; set; }
    public PersonalBestDto? BestHalfMarathon { get; set; }
    public PersonalBestDto? BestMarathon { get; set; }
}

public class PersonalBestDto
{
    public int DurationSeconds { get; set; }
    public DateTime AchievedAt { get; set; }
}
