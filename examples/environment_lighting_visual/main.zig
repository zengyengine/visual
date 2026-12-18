//! Visual Environment Lighting example: numeric sun, cloud, and visibility inputs drive the scene.
const std = @import("std");
const engine = @import("engine");
const lighting = @import("environment_lighting");
const canvas = @import("canvas");

const State = struct {
    canvas: *canvas.Canvas,
    time: f32 = 0,
    label: [96]u8 = undefined,
};

fn render(ctx: *engine.SystemContext) !void {
    const state = ctx.resources.get(State) orelse return;
    const view = state.canvas;
    state.time += @max(ctx.deltaSeconds(), 1.0 / 60.0);

    const phase = state.time * 0.15;
    const daylight = std.math.clamp(0.5 + 0.5 * @sin(phase), 0, 1);
    const clouds = 0.35 + 0.35 * @sin(phase * 0.7);
    const state_light = lighting.evaluate(.{
        .sun_direction = .{ @cos(phase), 0.2 + daylight, 0.1 },
        .sun_elevation = daylight * 2 - 1,
        .daylight = daylight,
        .moonlight = 1 - daylight,
        .twilight = 1 - @abs(daylight - 0.5) * 2,
        .cloud_coverage = clouds,
        .visibility = 0.55 + 0.4 * daylight,
    }, 10_000);

    const sky_scale = std.math.clamp(state_light.sun_illuminance_lux / 10_000, 0.08, 1);
    try view.begin(canvas.rgb(0.25 * sky_scale + 0.05, 0.4 * sky_scale + 0.06, 0.7 * sky_scale + 0.1));
    const ground = state_light.ambient_brightness + sky_scale * 0.35;
    try view.rect(0, 460, view.width, view.height - 460, canvas.rgb(ground * 0.7, ground, ground * 0.45));
    try view.rect(180, 300, 160, 160, canvas.rgb(ground * 0.9, ground * 0.75, ground * 0.55));
    try view.circle(820, 180, 36, canvas.rgba(state_light.sun_color[0], state_light.sun_color[1], state_light.sun_color[2], 0.9));

    const fog_alpha = std.math.clamp(state_light.fog_density * 6, 0, 0.55);
    try view.rect(0, 0, view.width, view.height, canvas.rgba(0.75, 0.78, 0.82, fog_alpha));

    const label = try std.fmt.bufPrint(&state.label, "sun {d:.0} lux  fog {d:.3}", .{
        state_light.sun_illuminance_lux,
        state_light.fog_density,
    });
    try view.text(24, 24, "Environment Lighting", canvas.rgb(0.96, 0.97, 0.99));
    try view.text(24, 52, label, canvas.rgb(0.9, 0.93, 0.98));
    try view.present();
}

pub fn main() !void {
    var gpa: std.heap.DebugAllocator(.{}) = .init;
    defer _ = gpa.deinit();

    var app = engine.App.init(gpa.allocator(), .{});
    defer app.deinit();
    try canvas.Canvas.prepare(&app, "Zengy Visual - Environment Lighting");
    try app.scheduler.addSystem(.{
        .name = "lighting_visual.render",
        .stage = .render_extract,
        .run = render,
    });
    try app.initialize();

    var view = try canvas.Canvas.attach(&app);
    defer view.deinit();
    try app.resources.insert(State, .{ .canvas = &view });
    try canvas.run(&app);
}
