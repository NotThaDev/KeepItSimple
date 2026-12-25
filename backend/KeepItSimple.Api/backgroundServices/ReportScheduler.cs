using KeepItSimple.Api.Helpers;
using KeepItSimple.Api.Models;
using KeepItSimple.Api.Models.Notifications;
using KeepItSimple.Api.Models.Reports;
using KeepItSimple.Api.Settings;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace KeepItSimple.Api.BackgroundServices;

// Generates the report of each schedule whose NextRunAt has passed. Relies on KeepItSimpleContext.InitContext running before app.Run().
public class ReportScheduler(IOptions<NotificationSettings> options, IOptions<FrontendSettings> frontend, ILogger<ReportScheduler> logger) : BackgroundService
{
    private readonly NotificationSettings _settings = options.Value;
    private readonly string _baseUrl = frontend.Value.BaseUrl.TrimEnd('/');

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        try
        {
            using var timer = new PeriodicTimer(TimeSpan.FromSeconds(_settings.ReminderPollSeconds));
            do
            {
                try
                {
                    await RunDueAsync(DateTime.UtcNow, stoppingToken);
                }
                catch (Exception ex) when (!stoppingToken.IsCancellationRequested)
                {
                    logger.LogError(ex, "Report scheduling failed.");
                }
            }
            while (await timer.WaitForNextTickAsync(stoppingToken));
        }
        catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
        {
        }
    }

    internal async Task RunDueAsync(DateTime nowUtc, CancellationToken ct)
    {
        // shortcut: loads every due row at once, fine while due schedules per tick stay in the thousands; page by Id if that grows.
        var due = await ReportSchedule.GetDueAsync(nowUtc);
        foreach (var batch in due.Chunk(_settings.BatchSize))
        {
            var ids = batch.Select(s => s.UserId).ToList();
            var users = await KeepItSimpleContext.Context.WithDbContextAsync(db =>
                db.Users.AsNoTracking().Where(u => ids.Contains(u.Id)).ToListAsync());
            var byId = users.ToDictionary(u => u.Id);

            // shortcut: schedules run one after another, so a busy tick is just longer; do not parallelize.
            foreach (var schedule in batch)
            {
                ct.ThrowIfCancellationRequested();
                try
                {
                    await RunOneAsync(schedule, byId.GetValueOrDefault(schedule.UserId), nowUtc);
                }
                catch (Exception ex) when (!ct.IsCancellationRequested)
                {
                    logger.LogError(ex, "Report schedule {Id} failed.", schedule.Id);
                    try
                    {
                        await NotificationManager.EnqueueInAppAsync(schedule.UserId, $"Your {ReportPeriodLabel(schedule.Period)} report could not be generated",
                            "Something went wrong. It will be tried again at the next scheduled run.", "/reports");
                    }
                    catch (Exception noticeEx) when (!ct.IsCancellationRequested)
                    {
                        logger.LogError(noticeEx, "Could not notify the user about failed report schedule {Id}.", schedule.Id);
                    }
                }
            }
        }
    }

    private async Task RunOneAsync(ReportSchedule schedule, KeepItSimpleUser? user, DateTime nowUtc)
    {
        // Advance first: a crash between the two skips one run instead of generating twice.
        // shortcut: single API instance assumed, two instances could both read a due row and generate twice; upgrade to a conditional UPDATE ... WHERE NextRunAt = <old> if the app is scaled out.
        if (user == null)
        {
            await ReportSchedule.SetNextRunAsync(schedule.Id, null);
            return;
        }

        DateTime nextRun;
        try
        {
            nextRun = ReportSchedule.NextRunUtc(schedule.Period, schedule.TimeOfDay, schedule.TimeZone, nowUtc);
        }

        // A time zone the host no longer knows would stay due forever; pause the row instead.
        catch (Exception ex) when (ex is TimeZoneNotFoundException or InvalidTimeZoneException or InvalidOperationException)
        {
            logger.LogWarning(ex, "Report schedule {Id} has an unusable schedule; it is paused.", schedule.Id);
            await ReportSchedule.SetNextRunAsync(schedule.Id, null);
            await NotificationManager.EnqueueInAppAsync(schedule.UserId, $"Your {ReportPeriodLabel(schedule.Period)} schedule was paused",
                "Its time zone is no longer available. Edit the schedule on the Reports page to turn it back on.", "/reports");
            return;
        }
        await ReportSchedule.SetNextRunAsync(schedule.Id, nextRun);

        var label = ReportPeriodLabel(schedule.Period);
        if (await Report.CountAsync(schedule.UserId) >= Report.MaxPerUser)
        {
            await NotificationManager.EnqueueReportLimitReachedAsync(schedule.UserId, label);
            return;
        }

        // The user's local date decides the period: 00:30 local on the 1st can still be the last UTC day of the previous month.
        var periodDate = TimeZoneInfo.ConvertTimeFromUtc(nowUtc, TimeZoneInfo.FindSystemTimeZoneById(schedule.TimeZone));
        var report = await Report.CreateAsync(schedule.Period, schedule.UserId, nowUtc, periodDate);
        await NotificationManager.EnqueueReportReadyAsync(user, report, schedule.SendEmail, _baseUrl);
    }

    private static string ReportPeriodLabel(ReportPeriod period) => period switch
    {
        ReportPeriod.LastMonth => "monthly",
        ReportPeriod.LastQuarter => "quarterly",
        _ => "yearly",
    };
}
