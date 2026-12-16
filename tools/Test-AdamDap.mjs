// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Coleco Adam DAP integration: a launched source loads into RAM at $8000, where the session starts it; the hardware
// rows name the machine; a breakpoint stops it; a typed key and a key that types nothing (128 plus its place in the
// matrix) are taken; and the stopped frame is the Adam's. Coleco's ROMs are not needed: the launch takes synthetic
// ones by MAME's names, which never run before the entry stop.

import { resolve, join } from "node:path";
import { writeFileSync, mkdtempSync, mkdirSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const { request, event, fail, close, failure } = startDap(root);
const timeout = setTimeout(() => fail(new Error("Adam DAP integration timed out.")),
    Number(process.env.RETROCORE_DAP_TIMEOUT ?? 240000));

const source = [
    ".cpu Z80",
    "        LD A,$41",
    "        LD [$9000],A",
    "Stored: NOP",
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

const folder = mkdtempSync(join(tmpdir(), "retrocore-adam-"));
try {
    // Synthetic dumps: SmartWriter spins at $0000 and the 6801s' reset vectors point at a spin.
    const adam = join(folder, "adam");
    const keyboard = join(folder, "adam_kb");
    mkdirSync(adam);
    mkdirSync(keyboard);
    const smartWriter = Buffer.alloc(8192);
    smartWriter.set([0x18, 0xFE]);
    const microcontroller = Buffer.alloc(2048);
    microcontroller.set([0x20, 0xFE]);
    microcontroller.set([0xF8, 0x00], 2046);
    writeFileSync(join(adam, "os7.u2"), Buffer.alloc(8192));
    writeFileSync(join(adam, "alf @1 rev 57 e3d5.u8"), smartWriter);
    writeFileSync(join(adam, "alf @2 rev 57 ae6a.u20"), Buffer.alloc(8192));
    writeFileSync(join(adam, "alf @3 rev 57 8534.u21"), Buffer.alloc(8192));
    writeFileSync(join(adam, "eos 6 rev 57 08dd.u22"), Buffer.alloc(16384));
    writeFileSync(join(adam, "master rev a 174b.u6"), microcontroller);
    writeFileSync(join(keyboard, "keyboard.u2"), microcontroller);
    mkdirSync(join(folder, "adam_ddp"));
    writeFileSync(join(folder, "adam_ddp", "tape rev a 8865.u24"), microcontroller);
    const program = join(folder, "program.asm");
    writeFileSync(program, [...source, ""].join("\n"));

    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", {
        machine: "adam", romDirectory: folder, source: program, stopOnEntry: true, speed: "max", sound: "off",
        controllers: false
    });
    await request("setExceptionBreakpoints", { filters: [] });
    const set = await request("setBreakpoints", { source: { path: program }, breakpoints: [{ line: line("Stored:") }] });
    assert.ok(set.breakpoints.every(breakpoint => breakpoint.verified), JSON.stringify(set.breakpoints));
    await request("configurationDone");
    await stopped("entry");
    assert.equal(await evaluate("PC"), "$8000 (32768)", "the program is in RAM at $8000");
    assert.equal((await request("threads")).threads[0].name, "Adam Z80");

    const hardware = Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
    assert.deepEqual(Object.keys(hardware), ["model", "rom", "memory", "network", "cartridge", "video", "sound", "joysticks"]);
    assert.equal(hardware.model.name, "Adam");
    assert.equal(hardware.video.value, "TMS9928A");
    assert.equal(hardware.cartridge.value, "none");
    assert.equal(hardware.memory.value, "64 KB of RAM, 64 KB in the memory expander, 16 KB of video RAM", "the expander is in by default");

    await request("continue", { threadId: 1 });
    await stopped("breakpoint");
    assert.equal(await evaluate("A"), "$41 (65)");

    // A letter and smart key I go to the keyboard.
    await request("retro/key", { code: "a".charCodeAt(0) });
    await request("retro/key", { code: 0x81 });

    const frame = await stoppedFrame();
    assert.equal(frame.machine, "adam");
    assert.equal(frame.model, "Adam");

    await request("disconnect", {});
    console.log("Adam DAP integration passed.");
} finally {
    clearTimeout(timeout);
    close();
    rmSync(folder, { recursive: true, force: true });
}

if (failure()) throw failure();
