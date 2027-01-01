// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// IBM PC, PC XT and PC AT DAP integration: an 8086 source goes in RAM at $10000 after the BIOS has run, and the session
// starts it there; the hardware rows name the machine; a key held through ibmpc/key sends its scan code to port 60h;
// the CGA's screens can be chosen; and the stopped frame is the PC's. IBM's ROMs are not needed: the launch takes
// synthetic ones, whose BIOS only loops. The XT has hard disks and no cassette. The AT runs 80286 source, with its own hardware rows and a fixed disk that
// is connected and taken away.

import { resolve, join } from "node:path";
import { writeFileSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");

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

const atSource = [
    ".cpu I80286",
    "        PUSH $1234           ; the 80286's own",
    "        POP BX",
    "        MOV AX,$0102",
    "        SHL AX,4",
    "Ready:  NOP",
    "Done:   JMPS Done"
];

const atLine = label => atSource.findIndex(text => text.startsWith(label)) + 1;

const folder = mkdtempSync(join(tmpdir(), "retrocore-ibmpc-"));
try {
    // JMP FAR F000:E000 at the reset's entry, and there a jump to itself.
    const bios = Buffer.alloc(8192, 0x90);
    bios.set([0xEB, 0xFE]);
    bios.set([0xEA, 0x00, 0xE0, 0x00, 0xF0], 0x1FF0);
    writeFileSync(join(folder, "1501476.u33"), bios);
    writeFileSync(join(folder, "5788005.u33"), Buffer.alloc(8192));

    // The XT's, at the end of the second of two ROMs.
    const high = Buffer.alloc(32768, 0x90);
    bios.copy(high, 0x6000);
    writeFileSync(join(folder, "5000027.u19"), Buffer.alloc(32768));
    writeFileSync(join(folder, "1501512.u18"), high);

    // The AT's BIOS, whose even and odd bytes are in two ROMs.
    const at = Buffer.alloc(65536, 0x90);
    bios.copy(at, 0xE000);
    writeFileSync(join(folder, "6480090.u27"), at.filter((_, index) => index % 2 === 0));
    writeFileSync(join(folder, "6480091.u47"), at.filter((_, index) => index % 2 === 1));
    writeFileSync(join(folder, "ibm-vga.bin"), Buffer.alloc(0x8000));
    await session("IBM PC", testPc);
    await session("IBM PC with VGA", testVga);
    await session("IBM PC XT", testXt);
    await session("IBM PC XT with a hard disk", testXtHardDisk);
    await session("IBM PC AT", testAt);
    await session("IBM PC AT with 8086 source", testAtWith8086Source);
} finally {
    rmSync(folder, { recursive: true, force: true });
}

// Runs a test with a debug host of its own.
async function session(name, test) {
    const client = startDap(root);
    const timeout = setTimeout(() => client.fail(new Error(`${name} DAP integration timed out.`)),
        Number(process.env.RETROCORE_DAP_TIMEOUT ?? 240000));
    try {
        await test(client);
        await client.request("disconnect", {});
        console.log(`${name} DAP integration passed.`);
    } finally {
        clearTimeout(timeout);
        client.close();
    }

    if (client.failure()) throw client.failure();
}

async function stopped({ event }, reason) {
    const stop = await event("stopped");
    assert.equal(stop.reason, reason, JSON.stringify(stop));
    return stop;
}

// Waits for a stopped frame; running frames sent before the stop can still be queued ahead of it.
async function stoppedFrame({ event }) {
    for (;;) {
        const frame = await event("retro/frame");
        if (!frame.running) return frame;
    }
}

async function evaluate({ request }, expression) {
    return (await request("evaluate", { expression })).result;
}

async function hardwareRows({ request }) {
    return Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
}

async function testPc(client) {
    const { request } = client;
    const program = join(folder, "game.asm");
    writeFileSync(program, [...source, ""].join("\n"));

    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", {
        machine: "ibmpc", romDirectory: folder, source: program, stopOnEntry: true, speed: "max",
        bootSeconds: 0.1, floppyDrives: "360,360,360", sound: "off", soundCard: "adlib", midiCard: "mpu401"
    });
    await request("setExceptionBreakpoints", { filters: [] });
    const set = await request("setBreakpoints", {
        source: { path: program },
        breakpoints: [{ line: line("Ready:") }, { line: line("Key:") }]
    });
    assert.ok(set.breakpoints.every(breakpoint => breakpoint.verified), JSON.stringify(set.breakpoints));
    await request("configurationDone");
    await stopped(client, "entry");
    assert.equal(await evaluate(client, "CS"), "$1000 (4096)", "the program is in RAM");
    assert.equal((await request("threads")).threads[0].name, "IBM PC 8088");

    const hardware = await hardwareRows(client);
    assert.deepEqual(Object.keys(hardware),
        ["model", "rom", "memory", "drive0", "drive1", "drive2", "cassette", "printer", "serial", "video", "sound", "soundCard", "midiCard", "joysticks"]);
    assert.equal(hardware.model.name, "IBM PC");
    assert.equal(hardware.soundCard.value, "Ad Lib, 0 of 9 voices playing");

    for (const screen of ["composite", "tv", "white", "color"]) {
        assert.equal((await request("retro/screen", { screen })).screen, screen);
    }

    // The keyboard is ready once the program has cleared it.
    await request("continue", { threadId: 1 });
    await stopped(client, "breakpoint");

    // The A key, held down.
    await request("ibmpc/key", { code: 0x1E, pressed: true });
    await request("continue", { threadId: 1 });
    await stopped(client, "breakpoint");
    assert.equal(await evaluate(client, "AL"), "$1E (30)");
    await request("ibmpc/key", { releaseAll: true });

    const frame = await stoppedFrame(client);
    assert.equal(frame.machine, "ibmpc");
    assert.equal(frame.model, "IBM PC");
}

