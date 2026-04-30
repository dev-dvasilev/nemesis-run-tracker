namespace RunCrown.Api.Models;

public class UserFollow
{
    public string FollowerId { get; set; } = string.Empty;
    public User?  Follower   { get; set; }

    public string FolloweeId { get; set; } = string.Empty;
    public User?  Followee   { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}
