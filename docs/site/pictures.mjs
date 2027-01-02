// Enlarges the machines' screens to the sizes that the pages show them at. A browser blurs a small picture that it
// enlarges, and most of these screens have pixels that are not square.

import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { basename, join } from "node:path";
import { crc32, deflateSync, inflateSync } from "node:zlib";

const signature = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);

/** Reads a PNG of 8 bits or fewer a channel, without interlacing, as red, green and blue bytes. Transparency is left out. */
export function readPng(file) {
    if (!file.subarray(0, 8).equals(signature)) { throw new Error("Not a PNG."); }
    let header;
    let palette;
    const packed = [];
    for (let at = 8; at < file.length;) {
        const length = file.readUInt32BE(at);
        const type = file.toString("latin1", at + 4, at + 8);
        const data = file.subarray(at + 8, at + 8 + length);
        if (type === "IHDR") { header = data; }
        if (type === "PLTE") { palette = data; }
        if (type === "IDAT") { packed.push(data); }
        at += length + 12;
    }

    const width = header.readUInt32BE(0);
    const height = header.readUInt32BE(4);
    const [depth, color, , , interlaced] = header.subarray(8);
    const channels = { 0: 1, 2: 3, 3: 1, 4: 2, 6: 4 }[color];
    if (depth > 8 || interlaced || !channels) { throw new Error("A PNG of a kind that this doesn't read."); }

    const bytes = inflateSync(Buffer.concat(packed));
    const row = Math.ceil(width * channels * depth / 8);
    const before = Math.max(1, channels * depth >> 3);
    const pixels = Buffer.alloc(width * height * 3);
    let above = Buffer.alloc(row);
    for (let y = 0; y < height; y++) {
        const start = y * (row + 1);
        const filter = bytes[start];
        const line = bytes.subarray(start + 1, start + 1 + row);
        for (let i = 0; i < row; i++) {
            const left = i < before ? 0 : line[i - before];
            const up = above[i];
            const corner = i < before ? 0 : above[i - before];
            line[i] += filter === 0 ? 0 : filter === 1 ? left : filter === 2 ? up : filter === 3 ? left + up >> 1 : paeth(left, up, corner);
        }

        for (let x = 0; x < width; x++) {
            const sample = channel => {
                const bit = (x * channels + channel) * depth;
                return line[bit >> 3] >> 8 - depth - (bit & 7) & (1 << depth) - 1;
            };
            const grey = color === 0 || color === 4;
            for (let c = 0; c < 3; c++) {
                pixels[(y * width + x) * 3 + c] = color === 3 ? palette[sample(0) * 3 + c]
                    : sample(grey ? 0 : c) * 255 / ((1 << depth) - 1);
            }
        }

        above = line;
    }

    return { width, height, pixels };
}

function paeth(left, up, corner) {
    const [a, b, c] = [Math.abs(up - corner), Math.abs(left - corner), Math.abs(left + up - 2 * corner)];
    return a <= b && a <= c ? left : b <= c ? up : corner;
}

/** Writes red, green and blue bytes as a PNG. */
export function writePng({ width, height, pixels }) {
    const chunk = (type, data) => {
        const body = Buffer.concat([Buffer.from(type, "latin1"), data]);
        const ends = Buffer.alloc(8);
        ends.writeUInt32BE(data.length, 0);
        ends.writeUInt32BE(crc32(body), 4);
        return Buffer.concat([ends.subarray(0, 4), body, ends.subarray(4)]);
    };
    const header = Buffer.alloc(13);
    header.writeUInt32BE(width, 0);
    header.writeUInt32BE(height, 4);
    header.set([8, 2], 8);

    // Most rows repeat the one above, which the filter of 2 writes as zeros.
    const row = width * 3;
    const lines = Buffer.alloc((row + 1) * height);
    for (let y = 0; y < height; y++) {
        lines[y * (row + 1)] = 2;
        for (let i = 0; i < row; i++) { lines[y * (row + 1) + 1 + i] = pixels[y * row + i] - (y ? pixels[(y - 1) * row + i] : 0); }
    }

    return Buffer.concat([signature, chunk("IHDR", header), chunk("IDAT", deflateSync(lines, { level: 9 })), chunk("IEND", Buffer.alloc(0))]);
}

// What each pixel of a new row takes from which pixels of the old one, as [from, share] pairs.
const shares = (from, to) => Array.from({ length: to }, (_, i) => {
    const [start, end] = [i * from / to, (i + 1) * from / to];
    const parts = [];
    for (let at = Math.floor(start); at < end - 1e-9; at++) {
        parts.push([at, (Math.min(end, at + 1) - Math.max(start, at)) / (end - start)]);
    }

    return parts;
});

// Light adds up, but the numbers in a picture don't: they are the light's amount to the power of 1/2.2, near enough.
const light = Float64Array.from({ length: 256 }, (_, value) => (value / 255) ** 2.2);

/** Gives a picture another size. Each pixel keeps its color and hard edges, and only a pixel that an edge crosses is a mix. */
export function resize({ width, height, pixels }, toWidth, toHeight) {
    const across = shares(width, toWidth);
    const down = shares(height, toHeight);
    const row = toWidth * 3;
    const wide = new Float64Array(row * height);
    for (let y = 0; y < height; y++) {
        for (let i = 0; i < row; i++) {
            for (const [column, share] of across[Math.floor(i / 3)]) { wide[y * row + i] += light[pixels[(y * width + column) * 3 + i % 3]] * share; }
        }
    }

    const result = Buffer.alloc(row * toHeight);
    for (let y = 0; y < toHeight; y++) {
        for (let i = 0; i < row; i++) {
            let sum = 0;
            for (const [from, share] of down[y]) { sum += wide[from * row + i] * share; }
            result[y * row + i] = Math.round(sum ** (1 / 2.2) * 255);
        }
    }

    return { width: toWidth, height: toHeight, pixels: result };
}

/** The widths that a machine's screen is made in: as wide as a page shows it, and for finer displays. */
export const widths = [640, 960, 1280];

/** Writes a machine's screen in each width, as name-640.png and so on. */
export function enlarge(file, folder, aspect = "4/3") {
    const picture = readPng(readFileSync(file));
    const [wide, tall] = aspect.split("/").map(Number);
    mkdirSync(folder, { recursive: true });
    for (const width of widths) {
        writeFileSync(join(folder, `${basename(file, ".png")}-${width}.png`), writePng(resize(picture, width, Math.round(width * tall / wide))));
    }
}