// A VGA is a row of the hardware, with its own monitor and a frame that isn't the CGA's size.
async function testVga(client) {
    const { request } = client;
    const program = join(folder, "vga.asm");
    writeFileSync(program, [".cpu I8086", "Start:  NOP", "        JMPS Start", ""].join("\n"));
    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", {
        machine: "ibmpc", romDirectory: folder, source: program, stopOnEntry: true, bootSeconds: 0.1,
        displayAdapter: "vga", vgaMonitor: "monochrome", sound: "off"
    });
    await request("setExceptionBreakpoints", { filters: [] });
    await request("configurationDone");
    await stopped(client, "entry");
    const { video } = await hardwareRows(client);
    assert.equal(video.value, "Video Graphics Array, 256 KB, monochrome display");
    for (const screen of ["green", "amber", "white"]) {
        assert.equal((await request("retro/screen", { screen })).screen, screen);
    }

    const frame = await stoppedFrame(client);
    assert.equal(frame.model, "IBM PC with VGA");
    assert.equal(Buffer.from(frame.video.pixels, "base64").length, frame.video.width * frame.video.height * 4);
}

async function testXt(client) {
    const { request } = client;
    const program = join(folder, "xt.asm");
    writeFileSync(program, [...source, ""].join("\n"));
    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", {
        machine: "ibmpc", model: "5160", romDirectory: folder, source: program, stopOnEntry: true, speed: "max",
        bootSeconds: 0.1, sound: "off"
    });
    await request("setExceptionBreakpoints", { filters: [] });
    await request("configurationDone");
    await stopped(client, "entry");
    assert.equal(await evaluate(client, "CS"), "$1000 (4096)", "the program is in RAM");
    assert.equal((await request("threads")).threads[0].name, "IBM PC XT 8088");
    const hardware = await hardwareRows(client);
    assert.deepEqual(Object.keys(hardware),
        ["model", "rom", "memory", "drive0", "drive1", "printer", "serial", "video", "sound", "joysticks"]);
    assert.equal(hardware.model.name, "IBM PC XT");
    const frame = await stoppedFrame(client);
    assert.equal(frame.machine, "ibmpc");
    assert.equal(frame.model, "IBM PC XT");
}

