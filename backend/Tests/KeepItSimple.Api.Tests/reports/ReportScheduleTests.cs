using KeepItSimple.Api.Helpers;
using KeepItSimple.Api.Models.Reports;
using KeepItSimple.Api.Tests.Support;

namespace KeepItSimple.Api.Tests.Reports;

public class ReportScheduleTests
{
    private static DateTime Utc(int y, int m, int d, int h = 0, int min = 0) => new(y, m, d, h, min, 0, DateTimeKind.Utc);

    private static ReportSchedule Valid(ReportPeriod period = ReportPeriod.LastMonth) =>
        new() { Period = period, TimeOfDay = new TimeOnly(2, 0), TimeZone = "UTC" };

    [Fact]
    public void GenericNextRunUtc_every_day_returns_next_slot()
    {
        var next = ReminderSchedule.NextRunUtc(TimeZoneInfo.Utc, new TimeOnly(9, 0), _ => true, Utc(2026, 5, 1, 10), 5);

        Assert.Equal(Utc(2026, 5, 2, 9), next);
    }

    [Fact]
    public void GenericNextRunUtc_time_in_dst_gap_moves_forward_an_hour()
    {
        var rome = TimeZoneInfo.FindSystemTimeZoneById("Europe/Rome");

        var next = ReminderSchedule.NextRunUtc(rome, new TimeOnly(2, 30), d => d == new DateOnly(2026, 3, 29), Utc(2026, 3, 1), 62);

        Assert.Equal(Utc(2026, 3, 29, 1, 30), next);
    }

    [Fact]
    public void GenericNextRunUtc_match_365_days_away_is_found()
    {
        var target = new DateOnly(2027, 1, 1);

        var next = ReminderSchedule.NextRunUtc(TimeZoneInfo.Utc, new TimeOnly(2, 0), d => d == target, Utc(2026, 1, 1, 3), 370);

        Assert.Equal(Utc(2027, 1, 1, 2), next);
    }

    [Fact]
    public void GenericNextRunUtc_no_match_in_range_throws()
    {
        Assert.Throws<InvalidOperationException>(() =>
            ReminderSchedule.NextRunUtc(TimeZoneInfo.Utc, new TimeOnly(2, 0), _ => false, Utc(2026, 1, 1), 5));
    }

    [Theory]
    [InlineData(3, 2026, 2, 1)] // on the 1st, after the time: next month
    [InlineData(1, 2026, 1, 1)] // on the 1st, before the time: same day
    public void NextRunUtc_monthly_on_the_first(int hour, int ey, int em, int ed)
    {
        var next = ReportSchedule.NextRunUtc(ReportPeriod.LastMonth, new TimeOnly(2, 0), "UTC", Utc(2026, 1, 1, hour));

        Assert.Equal(Utc(ey, em, ed, 2), next);
    }

    [Fact]
    public void NextRunUtc_quarterly_only_in_quarter_months()
    {
        var next = ReportSchedule.NextRunUtc(ReportPeriod.LastQuarter, new TimeOnly(2, 0), "UTC", Utc(2026, 4, 2));

        Assert.Equal(Utc(2026, 7, 1, 2), next);
    }

    [Fact]
    public void NextRunUtc_yearly_only_on_first_of_january()
    {
        var next = ReportSchedule.NextRunUtc(ReportPeriod.LastYear, new TimeOnly(2, 0), "UTC", Utc(2026, 1, 1, 5));

        Assert.Equal(Utc(2027, 1, 1, 2), next);
    }

    [Fact]
    public void NextRunUtc_zone_ahead_of_utc_uses_local_first_of_month()
    {
        // 00:30 on the 1st in Rome (UTC+1 in winter) is 23:30 UTC on the previous day.
        var next = ReportSchedule.NextRunUtc(ReportPeriod.LastMonth, new TimeOnly(0, 30), "Europe/Rome", Utc(2026, 1, 15));

        Assert.Equal(Utc(2026, 1, 31, 23, 30), next);
    }

    [Fact]
    public async Task CreateAsync_with_period_date_resolves_that_period_but_stamps_utc_now()
    {
        var userId = TestApp.NewUserId();
        var now = Utc(2026, 5, 3, 10);

        var report = await Report.CreateAsync(ReportPeriod.LastMonth, userId, now, Utc(2026, 2, 1, 2));

        Assert.Equal(Utc(2026, 1, 1), report.PeriodStart);
        Assert.Equal(now, report.CreatedAt);
    }

