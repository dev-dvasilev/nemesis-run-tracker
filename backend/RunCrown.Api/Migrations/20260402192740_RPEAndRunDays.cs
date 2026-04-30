using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace RunCrown.Api.Migrations
{
    /// <inheritdoc />
    public partial class RPEAndRunDays : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "RunDaysJson",
                table: "TrainingPlans",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<int>(
                name: "FeelingRating",
                table: "PlannedWorkouts",
                type: "integer",
                nullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "RunDaysJson",
                table: "TrainingPlans");

            migrationBuilder.DropColumn(
                name: "FeelingRating",
                table: "PlannedWorkouts");
        }
    }
}
