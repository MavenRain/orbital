module Main exposing (main)

import Browser
import Html exposing (Html, button, div, h1, h2, li, p, span, text, ul)
import Html.Attributes exposing (class, id, style)
import Html.Events exposing (onClick)
import Json.Decode as D
import Json.Encode as E
import Ports
import Types exposing (GeoPoint, SatelliteInfo, geoPointDecoder, satelliteInfoDecoder)


-- MODEL


type alias Model =
    { satellites : List SatelliteInfo
    , selectedIndex : Maybe Int
    , orbitTrack : List GeoPoint
    , error : Maybe String
    , globeReady : Bool
    , loading : Bool
    }


init : () -> ( Model, Cmd Msg )
init _ =
    ( { satellites = []
      , selectedIndex = Nothing
      , orbitTrack = []
      , error = Nothing
      , globeReady = False
      , loading = False
      }
    , Ports.initGlobe ()
    )


-- MSG


type Msg
    = GlobeInitialized
    | LoadTleFile String
    | TleFileParsed D.Value
    | SelectSatellite Int
    | PropagationResult D.Value
    | PropagationError String


-- UPDATE


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    case msg of
        GlobeInitialized ->
            ( { model | globeReady = True }, Cmd.none )

        LoadTleFile contents ->
            ( { model | loading = True, error = Nothing }
            , Ports.parseTleFile contents
            )

        TleFileParsed value ->
            case D.decodeValue (D.list satelliteInfoDecoder) value of
                Ok sats ->
                    ( { model
                        | satellites = sats
                        , loading = False
                        , error = Nothing
                      }
                    , Cmd.none
                    )

                Err err ->
                    ( { model
                        | loading = False
                        , error = Just (D.errorToString err)
                      }
                    , Cmd.none
                    )

        SelectSatellite index ->
            ( { model | selectedIndex = Just index, loading = True }
            , propagateSelected model.satellites index
            )

        PropagationResult value ->
            case D.decodeValue (D.list geoPointDecoder) value of
                Ok track ->
                    ( { model
                        | orbitTrack = track
                        , loading = False
                        , error = Nothing
                      }
                    , Ports.updateOrbitTrack (encodeTrack track)
                    )

                Err err ->
                    ( { model
                        | loading = False
                        , error = Just (D.errorToString err)
                      }
                    , Cmd.none
                    )

        PropagationError errMsg ->
            ( { model | loading = False, error = Just errMsg }
            , Cmd.none
            )


propagateSelected : List SatelliteInfo -> Int -> Cmd Msg
propagateSelected satellites index =
    satellites
        |> List.drop index
        |> List.head
        |> Maybe.map
            (\_ ->
                -- We need the raw TLE lines, not just the info.
                -- For now, send the satellite index back to JS which
                -- will look up the TLE lines from the original file.
                Ports.propagateSatellite
                    { line0 = ""
                    , line1 = ""
                    , line2 = ""
                    , startMin = 0
                    , stepMin = 1
                    , count = 90
                    }
            )
        |> Maybe.withDefault Cmd.none


encodeTrack : List GeoPoint -> E.Value
encodeTrack points =
    E.list encodeGeoPoint points


encodeGeoPoint : GeoPoint -> E.Value
encodeGeoPoint pt =
    E.object
        [ ( "lat", E.float pt.latDeg )
        , ( "lon", E.float pt.lonDeg )
        , ( "alt", E.float pt.altKm )
        ]


-- SUBSCRIPTIONS


subscriptions : Model -> Sub Msg
subscriptions _ =
    Sub.batch
        [ Ports.tleFileParsed TleFileParsed
        , Ports.propagationResult PropagationResult
        , Ports.propagationError PropagationError
        ]


-- VIEW


view : Model -> Html Msg
view model =
    div [ class "app" ]
        [ div [ class "sidebar" ]
            [ h1 [] [ text "Orbital" ]
            , viewError model.error
            , viewLoading model.loading
            , viewSatelliteList model.satellites model.selectedIndex
            , viewSelectedInfo model
            ]
        , div [ class "globe-container", id "globe" ] []
        ]


viewError : Maybe String -> Html Msg
viewError maybeErr =
    case maybeErr of
        Just err ->
            div [ class "error" ] [ text err ]

        Nothing ->
            text ""


viewLoading : Bool -> Html Msg
viewLoading isLoading =
    if isLoading then
        div [ class "loading" ] [ text "Computing..." ]

    else
        text ""


viewSatelliteList : List SatelliteInfo -> Maybe Int -> Html Msg
viewSatelliteList satellites selectedIndex =
    div [ class "satellite-list" ]
        [ h2 [] [ text "Satellites" ]
        , ul []
            (List.indexedMap
                (\i sat ->
                    li
                        [ onClick (SelectSatellite i)
                        , class
                            (if selectedIndex == Just i then
                                "selected"

                             else
                                ""
                            )
                        ]
                        [ span [ class "sat-name" ] [ text sat.name ]
                        , span [ class "sat-period" ]
                            [ text
                                (String.fromFloat (toFloat (round (sat.periodMinutes * 10)) / 10)
                                    ++ " min"
                                )
                            ]
                        ]
                )
                satellites
            )
        ]


viewSelectedInfo : Model -> Html Msg
viewSelectedInfo model =
    case model.selectedIndex of
        Nothing ->
            p [ class "hint" ] [ text "Select a satellite to track" ]

        Just idx ->
            model.satellites
                |> List.drop idx
                |> List.head
                |> Maybe.map
                    (\sat ->
                        div [ class "selected-info" ]
                            [ h2 [] [ text sat.name ]
                            , p [] [ text ("NORAD ID: " ++ String.fromInt sat.noradId) ]
                            , p [] [ text ("Period: " ++ String.fromFloat sat.periodMinutes ++ " min") ]
                            , p []
                                [ text
                                    (if sat.isDeepSpace then
                                        "Deep space (SDP4)"

                                     else
                                        "Near earth (SGP4)"
                                    )
                                ]
                            , p [] [ text (String.fromInt (List.length model.orbitTrack) ++ " track points") ]
                            ]
                    )
                |> Maybe.withDefault (text "")


-- MAIN


main : Program () Model Msg
main =
    Browser.element
        { init = init
        , update = update
        , subscriptions = subscriptions
        , view = view
        }
