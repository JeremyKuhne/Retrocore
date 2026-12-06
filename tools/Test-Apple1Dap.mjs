// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Apple-1 DAP integration: boots the Monitor to its prompt, examines memory, stops at a breakpoint in the SDK's
// Monitor source with the 6502 call stack, stops where the machine resets, clears the screen, saves and loads memory
// on a WAV tape through the cassette interface, and runs a launched source that prints through the Monitor's ECHO.
// The ROMs are the host's choice: the dumps from RETROCORE_APPLE1_ROMS or the cache's apple1-roms, or the SDK's build
// of the same PROMs.

import { resolve, join } from "node:path";
import { readFileSync, writeFileSync, existsSync, unlinkSync } from "node:fs";
import { tmpdir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const sdkRoms = join(root, "src", "Retrocore.Machines.Apple1", "Roms");
const monitor = join(sdkRoms, "WozMonitor.asm");

const { request, event, events, fail, close, failure } = startDap(root);
let last = "";
const timeout = setTimeout(() => fail(new Error(`Apple-1 DAP integration timed out; the screen was:
${last}`)), Number(process.env.RETROCORE_DAP_TIMEOUT ?? 240000));
const verbose = process.env.RETROCORE_DAP_VERBOSE === "1";
function phase(text) { if (verbose) console.log(`${new Date().toISOString()} ${text}`); }

// The line after a label: its first instruction.
function lineOf(label) {
    const lines = readFileSync(monitor, "utf8").split(/\r?\n/);
    const index = lines.findIndex(line => line === `${label}:`);
    assert.ok(index >= 0, `${label} is in WozMonitor.asm`);
    return index + 2;
}

// Forgets queued events of a kind, so a wait sees only what happens next.
function drop(name) {
    for (let index = events.length - 1; index >= 0; index--) {
        if (events[index].event === name) events.splice(index, 1);
    }
}

// The screen's lines, without their trailing blanks.
const text = frame => frame.rows.map(row => row.trimEnd()).join("\n");

// Waits for a running frame whose screen satisfies a test, while the machine runs.
async function screen(test, what) {
    phase(`waiting for ${what}`);
    drop("retro/frame");
    for (;;) {
        const frame = await event("retro/frame");
        last = `${text(frame)}\n(${frame.cycles} cycles)`;
        if (test(text(frame))) return frame;
        if (!frame.running) throw new Error(`Stopped before ${what}.`);
    }
}

// Waits for a stopped frame. Running frames sent before the stop can still be queued ahead of it, and may leave
// out their pixels.
async function stoppedFrame() {
    for (;;) {
        const frame = await event("retro/frame");
        if (!frame.running) return frame;
    }
}

async function type(line) {
    for (const character of line) await request("retro/key", { code: character === "\r" ? 13 : character.charCodeAt(0) });
}

async function launch(args, filters) {
    events.length = 0;
    phase("launching");
    // Each launch waits for its own configurationDone, so its filters are set after the launch and before that.
    await request("launch", { machine: "apple1", sdkRoms, stopOnEntry: false, speed: "max", ...args });
    await request("setExceptionBreakpoints", { filters: filters ?? [] });
    await request("configurationDone");
}

// Waits for a stop, checking its reason, thread and description, and returns the top frame.
async function stoppedAt(reason, description) {
    const stopped = await event("stopped");
    assert.equal(stopped.reason, reason);
    assert.equal(stopped.threadId, 1);
    assert.equal(stopped.description, description);
    return (await request("stackTrace", { threadId: 1 })).stackFrames[0];
}

const tape = join(tmpdir(), `retrocore-apple1-${process.pid}.wav`);
const hello = join(tmpdir(), `retrocore-apple1-${process.pid}.asm`);
const second = join(tmpdir(), `retrocore-apple1-${process.pid}-2.wav`);
try {
    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });

    // Boot: the Monitor shows its backslash.
    await launch({});
    await screen(screen => screen.startsWith("\\"), "the Monitor's prompt");
    assert.equal((await request("threads")).threads[0].name, "Apple-1 CPU");
    const hardware = Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
    assert.deepEqual(Object.keys(hardware), ["model", "rom", "memory", "terminal", "cassette"]);
    assert.match(hardware.rom.value, /^Woz Monitor/, "the Monitor, its dump or the SDK's build");
    assert.equal(hardware.memory.value, "4 KB at $0000, 4 KB at $E000 with BASIC");
    assert.deepEqual(hardware.cassette.devices, ["cassette"]);

    // The Monitor examines its own first bytes, after the blank line its Return leaves.
    await type("FF00.FF07\r");
    await screen(screen => screen.includes("FF00.FF07\n\nFF00: D8 58 A0 7F 8C 12 D0 A9"), "the examined bytes");

    // A stop shows the 40x24 picture.
    await request("pause", { threadId: 1 });
    await event("stopped");
    const paused = await stoppedFrame();
    assert.equal(paused.running, false);
    assert.equal(paused.machine, "apple1");
    assert.equal(Buffer.from(paused.video.pixels, "base64").length, 280 * 192 * 4);
    assert.equal(paused.screen, "green", "a green monitor by default");
    assert.deepEqual(paused.screens, ["green", "white", "amber"], "the terminal has no color to show");

    // The characters light in the monitor's phosphor; a new monitor sends a stopped frame drawn on it.
    const brightest = frame => {
        const pixels = Buffer.from(frame.video.pixels, "base64");
        let best = [0, 0, 0];
        for (let i = 0; i < pixels.length; i += 4) if (pixels[i + 1] > best[1]) best = [pixels[i], pixels[i + 1], pixels[i + 2]];
        return best;
    };
    assert.deepEqual(brightest(paused), [51, 255, 102]);
    await request("retro/screen", { screen: "white" });
    const white = await stoppedFrame();
    assert.equal(white.screen, "white");
    assert.deepEqual(brightest(white), [240, 240, 240]);
    await assert.rejects(request("retro/screen", { screen: "color" }), /screen must be green, white or amber/);
    await request("retro/screen", { screen: "green" });
    await stoppedFrame();

    // CLEAR SCREEN while stopped sends a frame showing the blank screen.
    await request("apple1/clearScreen");
    assert.ok((await stoppedFrame()).rows.every(row => row.trim() === ""), "the stopped frame shows the cleared screen");
    await request("continue", { threadId: 1 });

    // A breakpoint in the Monitor: each typed key is echoed through ECHO, called from NEXTCHAR.
    const echo = lineOf("ECHO");
    const set = await request("setBreakpoints", { source: { path: monitor }, breakpoints: [{ line: echo }] });
    assert.equal(set.breakpoints[0].verified, true);
    await type("A");
    assert.equal((await event("stopped")).reason, "breakpoint");
    let stack = await request("stackTrace", { threadId: 1 });
    assert.equal(stack.stackFrames[0].line, echo);
    assert.equal(stack.stackFrames[0].name, "ECHO");
    assert.ok(stack.totalFrames >= 2, "the caller is on the call stack");
    assert.equal(stack.stackFrames[1].name, "NEXTCHAR");
    assert.equal((await request("evaluate", { expression: "A" })).result, "$C1 (193)");
    // While debugging, the editor's hover is the debugger's: a documented name brings its ;; summary.
    assert.equal((await request("evaluate", { expression: "XAML", context: "hover", frameId: 1 })).result,
        "$24 (36) · The low byte of the address being examined, the last one opened.");
    assert.equal((await request("evaluate", { expression: "XAML", context: "watch", frameId: 1 })).result, "$24 (36)", "a watch is the value alone");
    // ECHO starts with its wait for the terminal, which loops back to ECHO while the terminal is busy, so the
    // breakpoint comes out first or step out could stop on it again.
    await request("setBreakpoints", { source: { path: monitor }, breakpoints: [] });
    await request("stepOut", { threadId: 1 });
    assert.equal((await event("stopped")).reason, "step");
    stack = await request("stackTrace", { threadId: 1 });
    assert.equal(stack.stackFrames[0].name, "NEXTCHAR", "step out returns to the caller");
    await request("continue", { threadId: 1 });
    await type("\u001b");

    // RESET: Machine reset stops at the Monitor's first instruction, once, and the Monitor starts again.
    await request("setExceptionBreakpoints", { filters: ["machineReset"] });
    await request("retro/reset");
    const reset = await stoppedAt("breakpoint", "The machine reset.");
    assert.equal(reset.name, "RESET");
    assert.equal(reset.line, lineOf("RESET"));
    await request("continue", { threadId: 1 });
    await request("setExceptionBreakpoints", { filters: [] });
    // The Monitor shows its backslash and a Return after the reset, and again for an Escape still to be read, each
    // before or after the screen is cleared: what lands after the clear, a backslash line or only the Return's blank
    // line, is above what is typed, as the Monitor reads keys only after its prompt.

    // CLEAR SCREEN blanks the screen and puts the cursor at the top left.
    await request("apple1/clearScreen");
    await type("300: 11 22 33 44\r");
    await screen(screen => /^(\\?\n)*300: 11 22 33 44\n\n0300: /.test(screen), "the store after CLEAR SCREEN");

    // The cassette interface writes the bytes to a tape whose WAV file is written blank as the recording starts. The
    // recording is a changed tape, which an eject holds back until it is saved. It starts at the interface's prompt,
    // so the silence before its leader is only the keys of the write command.
    await type("C100R\r");
    await screen(screen => screen.includes("C100: A9*"), "the cassette interface's prompt");
    await request("retro/media", { device: "cassette", action: "record", path: tape });
    assert.equal(readFileSync(tape).subarray(0, 4).toString(), "RIFF", "the recording's blank file");
    await type("300.303W\r");
    await screen(screen => /300\.303W\n\\/.test(screen), "the Monitor again after writing");
    assert.equal((await request("retro/devices")).devices.find(device => device.id === "cassette").media.changed, true);
    await assert.rejects(request("retro/media", { device: "cassette", action: "eject" }), /tape in Cassette has changes not saved/);
    const saved = await request("retro/device", { id: "cassette", action: "save", supportsRetrocoreMedia: 1 });
    assert.equal(saved.outcome, "saved", JSON.stringify(saved));
    assert.equal(saved.notes?.length, 1, "moving each change of level to its WAV sample is a note, not a loss");
    await request("retro/media", { device: "cassette", action: "eject" });
    assert.ok(readFileSync(tape).length > 1000, "the recording is saved");

    // Reading it back restores the bytes. The tape plays from the moment it goes in, as the Apple-1's has no motor
    // control, and a read that starts after the leader's first eight emulated seconds misses it, which at max speed is
    // under half a second of wall time spent typing (a run here measured about 20 million cycles a second). The read
    // waits for the tape's first change of level, so the tape goes in right after the read command, and only the keys
    // the Monitor has still to read take part of the leader.
    await request("apple1/clearScreen");
    await type("300: 0 0 0 0\r");
    await type("C100R\r");
    await screen(screen => screen.includes("C100: A9*"), "the cassette interface's prompt again");
    await type("300.303R\r");
    await request("retro/media", { device: "cassette", action: "insert", path: tape });
    await screen(screen => /300\.303R\n\\/.test(screen), "the Monitor again after reading");
    await type("300.303\r");
    await screen(screen => screen.includes("0300: 11 22 33 44"), "the bytes read from tape");

    // A tape that cannot be read, or a recording with nowhere to go, is refused and leaves the recording in; a
    // recording still in is not written when the session relaunches, as nothing but a save writes an image.
    await request("retro/media", { device: "cassette", action: "record", path: second });
    const blank = readFileSync(second);
    const missing = join(tmpdir(), `retrocore-missing-${process.pid}`, "missing.wav");
    await assert.rejects(request("retro/media", { device: "cassette", action: "insert", path: missing }));
    await assert.rejects(request("retro/media", { device: "cassette", action: "record", path: missing }));
    await assert.rejects(request("retro/media", { device: "cassette", action: "record", path: tmpdir() }), "a folder is no file");
    const recorder = (await request("retro/devices")).devices.find(device => device.id === "cassette");
    assert.equal(recorder.media?.label, resolve(second), "the recording is still in");
    await request("apple1/clearScreen");
    await type("C100R\r");
    await screen(screen => screen.includes("C100: A9*"), "the cassette interface's prompt for the second tape");
    await type("300.303W\r");
    await screen(screen => /300\.303W\n\\/.test(screen), "the Monitor again after the second tape");
    assert.deepEqual(readFileSync(second), blank, "nothing but a save writes the recording");

    // Machine reset stops as the machine powers on, at the Monitor's first instruction.
    await launch({}, ["machineReset"]);
    assert.deepEqual(readFileSync(second), blank, "the relaunch does not write the recording");
    const powerOn = await stoppedAt("breakpoint", "The machine reset as it powered on.");
    assert.equal(powerOn.source.path.toLowerCase(), monitor.toLowerCase());
    assert.equal((await request("evaluate", { expression: "PC" })).result, "$FF00 (65280)");
    await request("continue", { threadId: 1 });
    await screen(screen => screen.startsWith("\\"), "the prompt after the power-on stop");

    // A launched source loads at $0300 and prints through the Monitor's ECHO, which the boot has set the PIA up for.
    writeFileSync(hello, [
        ".cpu Mos6502",
        "ECHO = $FFEF",
        "GETLINE = $FF1F",
        "        LDX #0",
        "Next:   LDA Message,X",
        "        BEQ Done",
        "        JSR ECHO",
        "        INX",
        "        BNE Next",
        "Done:   JMP GETLINE",
        "Message: .byte $C8, $C5, $CC, $CC, $CF, 0",
        ""
    ].join("\n"));
    events.length = 0;
    await request("launch", { machine: "apple1", sdkRoms, source: hello, stopOnEntry: true, speed: "max" });
    await request("setExceptionBreakpoints", { filters: [] });
    await request("configurationDone");
    assert.equal((await event("stopped")).reason, "entry");
    assert.equal((await request("evaluate", { expression: "PC" })).result, "$300 (768)");
    await request("continue", { threadId: 1 });
    await screen(screen => screen.includes("HELLO"), "the program's output");

    await request("disconnect", {});
    console.log("Apple-1 DAP integration passed.");
} finally {
    clearTimeout(timeout);
    close();
    for (const file of [tape, hello, second]) if (existsSync(file)) unlinkSync(file);
}

if (failure()) throw failure();
