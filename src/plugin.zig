//! Optional Zengy plugin that publishes `LightingState` from numeric inputs.
//!
//! The plugin does not write Prism lights. The application adapter does that.

const std = @import("std");
const engine = @import("engine");
const lighting = @import("environment_lighting");

/// Shared lighting inputs and the last evaluated state.
pub const LightingResources = struct {
    inputs: lighting.Inputs = .{},
    state: lighting.LightingState = lighting.evaluate(.{}, 10_000),
    clear_sun_lux: f32 = 10_000,
};

/// Registers lighting resources and refreshes them every update.
pub const EnvironmentLightingPlugin = struct {
    pub const id = "zengy.visual.environment_lighting";

    pub fn build(app: *engine.App) !void {
        if (app.resources.get(LightingResources) == null) {
            try app.resources.insert(LightingResources, .{});
        }
        try app.addSystem(.{
            .name = "zengy.visual.environment_lighting.step",
            .stage = .update,
            .writes = engine.access.resources(.{LightingResources}),
            .run = stepLighting,
        });
    }
};

fn stepLighting(ctx: *engine.scheduler.SystemContext) anyerror!void {
    const resources = ctx.resources.get(LightingResources) orelse return;
    resources.state = lighting.evaluate(resources.inputs, resources.clear_sun_lux);
}

test "lighting plugin publishes a headless lighting state" {
    var app = engine.App.init(std.testing.allocator, .{});
    defer app.deinit();
    try app.addPlugin(EnvironmentLightingPlugin);
    try app.initialize();
    const resources = app.resources.get(LightingResources).?;
    resources.inputs.cloud_coverage = 1;
    try app.tick(1.0 / 60.0);
    try std.testing.expect(resources.state.sun_illuminance_lux < 10_000);
}
