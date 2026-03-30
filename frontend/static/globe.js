// globe.js -- Three.js globe rendering.
//
// Creates a 3D Earth sphere with orbit tracks rendered as lines
// and satellite positions as point markers.
//
// Elm sends data via ports; this module manages the Three.js scene.

let scene, camera, renderer, earth, orbitLine, controls;
let animationId = null;

const EARTH_RADIUS = 1.0;
const SCALE = 1.0 / 6371; // km to globe units

export function initGlobe(container) {
    const THREE = window.THREE;
    if (!THREE) {
        console.error('Three.js not loaded');
        return;
    }

    scene = new THREE.Scene();
    scene.background = new THREE.Color(0x0a0a1a);

    // Camera
    camera = new THREE.PerspectiveCamera(
        45,
        container.clientWidth / container.clientHeight,
        0.01,
        100
    );
    camera.position.set(0, 0, 3.5);

    // Renderer
    renderer = new THREE.WebGLRenderer({ antialias: true });
    renderer.setSize(container.clientWidth, container.clientHeight);
    renderer.setPixelRatio(window.devicePixelRatio);
    container.appendChild(renderer.domElement);

    // Earth sphere
    const geometry = new THREE.SphereGeometry(EARTH_RADIUS, 64, 64);
    const material = new THREE.MeshPhongMaterial({
        color: 0x1a5276,
        emissive: 0x0a1a2a,
        shininess: 10,
        wireframe: false,
    });
    earth = new THREE.Mesh(geometry, material);
    scene.add(earth);

    // Wireframe overlay for landmass suggestion
    const wireGeo = new THREE.SphereGeometry(EARTH_RADIUS * 1.001, 36, 36);
    const wireMat = new THREE.MeshBasicMaterial({
        color: 0x2e86c1,
        wireframe: true,
        transparent: true,
        opacity: 0.15,
    });
    const wireframe = new THREE.Mesh(wireGeo, wireMat);
    scene.add(wireframe);

    // Lighting
    const ambient = new THREE.AmbientLight(0x404060);
    scene.add(ambient);
    const directional = new THREE.DirectionalLight(0xffffff, 0.8);
    directional.position.set(5, 3, 5);
    scene.add(directional);

    // Orbit track line (initially empty)
    const lineGeo = new THREE.BufferGeometry();
    const lineMat = new THREE.LineBasicMaterial({
        color: 0x00ff88,
        linewidth: 2,
    });
    orbitLine = new THREE.Line(lineGeo, lineMat);
    scene.add(orbitLine);

    // OrbitControls (if available)
    if (THREE.OrbitControls) {
        controls = new THREE.OrbitControls(camera, renderer.domElement);
        controls.enableDamping = true;
        controls.dampingFactor = 0.05;
        controls.minDistance = 1.5;
        controls.maxDistance = 10;
    }

    // Handle resize
    window.addEventListener('resize', function () {
        camera.aspect = container.clientWidth / container.clientHeight;
        camera.updateProjectionMatrix();
        renderer.setSize(container.clientWidth, container.clientHeight);
    });

    // Start animation loop
    animate();
}

function animate() {
    animationId = requestAnimationFrame(animate);
    if (controls) {
        controls.update();
    }
    // Slow Earth rotation
    if (earth) {
        earth.rotation.y += 0.001;
    }
    renderer.render(scene, camera);
}

// Convert geodetic (lat_deg, lon_deg, alt_km) to 3D cartesian for the globe.
function geoTo3D(latDeg, lonDeg, altKm) {
    const lat = latDeg * Math.PI / 180;
    const lon = lonDeg * Math.PI / 180;
    const r = EARTH_RADIUS + altKm * SCALE;
    return {
        x: r * Math.cos(lat) * Math.cos(lon),
        y: r * Math.sin(lat),
        z: -r * Math.cos(lat) * Math.sin(lon),
    };
}

// Update the orbit track from an array of {lat, lon, alt} objects.
export function updateOrbitTrack(points) {
    const THREE = window.THREE;
    if (!THREE || !orbitLine) return;

    const positions = new Float32Array(points.length * 3);
    points.forEach(function (pt, i) {
        const p = geoTo3D(pt.lat, pt.lon, pt.alt);
        positions[i * 3] = p.x;
        positions[i * 3 + 1] = p.y;
        positions[i * 3 + 2] = p.z;
    });

    orbitLine.geometry.dispose();
    orbitLine.geometry = new THREE.BufferGeometry();
    orbitLine.geometry.setAttribute(
        'position',
        new THREE.BufferAttribute(positions, 3)
    );
}
