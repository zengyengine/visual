# visual

Presentation helpers for [Zengy](https://github.com/zengyengine/zengy): vegetation motion, grass placement, and environment lighting values.

The modules in this first cut are backend-neutral. They compute instance and lighting data that a renderer adapter can upload. Vegetation works without the Environment Wind module by accepting any sampler with the same shape, or a default velocity. Lighting consumes numbers, not renderer resources, and does not require [environment](https://github.com/zengyengine/environment).

| Module | Import | Needs | What it gives you |
| --- | --- | --- | --- |
| Vegetation | `@import("vegetation")` | `std` | Optional wind input, sway, and bend |
| Grass | `@import("grass")` | Vegetation types | Deterministic scatter over a consumer region |
| Environment Lighting | `@import("environment_lighting")` | `std` | Sun, ambient, and fog values from numeric inputs |

The facade `@import("zengy_visual")` re-exports the same modules.

GPU materials, instancing, shadow-pass deformation, and Prism light writes are follow-up work. The current lighting plugin only publishes `LightingState`.

Status: initial version (`0.1.0`). Tested with Zig `0.17.1` and the Zengy revision pinned in `build.zig.zon`. No release tag is published yet; pin the commit you fetch.

## Install

```sh
zig fetch --save=zengy_visual git+https://github.com/zengyengine/visual#95009299748d3415c35c24d0a95f418f5c46dd38
```

That revision is the initial published commit. Pin a later commit explicitly when you adopt one.

`build.zig` of your project:

```zig
const visual = b.dependency("zengy_visual", .{ .target = target, .optimize = optimize });
exe.root_module.addImport("vegetation", visual.module("vegetation"));
exe.root_module.addImport("grass", visual.module("grass"));
exe.root_module.addImport("environment_lighting", visual.module("environment_lighting"));
exe.root_module.addImport("zengy_visual", visual.module("zengy_visual"));
// optional, requires the package's Zengy dependency to resolve:
exe.root_module.addImport("visual_plugin", visual.module("visual_plugin"));
```

`grass` imports `vegetation`. The named module already wires that import. Your project must use the same Zengy SDK revision as the plugin module.

## Quick start

```zig
const vegetation = @import("vegetation");
const grass = @import("grass");
const lighting = @import("environment_lighting");

const blades = try grass.scatter(allocator, .{
    .min = .{ -4, -4 },
    .max = .{ 4, 4 },
}, .{ .density_per_square_unit = 0.25, .seed = 3 });
defer allocator.free(blades);

const motion = vegetation.evaluate(.{
    .position = blades[0].position,
    .height = blades[0].scale,
    .stiffness = 0.35,
}, .{ .default_strength = 1.1 }, 0.4, 9);

const sun = lighting.evaluate(.{
    .daylight = 1,
    .cloud_coverage = 0.2,
    .visibility = 1,
    .sun_direction = .{ 0.2, 0.9, 0.1 },
}, 10_000);
```

Optional Zengy plugin:

```zig
const visual_plugin = @import("visual_plugin");

try app.addPlugin(visual_plugin.EnvironmentLightingPlugin);

// After initialize, copy numbers from your own simulation:
const resources = app.resources.get(visual_plugin.LightingResources).?;
resources.inputs.cloud_coverage = 0.8;
resources.inputs.visibility = 0.4;
resources.clear_sun_lux = 10_000;
// After the next tick, read resources.state.
```

The plugin does not read Day Night or Weather. The application writes `LightingResources.inputs`. The plugin does not write Prism lights.

## Vegetation (`vegetation`)

`evaluate` returns a bounded `sway` in `[0, 1]` and a horizontal `bend` vector. Vertex deformation stays in the renderer adapter.

| Input | Meaning |
| --- | --- |
| `Instance.position` | Sample position passed to the wind sampler |
| `Instance.stiffness` | `0` moves freely, `1` is rigid |
| `Instance.phase` | Offsets the oscillation |
| `Instance.height` | Scales sway. Negative height contributes no sway. |
| `Config.wind` | Optional sampler. When absent, the module uses `default_velocity * default_strength`. |
| `time_seconds`, `tick` | Oscillation time and the tick passed to the sampler |

```zig
const Source = struct {
    fn sample(_: *const anyopaque, _: vegetation.Vec3, _: u64) vegetation.Vec3 {
        return .{ 0, 0, 3 };
    }
};

const dummy: u8 = 0;
const windy = vegetation.evaluate(.{
    .stiffness = 0.1,
    .height = 2,
    .phase = 0.2,
}, .{
    .wind = .{ .context = &dummy, .sampleFn = Source.sample },
}, 0.25, 4);
```

`WindSampler` is intentionally independent of Environment. An Environment `WindField` can be adapted by the application; this module never imports it.

## Grass (`grass`)

`scatter` places instances on the XZ plane inside `Region`. The caller owns the returned slice. Mesh creation stays with the renderer.

| Setting | Meaning |
| --- | --- |
| `Region.min`, `Region.max` | Axis-aligned XZ bounds. `y` is the instance height. |
| `density_per_square_unit` | Expected instances per square unit |
| `seed` | Same seed and region reproduce the same instances |
| `min_scale`, `max_scale` | Uniform scale range |

```zig
const count = grass.expectedCount(.{ .density_per_square_unit = 0.5 }, 16);
const blades = try grass.scatter(allocator, .{
    .min = .{ 0, 0 },
    .max = .{ 4, 4 },
}, .{ .density_per_square_unit = 0.5, .seed = 99 });
defer allocator.free(blades);
```

Each instance stores `position`, `scale`, `yaw`, and `color_variation` in `[0, 1)`. A non-finite or negative area yields zero instances. The grass example feeds `scale` into Vegetation as blade height.

## Environment Lighting (`environment_lighting`)

`evaluate(inputs, clear_sun_lux)` returns values for an application adapter.

| Input | Meaning |
| --- | --- |
| `sun_direction` | Direction toward the sun, matching Day Night |
| `sun_elevation` | Stored on the inputs; the current evaluation uses daylight, moonlight, twilight, clouds, and visibility |
| `daylight`, `moonlight`, `twilight` | Clamped to `[0, 1]` |
| `cloud_coverage`, `visibility` | Clamped to `[0, 1]` |

| Output | Meaning |
| --- | --- |
| `sun_direction` | Opposite of the input direction, so the vector points along the light |
| `sun_illuminance_lux` | Day sun plus a weaker moon contribution, both reduced by clouds |
| `sun_color` | Warm near twilight, slightly cooler under moonlight |
| `ambient_brightness` | Base ambient plus daylight and moonlight |
| `fog_density` | Grows as visibility falls and cloud coverage rises |

```zig
const clear = lighting.evaluate(.{ .daylight = 1, .cloud_coverage = 0, .visibility = 1 }, 10_000);
const storm = lighting.evaluate(.{
    .daylight = 0.7,
    .cloud_coverage = 0.95,
    .visibility = 0.3,
}, 10_000);
// storm.sun_illuminance_lux < clear.sun_illuminance_lux
// storm.fog_density > clear.fog_density
```

Night with `moonlight = 1` keeps a positive illuminance. Missing inputs use the defaults on `Inputs`: overhead sun, full daylight, no clouds, full visibility.

## Examples

```sh
zig build run-example-vegetation
zig build run-example-grass
zig build run-example-environment-lighting
zig build run-examples
```

Windowed examples need SDL3, the desktop Zengy profile, and wgpu-native:

```sh
# from a Zengy checkout
python3 tools/wgpu/install_wgpu.py --output .deps/wgpu-native

zig build run-example-grass-visual -Dwgpu-root=/absolute/path/to/.deps/wgpu-native -Dwith-zengy=true
zig build run-example-environment-lighting-visual -Dwgpu-root=/absolute/path/to/.deps/wgpu-native -Dwith-zengy=true
zig build run-examples-visual -Dwgpu-root=/absolute/path/to/.deps/wgpu-native -Dwith-zengy=true
```

When this repository sits next to a Zengy checkout at `../../..`, the default `wgpu-root` points at that checkout's `.deps/wgpu-native`. Pass `-Dwgpu-root` otherwise. Escape or the close button ends the window. `ZENGY_EXAMPLE_FRAMES=12` exits after 12 frames.

| Example | What it shows |
| --- | --- |
| Grass | A deterministic scatter. Each blade sways with Vegetation motion and a default wind. |
| Environment Lighting | Daylight, clouds, and visibility animate. The label shows sun illuminance and fog density. |

Vegetation stays headless because the result is a sway and bend sample.

## Tests

```sh
zig build test --summary all
zig build test-plugin -Dwith-zengy=true
```

`zig build test` runs the unit tests and the headless examples. The Zengy plugin and visual examples are opt-in with `-Dwith-zengy=true`; plain module imports and headless tests do not resolve the SDK. The algorithm modules do not need a window or a GPU.

## Limits and notes

- These modules do not create GPU meshes, materials, or shadow-pass deformation.
- Grass scatter is uniform inside the region. Density maps and exclusion zones are not included.
- Lighting does not write renderer resources and does not subscribe to Environment plugins.
- `Inputs.sun_elevation` is accepted for callers that already compute it. The current `evaluate` function derives the light amount from daylight, moonlight, clouds, and visibility.
- Licensed under the MIT License (see `LICENSE`).
