// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// IMSAI 8080 DAP integration: launches an 8080 source that greets and echoes on the SIO 2's terminal, stops at a
// breakpoint in its Print routine with the 8080 call stack and registers, steps out to the caller, shows the terminal's
// frames and hardware, clears the screen while stopped, echoes typed keys, reads the front panel's switches and lights
// its programmed output, stops on a write to the serial data port and where the machine resets, and runs on after the
// reset. The IMSAI has no ROM, so nothing is needed but the repository; with SCS-1's image in the external test data
// (RETROCORE_IMSAI_ROMS, or the cache's imsai-roms folder), it also runs IMSAI's Self-Contained System,
// and with a CP/M disk (RETROCORE_IMSAI_DISKS, or the cache's imsai-disks folder), it boots it on the FIF.

import { resolve, join } from "node:path";
import { writeFileSync, existsSync, unlinkSync, readFileSync } from "node:fs";
import { tmpdir, homedir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const { request, event, events, fail, close, failure } = startDap(root);
let last = "";
const timeout = setTimeout(() => fail(new Error(`IMSAI DAP integration timed out; the screen was:
${last}`)), Number(process.env.RETROCORE_DAP_TIMEOUT ?? 120000));

const program = [
    ".cpu I8080",
    "Start:  lxi sp,$1000",
    "        mvi a,$4E           ; the 8251's mode: 16 clocks a bit, 8 bits, 1 stop bit",
    "        out $03",
    "        mvi a,$27           ; its command: transmit, receive, DTR and RTS",
    "        out $03",
    "        in $FF              ; the switches go to the PROGRAMMED OUTPUT lights",
    "        out $FF",
    "        lxi h,Greeting",
    "        call Print",
    "Loop:   in $03              ; echo each key",
    "        ani 2",
    "        jz Loop",
    "        in $02",
    "        mov b,a",
    "Wait:   in $03",
    "        rrc",
    "        jnc Wait",
    "        mov a,b",
    "        out $02",
    "        jmp Loop",
    ";; Prints the zero-terminated string at HL.",
    "Print:  in $03",
    "        rrc",
    "        jnc Print",
    "        mov a,m",
    "        ora a",
    "        rz",
    "        out $02",
    "        inx h",
    "        jmp Print",
    "Greeting: .byte \"IMSAI 8080\", 13, 10, 0",
    ""
];
const lineOf = label => program.findIndex(line => line.startsWith(`${label}:`)) + 1;

const roms = process.env.RETROCORE_IMSAI_ROMS || join(process.env.RETROCORE_CACHE || join(homedir(), "Retrocore"), "imsai-roms");
const selfContained = join(roms, "scs1.hex");
const disks = process.env.RETROCORE_IMSAI_DISKS
    || join(process.env.RETROCORE_CACHE || join(homedir(), "Retrocore"), "imsai-disks");
const cpm = join(disks, "imsai-cpm13.dsk");

// Forgets queued events of a kind, so a wait sees only what happens next.
function drop(name) {
    for (let index = events.length - 1; index >= 0; index--) {
        if (events[index].event === name) events.splice(index, 1);
    }
}

const text = frame => frame.rows.map(row => row.trimEnd()).join("\n");

// Waits for a running frame whose screen satisfies a test, while the machine runs.
async function screen(test, what) {
    drop("retro/frame");
    for (;;) {
        const frame = await event("retro/frame");
        last = `${text(frame)}\n(${frame.cycles} cycles)`;
        if (test(text(frame))) return frame;
        if (!frame.running) throw new Error(`Stopped before ${what}.`);
    }
}

// Waits for a stopped frame; running frames sent before the stop can still be queued ahead of it.
async function stoppedFrame() {
    for (;;) {
        const frame = await event("retro/frame");
        if (!frame.running) return frame;
    }
}

async function type(line) {
    for (const character of line) await request("retro/key", { code: character.charCodeAt(0) });
}

// The bytes of an Intel HEX file, from its lowest address.
function hexBytes(path) {
    const records = readFileSync(path, "latin1").split(/\r?\n/).filter(line => line.startsWith(":"))
        .map(line => Buffer.from(line.slice(1), "hex")).filter(record => record[0] > 0 && record[3] === 0);
    const start = Math.min(...records.map(record => record.readUInt16BE(1)));
    const bytes = Buffer.alloc(Math.max(...records.map(record => record.readUInt16BE(1) + record[0])) - start);
    for (const record of records) record.copy(bytes, record.readUInt16BE(1) - start, 4, 4 + record[0]);
    return { start, bytes };
}

const source = join(tmpdir(), `retrocore-imsai-${process.pid}.asm`);
const image = join(tmpdir(), `retrocore-imsai-${process.pid}.bin`);
try {
    writeFileSync(source, program.join("\n"));
    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });

    // The source loads at $0100 and stops on entry.
    await request("launch", { machine: "imsai", source, switches: 0xA500, stopOnEntry: true, speed: "max" });
    await request("setExceptionBreakpoints", { filters: [] });
    const print = lineOf("Print");
    const set = await request("setBreakpoints", { source: { path: source }, breakpoints: [{ line: print }] });
    assert.equal(set.breakpoints[0].verified, true);
    await request("configurationDone");
    assert.equal((await event("stopped")).reason, "entry");
    assert.equal((await request("evaluate", { expression: "PC" })).result, "$100 (256)");
    assert.equal((await request("threads")).threads[0].name, "IMSAI 8080");
    const hardware = async () => Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
    let rows = await hardware();
    assert.deepEqual(Object.keys(rows), ["model", "memory", "serial", "mio", "printer", "interrupts", "disk", "video", "terminal", "panel"]);
    assert.equal(rows.memory.value, "64 KB at $0000");
    assert.equal(rows.serial.value, "Two 8251 USARTs at ports $02 and $04, 9600 baud");
    assert.equal(rows.panel.value, "Switches $A500, programmed output $00");

    // The breakpoint in Print, called from Start, after the switches went to the lights.
    await request("continue", { threadId: 1 });
    assert.equal((await event("stopped")).reason, "breakpoint");
    let stack = await request("stackTrace", { threadId: 1 });
    assert.equal(stack.stackFrames[0].line, print);
    assert.equal(stack.stackFrames[0].name, "Print");
    assert.match(stack.stackFrames[1].name, /^Start/);
    assert.equal(stack.stackFrames[1].line, lineOf("Loop") - 1, "the caller's frame is at its CALL");
    assert.equal((await request("evaluate", { expression: "SP" })).result, "$FFE (4094)");
    rows = await hardware();
    assert.equal(rows.panel.value, "Switches $A500, programmed output $A5");

    // Step out returns to the caller, after the CALL.
    await request("setBreakpoints", { source: { path: source }, breakpoints: [] });
    drop("retro/frame");
    await request("stepOut", { threadId: 1 });
    assert.equal((await event("stopped")).reason, "step");
    stack = await request("stackTrace", { threadId: 1 });
    assert.equal(stack.stackFrames[0].line, lineOf("Loop"));
    assert.equal(stack.totalFrames, 1);

    // The greeting is on the terminal; a stop shows the 80x24 picture in white.
    const paused = await stoppedFrame();
    assert.equal(paused.machine, "imsai");
    assert.equal(paused.columns, 80);
    assert.equal(paused.rows[0].trimEnd(), "IMSAI 8080");
    assert.equal(Buffer.from(paused.video.pixels, "base64").length, 640 * 240 * 4);
    assert.equal(paused.screen, "white");

    // CLEAR SCREEN while stopped sends a frame showing the blank screen.
    await request("imsai/clearScreen");
    assert.ok((await stoppedFrame()).rows.every(row => row.trim() === ""), "the stopped frame shows the cleared screen");

    // Typed keys echo.
    await request("continue", { threadId: 1 });
    await type("Hello, 8080!");
    await screen(screen => screen.includes("Hello, 8080!"), "the echoed keys after the clear");

    // A watch on writes to the serial data port stops after the OUT that sends the next key.
    const watch = await request("setDataBreakpoints", { breakpoints: [{ dataId: "port:2:1", accessType: "write" }] });
    assert.equal(watch.breakpoints[0].verified, true);
    await type("Z");
    assert.equal((await event("stopped")).reason, "data breakpoint");
    assert.equal((await request("evaluate", { expression: "A" })).result, "$5A (90)");
    await request("setDataBreakpoints", { breakpoints: [] });
    await request("continue", { threadId: 1 });

    // RESET stops at $0000. The machine itself would stay stopped there until RUN, which the debugger presses, so it
    // steps and goes on; the empty RAM is NOPs, up to the program at $0100, which greets again.
    await request("setExceptionBreakpoints", { filters: ["machineReset"] });
    await request("retro/reset");
    const reset = await event("stopped");
    assert.equal(reset.reason, "breakpoint");
    assert.equal(reset.description, "The machine reset.");
    assert.equal((await request("evaluate", { expression: "PC" })).result, "$0 (0)");
    await request("next", { threadId: 1, granularity: "instruction" });
    assert.equal((await event("stopped")).reason, "step");
    assert.equal((await request("evaluate", { expression: "PC" })).result, "$1 (1)");
    await request("setExceptionBreakpoints", { filters: [] });
    await request("imsai/clearScreen");
    await request("continue", { threadId: 1 });
    await screen(screen => screen.includes("IMSAI 8080"), "the greeting after RESET");

    // SCS-1, when its image is there, dumps memory from its terminal.
    if (existsSync(selfContained)) {
        const { start, bytes } = hexBytes(selfContained);
        writeFileSync(image, bytes);
        events.length = 0;
        await request("launch", {
            machine: "imsai", program: image, loadAddress: start, entryAddress: start, upperCase: true, stopOnEntry: false,
            speed: "max"
        });
        await request("configurationDone");
        await new Promise(resolve => setTimeout(resolve, 500));
        await type("dump 0 f\r");
        const dump = [...bytes.subarray(0, 16)].map(byte => byte.toString(16).toUpperCase().padStart(2, "0")).join(" ");
        await screen(screen => screen.includes("DUMP 0 F") && (start !== 0 || screen.includes(dump)), "SCS-1's dump");
    } else {
        console.log(`SCS-1 (${selfContained}) is missing, so it was not run.`);
    }

    // CP/M boots from a disk in drive 0, and its drive has a device.
    if (existsSync(cpm)) {
        events.length = 0;
        await request("launch", { machine: "imsai", disks: [cpm], stopOnEntry: false, speed: "max" });
        await request("configurationDone");
        await screen(screen => screen.includes("CP/M VERS 1.31") && screen.includes("A>"), "CP/M's prompt");
        await type("DIR STAT.COM\r");
        await screen(screen => /A: STAT +COM/.test(screen), "CP/M's directory");
        assert.equal((await request("retro/devices")).devices.filter(device => /^disk\d$/.test(device.id)).length, 4);

        // It boots again by the front panel's switches alone, as an operator did it: RESET, which leaves the CPU stopped,
        // EXAMINE, through which the FIF writes its loader, and RUN.
        const push = (id, up) => request("retro/panel", { switch: id, up });
        await request("imsai/clearScreen");
        await push("reset", true);
        await screen(screen => screen.trim() === "", "the cleared screen");
        await new Promise(resolve => setTimeout(resolve, 300));
        const { layout } = await request("retro/panel");
        const lit = async name =>
            (await request("retro/panel")).panel.lights[layout.lights.findIndex(light => light.name === name)] > 0;
        assert.equal(await lit("RUN"), false);
        assert.equal(await lit("WAIT"), true);
        await push("examine", true);
        await push("run", true);
        await screen(screen => screen.includes("CP/M VERS 1.31") && screen.includes("A>"), "CP/M's prompt, booted by the switches");
        assert.equal(await lit("RUN"), true);
    } else {
        console.log(`CP/M (${cpm}) is missing, so it was not booted.`);
    }

    await request("disconnect", {});
    console.log("IMSAI DAP integration passed.");
} finally {
    clearTimeout(timeout);
    close();
    if (existsSync(source)) unlinkSync(source);
    if (existsSync(image)) unlinkSync(image);
}

if (failure()) throw failure();
