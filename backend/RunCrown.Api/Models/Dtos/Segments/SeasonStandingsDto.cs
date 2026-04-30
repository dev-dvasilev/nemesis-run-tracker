namespace RunCrown.Api.Models.Dtos.Segments;

public class SeasonStandingsDto
{
    public string SeasonName { get; set; } = string.Empty;   // e.g. "March 2026"
    public DateTime SeasonStart { get; set; }
    public DateTime SeasonEnd { get; set; }
    public int DaysRemaining { get; set; }
    public int TotalSegments { get; set; }
    public List<SeasonRankerDto> Leaderboard { get; set; } = new();
}

public class SeasonRankerDto
{
    public int Rank { get; set; }
    public string UserId { get; set; } = string.Empty;
    public string UserName { get; set; } = string.Empty;
    public int CrownsHeld { get; set; }
    public bool IsCurrentUser { get; set; }
}
