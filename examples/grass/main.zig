//! Grass example: scatter a deterministic patch and reuse one blade as a vegetation instance.
const std = @import("std");
const grass = @import("grass");
const vegetation = @import("vegetation");

pub fn main() !void {
    var gpa = std.heap.DebugAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    const region = grass.Region{ .min = .{ -4, -4 }, .max = .{ 4, 4 } };
    const config = grass.Config{ .density_per_square_unit = 0.25, .seed = 3 };
    const blades = try grass.scatter(allocator, region, config);
    defer allocator.free(blades);
    const again = try grass.scatter(allocator, region, config);
    defer allocator.free(again);

    if (blades.len == 0 or blades.len != again.len or blades[0].position[0] != again[0].position[0]) {
        return error.UnexpectedGrass;
    }

    const motion = vegetation.evaluate(.{
        .position = blades[0].position,
        .height = blades[0].scale,
        .stiffness = 0.35,
    }, .{ .default_strength = 1.1 }, 0.4, 9);

    std.debug.print(
        "blades={d} first_scale={d:.2} sway={d:.2}\n",
        .{ blades.len, blades[0].scale, motion.sway },
    );
}
