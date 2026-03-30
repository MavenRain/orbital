//! WASM bindings for the orbital propagation library.
//!
//! This crate is the effect execution boundary: all `Io` and `Stream`
//! values from orbital-core are `.run()` here, and results are serialized
//! to JSON strings for consumption by the Elm frontend via ports.

mod types;

use types::{BatchResult, GeoPoint, SatelliteInfo, SatelliteTrack};
use wasm_bindgen::prelude::*;

use orbital_core::propagation::classify;
use orbital_core::propagation::sgp4::SgpInit;
use orbital_core::time::series::geodetic_stream;
use orbital_core::tle::newtypes::MinutesSinceEpoch;
use orbital_core::tle::parse::parse_tle;

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Convert an orbital-core Error to a JS-friendly string.
fn err_to_string(e: &orbital_core::error::Error) -> String {
    format!("{e}")
}

/// A group of three TLE lines (name, line 1, line 2).
struct TleGroup {
    line0: String,
    line1: String,
    line2: String,
}

/// Split a TLE file into groups of 3 lines (name, line1, line2).
/// Filters out blank lines.
fn split_tle_groups(contents: &str) -> Vec<TleGroup> {
    let lines: Vec<&str> = contents
        .lines()
        .filter(|l| !l.trim().is_empty())
        .collect();

    lines
        .chunks(3)
        .filter_map(|chunk| {
            chunk.first().and_then(|l0| {
                chunk.get(1).and_then(|l1| {
                    chunk.get(2).map(|l2| TleGroup {
                        line0: (*l0).to_string(),
                        line1: (*l1).to_string(),
                        line2: (*l2).to_string(),
                    })
                })
            })
        })
        .collect()
}

// ---------------------------------------------------------------------------
// WASM exports
// ---------------------------------------------------------------------------

/// Propagate a single satellite and return a JSON array of geodetic positions.
///
/// # Arguments
/// * `tle_line0` - Satellite name line
/// * `tle_line1` - TLE line 1
/// * `tle_line2` - TLE line 2
/// * `start_minutes` - Start time (minutes since TLE epoch)
/// * `step_minutes` - Time step between positions
/// * `count` - Number of positions to generate
///
/// # Returns
/// JSON string: `[{"lat_deg": ..., "lon_deg": ..., "alt_km": ..., "minutes_since_epoch": ...}, ...]`
///
/// # Errors
/// Returns a string error if TLE parsing, initialization, or propagation fails.
#[wasm_bindgen]
pub fn propagate_tle(
    tle_line0: &str,
    tle_line1: &str,
    tle_line2: &str,
    start_minutes: f64,
    step_minutes: f64,
    count: u32,
) -> Result<String, String> {
    let tle = parse_tle(tle_line0, tle_line1, tle_line2)
        .run()
        .map_err(|e| err_to_string(&e))?;

    let init = SgpInit::from_tle(&tle).map_err(|e| err_to_string(&e))?;

    let stream = geodetic_stream(
        &init,
        MinutesSinceEpoch::new(start_minutes),
        step_minutes,
        usize::try_from(count).map_err(|e| format!("{e}"))?,
    );

    let positions = stream.collect().run().map_err(|e| err_to_string(&e))?;

    let geo_points: Vec<GeoPoint> = positions
        .iter()
        .map(|tg| GeoPoint {
            lat_deg: tg.position().latitude().degrees(),
            lon_deg: tg.position().longitude().degrees(),
            alt_km: tg.position().altitude().km(),
            minutes_since_epoch: tg.minutes_since_epoch().value(),
        })
        .collect();

    serde_json::to_string(&geo_points).map_err(|e| format!("{e}"))
}

/// Parse a TLE file and return JSON metadata for each satellite.
///
/// # Arguments
/// * `contents` - The full text of a TLE file (3 lines per satellite)
///
/// # Returns
/// JSON string: `[{"name": ..., "norad_id": ..., "period_minutes": ..., "is_deep_space": ...}, ...]`
///
/// # Errors
/// Returns a string error if any TLE fails to parse.
#[wasm_bindgen]
pub fn parse_tle_file(contents: &str) -> Result<String, String> {
    let groups = split_tle_groups(contents);

    let infos: Result<Vec<SatelliteInfo>, String> = groups
        .iter()
        .map(|group| {
            let tle = parse_tle(&group.line0, &group.line1, &group.line2)
                .run()
                .map_err(|e| err_to_string(&e))?;

            let kind = classify::select_propagator(tle.mean_motion());

            Ok(SatelliteInfo {
                name: tle.name().value().to_string(),
                norad_id: tle.satellite_number().value(),
                period_minutes: tle.mean_motion().period_minutes(),
                is_deep_space: kind == classify::PropagatorKind::Sdp4,
            })
        })
        .collect();

    serde_json::to_string(&infos?).map_err(|e| format!("{e}"))
}

/// Propagate multiple satellites from a TLE file.
///
/// # Arguments
/// * `tle_file` - Full text of a TLE file
/// * `sat_indices` - Comma-separated indices of satellites to propagate (0-based)
/// * `start_minutes` - Start time (minutes since TLE epoch)
/// * `step_minutes` - Time step between positions
/// * `count` - Number of positions per satellite
///
/// # Returns
/// JSON string: `{"satellites": [{"name": ..., "positions": [...]}, ...]}`
///
/// # Errors
/// Returns a string error if parsing or propagation fails.
#[wasm_bindgen]
pub fn propagate_batch(
    tle_file: &str,
    sat_indices: &str,
    start_minutes: f64,
    step_minutes: f64,
    count: u32,
) -> Result<String, String> {
    let groups = split_tle_groups(tle_file);

    let indices: Vec<usize> = sat_indices
        .split(',')
        .filter_map(|s| s.trim().parse::<usize>().ok())
        .collect();

    let tracks: Result<Vec<SatelliteTrack>, String> = indices
        .iter()
        .filter_map(|&idx| groups.get(idx).map(|g| (idx, g)))
        .map(|(_idx, group)| {
            let tle = parse_tle(&group.line0, &group.line1, &group.line2)
                .run()
                .map_err(|e| err_to_string(&e))?;

            let init = SgpInit::from_tle(&tle).map_err(|e| err_to_string(&e))?;

            let stream = geodetic_stream(
                &init,
                MinutesSinceEpoch::new(start_minutes),
                step_minutes,
                usize::try_from(count).map_err(|e| format!("{e}"))?,
            );

            let positions = stream.collect().run().map_err(|e| err_to_string(&e))?;

            let geo_points: Vec<GeoPoint> = positions
                .iter()
                .map(|tg| GeoPoint {
                    lat_deg: tg.position().latitude().degrees(),
                    lon_deg: tg.position().longitude().degrees(),
                    alt_km: tg.position().altitude().km(),
                    minutes_since_epoch: tg.minutes_since_epoch().value(),
                })
                .collect();

            Ok(SatelliteTrack {
                name: tle.name().value().to_string(),
                positions: geo_points,
            })
        })
        .collect();

    serde_json::to_string(&BatchResult {
        satellites: tracks?,
    })
    .map_err(|e| format!("{e}"))
}
