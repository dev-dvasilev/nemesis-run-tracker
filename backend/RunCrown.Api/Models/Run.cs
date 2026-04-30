using System;
using RunCrown.Api.Models; // for User

namespace RunCrown.Api.Models
{
    public class Run
    {
        public Guid Id { get; set; }

        // FK to Identity user
        public string? UserId { get; set; } 
        public User? User { get; set; } 

        public DateTime StartTimeUtc { get; set; }
        public DateTime EndTimeUtc { get; set; }
        
        /// Total duration in seconds.
        public int DurationSeconds { get; set; }
        
        /// Total distance in meters.
        public double DistanceMeters { get; set; }
        
        /// Average pace in seconds per kilometer (optional).
        public double? AveragePaceSecondsPerKm { get; set; }

        public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;

        public string? Title { get; set; }
        public string? Notes { get; set; }
        public double? ElevationGainMeters { get; set; }
        /// JSON array of {lat, lon} objects representing the GPS route.
        public string? RoutePointsJson { get; set; }
    }
}