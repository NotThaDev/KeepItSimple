using KeepItSimple.Api.Helpers;
using KeepItSimple.Api.Models.Notifications;
using KeepItSimple.Api.Models.Notifications.Channels;
using KeepItSimple.Api.Tests.Support;
using Microsoft.EntityFrameworkCore;

namespace KeepItSimple.Api.Tests.Notifications;

public class NotificationLinkTests
{
    [Theory]
    [InlineData(null)]
    [InlineData("/reports")]
    [InlineData("/reports?highlight=5")]
    public void IsValidLink_valid_values_return_true(string? link)
    {
        Assert.True(InAppNotification.IsValidLink(link));
    }

    [Theory]
    [InlineData("//evil.com")]
    [InlineData("https://x")]
    [InlineData("reports")]
    [InlineData("/a\\b")]
    [InlineData("")]
    public void IsValidLink_unsafe_values_return_false(string link)
    {
        Assert.False(InAppNotification.IsValidLink(link));
    }

    [Fact]
    public async Task CreateAsync_with_invalid_link_throws()
    {
        var userId = TestApp.NewUserId();

        await Assert.ThrowsAsync<ArgumentException>(() => InAppNotification.CreateAsync(userId, "t", "b", "https://x"));
    }

    [Fact]
    public async Task EnqueueAsync_with_invalid_link_throws()
    {
        await Assert.ThrowsAsync<ArgumentException>(() =>
            NotificationManager.EnqueueInAppAsync(TestApp.NewUserId(), "t", "b", "//evil.com"));
    }

    [Fact]
    public async Task EnqueueInAppAsync_link_reaches_in_app_row_after_delivery()
    {
        var userId = TestApp.NewUserId();
        await NotificationManager.EnqueueInAppAsync(userId, "Ready", "Body", "/reports?highlight=5");
        var queued = await KeepItSimpleContext.Context.WithDbContextAsync(db =>
            db.Notifications.SingleAsync(n => n.UserId == userId));

        await new InAppChannel().SendAsync(queued, CancellationToken.None);

        var row = (await InAppNotification.ListAsync(false, userId)).Single();
        Assert.Equal("/reports?highlight=5", row.Link);
    }
}