// The SDK's ROMs, those of 1986, with a hard disk, which brings the adapter.
async function testXtHardDisk(client) {
    const { request } = client;
    const disk = join(folder, "xt.img");
    const program = join(folder, "xtdisk.asm");
    writeFileSync(disk, Buffer.alloc(306 * 4 * 17 * 512));
    writeFileSync(program, [".cpu I8086", "Start:  NOP", "        JMPS Start", ""].join("\n"));
    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", {
        machine: "ibmpc", model: "5160", biosYear: 1986, roms: "sdk", source: program, stopOnEntry: true, speed: "max",
        hardDisks: [disk], floppyDrives: "360,720", sound: "off"
    });
    await request("setExceptionBreakpoints", { filters: [] });
    await request("configurationDone");
    await stopped(client, "entry");
    assert.equal(await evaluate(client, "CS"), "$1000 (4096)");
    const hardware = await hardwareRows(client);
    assert.match(hardware.rom.value, /^BIOS 05\/09\/86/);
    assert.equal(hardware.hardDisk0.value, "xt.img");
    assert.equal(hardware.hardDisk1.value, "none");
    await request("retro/media", { action: "eject", device: "hardDisk", drive: 0 });
    assert.equal((await hardwareRows(client)).hardDisk0.value, "none");
}

async function testAt(client) {
    const { request } = client;
    const program = join(folder, "at.asm");
    writeFileSync(program, [...atSource, ""].join("\n"));
    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", {
        machine: "ibmpc", model: "5170", romDirectory: folder, source: program, stopOnEntry: true, speed: "max",
        bootSeconds: 0.1, extendedKilobytes: 512, sound: "off"
    });
    await request("setExceptionBreakpoints", { filters: [] });
    const set = await request("setBreakpoints", {
        source: { path: program },
        breakpoints: [{ line: atLine("Ready:") }]
    });
    assert.ok(set.breakpoints.every(breakpoint => breakpoint.verified), JSON.stringify(set.breakpoints));
    await request("configurationDone");
    await stopped(client, "entry");
    assert.equal(await evaluate(client, "CS"), "$1000 (4096)", "the program is in RAM");
    assert.equal((await request("threads")).threads[0].name, "IBM PC AT 80286");
    await request("next", { threadId: 1 });
    await stopped(client, "step");
    await request("continue", { threadId: 1 });
    await stopped(client, "breakpoint");
    assert.equal(await evaluate(client, "BX"), "$1234 (4660)");
    assert.equal(await evaluate(client, "AX"), "$1020 (4128)");

    let hardware = await hardwareRows(client);
    assert.deepEqual(Object.keys(hardware),
        ["model", "rom", "memory", "drive0", "drive1", "hardDisk0", "hardDisk1", "printer", "serial", "video", "sound", "joysticks"]);
    assert.equal(hardware.model.name, "IBM PC AT");

    // A drive of the BIOS's type 1.
    const disk = join(folder, "c.img");
    writeFileSync(disk, Buffer.alloc(306 * 4 * 17 * 512));
    await request("retro/media", { action: "insert", device: "hardDisk", drive: 0, path: disk });
    hardware = await hardwareRows(client);
    assert.equal(hardware.hardDisk0.value, "c.img");
    await request("retro/media", { action: "eject", device: "hardDisk", drive: 0 });
    assert.equal((await hardwareRows(client)).hardDisk0.value, "none");

    const frame = await stoppedFrame(client);
    assert.equal(frame.machine, "ibmpc");
    assert.equal(frame.model, "IBM PC AT");
}

// Source for the 8086 runs on the AT too.
async function testAtWith8086Source(client) {
    const { request } = client;
    const program = join(folder, "at86.asm");
    writeFileSync(program, [".cpu I8086", "Start:  NOP", "        JMPS Start", ""].join("\n"));
    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", {
        machine: "ibmpc", model: "5170", romDirectory: folder, source: program, stopOnEntry: true, bootSeconds: 0.1,
        sound: "off"
    });
    await request("setExceptionBreakpoints", { filters: [] });
    await request("configurationDone");
    await stopped(client, "entry");
    assert.equal(await evaluate(client, "CS"), "$1000 (4096)");
}