    [Fact]
    public async Task UpsertAsync_twice_same_period_edits_one_row()
    {
        var userId = TestApp.NewUserId();
        await ReportSchedule.UpsertAsync(Valid(), userId, Utc(2026, 1, 10));
        var changed = Valid();
        changed.SendEmail = true;

        await ReportSchedule.UpsertAsync(changed, userId, Utc(2026, 1, 10));

        var all = await ReportSchedule.GetAllAsync(userId);
        Assert.Single(all);
        Assert.True(all[0].SendEmail);
    }

    [Fact]
    public async Task UpsertAsync_only_send_email_change_keeps_a_due_next_run()
    {
        var userId = TestApp.NewUserId();
        var saved = await ReportSchedule.UpsertAsync(Valid(), userId, Utc(2026, 1, 10));
        var due = Utc(2026, 1, 20);
        await ReportSchedule.SetNextRunAsync(saved.Id, due);
        var changed = Valid();
        changed.SendEmail = true;

        var result = await ReportSchedule.UpsertAsync(changed, userId, Utc(2026, 2, 5));

        Assert.Equal(due, result.NextRunAt);
    }

    [Fact]
    public async Task UpsertAsync_changed_time_of_day_recomputes_next_run()
    {
        var userId = TestApp.NewUserId();
        await ReportSchedule.UpsertAsync(Valid(), userId, Utc(2026, 1, 10));
        var changed = Valid();
        changed.TimeOfDay = new TimeOnly(5, 0);

        var result = await ReportSchedule.UpsertAsync(changed, userId, Utc(2026, 1, 10));

        Assert.Equal(Utc(2026, 2, 1, 5), result.NextRunAt);
    }

    [Fact]
    public async Task UpsertAsync_valid_sets_next_run()
    {
        var saved = await ReportSchedule.UpsertAsync(Valid(), TestApp.NewUserId(), Utc(2026, 1, 10));

        Assert.Equal(Utc(2026, 2, 1, 2), saved.NextRunAt);
    }

    [Fact]
    public async Task UpsertAsync_unknown_time_zone_throws()
    {
        var bad = Valid();
        bad.TimeZone = "Mars/Base";

        await Assert.ThrowsAsync<ArgumentException>(() => ReportSchedule.UpsertAsync(bad, TestApp.NewUserId(), Utc(2026, 1, 10)));
    }

    [Fact]
    public async Task UpsertAsync_undefined_period_throws()
    {
        var bad = Valid((ReportPeriod)99);

        await Assert.ThrowsAsync<ArgumentException>(() => ReportSchedule.UpsertAsync(bad, TestApp.NewUserId(), Utc(2026, 1, 10)));
    }

    [Fact]
    public async Task GetAllAsync_is_empty_by_default_and_user_scoped()
    {
        var owner = TestApp.NewUserId();
        await ReportSchedule.UpsertAsync(Valid(), owner, Utc(2026, 1, 10));

        Assert.Empty(await ReportSchedule.GetAllAsync(TestApp.NewUserId()));
        Assert.Single(await ReportSchedule.GetAllAsync(owner));
    }

    [Fact]
    public async Task DeleteAsync_other_users_row_returns_false_and_keeps_it()
    {
        var owner = TestApp.NewUserId();
        await ReportSchedule.UpsertAsync(Valid(), owner, Utc(2026, 1, 10));

        Assert.False(await ReportSchedule.DeleteAsync(ReportPeriod.LastMonth, TestApp.NewUserId()));
        Assert.Single(await ReportSchedule.GetAllAsync(owner));
        Assert.True(await ReportSchedule.DeleteAsync(ReportPeriod.LastMonth, owner));
        Assert.Empty(await ReportSchedule.GetAllAsync(owner));
    }

    [Fact]
    public async Task GetDueAsync_returns_only_due_rows()
    {
        var userId = TestApp.NewUserId();
        var due = await ReportSchedule.UpsertAsync(Valid(ReportPeriod.LastMonth), userId, Utc(2026, 1, 10));
        var later = await ReportSchedule.UpsertAsync(Valid(ReportPeriod.LastYear), userId, Utc(2026, 1, 10));

        var result = await ReportSchedule.GetDueAsync(Utc(2026, 2, 1, 3));

        Assert.Contains(result, s => s.Id == due.Id);
        Assert.DoesNotContain(result, s => s.Id == later.Id);
    }

    [Fact]
    public async Task SetNextRunAsync_updates_the_row()
    {
        var userId = TestApp.NewUserId();
        var saved = await ReportSchedule.UpsertAsync(Valid(), userId, Utc(2026, 1, 10));

        await ReportSchedule.SetNextRunAsync(saved.Id, Utc(2030, 1, 1));

        Assert.Equal(Utc(2030, 1, 1), (await ReportSchedule.GetAllAsync(userId))[0].NextRunAt);
    }
}
