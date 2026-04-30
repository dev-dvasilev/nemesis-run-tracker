namespace RunCrown.Api.Models.Dtos.Training;

public class CompleteWorkoutRequest
{
    public Guid? RunId        { get; set; }
    public int?  FeelingRating { get; set; } // 1=Too hard, 2=Hard, 3=Just right, 4=Easy, 5=Too easy
}
