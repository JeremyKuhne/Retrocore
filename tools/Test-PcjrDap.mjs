// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// PCjr DAP integration: an 8086 source goes in RAM at $10000 after the BIOS has run, and the session starts it there;
// the hardware rows name the machine; the launch's cartridge reads at E0000h, and one put in while the program is
// stopped resets the machine; a joystick held through retro/joystick reads at port 201h; a key held through ibmpc/key
// sets the keyboard's latch at port 62h; and the stopped frame is the PCjr's. IBM's ROMs are not needed: the launch
// takes synthetic ones, whose BIOS only loops.

import { resolve, join } from "node:path";
import { writeFileSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const { request, event, fail, close, failure } = startDap(root);
const timeout = setTimeout(() => fail(new Error("PCjr DAP integration timed out.")),
    Number(process.env.RETROCORE_DAP_TIMEOUT ?? 240000));

const source = [
    ".cpu I8086",
    "        MOV AX,$E000",
    "        MOV DS,AX",
    "        MOV AL,[$0003]       ; a byte of the cartridge",
    "Cart:   NOP",
    "        MOV DX,$0201",
    "        IN AL,DX",
    "Stick:  NOP",
    "        IN AL,$A0           ; clears the keyboard's latch",
    "Poll:   IN AL,$62",
    "        TEST AL,1           ; the latch, which a key's first bit sets",
    "        JZ Poll",
    "Key:    NOP",
    "Done:   JMPS Done"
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

const folder = mkdtempSync(join(tmpdir(), "retrocore-pcjr-"));
try {
    // JMP FAR F000:0000 at the reset's entry, and there a jump to itself.
    const bios = Buffer.alloc(65536, 0x90);
    bios.set([0xEB, 0xFE]);
    bios.set([0xEA, 0x00, 0x00, 0x00, 0xF0], 0xFFF0);
    writeFileSync(join(folder, "bios.rom"), bios);
    writeFileSync(join(folder, "cga.chr"), Buffer.alloc(2048));
    const cartridge = join(folder, "game.rom");
    const image = Buffer.alloc(8192);
    image.set([0x55, 0xAA, 0x10, 0x5A]);
    writeFileSync(cartridge, image);
    const program = join(folder, "game.asm");
    writeFileSync(program, [...source, ""].join("\n"));

    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", {
        machine: "pcjr", romDirectory: folder, source: program, stopOnEntry: true, speed: "max",
        bootSeconds: 0.1, cartridge, sound: "off", controllers: false
    });
    await request("setExceptionBreakpoints", { filters: [] });
    const set = await request("setBreakpoints", {
        source: { path: program },
        breakpoints: [{ line: line("Cart:") }, { line: line("Stick:") }, { line: line("Key:") }]
    });
    assert.ok(set.breakpoints.every(breakpoint => breakpoint.verified), JSON.stringify(set.breakpoints));
    await request("configurationDone");
    await stopped("entry");
    assert.equal(await evaluate("CS"), "$1000 (4096)", "the program is in RAM");
    assert.equal((await request("threads")).threads[0].name, "IBM PCjr 8088");

    const hardware = Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
    assert.deepEqual(Object.keys(hardware),
        ["model", "rom", "memory", "drive0", "cartridge", "cartridge2", "cassette", "printer", "serial", "video", "sound",
            "joysticks"]);
    assert.equal(hardware.model.name, "IBM PCjr");
    assert.equal(hardware.cartridge.value, "game.rom ($E0000)");
    assert.equal(hardware.cartridge2.value, "none");

    await request("continue", { threadId: 1 });
    await stopped("breakpoint");
    assert.equal(await evaluate("AL"), "$5A (90)", "the program reads the cartridge");

    // The first joystick's button, then the stop after the program reads it.
    await request("retro/joystick", { port: 1, fire: true });
    await request("continue", { threadId: 1 });
    await stopped("breakpoint");
    const buttons = Number.parseInt((await evaluate("AL")).slice(1), 16) >> 4;
    assert.equal(buttons, 0xE, "the first button is bit 4, active low");
    await request("retro/joystick", { port: 1 });

    // The A key, held down.
    await request("ibmpc/key", { code: 0x1E, pressed: true });
    await request("continue", { threadId: 1 });
    await stopped("breakpoint");
    await request("ibmpc/key", { releaseAll: true });

    const frame = await stoppedFrame();
    assert.equal(frame.machine, "pcjr");
    assert.equal(frame.model, "IBM PCjr");

    // A cartridge put in the other slot resets the machine, and the stop's registers go with it.
    assert.equal(await evaluate("CS"), "$1000 (4096)");
    await request("retro/device", { id: "cartridge2", action: "insert", path: cartridge });
    const changed = Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
    assert.equal(changed.cartridge2.value, "game.rom ($D0000)");
    assert.equal(await evaluate("CS"), "$FFFF (65535)");

    await request("disconnect", {});
    console.log("PCjr DAP integration passed.");
} finally {
    clearTimeout(timeout);
    close();
    rmSync(folder, { recursive: true, force: true });
}

if (failure()) throw failure();
