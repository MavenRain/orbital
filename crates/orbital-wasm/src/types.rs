//! Flat, serializable structs for the WASM/JSON boundary.
//!
//! These types are intentionally simple (no newtypes, public fields)
//! because they cross the WASM boundary as JSON strings via Elm ports.

use serde::Serialize;

/// A geodetic position with time, serialized to JSON for the frontend.
#[derive(Serialize)]
pub struct GeoPoint {
    pub lat_deg: f64,
    pub lon_deg: f64,
    pub alt_km: f64,
    pub minutes_since_epoch: f64,
}

/// Satellite metadata extracted from a TLE, for the UI picker.
#[derive(Serialize)]
pub struct SatelliteInfo {
    pub name: String,
    pub norad_id: u32,
    pub period_minutes: f64,
    pub is_deep_space: bool,
}

/// A satellite's orbit track for batch propagation.
#[derive(Serialize)]
pub struct SatelliteTrack {
    pub name: String,
    pub positions: Vec<GeoPoint>,
}

/// Batch propagation result containing multiple satellites.
#[derive(Serialize)]
pub struct BatchResult {
    pub satellites: Vec<SatelliteTrack>,
}
