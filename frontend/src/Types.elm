module Types exposing
    ( GeoPoint
    , SatelliteInfo
    , SatelliteTrack
    , geoPointDecoder
    , satelliteInfoDecoder
    , satelliteTrackDecoder
    , batchResultDecoder
    )

import Json.Decode as D


type alias GeoPoint =
    { latDeg : Float
    , lonDeg : Float
    , altKm : Float
    , minutesSinceEpoch : Float
    }


type alias SatelliteInfo =
    { name : String
    , noradId : Int
    , periodMinutes : Float
    , isDeepSpace : Bool
    }


type alias SatelliteTrack =
    { name : String
    , positions : List GeoPoint
    }


type alias BatchResult =
    { satellites : List SatelliteTrack
    }


geoPointDecoder : D.Decoder GeoPoint
geoPointDecoder =
    D.map4 GeoPoint
        (D.field "lat_deg" D.float)
        (D.field "lon_deg" D.float)
        (D.field "alt_km" D.float)
        (D.field "minutes_since_epoch" D.float)


satelliteInfoDecoder : D.Decoder SatelliteInfo
satelliteInfoDecoder =
    D.map4 SatelliteInfo
        (D.field "name" D.string)
        (D.field "norad_id" D.int)
        (D.field "period_minutes" D.float)
        (D.field "is_deep_space" D.bool)


satelliteTrackDecoder : D.Decoder SatelliteTrack
satelliteTrackDecoder =
    D.map2 SatelliteTrack
        (D.field "name" D.string)
        (D.field "positions" (D.list geoPointDecoder))


batchResultDecoder : D.Decoder BatchResult
batchResultDecoder =
    D.map BatchResult
        (D.field "satellites" (D.list satelliteTrackDecoder))
