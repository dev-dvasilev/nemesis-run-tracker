using System.ComponentModel.DataAnnotations;

namespace RunCrown.Api.Models.Dtos.Runs;

public class ReactDto
{
    [Required]
    public string Emoji { get; set; } = string.Empty;
}
