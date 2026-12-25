// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// MSX DAP integration: a launched source goes in RAM at $C000 after the ROM has run, and the session starts it there;
// the hardware rows name the machine; a joystick held through retro/joystick reads at the AY-3-8910's port A; a typed
// letter closes its switch in the keyboard's matrix; and the stopped frame is the MSX's. Spectravideo's ROM is not
// needed: the launch takes a synthetic one, which puts the RAM in the upper half of memory and loops.

import { resolve, join } from "node:path";
import { writeFileSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const { request, event, fail, close, failure } = startDap(root);
const timeout = setTimeout(() => fail(new Error("MSX DAP integration timed out.")),
    Number(process.env.RETROCORE_DAP_TIMEOUT ?? 240000));

const source = [
    ".cpu Z80",
    "        LD A,7              ; the AY-3-8910's port B is an output, whose bit 6 low picks the first joystick",
    "        OUT [$A0],A",
    "        LD A,$B8",
    "        OUT [$A1],A",
    "        LD A,15",
    "        OUT [$A0],A",
    "        LD A,$0F",
    "        OUT [$A1],A",
    "        LD A,14             ; port A",
    "        OUT [$A0],A",
    "        IN A,[$A2]",
    "Stick:  NOP",
    "        LD A,2              ; the matrix's row with A in bit 6",
    "        OUT [$AA],A",
    "Poll:   IN A,[$A9]",
    "        CP $FF",
    "        JR Z,Poll",
    "Key:    NOP",
    "Done:   JR Done"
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

const folder = mkdtempSync(join(tmpdir(), "retrocore-msx-"));
try {
    // The PPI's control word, then slot 1, the RAM, for $8000-$FFFF; JR to itself.
    const bios = Buffer.alloc(32768);
    bios.set([0x3E, 0x82, 0xD3, 0xAB, 0x3E, 0x50, 0xD3, 0xA8, 0x18, 0xFE]);
    writeFileSync(join(folder, "728bios.rom"), bios);
    const program = join(folder, "game.asm");
    writeFileSync(program, [...source, ""].join("\n"));

    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", {
        machine: "msx", romDirectory: folder, source: program, stopOnEntry: true, speed: "max", bootSeconds: 0.1,
        sound: "off", controllers: false
    });
    await request("setExceptionBreakpoints", { filters: [] });
    const set = await request("setBreakpoints", {
        source: { path: program },
        breakpoints: [{ line: line("Stick:") }, { line: line("Key:") }]
    });
    assert.ok(set.breakpoints.every(breakpoint => breakpoint.verified), JSON.stringify(set.breakpoints));
    await request("configurationDone");
    await stopped("entry");
    assert.equal(await evaluate("PC"), "$C000 (49152)", "the program is in RAM");
    assert.equal((await request("threads")).threads[0].name, "MSX Z80");

    const hardware = Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
    assert.deepEqual(Object.keys(hardware),
        ["model", "rom", "memory", "cartridge", "cartridgeRam", "disks", "cassette", "printer", "video", "sound", "joysticks"]);
    assert.equal(hardware.model.name, "SVI-728");
    assert.equal(hardware.video.value, "TMS9918A");
    assert.equal(hardware.cartridge.value, "none");

    // Up on the first joystick, then the stop after the program reads it.
    await request("retro/joystick", { port: 1, up: true });
    await request("continue", { threadId: 1 });
    await stopped("breakpoint");
    const stick = Number.parseInt((await evaluate("A")).slice(1), 16);
    assert.equal(stick & 0x3F, 0x3E, "up is bit 0, active low");
    await request("retro/joystick", { port: 1 });

    // A typed "a" closes its switch.
    await request("continue", { threadId: 1 });
    await request("retro/key", { code: "a".charCodeAt(0) });
    await stopped("breakpoint");
    assert.equal(await evaluate("A"), "$BF (191)");

    const frame = await stoppedFrame();
    assert.equal(frame.machine, "msx");
    assert.equal(frame.model, "SVI-728");

    await request("disconnect", {});
    console.log("MSX DAP integration passed.");
} finally {
    clearTimeout(timeout);
    close();
    rmSync(folder, { recursive: true, force: true });
}

if (failure()) throw failure();
