// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Tandy 1000 DAP integration: an 8086 source goes in RAM at $10000 after the BIOS has run, and the session starts it
// there; the hardware rows name the machine; a joystick held through retro/joystick reads at port 201h; a key held
// through tandy1000/key sends its scan code to port 60h; and the stopped frame is the Tandy's. Tandy's ROMs are not
// needed: the launch takes synthetic ones, whose BIOS only loops.

import { resolve, join } from "node:path";
import { writeFileSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const { request, event, fail, close, failure } = startDap(root);
const timeout = setTimeout(() => fail(new Error("Tandy 1000 DAP integration timed out.")),
    Number(process.env.RETROCORE_DAP_TIMEOUT ?? 240000));

const source = [
    ".cpu I8086",
    "        CALL Clear",
    "        MOV DI,$2000         ; one instruction of a third of a million clocks",
    "        MOV CX,$8000",
    "        REP",
    "        STOSB",
    "        MUL AX",
    "        MOV DX,$0201",
    "        IN AL,DX",
    "Stick:  NOP",
    "Poll:   IN AL,$60",
    "        CMP AL,$1E          ; the make code of A",
    "        JNZ Poll",
    "Key:    NOP",
    "Done:   JMPS Done",
    "Clear:  MOV AL,$80          ; port 61h's bit 7 clears the keyboard and holds it off",
    "        OUT $61,AL",
    "        MOV AL,0",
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

const folder = mkdtempSync(join(tmpdir(), "retrocore-tandy1000-"));
try {
    // JMP FAR F000:0000 at the reset's entry, and there a jump to itself.
    const bios = Buffer.alloc(32768, 0x90);
    bios.set([0xEB, 0xFE]);
    bios.set([0xEA, 0x00, 0x00, 0x00, 0xF0], 0x7FF0);
    writeFileSync(join(folder, "8040328.u41"), bios);
    writeFileSync(join(folder, "bigblue.chr"), Buffer.alloc(16384));
    const program = join(folder, "game.asm");
    writeFileSync(program, [...source, ""].join("\n"));

    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", {
        machine: "tandy1000", model: "1000sx", romDirectory: folder, source: program, stopOnEntry: true, speed: "max",
        bootSeconds: 0.1, floppyDrives: "360,720", sound: "off", soundCard: "adlib", midiCard: "mpu401", controllers: false
    });
    await request("setExceptionBreakpoints", { filters: [] });
    const set = await request("setBreakpoints", {
        source: { path: program },
        breakpoints: [{ line: line("Stick:") }, { line: line("Key:") }]
    });
    assert.ok(set.breakpoints.every(breakpoint => breakpoint.verified), JSON.stringify(set.breakpoints));
    await request("configurationDone");
    await stopped("entry");
    assert.equal(await evaluate("CS"), "$1000 (4096)", "the program is in RAM");
    assert.equal((await request("threads")).threads[0].name, "Tandy 1000 8088");

    const hardware = Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
    assert.deepEqual(Object.keys(hardware),
        ["model", "rom", "memory", "drive0", "drive1", "printer", "serial", "video", "sound", "soundCard", "midiCard", "joysticks"]);
    assert.equal(hardware.model.name, "Tandy 1000 SX");

    // The first joystick's button, then the stop after the program reads it.
    await request("retro/joystick", { port: 1, fire: true });
    await request("continue", { threadId: 1 });
    await stopped("breakpoint");
    const buttons = Number.parseInt((await evaluate("AL")).slice(1), 16) >> 4;
    assert.equal(buttons, 0xE, "the first button is bit 4, active low");
    await request("retro/joystick", { port: 1 });

    // The A key, held down.
    await request("tandy1000/key", { code: 0x1E, pressed: true });
    await request("continue", { threadId: 1 });
    await stopped("breakpoint");
    assert.equal(await evaluate("AL"), "$1E (30)");
    await request("tandy1000/key", { releaseAll: true });

    const frame = await stoppedFrame();
    assert.equal(frame.machine, "tandy1000");
    assert.equal(frame.model, "Tandy 1000 SX");

    await request("disconnect", {});
    console.log("Tandy 1000 DAP integration passed.");
} finally {
    clearTimeout(timeout);
    close();
    rmSync(folder, { recursive: true, force: true });
}

if (failure()) throw failure();
