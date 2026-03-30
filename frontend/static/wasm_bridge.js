// wasm_bridge.js -- Bridges Elm ports to the orbital WASM module.
//
// Elm sends commands via ports; this module calls WASM functions
// and sends results back via Elm subscriptions.

import init, {
    propagate_tle,
    parse_tle_file,
    propagate_batch,
} from './pkg/orbital_wasm.js';

// The raw TLE file text, stored so we can look up lines by index.
let tleFileContents = '';

export async function setup(app) {
    await init();

    // Parse TLE file: Elm sends the file text, we parse and return metadata.
    app.ports.parseTleFile.subscribe(function (contents) {
        tleFileContents = contents;
        try {
            const result = parse_tle_file(contents);
            app.ports.tleFileParsed.send(JSON.parse(result));
        } catch (e) {
            app.ports.propagationError.send(e.toString());
        }
    });

    // Propagate a satellite: Elm sends params, we propagate and return positions.
    // The satellite index is used to look up lines from the stored TLE file.
    app.ports.propagateSatellite.subscribe(function (params) {
        try {
            // If line0 is empty, look up from stored file by index
            const lines = getNonEmptyLines(tleFileContents);
            const idx = params.selectedIndex || 0;
            const line0 = params.line0 || lines[idx * 3] || '';
            const line1 = params.line1 || lines[idx * 3 + 1] || '';
            const line2 = params.line2 || lines[idx * 3 + 2] || '';

            const result = propagate_tle(
                line0, line1, line2,
                params.startMin,
                params.stepMin,
                params.count
            );
            app.ports.propagationResult.send(JSON.parse(result));
        } catch (e) {
            app.ports.propagationError.send(e.toString());
        }
    });
}

function getNonEmptyLines(text) {
    return text.split('\n').filter(function (l) {
        return l.trim().length > 0;
    });
}
