// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// OSI Model 400 DAP integration, for the 6502 with the 65A and the 6800 with the 68A 8K: a launched source prints
// through the monitor's WriteCharacter, where a breakpoint in the monitor's source stops with the program's call below
// it and step out returns to it; typed keys echo on the terminal; the hardware rows name the board; CLEAR SCREEN blanks
// the stopped screen; a BRK, or the 6800's SWI, stops through the exception filter; and on the 6800 a step over WAI
// stops at the wait, from which RESET stops at the monitor's reset entry. The PROMs are the SDK's builds.

import { resolve, join } from "node:path";
import { readFileSync, writeFileSync, existsSync, unlinkSync } from "node:fs";
import { tmpdir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const sdkRoms = join(root, "src", "Retrocore.Machines.Osi", "Roms");

const { request, event, events, fail, close, failure } = startDap(root);
let last = "";
const timeout = setTimeout(() => fail(new Error(`OSI Model 400 DAP integration timed out; the screen was:
${last}`)), Number(process.env.RETROCORE_DAP_TIMEOUT ?? 240000));

// Each model: its monitor's source, the program, and the instruction at its Trap.
const models = [
    {
        model: "6502",
        monitor: join(sdkRoms, "Monitor65A.asm"),
        proms: "65A at $FE00 and $FF00",
        trap: "BRK",
        source: [
            ".cpu Mos6502",
            "ReadCharacter = $FE00",
            "WriteCharacter = $FE0B",
            "        ldx #0",
            "Next:   lda Greeting,x",
            "        beq Keys",
            "        jsr WriteCharacter",
            "        inx",
            "        bne Next",
            "Keys:   jsr ReadCharacter      ; which echoes",
            "        cmp #$21               ; !",
            "        bne Keys",
            "Trap:   brk",
            "Greeting: .byte \"HELLO, MODEL 400\", 13, 10, 0"
        ]
    },
    {
        model: "6800",
        monitor: join(sdkRoms, "Monitor68A2.asm"),
        proms: "68A 8K at $FE00 and $FF00",
        trap: "SWI",
        source: [
            ".cpu M6800",
            "InputCharacter = $FE00",
            "WriteCharacter = $FE88",
            "        lds #$01FF",
            "        ldx #Greeting",
            "Next:   ldaa 0,x",
            "        beq Keys",
            "        jsr WriteCharacter",
            "        inx",
            "        bra Next",
            "Keys:   jsr InputCharacter     ; which echoes",
            "        cmpa #$21              ; !",
            "        beq Trap",
            "        cmpa #$3F              ; ?",
            "        bne Keys",
            "Waiting: wai",
            "        nop",
            "Trap:   swi",
            "Greeting: .byte \"HELLO, MODEL 400\", 13, 10, 0"
        ]
    }
];

// The line of a source's first instruction in a routine.
function procLine(path, name) {
    const lines = readFileSync(path, "utf8").split(/\r?\n/);
    const index = lines.findIndex(line => line === `.proc ${name}`);
    assert.ok(index >= 0, `${name} is in ${path}`);
    return index + 2;
}

// The line, from 1, of a program's line that starts with a label.
function lineOf(source, label) {
    const index = source.findIndex(line => line.startsWith(label));
    assert.ok(index >= 0, `${label} is in the program`);
    return index + 1;
}

// Forgets queued events of a kind, so a wait sees only what happens next.
function drop(name) {
    for (let index = events.length - 1; index >= 0; index--) {
        if (events[index].event === name) events.splice(index, 1);
    }
}

// The screen's lines, without their trailing blanks.
const text = frame => frame.rows.map(row => row.trimEnd()).join("\n");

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

// Waits for a stopped frame; running frames sent before the stop can still be queued ahead of it.
async function stoppedFrame() {
    for (;;) {
        const frame = await event("retro/frame");
        if (!frame.running) return frame;
    }
}

async function type(keys) {
    for (const character of keys) await request("retro/key", { code: character.charCodeAt(0) });
}

async function stopped(reason) {
    const stop = await event("stopped");
    assert.equal(stop.reason, reason, JSON.stringify(stop));
    return stop;
}

const evaluate = async expression => (await request("evaluate", { expression })).result;

const program = join(tmpdir(), `retrocore-osi400-${process.pid}.asm`);
try {
    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    for (const model of models) {
        writeFileSync(program, [...model.source, ""].join("\n"));
        events.length = 0;
        await request("launch", { machine: "osi400", model: model.model, sdkRoms, source: program, stopOnEntry: true, speed: "max" });
        await request("setExceptionBreakpoints", { filters: [] });
        const write = procLine(model.monitor, "WriteCharacter");
        const set = await request("setBreakpoints", { source: { path: model.monitor }, breakpoints: [{ line: write }] });
        assert.equal(set.breakpoints[0].verified, true, `${model.model}: the breakpoint in the monitor's source`);
        await request("configurationDone");
        await stopped("entry");
        assert.equal(await evaluate("PC"), "$200 (512)");
        assert.equal((await request("threads")).threads[0].name, `OSI 400 ${model.model}`);

        const hardware = Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
        assert.deepEqual(Object.keys(hardware), ["model", "memory", "serial", "pia", "proms", "terminal"]);
        assert.equal(hardware.model.value, `${model.model} at 1 MHz`);
        assert.equal(hardware.memory.value, "1 KB at $0000");
        assert.equal(hardware.serial.value, "MC6850 at $FC00, 9600 baud");
        assert.equal(hardware.pia.value, "none");
        assert.equal(hardware.proms.value, model.proms);

        // The breakpoint in the monitor's WriteCharacter, called from the program's Next with the first letter.
        await request("continue", { threadId: 1 });
        await stopped("breakpoint");
        let stack = await request("stackTrace", { threadId: 1 });
        assert.equal(stack.stackFrames[0].name, "WriteCharacter");
        assert.equal(stack.stackFrames[0].line, write);
        assert.equal(stack.totalFrames, 2, "the program's call is below the monitor's routine");
        assert.equal(stack.stackFrames[1].name, "Next");
        assert.equal(stack.stackFrames[1].source.path.toLowerCase(), program.toLowerCase());
        assert.equal(await evaluate("A"), "$48 (72)", "the H");
        const scopes = (await request("scopes", { frameId: stack.stackFrames[0].id })).scopes;
        const registers = (await request("variables", { variablesReference: scopes[0].variablesReference })).variables;
        assert.ok(["A", "X", "PC"].every(name => registers.some(item => item.name === name)), JSON.stringify(registers.map(item => item.name)));

        // Step out returns to the program, after its JSR.
        await request("setBreakpoints", { source: { path: model.monitor }, breakpoints: [] });
        await request("stepOut", { threadId: 1 });
        await stopped("step");
        stack = await request("stackTrace", { threadId: 1 });
        assert.equal(stack.totalFrames, 1);
        assert.equal(stack.stackFrames[0].source.path.toLowerCase(), program.toLowerCase());

        // The greeting, then typed keys echoed by the monitor's input routine.
        await request("continue", { threadId: 1 });
        await screen(screen => screen.includes("HELLO, MODEL 400"), `${model.model}: the greeting`);
        await type("XYZ");
        await screen(screen => screen.includes("HELLO, MODEL 400\nXYZ"), `${model.model}: the echoed keys`);

        // CLEAR SCREEN while stopped sends a frame showing the blank screen.
        await request("pause", { threadId: 1 });
        await stopped("pause");
        const paused = await stoppedFrame();
        assert.ok(paused.rows.some(row => row.trim() !== ""), "the greeting is on the screen before the clear");
        assert.equal(paused.machine, "osi400");
        assert.equal(paused.model, model.model);
        await request("osi400/clearScreen");
        assert.ok((await stoppedFrame()).rows.every(row => row.trim() === ""), "the stopped frame shows the cleared screen");

        // The program's BRK, or SWI, stops through the filter before it runs.
        await request("setExceptionBreakpoints", { filters: ["brk"] });
        await request("continue", { threadId: 1 });
        await type("!");
        const trap = await stopped("exception");
        const at = Number(/\((\d+)\)/.exec(await evaluate("Trap"))[1]);
        assert.equal(trap.description, `${model.trap} at $${at.toString(16).toUpperCase().padStart(4, "0")}.`);

        if (model.model === "6800") {
            // Again, to the WAI that a ? reaches: a step over it stops at the wait, as nothing interrupts the CPU.
            events.length = 0;
            await request("launch", { machine: "osi400", model: model.model, sdkRoms, source: program, stopOnEntry: false, speed: "max" });
            await request("setExceptionBreakpoints", { filters: [] });
            await request("setBreakpoints", { source: { path: program }, breakpoints: [{ line: lineOf(model.source, "Waiting:") }] });
            await request("configurationDone");
            await screen(screen => screen.includes("HELLO, MODEL 400"), "the greeting again");
            await type("?");
            await stopped("breakpoint");
            const wai = Number(/\((\d+)\)/.exec(await evaluate("Waiting"))[1]);
            assert.equal(await evaluate("PC"), `$${wai.toString(16).toUpperCase()} (${wai})`);
            await request("next", { threadId: 1, granularity: "instruction" });
            await stopped("step");
            assert.equal(await evaluate("PC"), `$${(wai + 1).toString(16).toUpperCase()} (${wai + 1})`, "WAI stacks the address after it and waits there");

            // RESET ends the wait: Machine reset stops at the monitor's reset entry, in its source.
            await request("setExceptionBreakpoints", { filters: ["machineReset"] });
            await request("continue", { threadId: 1 });
            await request("retro/reset");
            assert.equal((await stopped("breakpoint")).description, "The machine reset.");
            const top = (await request("stackTrace", { threadId: 1 })).stackFrames[0];
            assert.equal(top.source.path.toLowerCase(), model.monitor.toLowerCase());
            assert.equal(await evaluate("PC"), "$FEE7 (65255)");
        }
    }

    await request("disconnect", {});
    console.log("OSI Model 400 DAP integration passed.");
} finally {
    clearTimeout(timeout);
    close();
    if (existsSync(program)) unlinkSync(program);
}

if (failure()) throw failure();
