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

// Rounded chevron strokes, antialiased for their final 8x10px display size.
function regenChevron() {
    const n = 32, data = Buffer.alloc(18 + n * n * 4);
    data[2] = 2; data.writeUInt16LE(n, 12); data.writeUInt16LE(n, 14);
    data[16] = 32; data[17] = 40;
    const segmentDistance = (x, y, ax, ay, bx, by) => {
        const dx = bx - ax, dy = by - ay;
        const t = Math.max(0, Math.min(1, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)));
        return Math.hypot(x - ax - t * dx, y - ay - t * dy);
    };
    for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
        const px = (x + 0.5) * 8 / n, py = (y + 0.5) * 10 / n;
        const d = Math.min(segmentDistance(px, py, 2, 1.7, 5.2, 5), segmentDistance(px, py, 5.2, 5, 2, 8.3));
        const offset = 18 + (y * n + x) * 4;
        data[offset] = data[offset + 1] = data[offset + 2] = 255;
        data[offset + 3] = Math.round(255 * Math.max(0, Math.min(1, 1.3 - d)));
    }
    fs.writeFileSync(path.join(__dirname, '..', 'RegenChevron.tga'), data);
}
regenChevron();

// Full-bleed square rim: unlike cropped quickslot artwork, the visible border
// reaches the exact icon bounds (about 2px thick at the default 44px size).
function iconBorder() {
    const n = 64, data = Buffer.alloc(18 + n * n * 4);
    data[2] = 2; data.writeUInt16LE(n, 12); data.writeUInt16LE(n, 14);
    data[16] = 32; data[17] = 40;
    for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
        const offset = 18 + (y * n + x) * 4;
        data[offset] = data[offset + 1] = data[offset + 2] = 255;
        data[offset + 3] = x < 3 || y < 3 || x >= n - 3 || y >= n - 3 ? 255 : 0;
    }
    fs.writeFileSync(path.join(__dirname, '..', 'IconBorder.tga'), data);
}
iconBorder();
