using KeepItSimple.Api.Helpers;
using KeepItSimple.Api.Models;

namespace KeepItSimple.Api.Models.Notifications;

// The single entry point features call. It only queues: NotificationDispatcher sends on its next poll (Notifications:PollIntervalSeconds).
public static class NotificationManager
{
    public static Task EnqueueAsync(string? userId, NotificationChannelType channel, string recipient, string subject, string body, string? link = null)
    {
        if (!Enum.IsDefined(channel))
        {
            throw new ArgumentException($"Unknown notification channel {channel}.", nameof(channel));
        }

        if (string.IsNullOrWhiteSpace(recipient))
        {
            throw new ArgumentException("Recipient is required.", nameof(recipient));
        }

        return Notification.EnqueueAsync(new Notification
        {
            UserId = userId,
            Channel = channel,
            Recipient = recipient,
            Subject = subject,
            Body = body,
            Link = link,
        });
    }

    public static Task EnqueueInAppAsync(string userId, string title, string body, string? link = null) =>
        EnqueueAsync(userId, NotificationChannelType.InApp, userId, title, body, link);

    public static Task EnqueueEmailConfirmationAsync(KeepItSimpleUser user, string confirmationLink) =>
        EnqueueEmailAsync(user, EmailTemplates.EmailConfirmation, confirmationLink);

    public static Task EnqueuePasswordForgotAsync(KeepItSimpleUser user, string resetLink) =>
        EnqueueEmailAsync(user, EmailTemplates.PasswordForgot, resetLink);

    public static async Task EnqueueImportReminderAsync(KeepItSimpleUser user, ImportReminderSetting setting, string link)
    {
        await EnqueueInAppAsync(user.Id, EmailTemplates.ImportReminderTitle, setting.Message ?? EmailTemplates.DefaultReminderBody);
        if (!setting.SendEmail || !user.EmailConfirmed || string.IsNullOrWhiteSpace(user.Email))
        {
            return;
        }

        var (subject, body) = EmailTemplates.ImportReminder(user.UserName ?? user.Email, setting.Message, link);
        await EnqueueAsync(user.Id, NotificationChannelType.Email, user.Email, subject, body);
    }

    public static async Task EnqueueReportReadyAsync(KeepItSimpleUser user, Models.Reports.Report report, bool sendEmail, string baseUrl)
    {
        var link = $"/reports?highlight={report.Id}";
        await EnqueueInAppAsync(user.Id, EmailTemplates.ReportReadyTitle(report.Label), EmailTemplates.ReportReadyBody, link);
        if (!sendEmail || !user.EmailConfirmed || string.IsNullOrWhiteSpace(user.Email))
        {
            return;
        }

        var (subject, body) = EmailTemplates.ReportReady(user.UserName ?? user.Email, report.Label, baseUrl.TrimEnd('/') + link);
        await EnqueueAsync(user.Id, NotificationChannelType.Email, user.Email, subject, body);
    }

    public static Task EnqueueReportLimitReachedAsync(string userId, string label) =>
        EnqueueInAppAsync(userId, $"Your {label} report was not generated",
            $"Your {label} report was not generated: you have {Models.Reports.Report.MaxPerUser} reports. Delete some on the Reports page.", "/reports");

    private static Task EnqueueEmailAsync(KeepItSimpleUser user, Func<string, string, (string Subject, string Body)> template, string link)
    {
        if (string.IsNullOrWhiteSpace(user.Email))
        {
            throw new ArgumentException("User has no email address.", nameof(user));
        }

        var (subject, body) = template(user.UserName ?? user.Email, link);
        return EnqueueAsync(user.Id, NotificationChannelType.Email, user.Email, subject, body);
    }
}
