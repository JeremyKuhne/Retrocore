// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Apple III DAP integration: stops at a breakpoint in the SDK's boot ROM source at power-on, runs the diagnostics to
// RETRY, lists the hardware, drives and memory banks, reads memory through a bank and an X-byte, stops at the video
// beam's positions, on the Apple III Plus too, stops, disassembles and follows calls across switchable banks, and boots SOS 1.3's System
// Utilities to their menu when the disk is present, stopping at an sos function breakpoint's call, tracing another's,
// and stopping at a BRK that is no SOS call. With Business BASIC 1.23's disk, it stops in the interpreter's source as
// HELLO runs.
// The ROM is the host's choice: MAME's apple3 set from RETROCORE_APPLE3_ROMS or the cache's apple3-roms/mame/apple3,
// or the SDK's build of the same chip from BootRom.asm.

import { resolve, join } from "node:path";
import { readFileSync, existsSync, writeFileSync, unlinkSync } from "node:fs";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const sdkRoms = join(root, "src", "Retrocore.Machines.Apple3", "Roms");
const bootRom = join(sdkRoms, "BootRom.asm");
const utilities = process.env.RETROCORE_APPLE3_UTILITIES
    ?? join(process.env.RETROCORE_CACHE ?? join(process.env.USERPROFILE ?? "", "Retrocore"), "apple3-disks", "Apple3SOS1.3SysUtils.dsk");
const businessBasic = process.env.RETROCORE_APPLE3_BUSINESS_BASIC
    ?? join(process.env.RETROCORE_CACHE ?? join(process.env.USERPROFILE ?? "", "Retrocore"), "apple3-disks", "Apple3BusBasic1.23.dsk");

const { request, event, events, fail, close, failure } = startDap(root);
let last = "";
const timeout = setTimeout(() => fail(new Error(`Apple III DAP integration timed out; the screen was:
${last}`)), Number(process.env.RETROCORE_DAP_TIMEOUT ?? 240000));

// The line after a label or a .proc: its first instruction.
function lineOf(label, file = bootRom) {
    const lines = readFileSync(file, "utf8").split(/\r?\n/);
    const index = lines.findIndex(line => line === `${label}:` || line === `.proc ${label}`);
    assert.ok(index >= 0, `${label} is in ${file}`);
    let next = index + 1;
    while (/^\s*(;.*)?$/.test(lines[next])) next++;
    return next + 1;
}

// Waits for a running frame whose screen satisfies a test.
async function screen(test, what) {
    for (let index = events.length - 1; index >= 0; index--) {
        if (events[index].event === "retro/frame") events.splice(index, 1);
    }

    for (;;) {
        const frame = await event("retro/frame");
        last = `${frame.rows.join("\n")}\n(${frame.cycles} cycles)`;
        if (test(frame.rows.join("\n"))) return frame;
        if (!frame.running) throw new Error(`Stopped before ${what}.`);
    }
}

function phase(text) { if (process.env.RETROCORE_DAP_VERBOSE === "1") console.log(`${new Date().toISOString()} ${text}`); }

