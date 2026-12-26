// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Commodore 128 DAP integration, on the ROMs the debug host chooses (MAME's c128 set in RETROCORE_C128_ROMS or the
// cache's c128-roms/extract, never committed, or the SDK's build of the same chips): boots BASIC 7.0 to READY. on the
// 40-column screen, with the VDC's 80-column screen as the frame's second display; stops at a breakpoint on a line of
// the kernal's source (the SDK's C128/Kernal.asm) and shows it; stops on the Z80's thread at a line of the Z80 BIOS's
// source (C128/Z80Bios.asm) after a reset; boots with 40/80 DISPLAY down onto the 80-column screen, which text reads
// follow; goes to C64 mode with GO64 and stops in the 64's kernal through the kernal64: bank; and, where MAME's
// c128_flop list is in the cache, boots CP/M and stops on the Z80's thread at BDOS's entry.

import { resolve, join } from "node:path";
import { readFileSync, writeFileSync, existsSync, unlinkSync } from "node:fs";
import { inflateRawSync } from "node:zlib";
import { tmpdir, homedir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const sdkRoms = join(root, "src", "Retrocore.Machines.Commodore", "Roms");
const kernal = join(sdkRoms, "C128", "Kernal.asm");
const z80Bios = join(sdkRoms, "C128", "Z80Bios.asm");
const cache = process.env.RETROCORE_CACHE || join(homedir(), "Retrocore");
const cpmZip = join(cache, "c128-media", "extract", "c128_flop", "c128_flop", "cpm.zip");

// Reads one stored or deflated file from a zip through its central directory, so no unzip tool is needed.
function zipEntry(path, name) {
    const zip = readFileSync(path);
    const end = zip.lastIndexOf(Buffer.from([0x50, 0x4B, 0x05, 0x06]));
    assert.ok(end >= 0, `${path} is not a zip.`);
    let entry = zip.readUInt32LE(end + 16);
    for (let count = zip.readUInt16LE(end + 10); count > 0; count--) {
        const method = zip.readUInt16LE(entry + 10);
        const size = zip.readUInt32LE(entry + 20);
        const nameLength = zip.readUInt16LE(entry + 28);
        const skip = nameLength + zip.readUInt16LE(entry + 30) + zip.readUInt16LE(entry + 32);
        if (zip.toString("latin1", entry + 46, entry + 46 + nameLength) === name) {
            const local = zip.readUInt32LE(entry + 42);
            const start = local + 30 + zip.readUInt16LE(local + 26) + zip.readUInt16LE(local + 28);
            const data = zip.subarray(start, start + size);
            assert.ok(method === 0 || method === 8, `${name} uses zip method ${method}.`);
            return method === 0 ? data : inflateRawSync(data);
        }

        entry += 46 + skip;
    }

    throw new Error(`${name} is not in ${path}.`);
}

const { request, event, events, fail, close, failure } = startDap(root);
let last = "";
const timeout = setTimeout(() => fail(new Error(`C128 DAP integration timed out; the screen was:
${last}`)), Number(process.env.RETROCORE_DAP_TIMEOUT ?? 300000));

// The line after a label: its first instruction.
function lineOf(file, label) {
    const lines = readFileSync(file, "utf8").split(/\r?\n/);
    const index = lines.findIndex(line => line === `${label}:`);
    assert.ok(index >= 0, `${label} is in ${file}`);
    return index + 2;
}

// Forgets queued events of a kind, so a wait sees only what happens next.
function drop(name) {
    for (let index = events.length - 1; index >= 0; index--) {
        if (events[index].event === name) events.splice(index, 1);
    }
}

const text = rows => rows.map(row => row.trimEnd()).join("\n");
const ready = screen => /READY\.\s*$/.test(screen);

// Waits for a running frame whose text, the main display's or another's, satisfies a test.
async function screen(test, what, rowsOf = frame => frame.rows) {
    drop("retro/frame");
    for (;;) {
        const frame = await event("retro/frame");
        last = `${text(rowsOf(frame))}\n(${frame.cycles} cycles)`;
        if (test(text(rowsOf(frame)))) return frame;
        if (!frame.running) throw new Error(`Stopped before ${what}.`);
    }
}

async function type(line) {
    for (const character of line) await request("retro/key", { code: character === "\r" ? 13 : character.charCodeAt(0) });
}

async function launch(args) {
    events.length = 0;
    await request("setExceptionBreakpoints", { filters: [] });
    await request("launch", { machine: "c128", sdkRoms, sound: "off", stopOnEntry: false, speed: "max", ...args });
    await request("configurationDone");
}

async function stopped(reason) {
    const body = await event("stopped");
    assert.equal(body.reason, reason, JSON.stringify(body));
    return body;
}

const threadId = async name => (await request("threads")).threads.find(thread => thread.name === name).id;
const pc = async () => parseInt((await request("evaluate", { expression: "PC" })).result.slice(1), 16);

const cpmDisk = join(tmpdir(), `retrocore-c128-cpm-${process.pid}.d64`);
try {
    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await assert.rejects(request("launch", { machine: "c128", sdkRoms, display: "60" }), /display must be 40 or 80/);
    await assert.rejects(request("launch", { machine: "c128", sdkRoms, diskModel: "1540" }), /diskModel is 1571, 1541 or 1581/);

    // Boot: BASIC 7.0's banner and READY. on the 40-column screen; the VDC's screen is the frame's second display.
    await launch({});
    const booted = await screen(screen => screen.includes("COMMODORE BASIC V7.0") && ready(screen), "READY.");
    assert.equal(booted.machine, "c128");
    assert.equal(booted.startDisplay, "main");
    assert.deepEqual(booted.displays.map(display => display.id), ["main", "vdc"]);
    assert.deepEqual(booted.displays.map(display => display.name), ["40 columns", "80 columns"]);
    assert.equal(booted.displays[1].video.pixelFormat, "rgba");
    const threads = (await request("threads")).threads.map(thread => thread.name);
    for (const name of ["C128 8502", "C128 Z80", "BASIC"]) assert.ok(threads.includes(name), threads.join());

    // A breakpoint on a line of the kernal's source: IRQ, which the VIC-IIe's raster interrupt enters 60 times a
    // second, stops in that source with the line shown.
    const line = lineOf(kernal, "IRQ");
    const set = await request("setBreakpoints", { source: { path: kernal }, breakpoints: [{ line }] });
    assert.equal(set.breakpoints[0].verified, true, JSON.stringify(set.breakpoints[0]));
    await stopped("breakpoint");
    const frame = (await request("stackTrace", { threadId: await threadId("C128 8502") })).stackFrames[0];
    assert.equal(frame.source.path.toLowerCase(), kernal.toLowerCase());
    assert.equal(frame.line, line);
    console.log(`The kernal's IRQ stopped at $${(await pc()).toString(16).toUpperCase()}, line ${line} of C128/Kernal.asm.`);
    await request("setBreakpoints", { source: { path: kernal }, breakpoints: [] });
    await request("continue", { threadId: await threadId("C128 8502") });

    // A breakpoint on a line of the Z80 BIOS's source: START, which the Z80 runs from RESET after a reset, before it
    // gives the 8502 the bus, stops on the Z80's thread in that source.
    // A line typed but not entered marks the screen, which the kernal clears as it starts again.
    await type("REM BEFORE RESET");
    await screen(screen => screen.includes("REM BEFORE RESET"), "the line typed before the reset");
    const startLine = lineOf(z80Bios, "START");
    const setStart = await request("setBreakpoints", { source: { path: z80Bios }, breakpoints: [{ line: startLine }] });
    assert.equal(setStart.breakpoints[0].verified, true, JSON.stringify(setStart.breakpoints[0]));
    drop("stopped");
    await request("retro/reset");
    const resetStop = await stopped("breakpoint");
    assert.equal(resetStop.threadId, await threadId("C128 Z80"));
    const z80Frame = (await request("stackTrace", { threadId: resetStop.threadId })).stackFrames[0];
    assert.equal(z80Frame.source.path.toLowerCase(), z80Bios.toLowerCase());
    assert.equal(z80Frame.line, startLine);
    console.log(`The Z80 BIOS's START stopped on the Z80's thread, line ${startLine} of C128/Z80Bios.asm.`);
    await request("setBreakpoints", { source: { path: z80Bios }, breakpoints: [] });
    await request("continue", { threadId: resetStop.threadId });
    await screen(
        screen => screen.includes("COMMODORE BASIC V7.0") && ready(screen) && !screen.includes("REM BEFORE RESET"),
        "READY. on a screen cleared by the reset");

    // 40/80 DISPLAY down: the editor starts on the VDC, the frames say to show it first, and text reads follow it.
    await launch({ display: "80" });
    const eighty = await screen(screen => screen.includes("COMMODORE BASIC V7.0") && ready(screen), "80-column READY.",
        frame => frame.displays[1].rows ?? []);
    assert.equal(eighty.startDisplay, "vdc");
    assert.equal(eighty.displays[1].columns, 80);
    assert.deepEqual([eighty.displays[1].video.width, eighty.displays[1].video.height], [640, 200]);
    const snapshot = await request("retro/text", { surface: "visibleText" });
    assert.ok(snapshot.rows.some(row => row.includes("COMMODORE BASIC V7.0")), JSON.stringify(snapshot.rows));
    assert.equal(snapshot.columns, 80);

    // C64 mode: GO64, then a breakpoint in the 64's kernal, its IRQ handler at $EA31, through the kernal64: bank.
    await launch({});
    await screen(screen => screen.includes("COMMODORE BASIC V7.0") && ready(screen), "READY.");
    await type("GO64\r");
    await screen(screen => screen.includes("ARE YOU SURE?"), "ARE YOU SURE?");
    await type("Y\r");
    await screen(screen => screen.includes("**** COMMODORE 64 BASIC V2 ****") && ready(screen), "the 64's READY.");
    const breakpoint = await request("setInstructionBreakpoints", { breakpoints: [{ instructionReference: "kernal64:0xEA31" }] });
    assert.equal(breakpoint.breakpoints[0].verified, true, JSON.stringify(breakpoint.breakpoints[0]));
    await stopped("instruction breakpoint");
    assert.equal(await pc(), 0xEA31);
    console.log("C64 mode stopped in the 64's kernal at $EA31.");
    await request("setInstructionBreakpoints", { breakpoints: [] });

    // CP/M: the system disk boots, and a breakpoint at BDOS's entry on the Z80's thread stops once CP/M calls it.
    if (!existsSync(cpmZip)) {
        console.log(`CP/M skipped: MAME's c128_flop list is not in ${cache} (c128-media).`);
    } else {
        writeFileSync(cpmDisk, zipEntry(cpmZip, "cpm.system.622-580745.d64"));
        events.length = 0;
        await request("setExceptionBreakpoints", { filters: [] });
        await request("launch", { machine: "c128", sdkRoms, sound: "off", stopOnEntry: true, speed: "max", disks: [cpmDisk] });
        await request("setInstructionBreakpoints", { breakpoints: [{ instructionReference: "z80:0x0005" }] });
        await request("configurationDone");
        await stopped("entry");
        for (let stops = 0; ; stops++) {
            assert.ok(stops < 20, "CP/M calls BDOS");
            await request("continue", { threadId: await threadId("C128 8502") });
            const body = await stopped("instruction breakpoint");
            assert.equal(body.threadId, await threadId("C128 Z80"));

            // The BIOS ROM has a jump at $0005 too, to its own $003B; BDOS's is in RAM, higher up.
            const bytes = Buffer.from((await request("readMemory", { memoryReference: "z80:0x0005", count: 3 })).data, "base64");
            if (bytes[0] === 0xC3 && bytes[2] >= 0x10) break;
        }
        console.log("CP/M stopped on the Z80's thread at BDOS's entry.");
    }

    await request("disconnect", {});

    console.log("C128 DAP passed: boots BASIC 7.0 with the VDC as a second display, stops in the kernal's source and, after a reset, the Z80 BIOS's, starts on 80 columns, stops in C64 mode's kernal, and in CP/M where its disk is cached.");
} finally {
    clearTimeout(timeout);
    await close();
    try { if (existsSync(cpmDisk)) unlinkSync(cpmDisk); } catch { /* Left for the system's temp cleanup. */ }
}

if (failure()) throw failure();
