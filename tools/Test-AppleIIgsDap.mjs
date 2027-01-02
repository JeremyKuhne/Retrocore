// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Apple IIgs DAP integration: a launched W65C816 source loads and stops at its
// breakpoints with 16-bit registers; a JSL's caller is on the call stack; the hardware rows name the machine; a key and the
// mouse take apple2gs/key and apple2gs/mouse; and the stopped frame is the Apple IIgs's. Apple's ROMs are not needed: the
// launch takes a synthetic set whose reset handler is a loop.

import { join, resolve } from "node:path";
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const { request, event, fail, close, failure } = startDap(root);
const timeout = setTimeout(() => fail(new Error("Apple IIgs DAP integration timed out.")),
    Number(process.env.RETROCORE_DAP_TIMEOUT ?? 240000));

const source = [
    ".cpu W65C816",
    ".org $2000",
    "        CLC",
    "        XCE                 ; native mode",
    "        REP #$30",
    ".a16",
    ".i16",
    "        LDA #$1234",
    "        JSL Double",
    "Back:   LDA #$FFFF           ; 64 KB from bank 2 to bank 3",
    "        LDX #0",
    "        LDY #0",
    "        MVN $02,$03",
    "Moved:  NOP",
    "Done:   BRA Done",
    "Double: ASL A",
    "Twice:  NOP",
    "        RTL"
];

const line = label => source.findIndex(text => text.startsWith(label)) + 1;

async function stopped(reason) {
    const stop = await event("stopped");
    assert.equal(stop.reason, reason, JSON.stringify(stop));
    return stop;
}

// Waits for a stopped frame; running frames sent before the stop can still be queued ahead of it.
async function stoppedFrame() {
    for (;;) {
        const frame = await event("retro/frame");
        if (!frame.running) return frame;
    }
}

const evaluate = async expression => (await request("evaluate", { expression })).result;

// ROM 01's set: a 128 KB ROM whose reset vector is a loop at $FF/FA62, a blank character generator, and firmware for
// the keyboard's microcontroller that is a loop too.
function writeRoms(folder) {
    const set = join(folder, "apple2gsr1");
    mkdirSync(set);
    const rom = Buffer.alloc(0x20000);
    rom.set([0x4C, 0x62, 0xFA], 0x1FA62);
    rom.set([0x62, 0xFA], 0x1FFFC);
    writeFileSync(join(set, "342-0077-b"), rom);
    writeFileSync(join(set, "344s0047.bin"), Buffer.alloc(0x4000));
    const firmware = Buffer.alloc(0xC00);
    firmware.set([0x80, 0xFE]);
    firmware.set([0x00, 0x14], 0xBFE);
    writeFileSync(join(set, "341s0345.bin"), firmware);
}

const folder = mkdtempSync(join(tmpdir(), "retrocore-iigs-"));
try {
    writeRoms(folder);
    const program = join(folder, "double.asm");
    writeFileSync(program, [...source, ""].join("\n"));

    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", {
        machine: "apple2gs", romDirectory: folder, source: program, bootSeconds: 0.01, stopOnEntry: true, speed: "max",
        sound: "off", controllers: false
    });
    await request("setExceptionBreakpoints", { filters: [] });
    const set = await request("setBreakpoints", {
        source: { path: program },
        breakpoints: [{ line: line("Back:") }, { line: line("Twice:") }, { line: line("Moved:") }]
    });
    assert.ok(set.breakpoints.every(breakpoint => breakpoint.verified), JSON.stringify(set.breakpoints));
    await request("configurationDone");
    await stopped("entry");
    assert.equal(await evaluate("PC"), "$2000 (8192)");
    assert.equal((await request("threads")).threads[0].name, "65C816");

    await request("continue", { threadId: 1 });
    await stopped("breakpoint");
    assert.equal(await evaluate("A"), "$2468 (9320)", "all 16 bits doubled");
    const { stackFrames } = await request("stackTrace", { threadId: 1 });
    assert.deepEqual(stackFrames.map(frame => [frame.line, frame.instructionPointerReference]),
        [[line("Twice:"), "0x00201B"], [line("        JSL"), "0x002007"]]);
    const hardware = Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
    assert.deepEqual(Object.keys(hardware),
        ["model", "rom", "memory", "sound", "disk", "serial", "printer", "gamePort", "slot1", "slot2", "slot3", "slot4", "slot5",
            "slot6", "slot7", "batteryRam"]);
    assert.equal(hardware.model.name, "Apple IIgs, ROM 01");
    assert.equal(hardware.memory.value, "4352 KB");

    await request("apple2gs/key", { code: 0x37, pressed: true });
    await request("apple2gs/mouse", { dx: 1, dy: 1, pressed: true });
    await request("apple2gs/key", { releaseAll: true });
    await request("continue", { threadId: 1 });
    await stopped("breakpoint");
    await request("continue", { threadId: 1 });
    await stopped("breakpoint");
    assert.equal(await evaluate("A"), "$FFFF (65535)", "the block move, one instruction, is done");
    const frame = await stoppedFrame();
    assert.equal(frame.machine, "apple2gs");
    assert.equal(frame.model, "Apple IIgs, ROM 01");
    assert.deepEqual([frame.video.width, frame.video.height], [704, 240]);

    assert.deepEqual([frame.screen, frame.hiresColors], ["color", "iigs"]);
    assert.equal((await request("retro/screen", { screen: "composite" })).screen, "composite");
    assert.equal((await request("retro/hiresColors", { hiresColors: "iie" })).hiresColors, "iie");
    await assert.rejects(request("retro/hiresColors", { hiresColors: "iic" }), /hiresColors must be iigs or iie/);
    await request("disconnect", {});
    console.log("Apple IIgs DAP integration passed.");
} finally {
    clearTimeout(timeout);
    close();
    rmSync(folder, { recursive: true, force: true });
}

if (failure()) throw failure();
