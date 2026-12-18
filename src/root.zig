//! zengy-visual public facade.
//!
//! These modules compute presentation data. They do not require a GPU.

/// Vegetation motion independent of a specific wind implementation.
pub const vegetation = @import("vegetation");
/// Deterministic grass placement.
pub const grass = @import("grass");
/// Environment-to-lighting conversion.
pub const environment_lighting = @import("environment_lighting");

test {
    _ = vegetation;
    _ = grass;
    _ = environment_lighting;
}
