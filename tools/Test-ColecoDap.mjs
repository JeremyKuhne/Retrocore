// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// ColecoVision DAP integration: a launched source becomes the cartridge, which the session starts at $8000; the
// hardware rows name the machine; the first controller's joystick, held through retro/joystick, reads at its port;
// a typed digit presses its keypad key; and the stopped frame is the ColecoVision's. Coleco's OS7 is not needed: the
// launch takes a synthetic one (JP $8000), which never runs before the entry stop.

import { resolve, join } from "node:path";
import { writeFileSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const { request, event, fail, close, failure } = startDap(root);
const timeout = setTimeout(() => fail(new Error("ColecoVision DAP integration timed out.")),
    Number(process.env.RETROCORE_DAP_TIMEOUT ?? 240000));

const source = [
    ".cpu Z80",
    "        OUT [$C0],A         ; the controllers' joystick halves",
    "        IN A,[$FC]          ; the first controller",
    "Stick:  NOP",
    "        OUT [$80],A         ; their keypad halves",
    "Poll:   IN A,[$FC]",
    "        CP $7F",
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

const folder = mkdtempSync(join(tmpdir(), "retrocore-coleco-"));
try {
    const os7 = Buffer.alloc(8192);
    os7.set([0xC3, 0x00, 0x80]);
    writeFileSync(join(folder, "313_10031-4005_73108a.u2"), os7);
    const program = join(folder, "game.asm");
    writeFileSync(program, [...source, ""].join("\n"));

    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", {
        machine: "colecovision", romDirectory: folder, source: program, stopOnEntry: true, speed: "max",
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
    assert.equal(await evaluate("PC"), "$8000 (32768)", "the program is the cartridge");
    assert.equal((await request("threads")).threads[0].name, "ColecoVision Z80");

    const hardware = Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
    assert.deepEqual(Object.keys(hardware), ["model", "rom", "memory", "cartridge", "expansion", "video", "sound", "joysticks"]);
    assert.equal(hardware.model.name, "ColecoVision");
    assert.equal(hardware.video.value, "TMS9928A");
    assert.equal(hardware.cartridge.value, "loaded program");

    // Up on the first controller's joystick, then the stop after the program reads it.
    const held = await request("retro/joystick", { port: 1, up: true });
    assert.equal(held.port1, "up");
    await request("continue", { threadId: 1 });
    await stopped("breakpoint");
    assert.equal(await evaluate("A"), "$7E (126)", "up is bit 0, active low");
    await request("retro/joystick", { port: 1 });

    // A typed 5 holds its keypad key, whose code is 3.
    await request("continue", { threadId: 1 });
    await request("retro/key", { code: "5".charCodeAt(0) });
    await stopped("breakpoint");
    assert.equal(await evaluate("A"), "$73 (115)");

    const frame = await stoppedFrame();
    assert.equal(frame.machine, "colecovision");
    assert.equal(frame.model, "ColecoVision");

    await request("disconnect", {});
    console.log("ColecoVision DAP integration passed.");
} finally {
    clearTimeout(timeout);
    close();
    rmSync(folder, { recursive: true, force: true });
}

if (failure()) throw failure();
