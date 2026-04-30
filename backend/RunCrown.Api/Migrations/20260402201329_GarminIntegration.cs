using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace RunCrown.Api.Migrations
{
    /// <inheritdoc />
    public partial class GarminIntegration : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "GarminIntegrations",
                columns: table => new
                {
                    UserId = table.Column<string>(type: "text", nullable: false),
                    RequestToken = table.Column<string>(type: "text", nullable: true),
                    RequestSecret = table.Column<string>(type: "text", nullable: true),
                    AccessToken = table.Column<string>(type: "text", nullable: true),
                    AccessSecret = table.Column<string>(type: "text", nullable: true),
                    ConnectedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_GarminIntegrations", x => x.UserId);
                });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "GarminIntegrations");
        }
    }
}
