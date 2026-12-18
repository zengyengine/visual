//! Renderer-neutral lighting values derived from environment simulation.
//!
//! A game or Prism adapter applies `LightingState` to its own lights.

const std = @import("std");

/// Inputs collected from Day Night and Weather. Missing plugins leave defaults.
pub const Inputs = struct {
    sun_direction: [3]f32 = .{ 0, 1, 0 },
    sun_elevation: f32 = 1,
    daylight: f32 = 1,
    moonlight: f32 = 0,
    twilight: f32 = 0,
    cloud_coverage: f32 = 0,
    visibility: f32 = 1,
};

/// Lighting controls for an application renderer adapter.
pub const LightingState = struct {
    sun_direction: [3]f32,
    sun_illuminance_lux: f32,
    sun_color: [3]f32,
    ambient_brightness: f32,
    fog_density: f32,
};

/// Converts environment inputs into lighting values. Does not write renderer resources.
pub fn evaluate(inputs: Inputs, clear_sun_lux: f32) LightingState {
    const daylight = clamp01(inputs.daylight);
    const moonlight = clamp01(inputs.moonlight);
    const clouds = clamp01(inputs.cloud_coverage);
    const visibility = clamp01(inputs.visibility);
    const twilight = clamp01(inputs.twilight);

    const sun_lux = @max(0, clear_sun_lux) * daylight * (1 - clouds * 0.65);
    const moon_lux = 0.25 * @max(0, clear_sun_lux) * moonlight * (1 - clouds * 0.8);
    const warm = twilight * (1 - daylight);
    return .{
        .sun_direction = normalize(.{ -inputs.sun_direction[0], -inputs.sun_direction[1], -inputs.sun_direction[2] }),
        .sun_illuminance_lux = sun_lux + moon_lux,
        .sun_color = .{
            1.0,
            0.98 - warm * 0.25,
            0.94 - warm * 0.45 + moonlight * 0.08,
        },
        .ambient_brightness = 0.08 + 0.16 * daylight + 0.05 * moonlight,
        .fog_density = (1 - visibility) * 0.08 + clouds * 0.01,
    };
}

fn clamp01(value: f32) f32 {
    if (!std.math.isFinite(value)) return 0;
    return std.math.clamp(value, 0, 1);
}

fn normalize(v: [3]f32) [3]f32 {
    const len = @sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);
    if (!(len > 0)) return .{ 0, -1, 0 };
    return .{ v[0] / len, v[1] / len, v[2] / len };
}

test "clouds dim the sun and night keeps moonlight" {
    const day = evaluate(.{ .daylight = 1, .cloud_coverage = 0 }, 10_000);
    const overcast = evaluate(.{ .daylight = 1, .cloud_coverage = 1 }, 10_000);
    try std.testing.expect(overcast.sun_illuminance_lux < day.sun_illuminance_lux);

    const night = evaluate(.{
        .sun_direction = .{ 0, -1, 0 },
        .daylight = 0,
        .moonlight = 1,
        .sun_elevation = -1,
    }, 10_000);
    try std.testing.expect(night.sun_illuminance_lux > 0);
    try std.testing.expect(night.sun_direction[1] > 0);
}