try {
    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });

    // Power-on: a breakpoint on the reset vector's target, in the SDK's source, stops before it runs.
    events.length = 0;
    await request("setExceptionBreakpoints", { filters: [] });
    phase("launching");
    await request("launch", { machine: "apple3", sdkRoms, stopOnEntry: false, speed: "max", checkContracts: "log" });
    phase("launched");
    const set = await request("setBreakpoints", { source: { path: bootRom }, breakpoints: [{ line: lineOf("DIAGN") }] });
    assert.equal(set.breakpoints[0].verified, true, "the boot ROM's source maps where the ROM is");
    await request("configurationDone");
    phase("configured");
    const stopped = await event("stopped");
    phase(`stopped: ${JSON.stringify(stopped)}`);
    assert.equal(stopped.reason, "breakpoint");
    const frame = (await request("stackTrace", { threadId: 1 })).stackFrames[0];
    assert.equal(frame.source.path.toLowerCase(), bootRom.toLowerCase());
    assert.equal((await request("evaluate", { expression: "PC" })).result, "$F4EE (62702)");
    assert.equal((await request("threads")).threads[0].name, "Apple III 6502");

    // The diagnostics run to RETRY: there is no disk.
    await request("setBreakpoints", { source: { path: bootRom }, breakpoints: [] });
    await request("continue", { threadId: 1 });
    await screen(text => text.startsWith("RETRY"), "RETRY");

    // The boot ROM's routines keep what their ;; Keeps: comments promise, through the diagnostics' output.
    const broken = events.filter(message => message.event === "output" && /returned with/.test(message.body.output));
    assert.deepEqual(broken.map(message => message.body.output), [], "no Keeps: contract is broken");

    const devices = await request("retro/devices");
    const hardware = Object.fromEntries(devices.hardware.map(row => [row.id, row]));
    assert.deepEqual(Object.keys(hardware),
        ["model", "memory", "rom", "disk", "environment", "joysticks", "slot1", "slot2", "slot3", "slot4"]);
    assert.equal(hardware.memory.value, "256 KB, 7 switchable banks");
    assert.doesNotMatch(hardware.joysticks.value, /^(No controllers:|Controllers off)/, hardware.joysticks.value);
    assert.match(hardware.rom.value, /^Apple III boot ROM/, "the boot ROM, a dump or the SDK's build");
    assert.deepEqual(devices.devices.map(device => device.id), ["disk1", "disk2", "disk3", "disk4"]);

    // A ProFile card goes in a slot while the session runs, its ProFile takes an image, the configuration keeps both,
    // and Remove Card empties the slot again.
    assert.deepEqual(hardware.slot4.actions, ["addCard"]);
    const slotRow = (body, id) => body.hardware.find(row => row.id === id);
    let changed = await request("retro/hardware", { id: "slot4", action: "addProFile" });
    assert.equal(slotRow(changed, "slot4").value, "ProFile interface card");
    assert.deepEqual(slotRow(changed, "slot4").devices, ["slot4profile"]);
    await assert.rejects(request("retro/hardware", { id: "slot4", action: "addProFile" }), /does not support/);
    const profile = join(root, "artifacts", `profile-${process.pid}.po`);
    writeFileSync(profile, Buffer.alloc(512 * 280));
    try {
        changed = await request("retro/device", { id: "slot4profile", action: "insert", path: profile });
        const drive = changed.devices.find(device => device.id === "slot4profile");
        assert.equal(drive.media.format, "PO");
        assert.equal(drive.blocks.count, 280);
        assert.equal(changed.configuration.cards["4"], "proFile");
        assert.equal(changed.configuration.media.slot4profile.path, profile);
    } finally {
        unlinkSync(profile);
    }
    changed = await request("retro/hardware", { id: "slot4", action: "removeCard" });
    assert.equal(slotRow(changed, "slot4").value, "empty");
    assert.ok(!changed.devices.some(device => device.id === "slot4profile"), "its ProFile is gone");

    // The display panel's requests: the Apple keys, sound, fast disk and the drive lights.
    assert.deepEqual(await request("apple3/button", { button: 0, pressed: true }), { button: 0, pressed: true });
    await request("apple3/button", { button: 0, pressed: false });
    assert.deepEqual(await request("apple3/sound", { mode: "off" }), { mode: "off" });
    assert.deepEqual(await request("apple3/fastDisk", { enabled: true }), { fastDisk: true });
    assert.equal(typeof await request("apple3/disk"), "object");

    // Banks: the system bank, the switchable ones, the ROM and each X-byte's 64K.
    const banks = (await request("retro/memoryBanks")).banks.map(bank => bank.name);
    assert.deepEqual(banks.slice(0, 10), [null, "system", "bank0", "bank1", "bank2", "bank3", "bank4", "bank5", "bank6", "rom"]);
    assert.ok(banks.includes("x81") && banks.includes("x8f"), "an X-byte names its 64K");
    const reference = (await request("evaluate", { expression: "rom:$FFFC" })).memoryReference;
    const vector = Buffer.from((await request("readMemory", { memoryReference: reference, count: 2 })).data, "base64");
    assert.deepEqual([...vector], [0xEE, 0xF4], "the ROM bank reads the reset vector");

    // SOS calls are BRKs: the BRK filter stops at the rest, and an sos function breakpoint at calls.
    const filters = events.filter(message => message.event === "capabilities").at(-1).body.capabilities.exceptionBreakpointFilters;
    assert.deepEqual(filters.map(filter => filter.filter), ["machineReset", "brk", "scanline", "contracts"]);
    // Scanline breakpoints stop as the beam reaches a column, at the first cycle that starts once it has: a cycle is
    // half a column or one, and the 6502's cycles are not in step with the columns. A line starts with its visible
    // columns, 0-39, and vertical blanking starts at 192:0.
    async function beamStop(reason, position) {
        await request("continue", { threadId: 1 });
        const stop = await event("stopped");
        assert.equal(stop.reason, reason);
        const { scanline, column, horizontalBlank, verticalBlank } = await request("apple3/beam");
        assert.equal(horizontalBlank, column >= 40);
        assert.equal(verticalBlank, scanline >= 192);
        const [line, first] = position.split(":").map(Number);
        const late = (scanline * 65 + column) - (line * 65 + first);
        assert.ok(late === 0 || late === 1, `stopped at ${scanline}:${column} for ${position}`);
        assert.equal(stop.description, `The video beam reached scanline ${line}, column ${first}.`);
    }

    // The Apple III Plus: its frame's last line, 262, and its interlace switch.
    await request("launch", { machine: "apple3", model: "iiiplus", sdkRoms, stopOnEntry: true, speed: "max" });
    await request("setExceptionBreakpoints", { filters: [] });
    await request("configurationDone");
    await event("stopped");
    const lastLine = await request("setFunctionBreakpoints",
        { breakpoints: [{ name: "scanline 262:5" }, { name: "scanline 263" }] });

    assert.deepEqual(lastLine.breakpoints.map(breakpoint => breakpoint.verified), [true, false]);
    await beamStop("function breakpoint", "262:5");
    const switched = await request("retro/hardware",
        { id: "video", action: "setSetting", setting: "interlace", value: true });

    assert.equal(switched.hardware.find(row => row.id === "video").settings[0].value, true);
    await beamStop("function breakpoint", "262:5");
    assert.equal((await request("retro/video")).height, 384);
    await request("setFunctionBreakpoints", { breakpoints: [] });

    await request("launch", { machine: "apple3", sdkRoms, stopOnEntry: true, speed: "max" });
    await request("setExceptionBreakpoints", { filters: [] });
    await request("configurationDone");
    await event("stopped");
    const invalidBeam = await request("setFunctionBreakpoints", { breakpoints: [{ name: "scanline 262" }, { name: "scanline 0:65" }] });
    assert.deepEqual(invalidBeam.breakpoints.map(breakpoint => breakpoint.verified), [false, false]);
    for (const position of ["0:0", "0:39", "100:20", "191:64", "192:0", "261:64"]) {
        const beam = await request("setFunctionBreakpoints", { breakpoints: [{ name: `scanline ${position}` }] });
        assert.equal(beam.breakpoints[0].verified, true);
        await beamStop("function breakpoint", position);
    }

    // Adjacent columns each stop; the filter without a condition is 192:0.
    await request("setFunctionBreakpoints", { breakpoints: [{ name: "scanline 50:10" }, { name: "scanline 50:11" }] });
    await beamStop("function breakpoint", "50:10");
    await beamStop("function breakpoint", "50:11");
    await request("setFunctionBreakpoints", { breakpoints: [] });
    await request("setExceptionBreakpoints", { filters: ["scanline"] });
    await beamStop("breakpoint", "192:0");
    await request("setExceptionBreakpoints", { filters: [] });

    // A program in the system bank calls $3000 in bank 1, which calls back to a routine that switches to bank 2 and
    // calls $3000 there.
    const program = join(root, "artifacts", `apple3-banks-${process.pid}.bin`);
    const main = [
        0xA9, 0x0F, 0x8D, 0xE3, 0xFF,       // A000 LDA #$0F, STA $FFE3: the bank register's lines are outputs
        0xA9, 0x01, 0x8D, 0xEF, 0xFF,       // A005 LDA #1, STA $FFEF: bank 1
        0x20, 0x00, 0x30,                   // A00A JSR $3000
        0x4C, 0x05, 0xA0,                   // A00D JMP $A005
        0xA9, 0x02, 0x8D, 0xEF, 0xFF,       // A010 LDA #2, STA $FFEF: bank 2
        0x20, 0x00, 0x30,                   // A015 JSR $3000
        0xA9, 0x01, 0x8D, 0xEF, 0xFF,       // A018 LDA #1, STA $FFEF: bank 1 again
        0x60                                // A01D RTS
    ];
    writeFileSync(program, Buffer.from(main));
    try {
        await request("launch", { machine: "apple3", sdkRoms, stopOnEntry: true, speed: "max", program, loadAddress: 0xA000 });
        await request("setExceptionBreakpoints", { filters: [] });
        await request("configurationDone");
        await event("stopped");
        const write = (memoryReference, bytes) => request("writeMemory", { memoryReference, data: Buffer.from(bytes).toString("base64") });
        await write("bank1:0x3000", [0x20, 0x10, 0xA0, 0xEA, 0x60]);    // JSR $A010, NOP, RTS
        await write("bank2:0x3000", [0xE8, 0xC8, 0x60]);                // INX, INY, RTS
        const pc = async () => (await request("evaluate", { expression: "PC" })).result.slice(0, 5);
        const bank = async () => Buffer.from((await request("readMemory", { memoryReference: "0xFFEF", count: 1 })).data, "base64")[0] & 0x0F;
        const go = async (command = "continue") => { await request(command, { threadId: 1 }); return await event("stopped"); };

        // Each bank disassembles by name, whichever is switched in.
        const listing = async reference => (await request("disassemble", { memoryReference: reference, instructionCount: 3 }))
            .instructions.map(instruction => instruction.instruction);
        assert.match((await listing("bank1:0x3000"))[0], /^JSR/);
        assert.deepEqual((await listing("bank2:0x3000")).map(text => text.trim()), ["INX", "INY", "RTS"]);

        // A breakpoint on bank 2's $3000 does not stop in bank 1's, nor one on bank 1's in bank 2's.
        const inBank2 = await request("setFunctionBreakpoints", { breakpoints: [{ name: "bank2:$3000" }] });
        assert.equal(inBank2.breakpoints[0].verified, true, inBank2.breakpoints[0].message);
        for (let time = 0; time < 2; time++) {
            assert.equal((await go()).reason, "function breakpoint");
            assert.equal(await pc(), "$3000");
            assert.equal(await bank(), 2);
        }

        // The call stack keeps its frames across the switches: bank 2's routine, the switching one, bank 1's, the main loop.
        const stack = async () => (await request("stackTrace", { threadId: 1 })).stackFrames
            .map(frame => Number.parseInt(frame.instructionPointerReference.replace(/^.*0x/, ""), 16));
        assert.deepEqual(await stack(), [0x3000, 0xA015, 0x3000, 0xA00A]);
        await request("setFunctionBreakpoints", { breakpoints: [] });
        await go("stepOut");
        assert.equal(await pc(), "$A018");
        assert.deepEqual(await stack(), [0xA018, 0x3000, 0xA00A]);
        await go("stepOut");
        assert.equal(await pc(), "$3003");
        assert.equal(await bank(), 1, "the switching routine put bank 1 back");
        assert.deepEqual(await stack(), [0x3003, 0xA00A]);

        // The same address as an instruction breakpoint, in bank 1; stepping over its call runs through bank 2.
        const inBank1 = await request("setInstructionBreakpoints", { breakpoints: [{ instructionReference: "bank1:0x3000" }] });
        assert.equal(inBank1.breakpoints[0].verified, true, inBank1.breakpoints[0].message);
        for (let time = 0; time < 2; time++) {
            assert.equal((await go()).reason, "instruction breakpoint");
            assert.equal(await pc(), "$3000");
            assert.equal(await bank(), 1);
        }

        await go("next");
        assert.equal(await pc(), "$3003");
        await request("setInstructionBreakpoints", { breakpoints: [] });
    } finally {
        unlinkSync(program);
    }

    // A disks value that is not a list, or an entry that is neither a path nor null, is refused, rather than
    // launching with the drives empty.
    await assert.rejects(request("launch", { machine: "apple3", sdkRoms, disks: utilities }), /disks must be a list/);
    await assert.rejects(request("launch", { machine: "apple3", sdkRoms, disks: [null, 1] }), /disks\[1\] must be an image's path/);
    if (existsSync(utilities)) {
        events.length = 0;
        await request("launch", { machine: "apple3", sdkRoms, stopOnEntry: false, speed: "max", disks: [utilities], logpointLimit: 0 });
        await request("setExceptionBreakpoints", { filters: ["brk"] });
        const set = await request("setFunctionBreakpoints", { breakpoints: [
            { name: "sos OPNE" },
            { name: "sos open" },
            { name: "sos $84", logMessage: "{sos} from {PC}" }
        ] });
        assert.deepEqual(set.breakpoints.map(breakpoint => breakpoint.verified), [false, true, true]);
        await request("configurationDone");
        const open = await event("stopped");
        assert.equal(open.reason, "function breakpoint");
        assert.match(open.description, /^SOS call OPEN \(\$C8\) at \$[0-9A-F]{4}\.$/);

        // A trace point names each call with its parameters; with only BRK ticked, the calls run to the menu.
        await request("setFunctionBreakpoints", { breakpoints: [{ name: "sos $84", logMessage: "{sos} from {PC}" }] });
        await request("continue", { threadId: 1 });
        await screen(text => text.includes("Please select a command"), "the System Utilities' menu");
        const traced = events.filter(message => message.event === "output").map(message => message.body.output);
        assert.ok(traced.some(line => /^GET_DEV_NUM "\.CONSOLE" from \$[0-9A-F]{4}\n$/.test(line)), traced.join(""));
        await request("setFunctionBreakpoints", { breakpoints: [] });

        // A BRK $00 is no SOS call: it traps where it is. Continuing runs the paused instruction, a JMP to the BRK.
        await request("pause", { threadId: 1 });
        await event("stopped");
        const pc = Number.parseInt((await request("evaluate", { expression: "PC" })).result.slice(1, 5), 16);
        const brk = pc + 3;
        const here = (await request("evaluate", { expression: `$${pc.toString(16)}` })).memoryReference;
        const code = Buffer.from([0x4C, brk & 0xFF, brk >> 8, 0x00, 0x00]);
        await request("writeMemory", { memoryReference: here, data: code.toString("base64") });
        events.length = 0;
        await request("continue", { threadId: 1 });
        const trap = await event("stopped");
        assert.equal(trap.reason, "exception");
        const at = `$${brk.toString(16).toUpperCase().padStart(4, "0")}`;
        assert.ok(trap.description.startsWith(`BRK at ${at}`), trap.description);

        // SOS's kernel debugs at its source: every SOS call passes through the system call manager.
        events.length = 0;
        await request("launch", { machine: "apple3", sdkRoms, stopOnEntry: false, speed: "max", disks: [utilities] });
        await request("setExceptionBreakpoints", { filters: [] });
        const scmgr = join(sdkRoms, "Sos", "Kernel", "ScMgr.asm");
        const kernelSet = await request("setBreakpoints", { source: { path: scmgr }, breakpoints: [{ line: lineOf("SCMGR", scmgr) }] });
        assert.equal(kernelSet.breakpoints[0].verified, true, "the kernel's source maps where SOS runs");
        await request("configurationDone");
        assert.equal((await event("stopped")).reason, "breakpoint");
        const kernelFrame = (await request("stackTrace", { threadId: 1 })).stackFrames[0];
        assert.equal(kernelFrame.source.path.toLowerCase(), scmgr.toLowerCase());
        assert.equal(kernelFrame.line, lineOf("SCMGR", scmgr));

        // SOS's drivers map to their sources where SOS loaded them: the formatter's lines bind once it is loaded.
        await request("setBreakpoints", { source: { path: scmgr }, breakpoints: [] });
        await request("continue", { threadId: 1 });
        await screen(text => text.includes("Please select a command"), "the System Utilities' menu");
        await request("pause", { threadId: 1 });
        await event("stopped");
        const fmtd1 = join(sdkRoms, "Sos", "Drivers", "Fmtd1", "Fmtd1.asm");
        const driverSet = await request("setBreakpoints", { source: { path: fmtd1 }, breakpoints: [{ line: lineOf("FMTMAIN", fmtd1) }] });
        assert.equal(driverSet.breakpoints[0].verified, true, `the formatter's source maps where SOS loaded it: ${driverSet.breakpoints[0].message}`);
        await request("setBreakpoints", { source: { path: fmtd1 }, breakpoints: [] });
    } else {
        console.log(`Skipped the SOS boot: ${utilities} is missing.`);
    }

    // Business BASIC debugs at its source where SOS loaded it: HELLO's first statement passes through ExecuteStatement (Apple's GONE).
    if (existsSync(businessBasic)) {
        events.length = 0;
        await request("launch", { machine: "apple3", sdkRoms, stopOnEntry: false, speed: "max", disks: [businessBasic] });
        await request("setExceptionBreakpoints", { filters: [] });
        const listd = join(sdkRoms, "BusinessBasic", "B3ListD.asm");
        const basicSet = await request("setBreakpoints", { source: { path: listd }, breakpoints: [{ line: lineOf("ExecuteStatement", listd) }] });
        assert.equal(basicSet.breakpoints[0].verified, true, "Business BASIC's source maps where SOS loads it");
        await request("setFunctionBreakpoints", { breakpoints: [{ name: "ExecuteStatement" }] });
        await request("configurationDone");
        assert.match((await event("stopped")).reason, /breakpoint/);
        const basicFrame = (await request("stackTrace", { threadId: 1 })).stackFrames[0];
        assert.equal(basicFrame.source.path.toLowerCase(), listd.toLowerCase());
        assert.equal(basicFrame.line, lineOf("ExecuteStatement", listd));

        // ExecuteStatement in 1.23, or in 1.0, 1.1, 1.2 or 1.3 when its disk is the one.
        const executeStatement = (await request("evaluate", { expression: "PC" })).result;
        assert.ok(["$683E (26686)", "$7364 (29540)", "$6A10 (27152)", "$690B (26891)", "$67F7 (26615)"].includes(executeStatement), executeStatement);

        // The name is bound to the version in memory by now, so its breakpoint stops at the next statement.
        await request("setBreakpoints", { source: { path: listd }, breakpoints: [] });
        await request("continue", { threadId: 1 });
        await event("stopped");
        assert.equal((await request("evaluate", { expression: "PC" })).result, executeStatement);
        await request("setFunctionBreakpoints", { breakpoints: [] });
    } else {
        console.log(`Skipped Business BASIC: ${businessBasic} is missing.`);
    }

    await request("disconnect");
    console.log("Apple III DAP passed: a power-on breakpoint in BootRom.asm, the diagnostics to RETRY, the hardware, "
        + "drives and memory banks, scanline breakpoints, the Apple III Plus's interlace switch, breakpoints, disassembly and calls across banks" + (existsSync(utilities) ? ", SOS 1.3's System Utilities, SOS call breakpoints and trace points, the BRK filter, and breakpoints in SOS's kernel and driver sources" : "")
        + (existsSync(businessBasic) ? ", and a breakpoint in Business BASIC's source." : "."));
} finally {
    clearTimeout(timeout);
    close();
}
if (failure()) throw failure();
