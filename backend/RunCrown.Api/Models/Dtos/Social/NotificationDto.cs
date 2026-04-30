namespace RunCrown.Api.Models.Dtos.Social;

public class NotificationDto
{
    public Guid     Id          { get; set; }
    public string   Type        { get; set; } = string.Empty;
    public string   ActorId     { get; set; } = string.Empty;
    public string   ActorUserName    { get; set; } = string.Empty;
    public string   ActorDisplayName { get; set; } = string.Empty;
    public string?  ActorAvatarBase64 { get; set; }
    public string   Message     { get; set; } = string.Empty;
    public bool     IsRead      { get; set; }
    public DateTime CreatedAt   { get; set; }
    /// <summary>True if the current user already follows the actor back.</summary>
    public bool     IsFollowingActor { get; set; }
}
