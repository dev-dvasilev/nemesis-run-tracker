namespace RunCrown.Api.Models.Dtos.Runs;

public class GhostWaypointDto
{
    public double Lat { get; set; }
    public double Lon { get; set; }
    /// Seconds elapsed from the start of the run when this point was recorded.
    public int ElapsedSeconds { get; set; }
}
