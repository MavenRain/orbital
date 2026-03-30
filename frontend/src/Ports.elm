port module Ports exposing
    ( initGlobe
    , parseTleFile
    , propagateSatellite
    , updateOrbitTrack
    , tleFileParsed
    , propagationResult
    , propagationError
    )

import Json.Encode as E


-- Outgoing: Elm -> JS -> WASM

port parseTleFile : String -> Cmd msg

port propagateSatellite :
    { line0 : String
    , line1 : String
    , line2 : String
    , startMin : Float
    , stepMin : Float
    , count : Int
    }
    -> Cmd msg


-- Outgoing: Elm -> JS -> Three.js

port initGlobe : () -> Cmd msg

port updateOrbitTrack : E.Value -> Cmd msg


-- Incoming: WASM -> JS -> Elm

port tleFileParsed : (E.Value -> msg) -> Sub msg

port propagationResult : (E.Value -> msg) -> Sub msg

port propagationError : (String -> msg) -> Sub msg
