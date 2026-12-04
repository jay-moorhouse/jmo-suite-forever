// Original procedural UI shapes: 128px, antialiased, 32-bit RGBA TGA.
// Run from any directory with Node; no packages or network access required.
const fs = require('fs');
const path = require('path');
function write(name, ring) {
    const n = 128, data = Buffer.alloc(18 + n * n * 4);
    data[2] = 2;
    data.writeUInt16LE(n, 12); data.writeUInt16LE(n, 14);
    data[16] = 32; data[17] = 40; // eight alpha bits, top-left origin
    for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
        const distance = Math.hypot(x + 0.5 - n / 2, y + 0.5 - n / 2);
        const radius = n / 2 - 0.75;
        const outer = Math.max(0, Math.min(1, radius + 0.5 - distance));
        const inner = Math.max(0, Math.min(1, distance - (radius - 8) + 0.5));
        const offset = 18 + (y * n + x) * 4;
        data[offset] = data[offset + 1] = data[offset + 2] = 255;
        data[offset + 3] = Math.round(255 * outer * (ring ? inner : 1));
    }
    fs.writeFileSync(path.join(__dirname, '..', name), data);
}
write('CircleFill.tga', false);
write('CircleRim.tga', true);

// Rounded resource-bar slices: 16px corners scale to 6px in game, and the
// 8px rim scales to a 3px border. Stretch only the straight middle sections.
function rounded(name, rim) {
    const n = 64, data = Buffer.alloc(18 + n * n * 4);
    data[2] = 2; data.writeUInt16LE(n, 12); data.writeUInt16LE(n, 14);
    data[16] = 32; data[17] = 40;
    const distance = (x, y, inset) => {
        const radius = 16 - inset;
        const qx = Math.abs(x) - (32 - inset - radius);
        const qy = Math.abs(y) - (32 - inset - radius);
        return Math.hypot(Math.max(qx, 0), Math.max(qy, 0)) + Math.min(Math.max(qx, qy), 0) - radius;
    };
    const coverage = value => Math.max(0, Math.min(1, 0.5 - value));
    for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
        const outer = coverage(distance(x + 0.5 - 32, y + 0.5 - 32, 0));
        const inner = coverage(distance(x + 0.5 - 32, y + 0.5 - 32, 8));
        const offset = 18 + (y * n + x) * 4;
        data[offset] = data[offset + 1] = data[offset + 2] = 255;
        data[offset + 3] = Math.round(255 * outer * (rim ? 1 - inner : 1));
    }
    fs.writeFileSync(path.join(__dirname, '..', name), data);
}
rounded('RoundBarFill.tga', false);
rounded('RoundBarRim.tga', true);
