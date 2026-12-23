// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// A Pascal program of the integration scripts' own, as TI's Compiler (release 99/4 IV.0 C1a) lists and compiles it on a
// TI-99/4A, and a p-System disk with both.

import { inflateSync } from "node:zlib";

const sectors = 360;
const block = 512;

/** The Compiler's listing. */
export const listing = `
Pascal Compiler IV.0 C1a-4                                                            Page   1


    1   0    0:d    1  (*$L WORK:SAMPLE.LST.TEXT*)
    2   2    1:d    1  PROGRAM SAMPLE;
    3   2    1:d    1  CONST LIMIT = 3;
    4   2    1:d    1  TYPE NAME = STRING[8];
    5   2    1:d    1  VAR I, J: INTEGER;
    6   2    1:d    3      B: BOOLEAN;
    7   2    1:d    4      S: STRING[8];
    8   2    1:d    9      N: NAME;
    9   2    1:d   14
   10   2    1:d   14  SEGMENT PROCEDURE FAR(X: INTEGER);
   11   3    1:d    1  VAR Q: INTEGER;
   12   3    1:0    0  BEGIN
   13   3    1:1    0    Q := X * 2;
   14   3    1:1    4    WRITELN('FAR ', Q)
   15   3    1:0    0  END;
   16   3    1:0    0
   17   2    1:d    1  PROCEDURE SHOW(A, C: INTEGER; VAR R: INTEGER);
   18   2    2:d    1  VAR K, L: INTEGER;
   19   2    2:d    3
   20   2    2:d    3    FUNCTION TWICE(Z: INTEGER): INTEGER;
   21   2    3:0    0    BEGIN
   22   2    3:1    0      TWICE := Z + Z
   23   2    2:0    0    END;
   24   2    2:0    0
   25   2    2:0    0  BEGIN
   26   2    2:1    0    K := TWICE(A);
   27   2    2:1    5    L := K + C;
   28   2    2:1    9    R := L;
   29   2    2:1   12    WRITELN(S, L)
   30   2    1:0    0  END;
   31   2    1:0    0
   32   2    1:0    0  BEGIN
   33   2    1:1    0    S := 'HELLO';
   34   2    1:1    8    B := TRUE;
   35   2    1:1   11    FOR I := 1 TO LIMIT DO
   36   2    1:2   22      BEGIN
   37   2    1:3   22        SHOW(I, 10, J);
   38   2    1:3   28        IF B THEN FAR(J)
   39   2    1:2   32      END;
   40   2    1:1   40    REPEAT
   41   2    1:2   40      READLN(S);
   42   2    1:2   57      WRITELN('GOT ', S)
   43   2    1:1   88    UNTIL S = 'STOP'
   44   2     :0    0  END.

End of Compilation.
`;

/** The source: each line of the listing past its numbers. */
export const source = listing.split("\n").filter(line => /^ {1,4}\d+ /.test(line)).map(line => line.slice(23)).join("\n") + "\n";

/** The code file. */
export const code = inflateSync(Buffer.from(
    "eNpjYGLIYmBkUGMgEwQ7+gb4uCoouDkGKQwEYGJkYmZiwA0JgQamBuYGBtyQgY+Bi4EF4U+GAQdZfb91fuswTv+3hoEJ6D9GBgaW"
    + "cP8gbwaQK1e0ARUIMDCCxdlW1DAwbZHbIscxa8mC3x6MHP9CGJiBfClQsJiJFGmt+ABUpcrAAIs7IE8eZAoQWDMwKjL1ZMxiZG5q"
    + "YOKYy1DMXSAO5CgwFHOAGcV8BeLToLaDtTPwgNijYMiBTKS0zcgQDY1/OQYGBYVFmdMYGbyBqUVlAnOmovKiDCWFI8C4b2OZgT09"
    + "sDIwbGFgaGMBJpnXjByMS5kZmZfyLWUytN10RciQq41xIpPRFWaDIkbDt0uZul7OYmRqY+Eo5gLpZyrmBRvT1MCKSGxI9oCMB5nL"
    + "8YKR4cqxaeB0x+rh6uPjz+LuH6KgwBIc4h8QAEyDggwaDMwBjsHOjj6e/iwMsFJiNJpxAQAmNHBY",
    "base64"));

/**
 * Builds a single-sided disk with a p-System volume.
 * @param {string} volume The volume's name.
 * @param {{ name: string, kind: number, data: Buffer }[]} files The files: kind 2 for code, 3 for text.
 * @returns {Buffer} The image, by sectors.
 */
export function buildDisk(volume, files) {
    const image = Buffer.alloc(sectors * 256);

    // The console's own volume information block: 9 sectors a track, 40 tracks, one side, single density.
    image.write(volume.padEnd(10), 0, "ascii");
    image.writeUInt16BE(sectors, 10);
    image[12] = 9;
    image.write("DSK", 13, "ascii");
    image.set([40, 1, 1], 17);

    // The directory is at block 2, its first entry the volume's; a date's day is in bits 4 to 8, its year from bit 9.
    const directory = 2 * block;
    const date = 12 | (23 << 4) | (82 << 9);
    const name = (at, text) => {
        image[at] = text.length;
        image.write(text, at + 1, "ascii");
    };

    image.writeUInt16BE(6, directory + 2);
    name(directory + 6, volume);
    image.writeUInt16BE(sectors / 2, directory + 14);
    image.writeUInt16BE(files.length, directory + 16);
    image.writeUInt16BE(date, directory + 20);
    let next = 6;
    files.forEach((file, index) => {
        const entry = directory + 26 * (index + 1);
        const length = Math.ceil(file.data.length / block);
        image.writeUInt16BE(next, entry);
        image.writeUInt16BE(next + length, entry + 2);
        image.writeUInt16BE(file.kind, entry + 4);
        name(entry + 6, file.name);
        image.writeUInt16BE(block, entry + 22);
        image.writeUInt16BE(date, entry + 24);
        file.data.copy(image, next * block);
        next += length;
    });

    return image;
}

/**
 * Makes a p-System text file: a header of two blocks, then pages of two with whole lines, which start with DLE and their
 * indentation.
 * @param {string} text The text.
 * @returns {Buffer} The file.
 */
export function textFile(text) {
    const pages = [Buffer.alloc(1024)];
    let page = Buffer.alloc(1024);
    let used = 0;
    for (const line of text.replace(/\n$/, "").split("\n")) {
        const code = line.trimStart();
        const bytes = Buffer.concat([Buffer.from([16, 32 + line.length - code.length]), Buffer.from(`${code}\r`, "ascii")]);
        if (used + bytes.length >= page.length) {
            pages.push(page);
            page = Buffer.alloc(1024);
            used = 0;
        }

        bytes.copy(page, used);
        used += bytes.length;
    }

    return Buffer.concat([...pages, page]);
}
