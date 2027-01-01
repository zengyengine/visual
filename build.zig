const std = @import("std");

const module_names = [_][]const u8{
    "vegetation",
    "grass",
    "environment_lighting",
};

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const with_zengy = b.option(bool, "with-zengy", "Build optional Zengy plugins and visual examples") orelse false;

    const visual = b.addModule("zengy_visual", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
    });

    const vegetation = b.addModule("vegetation", .{
        .root_source_file = b.path("src/vegetation.zig"),
        .target = target,
        .optimize = optimize,
    });
    const grass = b.addModule("grass", .{
        .root_source_file = b.path("src/grass.zig"),
        .target = target,
        .optimize = optimize,
    });
    grass.addImport("vegetation", vegetation);
    const environment_lighting = b.addModule("environment_lighting", .{
        .root_source_file = b.path("src/environment_lighting.zig"),
        .target = target,
        .optimize = optimize,
    });
    _ = module_names;
    visual.addImport("vegetation", vegetation);
    visual.addImport("grass", grass);
    visual.addImport("environment_lighting", environment_lighting);

    const unit_tests = b.addTest(.{ .root_module = visual });
    const test_step = b.step("test", "Run Visual unit tests");
    test_step.dependOn(&b.addRunArtifact(unit_tests).step);
    inline for (.{ vegetation, grass, environment_lighting }) |module| {
        const module_tests = b.addTest(.{ .root_module = module });
        test_step.dependOn(&b.addRunArtifact(module_tests).step);
    }

    if (with_zengy) {
        if (b.lazyDependency("zengy", .{ .target = target, .optimize = optimize, .@"sdk-only" = true })) |sdk| {
            const plugin = b.addModule("visual_plugin", .{
                .root_source_file = b.path("src/plugin.zig"),
                .target = target,
                .optimize = optimize,
            });
            plugin.addImport("engine", sdk.module("engine"));
            plugin.addImport("environment_lighting", environment_lighting);
            const plugin_tests = b.addTest(.{ .root_module = plugin });
            const plugin_step = b.step("test-plugin", "Run optional Zengy plugin tests");
            plugin_step.dependOn(&b.addRunArtifact(plugin_tests).step);
            test_step.dependOn(plugin_step);
        }
    }

    const example_mod = b.createModule(.{
        .root_source_file = b.path("examples/headless/main.zig"),
        .target = target,
        .optimize = optimize,
    });
    example_mod.addImport("zengy_visual", visual);
    const example = b.addExecutable(.{ .name = "visual-headless", .root_module = example_mod });
    const run_example = b.step("run-example", "Run the headless Visual example");
    run_example.dependOn(&b.addRunArtifact(example).step);

    const module_examples = [_]struct { name: []const u8, path: []const u8, imports: []const []const u8 }{
        .{ .name = "vegetation", .path = "examples/vegetation/main.zig", .imports = &.{"vegetation"} },
        .{ .name = "grass", .path = "examples/grass/main.zig", .imports = &.{ "grass", "vegetation" } },
        .{ .name = "environment-lighting", .path = "examples/environment_lighting/main.zig", .imports = &.{"environment_lighting"} },
    };
    const run_examples = b.step("run-examples", "Run one usage example per Visual module");
    inline for (module_examples) |module_example| {
        const module_example_mod = b.createModule(.{
            .root_source_file = b.path(module_example.path),
            .target = target,
            .optimize = optimize,
        });
        inline for (module_example.imports) |import_name| {
            module_example_mod.addImport(import_name, b.modules.get(import_name).?);
        }
        const module_example_exe = b.addExecutable(.{
            .name = "visual-" ++ module_example.name,
            .root_module = module_example_mod,
        });
        const module_example_run = b.addRunArtifact(module_example_exe);
        run_examples.dependOn(&module_example_run.step);
        test_step.dependOn(&module_example_run.step);
        const module_example_step = b.step("run-example-" ++ module_example.name, "Run the " ++ module_example.name ++ " example");
        module_example_step.dependOn(&module_example_run.step);
    }

    if (with_zengy) {
        addVisualExamples(b, target, optimize, &.{
            .{ .name = "grass", .path = "examples/grass_visual/main.zig", .imports = &.{ "grass", "vegetation" } },
            .{ .name = "environment-lighting", .path = "examples/environment_lighting_visual/main.zig", .imports = &.{"environment_lighting"} },
        });
    }
}

const VisualExample = struct {
    name: []const u8,
    path: []const u8,
    imports: []const []const u8,
};

fn addVisualExamples(
    b: *std.Build,
    target: std.Build.ResolvedTarget,
    optimize: std.builtin.OptimizeMode,
    comptime examples: []const VisualExample,
) void {
    const wgpu_root = b.option([]const u8, "wgpu-root", "Absolute path to wgpu-native") orelse
        b.pathJoin(&.{ b.root.root_dir.path orelse ".", "..", "..", "..", ".deps", "wgpu-native" });
    const sdk = b.lazyDependency("zengy", .{
        .target = target,
        .optimize = optimize,
        .@"sdk-only" = true,
        .@"zengy-profile" = "desktop",
        .@"wgpu-root" = wgpu_root,
    }) orelse return;
    const zengy_mod = sdk.module("zengy");
    const draw_2d = zengy_mod.import_table.get("draw_2d") orelse return;
    const canvas = b.createModule(.{
        .root_source_file = b.path("examples/canvas.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    canvas.addImport("engine", sdk.module("engine"));
    canvas.addImport("zengy", zengy_mod);
    canvas.addImport("draw_2d", draw_2d);

    const run_visual = b.step("run-examples-visual", "Open the visual examples one after another");
    inline for (examples) |example| {
        const module = b.createModule(.{
            .root_source_file = b.path(example.path),
            .target = target,
            .optimize = optimize,
            .link_libc = true,
        });
        module.addImport("engine", sdk.module("engine"));
        module.addImport("zengy", zengy_mod);
        module.addImport("draw_2d", draw_2d);
        module.addImport("canvas", canvas);
        for (example.imports) |import_name| {
            module.addImport(import_name, b.modules.get(import_name).?);
        }
        const exe = b.addExecutable(.{
            .name = "visual-" ++ example.name ++ "-visual",
            .root_module = module,
        });
        exe.root_module.addRPath(.{ .cwd_relative = b.pathJoin(&.{ wgpu_root, "lib" }) });
        const run = b.addRunArtifact(exe);
        run_visual.dependOn(&run.step);
        const step = b.step("run-example-" ++ example.name ++ "-visual", "Open the visual " ++ example.name ++ " example");
        step.dependOn(&run.step);
    }
}
