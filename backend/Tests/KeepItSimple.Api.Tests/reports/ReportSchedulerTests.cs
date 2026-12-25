using KeepItSimple.Api.BackgroundServices;
using KeepItSimple.Api.Helpers;
using KeepItSimple.Api.Models;
using KeepItSimple.Api.Models.Notifications;
using KeepItSimple.Api.Models.Reports;
using KeepItSimple.Api.Settings;
using KeepItSimple.Api.Tests.Support;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;

namespace KeepItSimple.Api.Tests.Reports;

// Dates sit in 2020 and 2021 so other tests' schedules are never due.
public class ReportSchedulerTests
{
    private static DateTime Utc(int y, int m, int d, int h = 0, int min = 0) => new(y, m, d, h, min, 0, DateTimeKind.Utc);

    private static ReportScheduler NewScheduler() => new(
        Options.Create(new NotificationSettings()),
        Options.Create(new FrontendSettings { BaseUrl = "https://app.test/" }),
        NullLogger<ReportScheduler>.Instance);

    private static async Task<string> SeedUserAsync(bool confirmed = true)
    {
        var id = TestApp.NewUserId();
        await KeepItSimpleContext.Context.WithDbContextAsync(async db =>
        {
            db.Users.Add(new KeepItSimpleUser { Id = id, UserName = id, Email = $"{id}@example.com", EmailConfirmed = confirmed });
            await db.SaveChangesAsync();
            return 0;
        });
        return id;
    }

    private static Task<ReportSchedule> Schedule(string userId, ReportPeriod period, DateTime createdUtc, string zone = "UTC", TimeOnly? time = null, bool email = false) =>
        ReportSchedule.UpsertAsync(new ReportSchedule { Period = period, TimeOfDay = time ?? new TimeOnly(2, 0), TimeZone = zone, SendEmail = email }, userId, createdUtc);

    private static Task<List<Notification>> OutboxAsync(string userId) =>
        KeepItSimpleContext.Context.WithDbContextAsync(db => db.Notifications.Where(n => n.UserId == userId).ToListAsync());

    [Fact]
    public async Task RunDueAsync_monthly_generates_previous_month_and_advances_next_run()
    {
        var user = await SeedUserAsync();
        await Schedule(user, ReportPeriod.LastMonth, Utc(2020, 3, 15));

        await NewScheduler().RunDueAsync(Utc(2020, 4, 1, 2), CancellationToken.None);

        var report = Assert.Single(await Report.GetAllAsync(user));
        Assert.Equal(Utc(2020, 3, 1), report.PeriodStart);
        Assert.Equal(Utc(2020, 5, 1, 2), Assert.Single(await ReportSchedule.GetAllAsync(user)).NextRunAt);
    }

    [Fact]
    public async Task RunDueAsync_several_days_late_still_reports_the_same_period()
    {
        var user = await SeedUserAsync();
        await Schedule(user, ReportPeriod.LastMonth, Utc(2020, 6, 15));

        await NewScheduler().RunDueAsync(Utc(2020, 7, 5, 9), CancellationToken.None);

        Assert.Equal(Utc(2020, 6, 1), Assert.Single(await Report.GetAllAsync(user)).PeriodStart);
    }

    [Fact]
    public async Task RunDueAsync_quarterly_only_runs_in_a_quarter_start_month()
    {
        var user = await SeedUserAsync();
        await Schedule(user, ReportPeriod.LastQuarter, Utc(2020, 1, 15));

        await NewScheduler().RunDueAsync(Utc(2020, 2, 1, 2), CancellationToken.None);
        Assert.Empty(await Report.GetAllAsync(user));

        await NewScheduler().RunDueAsync(Utc(2020, 4, 1, 2), CancellationToken.None);
        Assert.Equal(Utc(2020, 1, 1), Assert.Single(await Report.GetAllAsync(user)).PeriodStart);
    }

    [Fact]
    public async Task RunDueAsync_yearly_only_runs_on_1_january()
    {
        var user = await SeedUserAsync();
        await Schedule(user, ReportPeriod.LastYear, Utc(2020, 6, 1));

        await NewScheduler().RunDueAsync(Utc(2020, 12, 1, 2), CancellationToken.None);
        Assert.Empty(await Report.GetAllAsync(user));

        await NewScheduler().RunDueAsync(Utc(2021, 1, 1, 2), CancellationToken.None);
        Assert.Equal(Utc(2020, 1, 1), Assert.Single(await Report.GetAllAsync(user)).PeriodStart);
    }

