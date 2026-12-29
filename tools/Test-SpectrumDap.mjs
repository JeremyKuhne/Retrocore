// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// ZX Spectrum DAP integration: a launched source goes in RAM at $8000 after the ROM has run, and the session starts it
// there; the hardware rows name the machine and its ZX Interface 1's Microdrives; a joystick held through
// retro/joystick reads at the Kempston interface's port; a typed letter closes its switch in the keyboard's matrix; and
// the stopped frame is the Spectrum's. Sinclair's ROMs are not needed: the launch takes one that loops, and an empty one.

import { resolve, join } from "node:path";
import { writeFileSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const { request, event, fail, close, failure } = startDap(root);
const timeout = setTimeout(() => fail(new Error("Spectrum DAP integration timed out.")),
    Number(process.env.RETROCORE_DAP_TIMEOUT ?? 240000));

const source = [
    ".cpu Z80",
    "        LD BC,$001F         ; the Kempston interface's port",
    "        IN A,[C]",
    "Stick:  NOP",
    "Poll:   LD A,$FD            ; the half-row from A to G",
    "        IN A,[$FE]",
    "        AND $1F",
    "        CP $1F",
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

const folder = mkdtempSync(join(tmpdir(), "retrocore-spectrum-"));
try {
    // DI, then JR to itself.
    const rom = Buffer.alloc(16384);
    rom.set([0xF3, 0x18, 0xFE]);
    writeFileSync(join(folder, "spectrum.rom"), rom);
    writeFileSync(join(folder, "if1-2.rom"), Buffer.alloc(8192));
    const program = join(folder, "game.asm");
    writeFileSync(program, [...source, ""].join("\n"));

    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", {
        machine: "spectrum", romDirectory: folder, source: program, stopOnEntry: true, speed: "max", bootSeconds: 0.1,
        sound: "off", controllers: false, interface1: true
    });
    await request("setExceptionBreakpoints", { filters: [] });
    const set = await request("setBreakpoints", {
        source: { path: program },
        breakpoints: [{ line: line("Stick:") }, { line: line("Key:") }]
    });
    assert.ok(set.breakpoints.every(breakpoint => breakpoint.verified), JSON.stringify(set.breakpoints));
    await request("configurationDone");
    await stopped("entry");
    assert.equal(await evaluate("PC"), "$8000 (32768)", "the program is in RAM");
    assert.equal((await request("threads")).threads[0].name, "Spectrum Z80");

    const hardware = Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
    assert.deepEqual(Object.keys(hardware),
        ["model", "rom", "memory", "cartridge", "interface1", "cassette", "snapshot", "video", "sound", "joysticks", "printer"]);
    assert.equal(hardware.model.name, "ZX Spectrum 48K");
    assert.equal(hardware.video.value, "ULA");
    assert.equal(hardware.cartridge.value, "none");
    assert.match(hardware.interface1.value, /empty/, "two Microdrives without cartridges");

    // Up on the joystick, then the stop after the program reads it.
    await request("retro/joystick", { port: 1, up: true });
    await request("continue", { threadId: 1 });
    await stopped("breakpoint");
    assert.equal(await evaluate("A"), "$8 (8)", "up is bit 3");
    await request("retro/joystick", { port: 1 });

    // A typed "a" closes its switch.
    await request("continue", { threadId: 1 });
    await request("retro/key", { code: "a".charCodeAt(0) });
    await stopped("breakpoint");
    assert.equal(await evaluate("A"), "$1E (30)");

    const frame = await stoppedFrame();
    assert.equal(frame.machine, "spectrum");
    assert.equal(frame.model, "ZX Spectrum 48K");

    await request("disconnect", {});
    console.log("Spectrum DAP integration passed.");
} finally {
    clearTimeout(timeout);
    close();
    rmSync(folder, { recursive: true, force: true });
}

if (failure()) throw failure();
