# Orbital

SGP4/SDP4 orbit propagation library in Rust with a WASM + Elm frontend for real-time satellite tracking on a 3D globe.

Built on [comp-cat-rs](https://github.com/your-username/comp-cat-rs) for categorical structure: coordinate frame transforms form a category, the propagation pipeline is a free category, and all effectful computation runs through `Io` and `Stream`.

## Architecture

```
orbital/
  crates/
    orbital-core/       Pure Rust propagation library (depends on comp-cat-rs)
    orbital-wasm/       WASM bindings (the effect execution boundary)
  frontend/
    src/                Elm application
    static/             HTML, JS glue, Three.js globe, bundled TLE files
```

### orbital-core

The core library is pure and side-effect-free.  All computation is expressed as `Io<Error, T>` or `Stream<Error, T>` values that are composed lazily and only executed at the WASM boundary.

Modules are organized by domain context:

| Module | Responsibility |
|--------|---------------|
| `tle` | TLE parsing, newtypes for all orbital elements |
| `propagation` | SGP4/SDP4 algorithms, WGS-84 constants, pipeline |
| `coordinate` | ECI/ECEF/geodetic frames, transforms, `Category` impl |
| `time` | Julian date, GMST, `Stream`-based time series |
| `error` | Single `Error` enum for the entire crate |

### orbital-wasm

Thin WASM boundary that calls `.run()` on `Io`/`Stream` values and serializes results to JSON for the Elm frontend.  Three exports: `propagate_tle`, `parse_tle_file`, `propagate_batch`.

### frontend

Elm app with Three.js globe.  Elm manages all application state; Three.js is a rendering backend controlled via ports.  The WASM module is called through a JS bridge layer.

## comp-cat-rs Integration

The library uses three categorical abstractions from comp-cat-rs:

### Coordinate frames as a Category

The three reference frames (ECI, ECEF, Geodetic) are the objects of a category.  Morphisms are coordinate transforms parameterized by GMST angle.  Composition fuses transforms algebraically:

```
EciToEcef + EcefToGeodetic = EciToGeodetic
EciToEcef + EcefToEci = Identity
```

The `Category` trait from comp-cat-rs is implemented on `FrameTag`, with `Hom<A, B> = FrameTransform`.

### Propagation pipeline as a Free Category

The SGP4/SDP4 computation is modeled as a directed graph (6 vertices, 8 edges) using comp-cat-rs's `Graph`, `Path`, `GraphMorphism`, and `interpret`.  Two paths through the graph correspond to the two propagation modes:

```
SGP4: RawTle -> CommonElems -> Init -> Secular -> Periodic -> EciOutput
SDP4: RawTle -> CommonElems -> Init -> Secular -> Periodic -> EciOutput
                               (deep-space branch)
```

`interpret` from comp-cat-rs evaluates a path into a concrete computation.

### Io and Stream for effects

- TLE parsing returns `Io<Error, Tle>` (lazy, fallible)
- Time series generation uses `Stream::unfold` for pull-based iteration
- The WASM boundary calls `.run()` on `Io` and `.collect().run()` on `Stream`

## Newtypes

Every domain primitive is a newtype with private fields and validated constructors:

| Category | Types |
|----------|-------|
| TLE elements | `Inclination`, `Raan`, `Eccentricity`, `ArgPerigee`, `MeanAnomaly`, `MeanMotion`, `Bstar`, `EpochYear`, `EpochDay`, `SatelliteNumber`, `Classification` |
| Time | `JulianDate`, `MinutesSinceEpoch`, `GmstAngle` |
| Coordinate | `Latitude`, `Longitude`, `Altitude`, `Vec3`, `EciPosition`, `EcefPosition`, `GeodeticPosition` |

## Code Conventions

See [CLAUDE.md](CLAUDE.md) for the full list.  Highlights:

- No `mut`, no `loop`/`for`, no `return`, no `unwrap`/`expect`, no `as` casts, no array indexing
- All domain primitives are newtypes with private fields
- Hand-rolled `Error` enum (no thiserror/anyhow)
- Standard traits (`Add`, `Sub`, `Mul`, `From`, `TryFrom`) over ad-hoc methods
- Combinators (`map`, `and_then`, `map_or_else`) over `match` on `Result`/`Option`
- Kepler equation solver uses bounded recursion instead of loops
- Geodetic conversion uses Ferrari's closed-form method (no iteration)

## Building

### Prerequisites

- Rust (stable)
- [wasm-pack](https://rustwasm.github.io/wasm-pack/installer/)
- [Elm](https://guide.elm-lang.org/install/elm.html) 0.19.1

### Rust library

```bash
cargo test                  # run all 42 tests
cargo clippy                # lint (pedantic warnings enabled)
cargo doc --open            # generate and view API docs
```

### Full frontend build

```bash
cd frontend
./build.sh                  # builds WASM + Elm, copies artifacts
cd static
python3 -m http.server 8080 # serve at http://localhost:8080
```

### WASM only

```bash
cd crates/orbital-wasm
wasm-pack build --target web
```

## Usage (library)

```rust
use orbital_core::tle::parse::parse_tle;
use orbital_core::propagation::sgp4::SgpInit;
use orbital_core::time::series::geodetic_stream;
use orbital_core::tle::newtypes::MinutesSinceEpoch;

// Parse a TLE (returns Io<Error, Tle>)
let tle = parse_tle(name_line, line1, line2).run()?;

// Initialize the propagator
let init = SgpInit::from_tle(&tle)?;

// Generate a stream of 90 geodetic positions, 1 minute apart
let stream = geodetic_stream(&init, MinutesSinceEpoch::new(0.0), 1.0, 90);
let positions = stream.collect().run()?;

// Each position has latitude, longitude, altitude, and time
positions.iter().for_each(|p| {
    println!(
        "{:.2} deg, {:.2} deg, {:.1} km at t+{:.0} min",
        p.position().latitude().degrees(),
        p.position().longitude().degrees(),
        p.position().altitude().km(),
        p.minutes_since_epoch().value(),
    );
});
```

## Current Limitations

- **SDP4 is a stub.** Deep-space propagation currently delegates to SGP4.  Luni-solar perturbations, resonance terms, and Runge-Kutta integration are not yet implemented.
- **No live TLE API.** TLE data comes from bundled static files or user-uploaded files.  CelesTrak/Space-Track integration is planned.
- **Epoch-relative time only.** Propagation is parameterized by minutes since TLE epoch, not absolute calendar time.

## References

- Vallado, Crawford, Hujsak, Kelso (2006), "Revisiting Spacetrack Report Number 3"
- Hoots, Roehrich (1980), "Spacetrack Report Number 3"
- IAU 1982 GMST formula
- Ferrari's method for geodetic coordinate conversion

## License

MIT
