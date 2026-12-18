//! Backend-neutral vegetation motion. Vertex deformation stays in a renderer adapter.
//!
//! Wind is optional. Without a sampler the module uses `default_velocity`.

const std = @import("std");

/// Three-component vector.
pub const Vec3 = [3]f32;

/// Replaceable wind input. Compatible with Environment `WindSampler` by shape, not by import.
pub const WindSampler = struct {
    context: *const anyopaque,
    sampleFn: *const fn (*const anyopaque, Vec3, u64) Vec3,

    /// Samples wind velocity at an instance position.
    pub fn sample(self: WindSampler, position: Vec3, tick: u64) Vec3 {
        return self.sampleFn(self.context, position, tick);
    }
};

/// Per-instance vegetation controls.
pub const Instance = struct {
    position: Vec3 = .{ 0, 0, 0 },
    stiffness: f32 = 0.5,
    phase: f32 = 0,
    height: f32 = 1,
};

/// Configuration for motion evaluation.
pub const Config = struct {
    wind: ?WindSampler = null,
    default_velocity: Vec3 = .{ 1, 0, 0 },
    default_strength: f32 = 0.5,
};

/// Motion result that a shader or CPU preview can consume.
pub const Motion = struct {
    sway: f32,
    bend: Vec3,
};

/// Computes bounded sway and a horizontal bend vector.
pub fn evaluate(instance: Instance, config: Config, time_seconds: f32, tick: u64) Motion {
    const velocity = if (config.wind) |wind|
        wind.sample(instance.position, tick)
    else
        scale(config.default_velocity, config.default_strength);
    const speed = length(velocity);
    const flexibility = 1 - clamp01(instance.stiffness);
    const oscillation = 0.5 + 0.5 * @sin(time_seconds + instance.phase);
    const sway = clamp01(speed * flexibility * @max(0, instance.height) * oscillation);
    const dir = normalize(velocity);
    return .{
        .sway = sway,
        .bend = scale(dir, sway),
    };
}

fn clamp01(value: f32) f32 {
    if (!std.math.isFinite(value)) return 0;
    return std.math.clamp(value, 0, 1);
}

fn length(v: Vec3) f32 {
    return @sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);
}

fn scale(v: Vec3, s: f32) Vec3 {
    return .{ v[0] * s, v[1] * s, v[2] * s };
}

fn normalize(v: Vec3) Vec3 {
    const len = length(v);
    if (!(len > 0)) return .{ 0, 0, 0 };
    return scale(v, 1.0 / len);
}

test "vegetation works without an official wind plugin" {
    const motion = evaluate(.{ .stiffness = 0.2, .height = 2 }, .{}, 0.0, 0);
    try std.testing.expect(motion.sway >= 0);
}

test "vegetation consumes a custom wind sampler" {
    const Source = struct {
        fn sample(_: *const anyopaque, _: Vec3, _: u64) Vec3 {
            return .{ 0, 0, 4 };
        }
    };
    const dummy: u8 = 0;
    const motion = evaluate(.{ .stiffness = 0, .height = 1, .phase = 0 }, .{
        .wind = .{ .context = &dummy, .sampleFn = Source.sample },
    }, 0, 1);
    try std.testing.expect(motion.bend[2] > 0);
}
