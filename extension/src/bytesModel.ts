// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// A file's bytes as the memory editor's page shows and changes them: the part in its 64K window, and edits that can make
// the file longer or shorter. Free of VS Code, so it can be tested.

import { hex } from "./memoryModel";

/** How many addresses the page shows at once. */
const windowSize = 0x10000;

/** Bytes that take others' place, or go before one: at an offset, some go and others come. */
export interface Splice {
    offset: number;
    remove: number;
    data: Buffer;
    /** The bytes that went, once it is done. */
    removed?: Buffer;
}

/**
 * Makes edits in turn, each on what those before it left. They can go on past the end, but not start there.
 * @returns The bytes, and the edits as they were done.
 */
export function applySplices(bytes: Buffer, splices: readonly Splice[]): { bytes: Buffer; done: Splice[] } {
    const done: Splice[] = [];
    for (const { offset, remove, data } of splices) {
        if (offset < 0 || offset > bytes.length) throw new Error("There is no byte there.");
        const removed = bytes.subarray(offset, offset + remove);
        bytes = Buffer.concat([bytes.subarray(0, offset), data, bytes.subarray(offset + removed.length)]);
        done.push({ offset, remove: removed.length, data, removed });
    }
    return { bytes, done };
}

/** The edits that take edits back. */
export function invertSplices(done: readonly Splice[]): Splice[] {
    return done.map(({ offset, data, removed }) => ({ offset, remove: data.length, data: removed ?? Buffer.alloc(0), removed: data })).reverse();
}

/**
 * The first address that the page shows of the part of a file that an address is in, 0 for a file at its own addresses. The
 * place after the last byte is in the last part.
 */
export function partOf(address: number, start: number, length: number): number {
    const at = Math.max(start, Math.min(start + length, address));
    // A file that has addresses has one part, also when it ends where they do.
    return start !== 0 ? 0 : at - at % windowSize;
}

/** The parts of a file, by the address each starts at, as the page's list has them. */
export function partsOf(start: number, length: number): { name: string; label: string }[] {
    const parts: { name: string; label: string }[] = [];
    const { digits } = fileWindow(start, length, 0);
    for (let origin = 0; origin <= partOf(start + length, start, length); origin += windowSize) {
        parts.push({ name: String(origin), label: `$${hex(origin, digits)}-$${hex(origin + windowSize - 1, digits)}` });
    }
    return parts;
}

/**
 * What the page is told of a file whose first byte is at an address: where it starts and ends in the window from an
 * origin on, the address of its first byte and its length, and how many digits its addresses have.
 */
export function fileWindow(start: number, length: number, origin: number): { first: number; end: number; start: number; length: number; digits: number } {
    return {
        first: Math.max(0, start - origin),
        end: Math.min(windowSize, start + length - origin),
        start, length,
        digits: start + length <= windowSize ? 4 : 6
    };
}
