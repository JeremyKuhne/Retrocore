// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Jupiter Ace DAP integration: a launched source goes in RAM at $6000 after the ROM has run, and the session starts it
// there; the hardware rows name the machine; a typed letter closes its switch in the keyboard's matrix; and the stopped frame
// is the Jupiter Ace's. Its ROM is not needed: the launch takes one that loops.

import { resolve, join } from "node:path";
import { writeFileSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const { request, event, fail, close, failure } = startDap(root);
const timeout = setTimeout(() => fail(new Error("Jupiter Ace DAP integration timed out.")),
    Number(process.env.RETROCORE_DAP_TIMEOUT ?? 240000));

const source = [
    ".cpu Z80",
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

const folder = mkdtempSync(join(tmpdir(), "retrocore-ace-"));
try {
    // DI, then JR to itself.
    const rom = Buffer.alloc(4096);
    rom.set([0xF3, 0x18, 0xFE]);
    writeFileSync(join(folder, "rom-a.z1"), rom);
    writeFileSync(join(folder, "rom-b.z2"), Buffer.alloc(4096));
    const program = join(folder, "game.asm");
    writeFileSync(program, [...source, ""].join("\n"));

    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", {
        machine: "jupiterace", romDirectory: folder, source: program, stopOnEntry: true, speed: "max", bootSeconds: 0.1
    });
    await request("setExceptionBreakpoints", { filters: [] });
    const set = await request("setBreakpoints", {
        source: { path: program },
        breakpoints: [{ line: line("Key:") }]
    });
    assert.ok(set.breakpoints.every(breakpoint => breakpoint.verified), JSON.stringify(set.breakpoints));
    await request("configurationDone");
    await stopped("entry");
    assert.equal(await evaluate("PC"), "$6000 (24576)", "the program is in RAM");
    assert.equal((await request("threads")).threads[0].name, "Jupiter Ace Z80");

    const hardware = Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
    assert.deepEqual(Object.keys(hardware),
        ["model", "rom", "memory", "cassette", "snapshot", "sound", "video"]);
    assert.equal(hardware.model.name, "Jupiter Ace");
    assert.equal(hardware.memory.value, "19 KB of RAM, 16 of them in a RAM pack");

    // A typed "a" closes its switch.
    await request("continue", { threadId: 1 });
    await request("retro/key", { code: "a".charCodeAt(0) });
    await stopped("breakpoint");
    assert.equal(await evaluate("A"), "$1E (30)");

    const frame = await stoppedFrame();
    assert.equal(frame.machine, "jupiterace");
    assert.equal(frame.model, "Jupiter Ace");

    await request("disconnect", {});
    console.log("Jupiter Ace DAP integration passed.");
} finally {
    clearTimeout(timeout);
    close();
    rmSync(folder, { recursive: true, force: true });
}

if (failure()) throw failure();
