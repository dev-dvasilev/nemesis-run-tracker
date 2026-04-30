namespace RunCrown.Api.Models;

public class RunReaction
{
    public Guid   Id     { get; set; } = Guid.NewGuid();
    public Guid   RunId  { get; set; }
    public Run?   Run    { get; set; }
    public string UserId { get; set; } = string.Empty;
    public User?  User   { get; set; }
    // One of: "🔥" "❤️" "👏"
    public string Emoji      { get; set; } = string.Empty;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}
