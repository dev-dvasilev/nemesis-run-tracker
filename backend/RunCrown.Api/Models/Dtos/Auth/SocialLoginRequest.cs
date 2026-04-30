namespace RunCrown.Api.Models.Dtos.Auth;

public record SocialLoginRequest(
    string Provider,    // "google" | "apple"
    string IdToken,
    string? Email,      // Apple only sends email on first sign-in, pass it from client
    string? DisplayName
);
