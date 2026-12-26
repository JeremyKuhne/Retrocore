// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Amstrad CPC DAP integration: a launched source goes in RAM at $4000 after the firmware has run, and the session starts
// it there; the hardware rows name the machine; a joystick held through retro/joystick reads in the keyboard's row 9, and
// a typed letter closes its switch, both through the 8255 and the sound chip as the firmware reads them; and the stopped
// frame is the CPC's. Amstrad's ROMs are not needed: the launch takes one that loops.

import { resolve, join } from "node:path";
import { writeFileSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const { request, event, fail, close, failure } = startDap(root);
const timeout = setTimeout(() => fail(new Error("CPC DAP integration timed out.")),
    Number(process.env.RETROCORE_DAP_TIMEOUT ?? 240000));

const source = [
    ".cpu Z80",
    "        LD BC,$F782         ; the 8255's port A is an output",
    "        OUT [C],C",
    "        LD BC,$F40E         ; the sound chip's register 14, its port",
    "        OUT [C],C",
    "        LD BC,$F6C0         ; is chosen",
    "        OUT [C],C",
    "        LD BC,$F600",
    "        OUT [C],C",
    "        LD BC,$F792         ; port A is an input",
    "        OUT [C],C",
    "        LD BC,$F649         ; and has row 9, joystick 1",
    "        OUT [C],C",
    "        LD B,$F4",
    "        IN A,[C]",
    "Stick:  NOP",
    "        LD BC,$F648         ; row 8",
    "        OUT [C],C",
    "        LD B,$F4",
    "Poll:   IN A,[C]",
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

const folder = mkdtempSync(join(tmpdir(), "retrocore-cpc-"));
try {
    // DI, then JR to itself.
    const rom = Buffer.alloc(32768);
    rom.set([0xF3, 0x18, 0xFE]);
    writeFileSync(join(folder, "cpc464.rom"), rom);
    const program = join(folder, "game.asm");
    writeFileSync(program, [...source, ""].join("\n"));

    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", {
        machine: "cpc", model: "464", romDirectory: folder, source: program, stopOnEntry: true, speed: "max", bootSeconds: 0.1,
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
    assert.equal(await evaluate("PC"), "$4000 (16384)", "the program is in RAM");
    assert.equal((await request("threads")).threads[0].name, "CPC Z80");

    const hardware = Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
    assert.deepEqual(Object.keys(hardware),
        ["model", "rom", "memory", "cassette", "video", "sound", "joysticks", "printer"]);
    assert.equal(hardware.model.name, "Amstrad CPC 464");
    assert.equal(hardware.sound.value, "off");

    // Up on the joystick, then the stop after the program reads it.
    await request("retro/joystick", { port: 1, up: true });
    await request("continue", { threadId: 1 });
    await stopped("breakpoint");
    assert.equal(await evaluate("A"), "$FE (254)", "up is bit 0");
    await request("retro/joystick", { port: 1 });

    // A typed "a" closes its switch.
    await request("continue", { threadId: 1 });
    await request("retro/key", { code: "a".charCodeAt(0) });
    await stopped("breakpoint");
    assert.equal(await evaluate("A"), "$DF (223)", "A is bit 5 of row 8");

    const frame = await stoppedFrame();
    assert.equal(frame.machine, "cpc");
    assert.equal(frame.model, "Amstrad CPC 464");

    await request("disconnect", {});
    console.log("CPC DAP integration passed.");
} finally {
    clearTimeout(timeout);
    close();
    rmSync(folder, { recursive: true, force: true });
}

if (failure()) throw failure();
