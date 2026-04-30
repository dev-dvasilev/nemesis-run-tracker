using System;

namespace RunCrown.Api.Models.Dtos.Runs
{
    public class RunDto
    {
        public Guid Id { get; set; }

        public DateTime StartTimeUtc { get; set; }
        public DateTime EndTimeUtc { get; set; }
        public int DurationSeconds { get; set; }
        public double DistanceMeters { get; set; }
        public double? AveragePaceSecondsPerKm { get; set; }
        public string? Title { get; set; }
        public string? Notes { get; set; }
        public double? ElevationGainMeters { get; set; }
        public string? RoutePointsJson { get; set; }

        public DateTime CreatedAtUtc { get; set; }
    }
}