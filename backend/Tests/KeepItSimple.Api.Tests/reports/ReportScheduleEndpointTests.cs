using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using KeepItSimple.Api.Controllers;
using KeepItSimple.Api.Models.Reports;
using KeepItSimple.Api.Tests.Support;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;

namespace KeepItSimple.Api.Tests.Reports;

public class ReportScheduleEndpointTests
{
    private static ReportController As(string userId) => new()
    {
        ControllerContext = new ControllerContext
        {
            HttpContext = new DefaultHttpContext { User = new ClaimsPrincipal(new ClaimsIdentity([new Claim(JwtRegisteredClaimNames.Sub, userId)], "test")) },
        },
    };

    private static ReportSchedule Body(ReportPeriod period = ReportPeriod.LastMonth, string zone = "UTC") =>
        new() { Period = period, TimeOfDay = new TimeOnly(9, 0), TimeZone = zone };

    [Fact]
    public async Task GetSchedules_returns_an_empty_list_by_default()
    {
        var result = await As(TestApp.NewUserId()).GetSchedules();

        Assert.Empty(Assert.IsType<List<ReportSchedule>>(Assert.IsType<OkObjectResult>(result.Result).Value));
    }

    [Fact]
    public async Task SaveSchedule_twice_edits_the_same_row()
    {
        var controller = As(TestApp.NewUserId());

        await controller.SaveSchedule(Body());
        var second = Body();
        second.SendEmail = true;
        var saved = Assert.IsType<ReportSchedule>(Assert.IsType<OkObjectResult>((await controller.SaveSchedule(second)).Result).Value);

        Assert.True(saved.SendEmail);
        var list = Assert.IsType<List<ReportSchedule>>(Assert.IsType<OkObjectResult>((await controller.GetSchedules()).Result).Value);
        Assert.Single(list);
    }

    [Fact]
    public async Task SaveSchedule_with_undefined_period_or_unknown_time_zone_returns_400()
    {
        var controller = As(TestApp.NewUserId());

        Assert.IsType<BadRequestObjectResult>((await controller.SaveSchedule(Body((ReportPeriod)99))).Result);
        Assert.IsType<BadRequestObjectResult>((await controller.SaveSchedule(Body(zone: "Not/AZone"))).Result);
    }

    [Fact]
    public async Task DeleteSchedule_returns_400_404_then_204()
    {
        var controller = As(TestApp.NewUserId());

        Assert.IsType<BadRequestObjectResult>(await controller.DeleteSchedule((ReportPeriod)99));
        Assert.IsType<NotFoundResult>(await controller.DeleteSchedule(ReportPeriod.LastMonth));
        await controller.SaveSchedule(Body());
        Assert.IsType<NoContentResult>(await controller.DeleteSchedule(ReportPeriod.LastMonth));
    }

    [Fact]
    public async Task Stranger_cannot_see_change_or_delete_another_users_schedule()
    {
        var owner = As(TestApp.NewUserId());
        var stranger = As(TestApp.NewUserId());
        await owner.SaveSchedule(Body());

        var strangerList = Assert.IsType<List<ReportSchedule>>(Assert.IsType<OkObjectResult>((await stranger.GetSchedules()).Result).Value);
        Assert.Empty(strangerList);
        Assert.IsType<NotFoundResult>(await stranger.DeleteSchedule(ReportPeriod.LastMonth));

        var strangerSave = Body(zone: "Europe/Rome");
        await stranger.SaveSchedule(strangerSave);
        var ownerList = Assert.IsType<List<ReportSchedule>>(Assert.IsType<OkObjectResult>((await owner.GetSchedules()).Result).Value);
        Assert.Equal("UTC", Assert.Single(ownerList).TimeZone);
    }
}
