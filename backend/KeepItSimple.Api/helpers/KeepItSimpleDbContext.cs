
using System.Text.Json;
using KeepItSimple.Api.Models;
using KeepItSimple.Api.Models.Auth;
using KeepItSimple.Api.Models.Notifications;
using KeepItSimple.Api.Models.Reports;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Identity.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.ChangeTracking;

namespace KeepItSimple.Api.Helpers;

public class KeepItSimpleDbContext(DbContextOptions<KeepItSimpleDbContext> options) : IdentityDbContext<KeepItSimpleUser>(options)
{
    public DbSet<Transaction> Transactions => Set<Transaction>();
    public DbSet<Pocket> Pockets => Set<Pocket>();
    public DbSet<Category> Categories => Set<Category>();
    public DbSet<CategoryRule> CategoryRules => Set<CategoryRule>();
    public DbSet<ImportMapping> ImportMappings => Set<ImportMapping>();
    public DbSet<RefreshToken> RefreshTokens => Set<RefreshToken>();
    public DbSet<Notification> Notifications => Set<Notification>();
    public DbSet<InAppNotification> InAppNotifications => Set<InAppNotification>();
    public DbSet<ProfilePicture> ProfilePictures => Set<ProfilePicture>();
    public DbSet<ImportReminderSetting> ImportReminderSettings => Set<ImportReminderSetting>();
    public DbSet<Report> Reports => Set<Report>();
    public DbSet<ReportSchedule> ReportSchedules => Set<ReportSchedule>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);
        UseIdentitySchema(modelBuilder);

        modelBuilder.Entity<Transaction>()
            .HasOne(transaction => transaction.Pocket)
            .WithMany(pocket => pocket.Transactions)
            .HasForeignKey(transaction => transaction.PocketId)
            .IsRequired()
            .OnDelete(DeleteBehavior.Restrict);

        modelBuilder.Entity<Category>(entity =>
        {
            entity.HasIndex(category => category.UserId);
            entity.Property(category => category.Key).HasMaxLength(40);
            entity.Property(category => category.Name).HasMaxLength(40).IsRequired();
            entity.Property(category => category.Group).HasMaxLength(40).IsRequired();
            entity.Property(category => category.Icon).HasMaxLength(40).IsRequired();
            entity.Property(category => category.Color).HasMaxLength(7).IsRequired();
            entity.HasOne<KeepItSimpleUser>()
                .WithMany()
                .HasForeignKey(category => category.UserId)
                .IsRequired(false)
                .OnDelete(DeleteBehavior.Restrict);
            entity.HasData(SystemCategories.All);
        });

        modelBuilder.Entity<Transaction>()
            .HasOne<Category>()
            .WithMany()
            .HasForeignKey(transaction => transaction.CategoryId)
            .IsRequired()
            .OnDelete(DeleteBehavior.Restrict);

        modelBuilder.Entity<RefreshToken>(entity =>
        {
            entity.HasIndex(token => token.TokenHash).IsUnique();
            entity.HasIndex(token => token.UserId);
            entity.HasIndex(token => token.SessionId);
            entity.Property(token => token.UserAgent).HasMaxLength(512);
            entity.HasOne<KeepItSimpleUser>()
                .WithMany()
                .HasForeignKey(token => token.UserId)
                .IsRequired()
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<ProfilePicture>(entity =>
        {
            entity.HasKey(picture => picture.UserId);
            entity.Property(picture => picture.ContentType).HasMaxLength(32).IsRequired();
            entity.HasOne<KeepItSimpleUser>()
                .WithOne()
                .HasForeignKey<ProfilePicture>(picture => picture.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<Notification>(entity =>
        {
            entity.HasIndex(notification => new { notification.Status, notification.NextAttemptAt });
            entity.HasIndex(notification => notification.UserId);
            entity.HasOne<KeepItSimpleUser>()
                .WithMany()
                .HasForeignKey(notification => notification.UserId)
                .IsRequired(false)
                .OnDelete(DeleteBehavior.Cascade);
            entity.Property(notification => notification.Recipient).IsRequired();
            entity.Property(notification => notification.Subject).IsRequired();
            entity.Property(notification => notification.Body).IsRequired();
            entity.Property(notification => notification.Link).HasMaxLength(InAppNotification.LinkMaxLength);
        });

        modelBuilder.Entity<InAppNotification>(entity =>
        {
            entity.Property(n => n.Title).HasMaxLength(InAppNotification.TitleMaxLength);
            entity.Property(n => n.Body).HasMaxLength(InAppNotification.BodyMaxLength);
            entity.Property(n => n.Link).HasMaxLength(InAppNotification.LinkMaxLength);
            entity.HasIndex(n => new { n.UserId, n.ReadAt, n.CreatedAt });
            entity.HasIndex(n => n.CreatedAt);
            entity.HasOne<KeepItSimpleUser>()
                .WithMany()
                .HasForeignKey(n => n.UserId)
                .IsRequired()
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<ImportReminderSetting>(entity =>
        {
            entity.HasIndex(s => s.UserId).IsUnique();
            entity.HasIndex(s => s.NextRunAt);
            entity.Property(s => s.Message).HasMaxLength(ImportReminderSetting.MessageMaxLength);
            entity.Property(s => s.TimeZone).HasMaxLength(100);
            entity.HasOne<KeepItSimpleUser>()
                .WithMany()
                .HasForeignKey(s => s.UserId)
                .IsRequired()
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<ReportSchedule>(entity =>
        {
            entity.HasIndex(s => new { s.UserId, s.Period }).IsUnique();
            entity.HasIndex(s => s.NextRunAt);
            entity.Property(s => s.TimeZone).HasMaxLength(100);
            entity.HasOne<KeepItSimpleUser>()
                .WithMany()
                .HasForeignKey(s => s.UserId)
                .IsRequired()
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<Report>(entity =>
        {
            entity.HasIndex(report => new { report.UserId, report.CreatedAt });
            entity.Property(report => report.FileName).HasMaxLength(200);
            entity.Property(report => report.Label).HasMaxLength(50);
            entity.Property(report => report.Data).IsRequired();
            entity.HasOne<KeepItSimpleUser>()
                .WithMany()
                .HasForeignKey(report => report.UserId)
                .IsRequired()
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<Pocket>(entity =>
        {
            entity.HasIndex(pocket => pocket.UserId);
            entity.HasOne<KeepItSimpleUser>()
                .WithMany()
                .HasForeignKey(pocket => pocket.UserId)
                .IsRequired()
                .OnDelete(DeleteBehavior.Restrict);
        });

        modelBuilder.Entity<CategoryRule>(entity =>
        {
            entity.HasIndex(rule => rule.UserId);
            entity.HasOne<Category>()
                .WithMany()
                .HasForeignKey(rule => rule.TargetCategoryId)
                .IsRequired()
                .OnDelete(DeleteBehavior.Restrict);
            entity.HasOne<KeepItSimpleUser>()
                .WithMany()
                .HasForeignKey(rule => rule.UserId)
                .IsRequired()
                .OnDelete(DeleteBehavior.Restrict);
            entity.Property(rule => rule.Name).IsRequired();
            entity.Property(rule => rule.Groups)
                .HasColumnType("jsonb")
                .HasConversion(
                    groups => JsonSerializer.Serialize(groups, CategoryRuleJson.Options),
                    json => JsonSerializer.Deserialize<List<CategoryRuleGroup>>(json, CategoryRuleJson.Options)
                        ?? new List<CategoryRuleGroup>())
                .Metadata.SetValueComparer(new ValueComparer<List<CategoryRuleGroup>>(
                    (left, right) => JsonSerializer.Serialize(left, CategoryRuleJson.Options)
                        == JsonSerializer.Serialize(right, CategoryRuleJson.Options),
                    groups => JsonSerializer.Serialize(groups, CategoryRuleJson.Options).GetHashCode(),
                    groups => JsonSerializer.Deserialize<List<CategoryRuleGroup>>(
                        JsonSerializer.Serialize(groups, CategoryRuleJson.Options),
                        CategoryRuleJson.Options) ?? new List<CategoryRuleGroup>()));
        });

        modelBuilder.Entity<ImportMapping>(entity =>
        {
            entity.HasIndex(mapping => mapping.UserId);
            entity.HasIndex(mapping => new { mapping.UserId, mapping.Name }).IsUnique();
            entity.HasOne<KeepItSimpleUser>()
                .WithMany()
                .HasForeignKey(mapping => mapping.UserId)
                .IsRequired()
                .OnDelete(DeleteBehavior.Cascade);
            entity.Property(mapping => mapping.Name).IsRequired().HasMaxLength(ImportMapping.MaxNameLength);
            entity.Property(mapping => mapping.Columns)
                .HasColumnType("jsonb")
                .HasConversion(
                    columns => JsonSerializer.Serialize(columns, ImportMappingJson.Options),
                    json => JsonSerializer.Deserialize<List<ImportMappingColumn>>(json, ImportMappingJson.Options)
                        ?? new List<ImportMappingColumn>())
                .Metadata.SetValueComparer(new ValueComparer<List<ImportMappingColumn>>(
                    (left, right) => JsonSerializer.Serialize(left, ImportMappingJson.Options)
                        == JsonSerializer.Serialize(right, ImportMappingJson.Options),
                    columns => JsonSerializer.Serialize(columns, ImportMappingJson.Options).GetHashCode(),
                    columns => JsonSerializer.Deserialize<List<ImportMappingColumn>>(
                        JsonSerializer.Serialize(columns, ImportMappingJson.Options),
                        ImportMappingJson.Options) ?? new List<ImportMappingColumn>()));
        });
    }

    private static void UseIdentitySchema(ModelBuilder modelBuilder)
    {
        var identityAssembly = typeof(IdentityUser).Assembly;
        foreach (var entityType in modelBuilder.Model.GetEntityTypes())
        {
            if (entityType.ClrType.Assembly == identityAssembly || entityType.ClrType == typeof(KeepItSimpleUser) || entityType.ClrType == typeof(RefreshToken))
            {
                entityType.SetSchema("identity");
            }
        }
    }

}