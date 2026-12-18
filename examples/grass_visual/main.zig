//! Visual Grass example: scattered blades sway with Vegetation motion.
const std = @import("std");
const engine = @import("engine");
const grass = @import("grass");
const vegetation = @import("vegetation");
const canvas = @import("canvas");

const State = struct {
    canvas: *canvas.Canvas,
    blades: []grass.Instance,
    time: f32 = 0,
    tick: u64 = 0,
};

fn render(ctx: *engine.SystemContext) !void {
    const state = ctx.resources.get(State) orelse return;
    const view = state.canvas;
    state.time += @max(ctx.deltaSeconds(), 1.0 / 60.0);
    state.tick += 1;

    try view.begin(canvas.rgb(0.45, 0.68, 0.86));
    try view.rect(0, 430, view.width, view.height - 430, canvas.rgb(0.28, 0.46, 0.22));

    for (state.blades) |blade| {
        const motion = vegetation.evaluate(.{
            .position = blade.position,
            .height = blade.scale,
            .stiffness = 0.25,
            .phase = blade.yaw,
        }, .{ .default_velocity = .{ 1, 0, 0.2 }, .default_strength = 1.4 }, state.time, state.tick);
        const base_x = view.width * 0.5 + blade.position[0] * 70;
        const base_y = 470 + blade.position[2] * 28;
        const height = 28 * blade.scale;
        const tip_x = base_x + motion.bend[0] * 18;
        const tip_y = base_y - height + motion.sway * 4;
        try drawBlade(view, base_x, base_y, tip_x, tip_y, blade.color_variation);
    }

    try view.text(24, 24, "Grass", canvas.rgb(0.08, 0.12, 0.16));
    try view.text(24, 52, "blades sway from Vegetation motion", canvas.rgb(0.12, 0.16, 0.2));
    try view.present();
}

fn drawBlade(view: *canvas.Canvas, x0: f32, y0: f32, x1: f32, y1: f32, variation: f32) !void {
    const steps: i32 = 6;
    var i: i32 = 0;
    while (i <= steps) : (i += 1) {
        const t = @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(steps));
        const width = 3.5 * (1 - t) + 1;
        try view.rect(
            x0 + (x1 - x0) * t - width * 0.5,
            y0 + (y1 - y0) * t,
            width,
            6,
            canvas.rgb(0.25 + variation * 0.15, 0.55 + variation * 0.2, 0.18),
        );
    }
}

pub fn main() !void {
    var gpa: std.heap.DebugAllocator(.{}) = .init;
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    const blades = try grass.scatter(allocator, .{
        .min = .{ -6, -4 },
        .max = .{ 6, 4 },
    }, .{ .density_per_square_unit = 1.4, .seed = 11, .min_scale = 0.7, .max_scale = 1.3 });
    defer allocator.free(blades);

    var app = engine.App.init(allocator, .{});
    defer app.deinit();
    try canvas.Canvas.prepare(&app, "Zengy Visual - Grass");
    try app.scheduler.addSystem(.{
        .name = "grass_visual.render",
        .stage = .render_extract,
        .run = render,
    });
    try app.initialize();

    var view = try canvas.Canvas.attach(&app);
    defer view.deinit();
    try app.resources.insert(State, .{ .canvas = &view, .blades = blades });
    try canvas.run(&app);
}
