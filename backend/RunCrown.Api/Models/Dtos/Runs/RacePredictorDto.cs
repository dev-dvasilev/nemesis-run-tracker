namespace RunCrown.Api.Models.Dtos.Runs;

public class RacePredictorDto
{
    public bool HasEnoughData { get; set; }
    public double Vdot { get; set; }
    public string BestEffortDescription { get; set; } = string.Empty;

    // Predicted finish times (null = insufficient data for that distance)
    public int? Predicted5KSeconds    { get; set; }
    public int? Predicted10KSeconds   { get; set; }
    public int? PredictedHalfSeconds  { get; set; }
    public int? PredictedFullSeconds  { get; set; }

    public TrainingZonesDto Zones { get; set; } = new();
}

public class TrainingZonesDto
{
    public int EasyMinPaceSecondsPerKm    { get; set; }
    public int EasyMaxPaceSecondsPerKm    { get; set; }
    public int MarathonPaceSecondsPerKm   { get; set; }
    public int ThresholdPaceSecondsPerKm  { get; set; }
    public int IntervalPaceSecondsPerKm   { get; set; }
    public int RepetitionPaceSecondsPerKm { get; set; }
}
