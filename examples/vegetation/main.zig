//! Vegetation example: evaluate sway with a default wind and with a custom sampler.
const std = @import("std");
const vegetation = @import("vegetation");

const Source = struct {
    fn sample(_: *const anyopaque, _: vegetation.Vec3, _: u64) vegetation.Vec3 {
        return .{ 0, 0, 3 };
    }
};

pub fn main() !void {
    const idle = vegetation.evaluate(.{ .stiffness = 0.4, .height = 2 }, .{ .default_strength = 1 }, 0.25, 4);
    const dummy: u8 = 0;
    const windy = vegetation.evaluate(.{ .stiffness = 0.1, .height = 2, .phase = 0.2 }, .{
        .wind = .{ .context = &dummy, .sampleFn = Source.sample },
    }, 0.25, 4);

    if (!(windy.bend[2] > 0) or idle.sway < 0) return error.UnexpectedVegetation;

    std.debug.print(
        "default_sway={d:.2} wind_bend_z={d:.2}\n",
        .{ idle.sway, windy.bend[2] },
    );
}
