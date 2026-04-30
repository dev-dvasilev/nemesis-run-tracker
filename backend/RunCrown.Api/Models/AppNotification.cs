namespace RunCrown.Api.Models;

public class AppNotification
{
    public Guid   Id          { get; set; } = Guid.NewGuid();

    /// <summary>The user who receives this notification.</summary>
    public string RecipientId { get; set; } = string.Empty;
    public User?  Recipient   { get; set; }

    /// <summary>The user who triggered the action.</summary>
    public string ActorId       { get; set; } = string.Empty;
    public User?  Actor         { get; set; }

    /// <summary>"follow" — more types can be added later.</summary>
    public string Type        { get; set; } = string.Empty;

    public bool     IsRead    { get; set; } = false;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}
