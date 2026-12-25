using System.Text.Json.Serialization;
using KeepItSimple.Api.Helpers;
using Microsoft.EntityFrameworkCore;

namespace KeepItSimple.Api.Models.Reports;

/// <summary>
/// A user's recurring report: one per period (monthly, quarterly, yearly). The scheduler reads NextRunAt.
/// </summary>
public class ReportSchedule
{
    [JsonIgnore]
    public int Id { get; set; }
    [JsonIgnore]
    public string UserId { get; set; } = "";
    [JsonConverter(typeof(JsonStringEnumConverter))]
    public ReportPeriod Period { get; set; }
    public TimeOnly TimeOfDay { get; set; }
    public string TimeZone { get; set; } = "UTC";
    public bool SendEmail { get; set; }
    // UTC. Set by the server only; the scheduler reads it.
    [JsonIgnore]
    public DateTime? NextRunAt { get; set; }

    // First scheduled run strictly after afterUtc: the 1st of every month, of Jan/Apr/Jul/Oct, or 1 January, at timeOfDay local time.
    public static DateTime NextRunUtc(ReportPeriod period, TimeOnly timeOfDay, string timeZone, DateTime afterUtc)
    {
        Func<DateOnly, bool> matches = period switch
        {
            ReportPeriod.LastMonth => d => d.Day == 1,
            ReportPeriod.LastQuarter => d => d.Day == 1 && (d.Month - 1) % 3 == 0,
            _ => d => d.Day == 1 && d.Month == 1,
        };
        return ReminderSchedule.NextRunUtc(TimeZoneInfo.FindSystemTimeZoneById(timeZone), timeOfDay, matches, afterUtc, 370);
    }

    public static Task<List<ReportSchedule>> GetAllAsync(string userId)
    {
        return KeepItSimpleContext.Context.WithDbContextAsync(dbContext =>
            dbContext.ReportSchedules.AsNoTracking().Where(s => s.UserId == userId).OrderBy(s => s.Period).ToListAsync());
    }

    public static Task<ReportSchedule> UpsertAsync(ReportSchedule incoming, string userId, DateTime nowUtc)
    {
        if (!Enum.IsDefined(incoming.Period))
        {
            throw new ArgumentException("Unknown report period.");
        }
        var timeZone = (incoming.TimeZone ?? "").Trim();
        if (!TimeZoneInfo.TryFindSystemTimeZoneById(timeZone, out _))
        {
            throw new ArgumentException("Unknown time zone.");
        }
        return UpsertWithRetryAsync(incoming, timeZone, userId, nowUtc);
    }

    private static async Task<ReportSchedule> UpsertWithRetryAsync(ReportSchedule incoming, string timeZone, string userId, DateTime nowUtc)
    {
        try
        {
            return await UpsertOnceAsync(incoming, timeZone, userId, nowUtc);
        }
        // Two concurrent saves of the same (user, period) can both insert; the second hits the unique index, so retry once and it updates.
        // The EF InMemory provider does not enforce the unique index, so this retry is not unit-testable.
        catch (DbUpdateException)
        {
            return await UpsertOnceAsync(incoming, timeZone, userId, nowUtc);
        }
    }

    private static Task<ReportSchedule> UpsertOnceAsync(ReportSchedule incoming, string timeZone, string userId, DateTime nowUtc)
    {
        return KeepItSimpleContext.Context.WithDbContextAsync(async dbContext =>
        {
            var row = await dbContext.ReportSchedules.FirstOrDefaultAsync(s => s.UserId == userId && s.Period == incoming.Period);
            var isNew = row == null;
            if (row == null)
            {
                row = new ReportSchedule { UserId = userId, Period = incoming.Period };
                dbContext.ReportSchedules.Add(row);
            }

            // Only a new row, a missing NextRunAt or a changed time/zone moves the next run; otherwise a run already due stays due.
            var recompute = isNew || row.NextRunAt == null || row.TimeOfDay != incoming.TimeOfDay || row.TimeZone != timeZone;
            row.TimeOfDay = incoming.TimeOfDay;
            row.TimeZone = timeZone;
            row.SendEmail = incoming.SendEmail;
            if (recompute)
            {
                row.NextRunAt = NextRunUtc(row.Period, row.TimeOfDay, row.TimeZone, nowUtc);
            }

            await dbContext.SaveChangesAsync();
            return row;
        });
    }

    public static Task<bool> DeleteAsync(ReportPeriod period, string userId)
    {
        return KeepItSimpleContext.Context.WithDbContextAsync(async dbContext =>
        {
            var row = await dbContext.ReportSchedules.FirstOrDefaultAsync(s => s.UserId == userId && s.Period == period);
            if (row == null)
            {
                return false;
            }

            dbContext.ReportSchedules.Remove(row);
            await dbContext.SaveChangesAsync();
            return true;
        });
    }

    public static Task<List<ReportSchedule>> GetDueAsync(DateTime nowUtc)
    {
        return KeepItSimpleContext.Context.WithDbContextAsync(dbContext =>
            dbContext.ReportSchedules.AsNoTracking()
                .Where(s => s.NextRunAt != null && s.NextRunAt <= nowUtc)
                .OrderBy(s => s.NextRunAt)
                .ToListAsync());
    }

    public static Task SetNextRunAsync(int id, DateTime? nextRunUtc)
    {
        return KeepItSimpleContext.Context.WithDbContextAsync(async dbContext =>
        {
            var row = await dbContext.ReportSchedules.FirstOrDefaultAsync(s => s.Id == id);
            if (row != null)
            {
                row.NextRunAt = nextRunUtc;
                await dbContext.SaveChangesAsync();
            }
            return 0;
        });
    }
}
