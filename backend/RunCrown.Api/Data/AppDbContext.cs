using Microsoft.AspNetCore.Identity.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore;
using RunCrown.Api.Models;

namespace RunCrown.Api.Data;

public class AppDbContext : IdentityDbContext<User>
{
    public AppDbContext(DbContextOptions<AppDbContext> options)
        : base(options)
    {
    }

    public DbSet<Run> Runs { get; set; }
    public DbSet<TrainingPlan> TrainingPlans { get; set; }
    public DbSet<PlannedWorkout> PlannedWorkouts { get; set; }
    public DbSet<Segment> Segments { get; set; }
    public DbSet<SegmentEffort> SegmentEfforts { get; set; }
    public DbSet<UserFollow> UserFollows { get; set; }
    public DbSet<RunReaction> RunReactions { get; set; }
    public DbSet<AppNotification> Notifications { get; set; }
    public DbSet<GarminIntegration> GarminIntegrations { get; set; }

    protected override void OnModelCreating(ModelBuilder builder)
    {
        base.OnModelCreating(builder);

        builder.Entity<SegmentEffort>()
            .HasOne(e => e.User)
            .WithMany()
            .HasForeignKey(e => e.UserId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.Entity<SegmentEffort>()
            .HasOne(e => e.Segment)
            .WithMany(s => s.Efforts)
            .HasForeignKey(e => e.SegmentId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.Entity<Segment>()
            .HasOne(s => s.CreatedByUser)
            .WithMany()
            .HasForeignKey(s => s.CreatedByUserId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.Entity<TrainingPlan>()
            .HasOne(p => p.User)
            .WithMany()
            .HasForeignKey(p => p.UserId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.Entity<PlannedWorkout>()
            .HasOne(w => w.Plan)
            .WithMany(p => p.Workouts)
            .HasForeignKey(w => w.PlanId)
            .OnDelete(DeleteBehavior.Cascade);

        // UserFollow — composite PK
        builder.Entity<UserFollow>()
            .HasKey(f => new { f.FollowerId, f.FolloweeId });

        builder.Entity<UserFollow>()
            .HasOne(f => f.Follower)
            .WithMany()
            .HasForeignKey(f => f.FollowerId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.Entity<UserFollow>()
            .HasOne(f => f.Followee)
            .WithMany()
            .HasForeignKey(f => f.FolloweeId)
            .OnDelete(DeleteBehavior.Restrict);

        // RunReaction — unique per (RunId, UserId)
        builder.Entity<RunReaction>()
            .HasIndex(r => new { r.RunId, r.UserId })
            .IsUnique();

        builder.Entity<RunReaction>()
            .HasOne(r => r.Run)
            .WithMany()
            .HasForeignKey(r => r.RunId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.Entity<RunReaction>()
            .HasOne(r => r.User)
            .WithMany()
            .HasForeignKey(r => r.UserId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.Entity<AppNotification>()
            .HasOne(n => n.Recipient)
            .WithMany()
            .HasForeignKey(n => n.RecipientId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.Entity<AppNotification>()
            .HasOne(n => n.Actor)
            .WithMany()
            .HasForeignKey(n => n.ActorId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.Entity<GarminIntegration>()
            .HasKey(g => g.UserId);
    }
}
