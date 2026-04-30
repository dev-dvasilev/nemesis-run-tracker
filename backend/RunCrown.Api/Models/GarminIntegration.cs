namespace RunCrown.Api.Models;

public class GarminIntegration
{
    public string    UserId          { get; set; } = string.Empty;
    public string?   RequestToken    { get; set; } // temporary during OAuth handshake
    public string?   RequestSecret   { get; set; }
    public string?   AccessToken     { get; set; }
    public string?   AccessSecret    { get; set; }
    public DateTime? ConnectedAtUtc  { get; set; }
}