    [Fact]
    public async Task RunDueAsync_uses_the_local_date_to_pick_the_period()
    {
        var user = await SeedUserAsync();
        await Schedule(user, ReportPeriod.LastMonth, Utc(2020, 2, 10), "Europe/Rome", new TimeOnly(0, 30));

        // 00:30 on 1 March in Rome is still 29 February in UTC.
        await NewScheduler().RunDueAsync(Utc(2020, 2, 29, 23, 30), CancellationToken.None);

        Assert.Equal(Utc(2020, 2, 1), Assert.Single(await Report.GetAllAsync(user)).PeriodStart);
    }

    [Fact]
    public async Task RunDueAsync_missing_user_clears_the_next_run_and_does_not_throw()
    {
        var user = TestApp.NewUserId();
        await Schedule(user, ReportPeriod.LastMonth, Utc(2020, 8, 15));

        await NewScheduler().RunDueAsync(Utc(2020, 9, 1, 2), CancellationToken.None);

        Assert.Null(Assert.Single(await ReportSchedule.GetAllAsync(user)).NextRunAt);
        Assert.Empty(await Report.GetAllAsync(user));
    }

    [Fact]
    public async Task RunDueAsync_at_the_report_limit_notifies_once_and_deletes_nothing()
    {
        var user = await SeedUserAsync();
        for (var i = 0; i < Report.MaxPerUser; i++)
        {
            await Report.SaveAsync(new Report { Period = ReportPeriod.LastMonth, Label = "Old", FileName = "r.xlsx", Data = [1], CreatedAt = Utc(2019, 1, 1) }, user);
        }
        await Schedule(user, ReportPeriod.LastMonth, Utc(2020, 10, 15));

        await NewScheduler().RunDueAsync(Utc(2020, 11, 1, 2), CancellationToken.None);

        Assert.Equal(Report.MaxPerUser, await Report.CountAsync(user));
        var rows = await OutboxAsync(user);
        var note = Assert.Single(rows);
        Assert.Equal(NotificationChannelType.InApp, note.Channel);
        Assert.Contains("not generated", note.Body);
        Assert.Equal("/reports", note.Link);
    }

    [Theory]
    [InlineData(true, true, true)]
    [InlineData(false, true, false)]
    [InlineData(true, false, false)]
    public async Task RunDueAsync_emails_only_when_asked_and_confirmed(bool sendEmail, bool confirmed, bool expectEmail)
    {
        var user = await SeedUserAsync(confirmed);
        await Schedule(user, ReportPeriod.LastMonth, Utc(2020, 12, 15), email: sendEmail);

        await NewScheduler().RunDueAsync(Utc(2021, 1, 1, 2), CancellationToken.None);

        var report = Assert.Single(await Report.GetAllAsync(user));
        var rows = await OutboxAsync(user);
        var inApp = Assert.Single(rows, n => n.Channel == NotificationChannelType.InApp);
        Assert.Equal($"/reports?highlight={report.Id}", inApp.Link);
        var emails = rows.Where(n => n.Channel == NotificationChannelType.Email).ToList();
        Assert.Equal(expectEmail, emails.Count == 1);
        if (expectEmail)
        {
            Assert.Contains($"https://app.test/reports?highlight={report.Id}", emails[0].Body);
        }
    }

    [Fact]
    public async Task Notification_stays_after_its_report_is_deleted()
    {
        var user = await SeedUserAsync();
        await Schedule(user, ReportPeriod.LastMonth, Utc(2020, 1, 15));
        await NewScheduler().RunDueAsync(Utc(2020, 2, 1, 2), CancellationToken.None);
        var report = Assert.Single(await Report.GetAllAsync(user));

        Assert.True(await Report.DeleteAsync(report.Id, user));

        Assert.Equal($"/reports?highlight={report.Id}", Assert.Single(await OutboxAsync(user)).Link);
    }

    [Fact]
    public async Task RunDueAsync_an_unusable_time_zone_does_not_block_the_next_schedule()
    {
        var bad = await SeedUserAsync();
        var good = await SeedUserAsync();
        await Schedule(good, ReportPeriod.LastMonth, Utc(2020, 4, 15));
        await KeepItSimpleContext.Context.WithDbContextAsync(async db =>
        {
            db.ReportSchedules.Add(new ReportSchedule { UserId = bad, Period = ReportPeriod.LastMonth, TimeZone = "Not/AZone", NextRunAt = Utc(2020, 4, 30) });
            await db.SaveChangesAsync();
            return 0;
        });

        await NewScheduler().RunDueAsync(Utc(2020, 5, 1, 2), CancellationToken.None);

        Assert.Empty(await Report.GetAllAsync(bad));
        Assert.Single(await Report.GetAllAsync(good));
        Assert.Single(await OutboxAsync(bad), n => n.Subject.Contains("paused"));
        Assert.Single(await OutboxAsync(bad));
        Assert.DoesNotContain(await OutboxAsync(good), n => n.Subject.Contains("paused"));
    }
}
