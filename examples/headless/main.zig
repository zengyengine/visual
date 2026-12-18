const std = @import("std");
const visual = @import("zengy_visual");

pub fn main() !void {
    var gpa = std.heap.DebugAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    const blades = try visual.grass.scatter(allocator, .{
        .min = .{ -4, -4 },
        .max = .{ 4, 4 },
    }, .{ .density_per_square_unit = 0.25, .seed = 3 });
    defer allocator.free(blades);

    const motion = visual.vegetation.evaluate(.{
        .position = blades[0].position,
        .height = blades[0].scale,
        .stiffness = 0.3,
    }, .{ .default_strength = 1.2 }, 0.4, 12);

    const lighting = visual.environment_lighting.evaluate(.{
        .daylight = 0.8,
        .cloud_coverage = 0.4,
        .visibility = 0.7,
        .sun_direction = .{ 0.2, 0.9, 0.1 },
    }, 10_000);

    std.debug.print(
        "blades={d} sway={d:.2} sun_lux={d:.0} fog={d:.3}\n",
        .{ blades.len, motion.sway, lighting.sun_illuminance_lux, lighting.fog_density },
    );
}
