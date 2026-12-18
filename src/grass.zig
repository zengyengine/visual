//! Deterministic grass placement on any consumer-provided surface region.
//!
//! Mesh creation stays with the renderer. This module only emits instance data.

const std = @import("std");
const vegetation = @import("vegetation");

/// Axis-aligned placement region on the XZ plane.
pub const Region = struct {
    min: [2]f32,
    max: [2]f32,
    y: f32 = 0,
};

/// Grass distribution settings.
pub const Config = struct {
    density_per_square_unit: f32 = 1,
    seed: u64 = 0,
    min_scale: f32 = 0.8,
    max_scale: f32 = 1.2,
};

/// One placed blade/tuft instance.
pub const Instance = struct {
    position: vegetation.Vec3,
    scale: f32,
    yaw: f32,
    color_variation: f32,
};

/// Returns the expected instance count for an area.
pub fn expectedCount(config: Config, area: f32) usize {
    const count = @max(0, area) * @max(0, config.density_per_square_unit);
    if (!std.math.isFinite(count)) return 0;
    return @intFromFloat(count);
}

/// Scatters instances inside `region`. Caller owns the returned slice.
pub fn scatter(allocator: std.mem.Allocator, region: Region, config: Config) ![]Instance {
    const width = @max(0, region.max[0] - region.min[0]);
    const depth = @max(0, region.max[1] - region.min[1]);
    const count = expectedCount(config, width * depth);
    const instances = try allocator.alloc(Instance, count);
    errdefer allocator.free(instances);

    var rng = std.Random.DefaultPrng.init(config.seed);
    const random = rng.random();
    for (instances) |*instance| {
        const x = region.min[0] + random.float(f32) * width;
        const z = region.min[1] + random.float(f32) * depth;
        const scale = config.min_scale + random.float(f32) * (config.max_scale - config.min_scale);
        instance.* = .{
            .position = .{ x, region.y, z },
            .scale = scale,
            .yaw = random.float(f32) * std.math.tau,
            .color_variation = random.float(f32),
        };
    }
    return instances;
}

test "scatter is deterministic for a given seed" {
    const allocator = std.testing.allocator;
    const region = Region{ .min = .{ 0, 0 }, .max = .{ 4, 4 } };
    const config = Config{ .density_per_square_unit = 0.5, .seed = 99 };
    const a = try scatter(allocator, region, config);
    defer allocator.free(a);
    const b = try scatter(allocator, region, config);
    defer allocator.free(b);
    try std.testing.expectEqual(a.len, b.len);
    try std.testing.expectEqual(a[0].position[0], b[0].position[0]);
    try std.testing.expect(a.len == expectedCount(config, 16));
}
