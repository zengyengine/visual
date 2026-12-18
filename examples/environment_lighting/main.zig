//! Environment Lighting example: turn numeric day/night and weather inputs into light values.
const std = @import("std");
const lighting = @import("environment_lighting");

pub fn main() !void {
    const clear = lighting.evaluate(.{
        .daylight = 1,
        .cloud_coverage = 0,
        .visibility = 1,
        .sun_direction = .{ 0.2, 0.9, 0.1 },
    }, 10_000);
    const storm = lighting.evaluate(.{
        .daylight = 0.7,
        .cloud_coverage = 0.95,
        .visibility = 0.3,
        .sun_direction = .{ 0.2, 0.6, 0.1 },
    }, 10_000);
    const night = lighting.evaluate(.{
        .daylight = 0,
        .moonlight = 1,
        .sun_direction = .{ 0, -1, 0 },
        .sun_elevation = -1,
    }, 10_000);

    if (!(storm.sun_illuminance_lux < clear.sun_illuminance_lux) or !(night.sun_illuminance_lux > 0) or !(storm.fog_density > clear.fog_density)) {
        return error.UnexpectedLighting;
    }

    std.debug.print(
        "clear_lux={d:.0} storm_lux={d:.0} night_lux={d:.0} storm_fog={d:.3}\n",
        .{ clear.sun_illuminance_lux, storm.sun_illuminance_lux, night.sun_illuminance_lux, storm.fog_density },
    );
}
