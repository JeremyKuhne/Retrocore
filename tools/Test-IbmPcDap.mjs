// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// IBM PC DAP integration: an 8086 source goes in RAM at $10000 after the BIOS has run, and the session starts it there;
// the hardware rows name the machine; a key held through ibmpc/key sends its scan code to port 60h; the
// CGA's screens can be chosen; and the stopped frame is the PC's. IBM's ROMs are not needed: the launch takes synthetic
// ones, whose BIOS only loops.

import { resolve, join } from "node:path";
import { writeFileSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const { request, event, fail, close, failure } = startDap(root);
const timeout = setTimeout(() => fail(new Error("IBM PC DAP integration timed out.")),
    Number(process.env.RETROCORE_DAP_TIMEOUT ?? 240000));

const source = [
    ".cpu I8086",
    "        CALL Clear",
    "        MOV DI,$2000         ; one instruction of a third of a million clocks",
    "        MOV CX,$8000",
    "        REP",
    "        STOSB",
    "        MUL AX",
    "Ready:  NOP",
    "Poll:   IN AL,$60",
    "        CMP AL,$1E          ; the make code of A",
    "        JNZ Poll",
    "Key:    NOP",
    "Done:   JMPS Done",
    "Clear:  MOV AL,$99          ; port A in, B out, C in: the BIOS's mode of the 8255",
    "        OUT $63,AL",
    "        MOV AL,$C0          ; port 61h's bit 7 clears the keyboard, and its bit 6 lets it send",
    "        OUT $61,AL",
    "        MOV AL,$40",
    "        OUT $61,AL",
    "        RET"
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

const folder = mkdtempSync(join(tmpdir(), "retrocore-ibmpc-"));
try {
    // JMP FAR F000:E000 at the reset's entry, and there a jump to itself.
    const bios = Buffer.alloc(8192, 0x90);
    bios.set([0xEB, 0xFE]);
    bios.set([0xEA, 0x00, 0xE0, 0x00, 0xF0], 0x1FF0);
    writeFileSync(join(folder, "1501476.u33"), bios);
    writeFileSync(join(folder, "5788005.u33"), Buffer.alloc(8192));
    const program = join(folder, "game.asm");
    writeFileSync(program, [...source, ""].join("\n"));

    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", {
        machine: "ibmpc", romDirectory: folder, source: program, stopOnEntry: true, speed: "max",
        bootSeconds: 0.1, floppyDrives: "360,360,360", sound: "off"
    });
    await request("setExceptionBreakpoints", { filters: [] });
    const set = await request("setBreakpoints", {
        source: { path: program },
        breakpoints: [{ line: line("Ready:") }, { line: line("Key:") }]
    });
    assert.ok(set.breakpoints.every(breakpoint => breakpoint.verified), JSON.stringify(set.breakpoints));
    await request("configurationDone");
    await stopped("entry");
    assert.equal(await evaluate("CS"), "$1000 (4096)", "the program is in RAM");
    assert.equal((await request("threads")).threads[0].name, "IBM PC 8088");

    const hardware = Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
    assert.deepEqual(Object.keys(hardware),
        ["model", "rom", "memory", "drive0", "drive1", "drive2", "video", "sound"]);
    assert.equal(hardware.model.name, "IBM PC");

    for (const screen of ["composite", "tv", "white", "color"]) {
        assert.equal((await request("retro/screen", { screen })).screen, screen);
    }

    // The keyboard is ready once the program has cleared it.
    await request("continue", { threadId: 1 });
    await stopped("breakpoint");

    // The A key, held down.
    await request("ibmpc/key", { code: 0x1E, pressed: true });
    await request("continue", { threadId: 1 });
    await stopped("breakpoint");
    assert.equal(await evaluate("AL"), "$1E (30)");
    await request("ibmpc/key", { releaseAll: true });

    const frame = await stoppedFrame();
    assert.equal(frame.machine, "ibmpc");
    assert.equal(frame.model, "IBM PC");

    await request("disconnect", {});
    console.log("IBM PC DAP integration passed.");
} finally {
    clearTimeout(timeout);
    close();
    rmSync(folder, { recursive: true, force: true });
}

if (failure()) throw failure();
