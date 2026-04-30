using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace RunCrown.Api.Migrations
{
    /// <inheritdoc />
    public partial class PersonalisedTrainingPlan : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<int>(
                name: "DaysPerWeek",
                table: "TrainingPlans",
                type: "integer",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<int>(
                name: "ExperienceLevel",
                table: "TrainingPlans",
                type: "integer",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<double>(
                name: "WeeklyBaseKm",
                table: "TrainingPlans",
                type: "double precision",
                nullable: false,
                defaultValue: 0.0);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "DaysPerWeek",
                table: "TrainingPlans");

            migrationBuilder.DropColumn(
                name: "ExperienceLevel",
                table: "TrainingPlans");

            migrationBuilder.DropColumn(
                name: "WeeklyBaseKm",
                table: "TrainingPlans");
        }
    }
}
