// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Commodore 64 DAP integration, on the ROM library's ROMs, which the SDK builds from its sources: boots BASIC 2 to
// READY. with 38911 bytes free on NTSC, shows the VIC-II's picture in colour and the VIC-II's, SID's and CIAs' registers in the Chips scope,
// stops in BASIC's source (the SDK's C64/Basic.asm and the shared modules) in its chip and in its part of the kernal's
// chip and in the kernal's source (C64/Kernal.asm), stops in BASIC through the basic: bank and BASIC's source only
// while BASIC is mapped and through the ram: bank only while RAM is, stops where the machine resets, warm starts with
// RUN/STOP and RESTORE, reads a joystick from the display's keys, and launches a .prg BASIC program and an assembly
// source that prints through the kernal, and an 8K cartridge that starts itself. Then PAL changes the VIC-II and the
// thread, and a 1541 on device 8 formats a blank disk, saves a program on it, saves the disk as a D64 image, lists it,
// and loads and runs the program.

import path, { resolve, join } from "node:path";
import { readFileSync, writeFileSync, existsSync, unlinkSync } from "node:fs";
import { tmpdir, homedir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const sdkRoms = join(root, "src", "Retrocore.Machines.Commodore", "Roms");
const coldStart = join(sdkRoms, "Basic", "Commodore.KernalStartup.asm");
const formatFac = join(root, "src", "Retrocore.Basic", "Roms", "Microsoft6502Basic", "MsBasic.OutputCore.asm");
// The computer's ROMs are the SDK's build, from the ROM library. The drive runs MAME's dumps when they are here.
const cache = process.env.RETROCORE_CACHE || join(homedir(), "Retrocore");
const dumpRoot = process.env.RETROCORE_C64_ROMS || join(cache, "c64-roms", "extract");

const { request, event, events, fail, close, failure } = startDap(root);
let last = "";
const timeout = setTimeout(() => fail(new Error(`C64 DAP integration timed out; the screen was:
${last}`)), Number(process.env.RETROCORE_DAP_TIMEOUT ?? 240000));

// The line after a routine's .proc: its first instruction.
function lineOf(file, label) {
    const lines = readFileSync(file, "utf8").split(/\r?\n/);
    const index = lines.findIndex(line => line === `${label}:` || line.trim() === `.proc ${label}`);
    assert.ok(index >= 0, `${label} is in ${file}`);
    return index + 2;
}

// Forgets queued events of a kind, so a wait sees only what happens next.
function drop(name) {
    for (let index = events.length - 1; index >= 0; index--) {
        if (events[index].event === name) events.splice(index, 1);
    }
}

const text = frame => frame.rows.map(row => row.trimEnd()).join("\n");
const joined = screen => screen.replace(/\n/g, "");

// Waits for a running frame whose screen satisfies a test.
async function screen(test, what) {
    drop("retro/frame");
    for (;;) {
        const frame = await event("retro/frame");
        last = `${text(frame)}\n(${frame.cycles} cycles)`;
        if (test(text(frame))) return frame;
        if (!frame.running) throw new Error(`Stopped before ${what}.`);
    }
}

async function stoppedFrame() {
    for (;;) {
        const frame = await event("retro/frame");
        if (!frame.running) return frame;
    }
}

async function type(line) {
    for (const character of line) await request("retro/key", { code: character === "\r" ? 13 : character.charCodeAt(0) });
}

// The last line with anything on it is a fresh READY.
const ready = screen => /READY\.\s*$/.test(screen);

// Types a command and waits for READY. after it.
async function command(line, what) {
    await type(`${line}\r`);
    await screen(screen => joined(screen).includes(line) && ready(screen.slice(screen.lastIndexOf(line.slice(-10)))), what);
}

// Waits for about as many emulated seconds, a million cycles each, to pass: a reset leaves the last READY. on the
// screen until the kernal clears it, and keys typed before then, while the kernal tests RAM for about two seconds, are
// lost.
async function settle(seconds = 1) {
    drop("retro/frame");
    const start = (await event("retro/frame")).cycles;
    while ((await event("retro/frame")).cycles < start + seconds * 1_000_000) { /* running */ }
}

async function launch(args, filters) {
    events.length = 0;
    await request("setExceptionBreakpoints", { filters: filters ?? [] });
    await request("launch", {
        machine: "c64", sdkRoms, controllers: false, stopOnEntry: false, speed: "max", ...args,
    });
    await request("configurationDone");
}

const rows = async () => Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
const pc = async () => parseInt((await request("evaluate", { expression: "PC" })).result.slice(1), 16);

// The variables of a scope or a variable, by name.
async function variables(reference) {
    const list = (await request("variables", { variablesReference: reference })).variables;
    return Object.fromEntries(list.map(item => [item.name, item]));
}

const prg = join(tmpdir(), `retrocore-c64-${process.pid}.prg`);
const disk = join(tmpdir(), `retrocore-c64-${process.pid}.d64`);
const cartridge = join(tmpdir(), `retrocore-c64-${process.pid}-counter.bin`);
const driveRoms = [join(dumpRoot, "c1541"), join(dumpRoot, "c64", "c1541")]
    .find(folder => existsSync(join(folder, "325302-01.uab4"))) ?? join(dumpRoot, "c1541");
const hello = join(tmpdir(), `retrocore-c64-${process.pid}.asm`);
try {
    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await assert.rejects(request("launch", { machine: "c64", video: "secam" }), /video must be ntsc or pal/);
    await assert.rejects(request("launch", { machine: "c64", sid: "6582" }), /sid must be 6581 or 8580/);
    await assert.rejects(request("launch", { machine: "c64", romDirectory: tmpdir() }), /901226-01\.u3 is missing/);

    // Boot: BASIC 2's banner, the free bytes and READY.
    await launch({});
    await screen(screen => screen.includes("**** COMMODORE 64 BASIC V2 ****") && screen.includes("38911 BASIC BYTES FREE") && ready(screen), "READY.");
    assert.equal((await request("threads")).threads[0].name, "C64 6510");
    assert.equal((await request("threads")).threads[1].name, "BASIC", "BASIC's thread from the SDK's C64/Basic.asm");
    const hardware = await rows();
    assert.deepEqual(Object.keys(hardware), [
        "video", "cpu", "rom", "memory", "sound", "cia", "joysticks", "cassette", "cartridge",
        "ramExpansion", "printer", "userPort", "serial8", "serial9", "serial10", "serial11"
    ]);
    assert.equal(hardware.serial8.value, "empty", "no drive unless the launch asks for one");
    assert.equal(hardware.video.value, "NTSC, the 6567R8");
    assert.ok(hardware.rom.value.startsWith("Kernal revision 3: 901226-01, 901227-03"), hardware.rom.value);
    console.log(`The 64 runs ${hardware.rom.value}.`);
    assert.equal(hardware.memory.value, "64 KB, with BASIC, I/O and the kernal mapped");

    // A stop shows the VIC-II's picture in colour, and the chips' registers.
    await request("pause", { threadId: 1 });
    await event("stopped");
    const paused = await stoppedFrame();
    assert.equal(paused.machine, "c64");
    assert.equal(paused.standard, "ntsc");
    assert.equal(paused.columns, 40);
    assert.equal(Buffer.from(paused.video.pixels, "base64").length, paused.video.width * paused.video.height * 4);
    assert.deepEqual(paused.screens, ["color", "tv", "white", "green", "amber"]);
    const pausedFrame = (await request("stackTrace", { threadId: 1 })).stackFrames[0];
    const frameId = pausedFrame.id;
    const scopes = Object.fromEntries((await request("scopes", { frameId })).scopes.map(scope => [scope.name, scope.variablesReference]));
    // Waiting at READY., the 6510 is in the kernal's own code, which debugs against the SDK's C64/Kernal.asm, and the
    // routine it waits in documents the frame.
    assert.ok(await pc() >= 0xE4B7, "paused in the kernal's own code");
    assert.match(pausedFrame.source?.path ?? "", /[\\/]C64[\\/]Kernal(\.\w+)?\.asm$/, "the kernal's source");
    const scopeNames = Object.keys(scopes);
    assert.deepEqual(scopeNames.slice(0, 3), ["Registers", "Zero page", "Chips"]);
    assert.equal(scopeNames.length, 4, `the kernal routine's documentation: ${JSON.stringify(scopeNames)}`);
    assert.match(scopeNames[3], /^\w+(::\w+)*(: |$)/, "a kernal routine's name, and its summary when it has one");
    const chips = await variables(scopes.Chips);
    assert.deepEqual(Object.keys(chips), ["VIC-II", "SID", "CIA 1", "CIA 2"]);
    assert.match(chips["VIC-II"].value, /^line \d+, cycle \d+; text; bank \$0000$/);
    const vic = await variables(chips["VIC-II"].variablesReference);
    assert.equal(vic["$D020 Border (EXTCOL)"].value, "14 (light blue)");
    const cia1 = await variables(chips["CIA 1"].variablesReference);
    assert.match(cia1["$DC04 Timer A (TIMALO, TIMAHI)"].value, /latch \$4295, running, continuous, counting cycles$/);
    assert.equal(cia1["$DC04 Timer A (TIMALO, TIMAHI)"].__vscodeVariableMenuContext, "memory", "a register opens in Retrocore Memory");
    const sid = await variables(chips.SID.variablesReference);
    assert.match(sid["$D400 Voice 1 (FRELO1-SUREL1)"].value, /^frequency \$[0-9A-F]{4} \([0-9.]+ Hz\), pulse /);
    assert.match(sid["$D418 Mode and volume (SIGVOL)"].value, /^\$[0-9A-F]{2}: .*, volume \d+$/);
    await request("continue", { threadId: 1 });

    // The jiffy interrupt's keyboard scan stops in the kernal's source.
    const scan = join(sdkRoms, "C64", "Kernal.Editor.asm");
    const setScan = await request("setBreakpoints", {
        source: { path: scan }, breakpoints: [{ line: lineOf(scan, "ScanKeyboard") }],
    });
    assert.equal(setScan.breakpoints[0].verified, true, JSON.stringify(setScan.breakpoints[0]));
    assert.equal((await event("stopped")).reason, "breakpoint");
    const scanFrame = (await request("stackTrace", { threadId: 1 })).stackFrames[0];
    assert.equal(scanFrame.source.path.toLowerCase(), scan.toLowerCase());
    await request("setBreakpoints", { source: { path: scan }, breakpoints: [] });
    await request("continue", { threadId: 1 });

    // A numeric PRINT stops in the shared Microsoft source, which the 64's BASIC builds at $BDDD in its own chip.
    const outputLine = lineOf(formatFac, "FormatFac");
    const setOutput = await request("setBreakpoints", {
        source: { path: formatFac }, breakpoints: [{ line: outputLine }],
    });
    assert.equal(setOutput.breakpoints[0].verified, true, JSON.stringify(setOutput.breakpoints[0]));
    await type("PRINT 42\r");
    assert.equal((await event("stopped")).reason, "breakpoint");
    const outputFrame = (await request("stackTrace", { threadId: 1 })).stackFrames[0];
    assert.equal(outputFrame.source.path.toLowerCase(), formatFac.toLowerCase());
    await request("setBreakpoints", { source: { path: formatFac }, breakpoints: [] });
    await request("continue", { threadId: 1 });
    await screen(screen => screen.includes(" 42") && ready(screen), "READY. after PRINT 42");

    // A breakpoint in BASIC's bank: NEWSTT, which fetches each statement, stops as a command runs.
    const newstt = await request("setFunctionBreakpoints", { breakpoints: [{ name: "basic:$A7AE" }] });
    assert.equal(newstt.breakpoints[0].verified, true, JSON.stringify(newstt.breakpoints[0]));
    await type("PRINT 6*7\r");
    assert.equal((await event("stopped")).reason, "function breakpoint");
    assert.equal(await pc(), 0xA7AE);
    await request("setFunctionBreakpoints", { breakpoints: [] });
    await request("continue", { threadId: 1 });
    await screen(screen => screen.includes(" 42") && ready(screen), "PRINT's answer");

    // BASIC copied into the RAM under it and RAM mapped in its place, as programs that change BASIC do: BASIC runs
    // from RAM, so neither the basic: breakpoint nor the one on BASIC's source stops, and the ram: one does.
    await command("FORI=40960TO49151:POKEI,PEEK(I):NEXT", "BASIC's copy into RAM");
    await command("POKE1,54", "RAM mapped over BASIC");
    assert.equal((await rows()).memory.value, "64 KB, with I/O and the kernal mapped");
    await request("setFunctionBreakpoints", { breakpoints: [{ name: "basic:$A7AE" }, { name: "ram:$A7AE" }] });
    await request("setBreakpoints", { source: { path: formatFac }, breakpoints: [{ line: outputLine }] });
    await type("PRINT 7*6\r");
    const inRam = await event("stopped");
    assert.equal(inRam.reason, "function breakpoint");
    assert.deepEqual(inRam.hitBreakpointIds.length, 1);
    const set = (await request("retro/breakpoints")).breakpoints;
    const hits = set.map(breakpoint => breakpoint.hits).sort();
    assert.deepEqual(hits, [0, 0, 1], `only the ram: breakpoint hits: ${JSON.stringify(set)}`);
    await request("setFunctionBreakpoints", { breakpoints: [] });
    await request("continue", { threadId: 1 });
    await screen(
        screen => {
            const after = screen.slice(screen.lastIndexOf("PRINT 7*6"));
            return after.includes(" 42") && ready(after);
        },
        "PRINT from RAM's BASIC");
    assert.deepEqual((await request("retro/breakpoints")).breakpoints.map(breakpoint => breakpoint.hits), [0],
        "BASIC's source does not stop in its copy in RAM");
    await request("setBreakpoints", { source: { path: formatFac }, breakpoints: [] });
    await command("POKE1,55", "BASIC mapped back");

    // BASIC's cold start, in its part of the kernal's chip, at $E394, stops in its source after a reset.
    const initLine = lineOf(coldStart, "ColdStart");
    const setInit = await request("setBreakpoints", { source: { path: coldStart }, breakpoints: [{ line: initLine }] });
    assert.equal(setInit.breakpoints[0].verified, true, JSON.stringify(setInit.breakpoints[0]));
    await request("retro/reset");
    assert.equal((await event("stopped")).reason, "breakpoint");
    const init = (await request("stackTrace", { threadId: 1 })).stackFrames[0];
    assert.equal(init.source.path.toLowerCase(), coldStart.toLowerCase());
    assert.equal(await pc(), 0xE394);
    await request("setBreakpoints", { source: { path: coldStart }, breakpoints: [] });
    await request("continue", { threadId: 1 });
    await settle(3);
    await screen(ready, "READY. after BASIC's cold start");

    // RESET stops at the kernal's reset handler, from its vector.
    await request("setExceptionBreakpoints", { filters: ["machineReset"] });
    await request("retro/reset");
    assert.equal((await event("stopped")).reason, "breakpoint");
    assert.equal(await pc(), 0xFCE2);
    await request("setExceptionBreakpoints", { filters: [] });
    await request("continue", { threadId: 1 });
    await settle(3);
    await screen(ready, "READY. after the reset");

    // RUN/STOP and RESTORE stop a running program and warm start to READY., keeping it.
    await type("10 GOTO 10\rRUN\r");
    await screen(screen => joined(screen).includes("RUN") && !ready(screen), "the loop running");
    await settle();
    assert.equal((await request("retro/key", { code: 257 })).delivered, 1);
    await screen(screen => ready(screen) && !joined(screen).includes("RUN"), "RUN/STOP and RESTORE's warm start");
    // The keys are down for a tenth of a second, longer than the warm start can take, and the next would be lost.
    await settle();
    await type("LIST\r");
    await screen(screen => screen.includes("10 GOTO 10") && ready(screen), "the program kept");
    await command("NEW", "NEW");

    // The display's keys hold port 2's fire button, which pulls CIA 1's PA4 low. Typing then would see the keys of
    // the keyboard's column 4 in every column, as on a 64, so the port is read while paused.
    await request("pause", { threadId: 1 });
    await event("stopped");
    const portA = async () => Buffer.from((await request("readMemory", { memoryReference: "0xDC00", count: 1 })).data, "base64")[0];
    const before = await portA();
    const stick = await request("retro/joystick", { port: 2, fire: true });
    assert.equal(stick.port2, "fire");
    assert.equal(await portA(), before & 0xEF, "fire pulls PA4 low");
    assert.equal((await request("retro/joystick", { port: 2 })).port2, "centred");
    assert.equal(await portA(), before);
    await request("continue", { threadId: 1 });

    // A .prg program at $0801 loads with BASIC's pointers set and runs.
    writeFileSync(prg, Buffer.from([
        0x01, 0x08, 0x11, 0x08, 0x0A, 0x00, 0x99, 0x20, 0x22, 0x43, 0x36, 0x34, 0x22, 0x3B, 0x36, 0xAC, 0x37, 0x00, 0x00, 0x00
    ]));
    await launch({ program: prg });
    await screen(screen => screen.includes("C64 42"), "the .prg program's output");

    // A launched source, at $C000 by default, prints through the kernal's character output, then waits.
    writeFileSync(hello, [
        ".cpu Mos6502",
        "CHROUT = $FFD2",
        "        ldx #0",
        "Next:   lda Message,x",
        "        beq Done",
        "        jsr CHROUT",
        "        inx",
        "        bne Next",
        "Done:   jmp Done",
        "Message: .byte \"HELLO\", 0",
        ""
    ].join("\n"));
    events.length = 0;
    await request("launch", { machine: "c64", controllers: false, source: hello, stopOnEntry: true, speed: "max" });
    await request("setExceptionBreakpoints", { filters: [] });
    await request("configurationDone");
    assert.equal((await event("stopped")).reason, "entry");
    assert.equal((await request("evaluate", { expression: "PC" })).result, "$C000 (49152)");
    await request("continue", { threadId: 1 });
    await screen(screen => screen.includes("HELLO"), "the program's output");

    // A cartridge that signs itself starts at power-on: 8K at $8000 that counts the border colour in a loop. Freeze
    // presses nothing without a freezer.
    {
        const rom = Buffer.alloc(0x2000);
        Buffer.from([0x09, 0x80, 0x09, 0x80, 0xC3, 0xC2, 0xCD, 0x38, 0x30, 0xEE, 0x20, 0xD0, 0x4C, 0x09, 0x80]).copy(rom);
        writeFileSync(cartridge, rom);
        await launch({ cartridge });
        await settle(1);
        const units = await rows();
        assert.equal(units.cartridge.value, path.basename(cartridge));
        assert.equal(units.cassette.devices[0], "cassette");
        await request("pause", { threadId: 1 });
        await event("stopped");
        const counter = await pc();
        assert.ok(counter >= 0x8009 && counter <= 0x800E, `the cartridge's loop, not ${counter.toString(16)}`);
        assert.equal((await request("retro/key", { code: 259 })).delivered, 0, "no freezer, no Freeze");
        await request("continue", { threadId: 1 });
    }

    // PAL: the 6569, its thread, and the same BASIC.
    await launch({ video: "pal" });
    const pal = await screen(screen => screen.includes("38911 BASIC BYTES FREE") && ready(screen), "PAL's READY.");
    assert.equal((await request("threads")).threads[0].name, "C64 (PAL) 6510");
    assert.equal((await rows()).video.value, "PAL, the 6569");
    assert.equal(pal.screen, "composite");
    assert.deepEqual(pal.screens, ["composite", "color", "tv", "white", "green", "amber"]);

    // A 1541 on device 8: a blank disk formatted, a program saved on it, the disk saved as a D64 image and listed. The
    // drive runs MAME's c1541 set when it is there, else the SDK's build of its DOS.
    {
        const dumps = ["325302-01.uab4", "901229-06 aa.uab5"].every(chip => existsSync(join(driveRoms, chip)));
        console.log(dumps
            ? "The 1541 runs MAME's c1541 set."
            : `No c1541 set in ${driveRoms}: the 1541 runs the SDK's build of its DOS.`);
        const drives = dumps ? { driveRomDirectory: driveRoms } : {};
        writeFileSync(disk, Buffer.alloc(174848));
        await launch({ ...drives, disks: [disk] });
        await screen(ready, "READY. with a 1541");
        const units = await rows();
        assert.equal(units.serial8.value, "1541 disk drive");
        assert.deepEqual(units.serial8.devices, ["disk8"]);
        assert.deepEqual(units.serial9.actions, ["addCard"]);
        await command("OPEN15,8,15,\"N:RETROCORE,RC\":CLOSE15", "the format's command");
        await type("10 PRINT \"DISK\";6*7\r");
        await command("SAVE \"PROG\",8", "the save to disk");
        const driveState = (await request("retro/devices")).devices.find(device => device.id === "disk8");
        assert.equal(driveState.media.changed, true, "the formatted disk is changed");
        const written = await request("retro/device", { id: "disk8", action: "save" });
        assert.equal(written.outcome, "saved", JSON.stringify(written));
        const d64 = readFileSync(disk);
        assert.equal(d64.length, 174848);
        assert.equal(d64.subarray(0x165A2, 0x165A4).toString(), "RC", "the disk ID is in the BAM");
        await command("NEW", "NEW");
        await command("LOAD \"$\",8", "the directory's load");
        await type("LIST\r");
        await screen(
            screen => joined(screen).includes("\"PROG\"") && joined(screen).includes("BLOCKS FREE"),
            "the directory");

        await command("LOAD \"PROG\",8", "the program's load");
        await type("RUN\r");
        await screen(screen => joined(screen).includes("DISK 42") && ready(screen), "the program from the disk");

        // A second drive connects as device 9 and leaves again; the 64 takes no 1540.
        await request("retro/hardware", { id: "serial9", action: "add1541" });
        assert.ok((await request("retro/devices")).devices.some(device => device.id === "disk9"));
        await request("retro/hardware", { id: "serial9", action: "removeCard" });
        assert.ok(!(await request("retro/devices")).devices.some(device => device.id === "disk9"));
        await assert.rejects(
            request("retro/hardware", { id: "serial9", action: "add1540" }),
            /does not support add1540/);

        await assert.rejects(
            request("launch", { machine: "c64", controllers: false, ...drives, diskUnits: [12] }),
            /diskUnits holds different device numbers, 8 to 11/);
        await assert.rejects(
            request("launch", { machine: "c64", controllers: false, ...drives, diskModel: "1540" }),
            /diskModel is 1541 or 1581 on the 64/);
    }

    await request("disconnect", {});
    console.log("C64 DAP integration passed.");
} finally {
    clearTimeout(timeout);
    close();
    for (const file of [prg, hello, disk, cartridge]) if (existsSync(file)) unlinkSync(file);
}

if (failure()) throw failure();
