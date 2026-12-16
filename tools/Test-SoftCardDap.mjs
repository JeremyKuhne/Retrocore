// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The Z80 SoftCard through the debug adapter, from the SDK's ROMs. A .cpu Z80 source launched on a II Plus with the
// card loads where the Z80's addresses reach and stops at its entry on the "SoftCard Z80" thread; it steps by line,
// into and out of a call, logs the Z80's registers from a logpoint, stops at a source breakpoint and at a data
// breakpoint on the Z80's own addresses, and shows both threads' registers and the Z80's disassembly. Its lines and
// calls count the Z80's T-states, and the 6502's calls and the machine's total the Apple's cycles.
// The card is a hardware row that comes out and goes back in. When the SoftCard CP/M disk is there
// (RETROCORE_SOFTCARD_DISKS, or softcard-disks under the external-files folder), CP/M boots to an instruction
// breakpoint at the Z80's first instruction and then to its prompt.

import { startDap } from "./DapClient.mjs";
import { resolve, join } from "node:path";
import { existsSync, writeFileSync, unlinkSync, mkdirSync } from "node:fs";
import { homedir } from "node:os";
import assert from "node:assert/strict";

const root = resolve(import.meta.dirname, "..");
const disks = process.env.RETROCORE_SOFTCARD_DISKS
    || join(process.env.RETROCORE_CACHE || join(homedir(), "Retrocore"), "softcard-disks");
const cpm = join(disks, "CPM_Z80SoftCard.dsk");

const { request, event, events, fail, close, failure: failed } = startDap(root);
const timeout = setTimeout(() => fail(new Error("SoftCard DAP integration timed out.")), 120000);
const screen = async () => (await request("apple2/text")).rows.join("\n");

// The Z80 thread's frames are numbered from 1001.
const z80Frame = 1001;
const top = async threadId => (await request("stackTrace", { threadId })).stackFrames[0];
const register = async (frameId, name) => {
    const scopes = (await request("scopes", { frameId })).scopes;
    const variables = (await request("variables", { variablesReference: scopes[0].variablesReference })).variables;
    return variables.find(variable => variable.name === name)?.value;
};

const stoppedOn = async (reason, threadId) => {
    const stopped = await event("stopped");
    assert.equal(stopped.reason, reason, JSON.stringify(stopped));
    assert.equal(stopped.threadId, threadId, JSON.stringify(stopped));
    return top(threadId);
};

mkdirSync(join(root, "artifacts"), { recursive: true });
const source = join(root, "artifacts", `softcard-${process.pid}.asm`);
const lines = [
    "        .cpu Z80",
    "start:  ld a,$12",
    "        ld b,$34",
    "        call bump",
    "        ld [$0200],a",
    "        ld [$E400],a",
    "spin:   jr spin",
    "bump:   inc a",
    "        ret"
];
const line = text => lines.findIndex(entry => entry.includes(text)) + 1;
const second = join(root, "artifacts", `softcard-calls-${process.pid}.asm`);
writeFileSync(source, lines.join("\n") + "\n");

try {
    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await assert.rejects(
        request("launch", { machine: "apple2", model: "iie", softCard: 3, stopOnEntry: true }),
        /slot 3 is not free/);

    events.length = 0;
    await request("launch", { machine: "apple2", model: "iiplus", softCard: 4, source, stopOnEntry: true, speed: "max" });
    await request("configurationDone");
    let frame = await stoppedOn("entry", 4);
    assert.equal(frame.line, line("ld a,$12"));
    assert.equal(frame.instructionPointerReference, "z80:0x0100");
    const entryCycles = (await request("retro/cycles")).cycles;
    assert.deepEqual((await request("threads")).threads.map(thread => [thread.id, thread.name]),
        [[1, "II Plus CPU"], [2, "BASIC"], [4, "SoftCard Z80"]]);

    // The 6502 waits; its thread still shows its registers, and the Z80's its own.
    assert.match(await register(1, "PC"), /^\$[0-9A-F]+$/);
    assert.equal(await register(z80Frame, "PC"), "$100");

    // A byte of the Z80 frame's memory scope is watched in the Z80's address space.
    const scopeWatch = await request("dataBreakpointInfo", { variablesReference: z80Frame * 2, name: "$F000" });
    assert.equal(scopeWatch.dataId, "bank:z80:F000:1");

    // The Z80's code disassembles as Z80 instructions, and its memory reads through the card's translation.
    const disassembly = await request("disassemble", { memoryReference: "z80:0x0100", instructionCount: 2 });
    assert.deepEqual(disassembly.instructions.map(instruction => instruction.address), ["z80:0x0100", "z80:0x0102"]);
    // An instruction breakpoint from the disassembly keeps its address space, and a Z80 value opens Z80 memory.
    const fromDisassembly = await request("setInstructionBreakpoints",
        { breakpoints: [{ instructionReference: disassembly.instructions[1].address }] });
    assert.equal(fromDisassembly.breakpoints[0].instructionReference, "z80:0x0102");
    await request("setInstructionBreakpoints", { breakpoints: [] });
    assert.equal((await request("evaluate", { expression: "PC", frameId: z80Frame })).memoryReference, "z80:0x0100");
    // The frame decides whose registers an expression reads, so Retrocore Memory's Go to evaluates in the focused one:
    // in the 6502's frame, z80:PC is the 6502's PC taken as a Z80 address.
    assert.equal((await request("evaluate", { expression: "z80:PC", frameId: z80Frame, context: "retrocore" })).memoryReference, "z80:0x0100");
    assert.notEqual((await request("evaluate", { expression: "z80:PC", context: "retrocore" })).memoryReference, "z80:0x0100");
    // cpu: names the 6502's memory from the Z80's frame, as Retrocore Memory's CPU view watches it: the Z80's $0100 is
    // the Apple's $1100, so the 6502's own $0100 differs.
    const apple0100 = (await request("evaluate", { expression: "[$0100]" })).result;
    assert.notEqual((await request("evaluate", { expression: "[$0100]", frameId: z80Frame })).result, apple0100);
    assert.equal((await request("evaluate", { expression: "[cpu:$0100]", frameId: z80Frame })).result, apple0100);
    assert.equal((await request("evaluate", { expression: "[$1100]" })).result, (await request("evaluate", { expression: "[$0100]", frameId: z80Frame })).result);
    assert.equal((await request("evaluate", { expression: "cpu:$0400", frameId: z80Frame, context: "retrocore" })).memoryReference, "0x0400");
    assert.equal((await request("dataBreakpointInfo", { name: "[cpu:$0400]" })).dataId, "mem:0400:1");
    const coprocessors = (await request("retro/memoryBanks")).banks.filter(bank => bank.coprocessor).map(bank => bank.name);
    assert.deepEqual(coprocessors, ["z80"]);
    assert.match(disassembly.instructions[0].instruction, /ld\s+a,\$12/i);
    assert.equal((await request("evaluate", { expression: "[z80:$0100]", frameId: z80Frame })).result, "$3E (62)");

    // Z80 $E000 is the Apple's I/O through the card's translation: Retrocore Memory shades it read-only, and it
    // cannot be frozen, while the Z80's RAM can.
    assert.deepEqual((await request("retro/memory/read", { memoryReference: "z80:0x0000", offset: 0xE000, count: 2 })).readOnly, [{ offset: 0, count: 2 }]);
    assert.deepEqual((await request("retro/memory/read", { memoryReference: "z80:0x0000", offset: 0x0100, count: 2 })).readOnly, []);
    await assert.rejects(request("retro/memory/freeze", { memoryReference: "z80:0x0000", freeze: [{ offset: 0xE000, value: 0 }] }), /not RAM now/);
    const frozen = await request("retro/memory/freeze", { memoryReference: "z80:0x0000", freeze: [{ offset: 0x0100, value: 0x3E }] });
    assert.deepEqual(frozen.frozen, [{ address: 0x0100, value: 0x3E }]);
    assert.deepEqual((await request("retro/memory/freeze", { memoryReference: "z80:0x0000", thaw: [0x0100] })).frozen, []);

    await request("next", { threadId: 4 });
    frame = await stoppedOn("step", 4);
    assert.equal(frame.line, line("ld b,$34"));
    assert.equal((await request("evaluate", { expression: "A", frameId: z80Frame })).result, "$12 (18)");

    await request("next", { threadId: 4 });
    frame = await stoppedOn("step", 4);
    assert.equal(frame.line, line("call bump"));
    // A logpoint on the Z80's code writes the Z80's registers.
    await request("setBreakpoints", { source: { path: source }, breakpoints: [{ line: line("inc a"), logMessage: "A={A} B={B}" }] });
    await request("stepIn", { threadId: 4 });
    frame = await stoppedOn("step", 4);
    assert.equal(frame.line, line("inc a"));
    const logged = events.filter(message => message.event === "output" && message.body.output.startsWith("A="));
    assert.deepEqual(logged.map(message => message.body.output.trim()), ["A=$12 B=$34"]);

    // A source breakpoint in the Z80's code stops the Z80's thread.
    const set = await request("setBreakpoints", { source: { path: source }, breakpoints: [{ line: line("ret") }] });
    assert.equal(set.breakpoints[0].verified, true);
    await request("continue", { threadId: 4 });
    frame = await stoppedOn("breakpoint", 4);
    assert.equal(frame.line, line("ret"));
    await request("setBreakpoints", { source: { path: source }, breakpoints: [] });
    assert.equal((await request("stackTrace", { threadId: 4 })).stackFrames[1].line, line("call bump"));
    await request("stepOut", { threadId: 4 });
    frame = await stoppedOn("step", 4);
    assert.equal(frame.line, line("ld [$0200],a"));
    assert.equal((await request("evaluate", { expression: "A", frameId: z80Frame })).result, "$13 (19)");

    // A data breakpoint on the Z80's address space watches the Z80's own addresses: z80:$0200 is the Apple's $1200.
    const info = await request("dataBreakpointInfo", { name: "z80:$0200", asAddress: true });
    assert.equal(info.dataId, "bank:z80:0200:1");
    await request("setDataBreakpoints", { breakpoints: [{ dataId: info.dataId, accessType: "write" }] });
    await request("retro/memory/freeze", { memoryReference: "z80:0x0000", freeze: [{ offset: 0x0200, value: 0x55 }] });
    await request("continue", { threadId: 4 });
    frame = await stoppedOn("data breakpoint", 4);
    assert.equal(frame.line, line("ld [$E400],a"));
    await request("setDataBreakpoints", { breakpoints: [] });

    // The call's count is in the Z80's T-states, as its lines' are: CALL 17, INC A 4 and RET 10. The machine's total
    // is in the Apple's cycles, two T-states each: the 58 of the two loads, the call and the store.
    const counts = await request("retro/cycles");
    assert.equal(counts.lines.find(entry => entry.path === source && entry.line === line("call bump"))?.cycles, 17);
    assert.equal(counts.calls.find(entry => entry.path === source && entry.line === line("call bump"))?.cycles, 31);
    assert.equal(counts.cycles - entryCycles, 29);
    // The store was to a frozen byte, which went back as the Z80's instruction ended, though the Z80's store reaches
    // the bus at the Apple's $1200.
    const held = await request("retro/memory/read", { memoryReference: "z80:0x0000", offset: 0x0200, count: 1 });
    assert.equal(Buffer.from(held.data, "base64")[0], 0x55, "the frozen value, not the Z80's $13");
    assert.deepEqual((await request("retro/memory/freeze", { memoryReference: "z80:0x0000", thaw: [0x0200] })).frozen, []);

    // Giving the bus back: the step ends on the Z80 thread, waiting at its next instruction, and the 6502 runs on
    // when continued; a pause stops it on its own thread.
    await request("next", { threadId: 4 });
    frame = await stoppedOn("step", 4);
    assert.equal(frame.line, line("spin:"));
    await request("continue", { threadId: 1 });
    await new Promise(done => setTimeout(done, 300));
    await request("pause", { threadId: 1 });
    await stoppedOn("pause", 1);
    assert.equal((await top(4)).line, line("spin:"));

    // The card is a slot's hardware, saved with the machine.
    let devices = await request("retro/devices");
    let slot4 = devices.hardware.find(row => row.id === "slot4");
    assert.equal(slot4.value, "Z80 SoftCard");
    assert.deepEqual(slot4.actions, ["removeCard"]);
    assert.equal(devices.configuration.cards["4"], "softCard");

    // Its switches are settings on the row: with translation off, the Z80's $0100 is the Apple's.
    assert.deepEqual(slot4.settings.map(setting => [setting.id, setting.value]), [["translation", true], ["refresh", true]]);
    devices = await request("retro/hardware", { id: "slot4", action: "setSetting", setting: "translation", value: false });
    slot4 = devices.hardware.find(row => row.id === "slot4");
    assert.equal(slot4.settings.find(setting => setting.id === "translation").value, false);
    assert.deepEqual(devices.configuration.settings, { slot4: { translation: false, refresh: true } });
    const apple = (await request("evaluate", { expression: "[$0100]" })).result;
    assert.equal((await request("evaluate", { expression: "[z80:$0100]", frameId: z80Frame })).result, apple);
    await assert.rejects(
        request("retro/hardware", { id: "slot4", action: "setSetting", setting: "speed", value: true }),
        /no setting 'speed'/);
    devices = await request("retro/hardware", { id: "slot4", action: "setSetting", setting: "translation", value: true });
    assert.equal((await request("evaluate", { expression: "[z80:$0100]", frameId: z80Frame })).result, "$3E (62)");
    // Taking the card out ends the Z80's thread, and putting one in starts it.
    const threadEvents = () => events.filter(message => message.event === "thread" && message.body.threadId === 4)
        .map(message => message.body.reason);
    events.length = 0;
    devices = await request("retro/hardware", { id: "slot4", action: "removeCard" });
    assert.equal(devices.hardware.find(row => row.id === "slot4").value, "empty");
    assert.deepEqual((await request("threads")).threads.map(thread => thread.id), [1, 2]);
    assert.deepEqual(threadEvents(), ["exited"]);
    devices = await request("retro/hardware", { id: "slot5", action: "addSoftCard" });
    assert.equal(devices.hardware.find(row => row.id === "slot5").value, "Z80 SoftCard");
    assert.deepEqual(threadEvents(), ["exited", "started"]);
    assert.equal(devices.configuration.cards["5"], "softCard");

    // A saved machine brings the card back with its switches.
    events.length = 0;
    await request("launch", {
        machine: "apple2", model: "iiplus", stopOnEntry: true, speed: "max",
        machineState: { cards: { "4": "softCard" }, settings: { slot4: { refresh: false } } }
    });
    await request("configurationDone");
    await event("stopped");
    slot4 = (await request("retro/devices")).hardware.find(row => row.id === "slot4");
    assert.equal(slot4.value, "Z80 SoftCard");
    assert.deepEqual(slot4.settings.map(setting => [setting.id, setting.value]), [["translation", true], ["refresh", false]]);

    // A program whose first instruction is a call has that call on the Z80's stack. A data breakpoint on the Z80's
    // write to the switch stops the Z80's thread and evaluates its condition on the Z80, though the 6502 has the bus
    // once the write ends.
    const calls = [
        "        .cpu Z80",
        "start:  call work",
        "        ld [$E400],a",
        "spin:   jr spin",
        "work:   ld a,$13",
        "        ret"
    ];
    writeFileSync(second, calls.join("\n") + "\n");
    const callLine = text => calls.findIndex(entry => entry.includes(text)) + 1;
    events.length = 0;
    await request("launch", { machine: "apple2", model: "iiplus", softCard: 4, source: second, stopOnEntry: true, speed: "max" });
    await request("configurationDone");
    await stoppedOn("entry", 4);
    await request("stepIn", { threadId: 4 });
    frame = await stoppedOn("step", 4);
    assert.equal(frame.line, callLine("ld a,$13"));
    const callers = (await request("stackTrace", { threadId: 4 })).stackFrames;
    assert.equal(callers[1].line, callLine("call work"), JSON.stringify(callers));
    const switchInfo = await request("dataBreakpointInfo", { name: "z80:$E400", asAddress: true });
    await request("setDataBreakpoints", { breakpoints: [{ dataId: switchInfo.dataId, accessType: "write", condition: "A == $13" }] });
    await request("continue", { threadId: 4 });
    frame = await stoppedOn("data breakpoint", 4);
    assert.equal(frame.line, callLine("spin:"));
    await request("setDataBreakpoints", { breakpoints: [] });

    // The 6502 resumes beside the Z80 finishing its write to the switch: a breakpoint where it resumes stops it there.
    const handBack = ["        .cpu Z80", "start:  ld [$E400],a", "spin:   jr spin"];
    writeFileSync(second, handBack.join("\n") + "\n");
    events.length = 0;
    await request("launch", { machine: "apple2", model: "iiplus", softCard: 4, source: second, stopOnEntry: true, speed: "max" });
    await request("configurationDone");
    await stoppedOn("entry", 4);
    const resume = (await top(1)).instructionPointerReference;
    await request("setInstructionBreakpoints", { breakpoints: [{ instructionReference: resume }] });

    // A data breakpoint on the Z80's switch write is the Z80's, and waits for its instruction to finish, beside the
    // 6502: the 6502's breakpoint where it resumes stops first, and continuing stops on the Z80's thread once the write
    // has finished, before the Z80's next instruction.
    const handBackWatch = await request("dataBreakpointInfo", { name: "z80:$E400", asAddress: true });
    await request("setDataBreakpoints", { breakpoints: [{ dataId: handBackWatch.dataId, accessType: "write" }] });
    await request("continue", { threadId: 4 });
    frame = await stoppedOn("instruction breakpoint", 1);
    assert.equal(frame.instructionPointerReference, resume);
    await request("setInstructionBreakpoints", { breakpoints: [] });
    await request("continue", { threadId: 1 });
    frame = await stoppedOn("data breakpoint", 4);
    assert.equal(frame.instructionPointerReference, "z80:0x0103");
    await request("setDataBreakpoints", { breakpoints: [] });

    // A Z80 call counts the Z80's T-states, which stop while the 6502 has the bus, and a 6502 call the Apple's cycles,
    // the Z80's time among them, each on its own CPU's stack. The Z80's call hands the bus to the 6502, which the
    // launch left at its reset handler; the soft entry vector warm-starts it at $0300, which points the output hook at
    // $0310 and prints ERR. The hook hands the bus back to the Z80, which returns and hands it back again.
    const handOff = [
        "        .cpu Z80",
        "start:  call io",
        "        ld [$E400],a",
        "spin:   jr spin",
        "io:     ld [$E400],a",
        "        ret"
    ];
    writeFileSync(second, handOff.join("\n") + "\n");
    const handOffLine = text => handOff.findIndex(entry => entry.includes(text)) + 1;
    events.length = 0;
    await request("launch", { machine: "apple2", model: "iiplus", softCard: 4, source: second, stopOnEntry: true, speed: "max" });
    await request("configurationDone");
    await stoppedOn("entry", 4);

    // LDA #$10, STA $36, LDA #$03, STA $37 (OutputHook) and JMP $FF2D (PrintError); at $0310, STA $C400 and RTS.
    const printer = [0xA9, 0x10, 0x85, 0x36, 0xA9, 0x03, 0x85, 0x37, 0x4C, 0x2D, 0xFF, 0, 0, 0, 0, 0, 0x8D, 0x00, 0xC4, 0x60];
    await request("writeMemory", { memoryReference: "0x0300", data: Buffer.from(printer).toString("base64") });
    await request("writeMemory", { memoryReference: "0x03F2", data: Buffer.from([0x00, 0x03, 0x03 ^ 0xA5]).toString("base64") });

    // PrintError's first JSR to CharacterOut, at $FF2F, returns to $FF32; the step from there ends its call.
    const print = (await request("disassemble", { memoryReference: "0xFF2F", instructionCount: 1 })).instructions[0];
    await request("setInstructionBreakpoints", { breakpoints: [{ instructionReference: "0xFF32" }] });
    await request("continue", { threadId: 4 });
    await stoppedOn("instruction breakpoint", 1);
    await request("setInstructionBreakpoints", { breakpoints: [] });
    await request("next", { threadId: 1, granularity: "instruction" });
    await stoppedOn("step", 1);
    const handedOff = (await request("retro/cycles")).calls;

    // CALL 17, LD 13 and RET 10, with the wait state that held the RET's fetch as the 6502 took the bus.
    assert.equal(handedOff.find(entry => entry.path === second && entry.line === handOffLine("call io"))?.cycles, 41);

    // JSR 6, CharacterOut's JMP 5, STA 4 and RTS 6, with the 11 cycles the 6502 waited while the Z80 had the bus.
    assert.equal(handedOff.find(entry => entry.path === print.location.path && entry.line === print.line)?.cycles, 32);

    // A reset, or a new card for the one taken out, while the Z80 is in a call drops the call uncounted: the Z80 starts
    // again from zero with SP at $FFFF. The 6502's warm start at $0300 gives it the bus, a JP at zero goes back to the
    // program, and its call counts afresh.
    const bumpCall = async () => (await request("retro/cycles")).calls
        .find(entry => entry.path === source && entry.line === line("call bump"))?.cycles;
    for (const swap of [false, true]) {
        events.length = 0;
        await request("launch", { machine: "apple2", model: "iiplus", softCard: 4, source, stopOnEntry: true, speed: "max" });
        await request("configurationDone");
        await stoppedOn("entry", 4);
        await request("writeMemory", { memoryReference: "0x0300", data: Buffer.from([0x8D, 0x00, 0xC4, 0x4C, 0x00, 0x03]).toString("base64") });
        await request("writeMemory", { memoryReference: "0x03F2", data: Buffer.from([0x00, 0x03, 0x03 ^ 0xA5]).toString("base64") });
        await request("writeMemory", { memoryReference: "z80:0x0000", data: Buffer.from([0xC3, 0x00, 0x01]).toString("base64") });
        await request("next", { threadId: 4 });
        await stoppedOn("step", 4);
        await request("next", { threadId: 4 });
        await stoppedOn("step", 4);
        await request("stepIn", { threadId: 4 });
        assert.equal((await stoppedOn("step", 4)).line, line("inc a"));
        if (swap) {
            await request("retro/hardware", { id: "slot4", action: "removeCard" });
            await request("retro/hardware", { id: "slot4", action: "addSoftCard" });
        } else {
            await request("retro/reset", {});
        }

        await request("setInstructionBreakpoints", { breakpoints: [{ instructionReference: "z80:0x0000" }] });
        await request("continue", { threadId: 1 });
        await stoppedOn("instruction breakpoint", 4);
        await request("setInstructionBreakpoints", { breakpoints: [] });
        await request("next", { threadId: 4, granularity: "instruction" });
        await stoppedOn("step", 4);
        assert.equal(await bumpCall(), undefined, swap ? "a new card" : "a reset");
        await request("setBreakpoints", { source: { path: source }, breakpoints: [{ line: line("ld [$E400],a") }] });
        await request("continue", { threadId: 4 });
        await stoppedOn("breakpoint", 4);
        await request("setBreakpoints", { source: { path: source }, breakpoints: [] });
        assert.equal(await bumpCall(), 31, swap ? "a new card" : "a reset");
    }

    // The Z80's first instruction once the 6502 gives the bus back, without a reset, is at a boundary: WAIT held its
    // opcode fetch before the read. The Z80's call hands the bus to the 6502, whose warm start at $0300 gives it back;
    // a breakpoint on the RET stops, and its line counts the RET's 10 T-states and the wait state.
    const resumed = [
        "        .cpu Z80",
        "start:  call io",
        "        nop",
        "spin:   jr spin",
        "io:     ld [$E400],a",
        "        ret"
    ];
    writeFileSync(second, resumed.join("\n") + "\n");
    const resumedLine = text => resumed.findIndex(entry => entry.includes(text)) + 1;
    events.length = 0;
    await request("launch", { machine: "apple2", model: "iiplus", softCard: 4, source: second, stopOnEntry: true, speed: "max" });
    await request("configurationDone");
    await stoppedOn("entry", 4);
    await request("writeMemory", { memoryReference: "0x0300", data: Buffer.from([0x8D, 0x00, 0xC4, 0x4C, 0x00, 0x03]).toString("base64") });
    await request("writeMemory", { memoryReference: "0x03F2", data: Buffer.from([0x00, 0x03, 0x03 ^ 0xA5]).toString("base64") });
    await request("setBreakpoints", { source: { path: second }, breakpoints: [{ line: resumedLine("ret") }] });
    await request("continue", { threadId: 4 });
    assert.equal((await stoppedOn("breakpoint", 4)).line, resumedLine("ret"));
    await request("setBreakpoints", { source: { path: second }, breakpoints: [{ line: resumedLine("nop") }] });
    await request("continue", { threadId: 4 });
    assert.equal((await stoppedOn("breakpoint", 4)).line, resumedLine("nop"));
    await request("setBreakpoints", { source: { path: second }, breakpoints: [] });
    await request("next", { threadId: 4, granularity: "instruction" });
    await stoppedOn("step", 4);
    const resumedCounts = await request("retro/cycles");
    assert.equal(resumedCounts.lines.find(entry => entry.path === second && entry.line === resumedLine("ret"))?.cycles, 11);
    assert.equal(resumedCounts.calls.find(entry => entry.path === second && entry.line === resumedLine("call io"))?.cycles, 41);

    // Counts cleared while the Z80 waits at the RET's fetch, its first T-state and the wait state run, count only the
    // RET's 9 T-states after the clear.
    events.length = 0;
    await request("launch", { machine: "apple2", model: "iiplus", softCard: 4, source: second, stopOnEntry: true, speed: "max" });
    await request("configurationDone");
    await stoppedOn("entry", 4);
    await request("writeMemory", { memoryReference: "0x0300", data: Buffer.from([0x8D, 0x00, 0xC4, 0x4C, 0x00, 0x03]).toString("base64") });
    await request("writeMemory", { memoryReference: "0x03F2", data: Buffer.from([0x00, 0x03, 0x03 ^ 0xA5]).toString("base64") });
    await request("setInstructionBreakpoints", { breakpoints: [{ instructionReference: "0x0300" }] });
    await request("continue", { threadId: 4 });
    await stoppedOn("instruction breakpoint", 1);
    await request("setInstructionBreakpoints", { breakpoints: [] });
    await request("retro/cycles", { clear: true });
    await request("setBreakpoints", { source: { path: second }, breakpoints: [{ line: resumedLine("nop") }] });
    await request("continue", { threadId: 1 });
    assert.equal((await stoppedOn("breakpoint", 4)).line, resumedLine("nop"));
    await request("setBreakpoints", { source: { path: second }, breakpoints: [] });
    const clearedCounts = await request("retro/cycles");
    assert.equal(clearedCounts.lines.find(entry => entry.path === second && entry.line === resumedLine("ret"))?.cycles, 9,
        "the RET's T-states after the clear");

    // The 6502 resumes beside the Z80 at an instruction that is observed as any other: the Monitor's MoveMemory
    // stores to $C400, giving the Z80 the bus, and resumes at its JSR, whose call counts. The Z80's EX writes $E500
    // and then the switch at $E4FF, and its last machine cycle's two internal T-states run beside the 6502's JSR.
    // The 6502's JSR starts at either half of an Apple cycle, as the Z80's T-states before it are even or odd.
    for (const odd of [false, true]) {
        const beside = [
            "        .cpu Z80",
            "start:  ld [$E400],a",
            "        ld sp,$E4FF",
            ...(odd ? ["        ld a,[hl]"] : []),
            "        ex [sp],hl",
            "spin:   jr spin"
        ];
        writeFileSync(second, beside.join("\n") + "\n");
        events.length = 0;
        await request("launch", { machine: "apple2", model: "iiplus", softCard: 4, source: second, stopOnEntry: true, speed: "max" });
        await request("configurationDone");
        await stoppedOn("entry", 4);

        // A1 = A2 = $0000 and A4 = $C400, Y = 0; JSR MoveMemory ($FE2C), then a loop at $0314.
        const mover = [0xA9, 0x00, 0x85, 0x3C, 0x85, 0x3D, 0x85, 0x3E, 0x85, 0x3F, 0x85, 0x42, 0xA8, 0xA9, 0xC4, 0x85, 0x43,
            0x20, 0x2C, 0xFE, 0x4C, 0x14, 0x03];
        await request("writeMemory", { memoryReference: "0x0300", data: Buffer.from(mover).toString("base64") });
        await request("writeMemory", { memoryReference: "0x03F2", data: Buffer.from([0x00, 0x03, 0x03 ^ 0xA5]).toString("base64") });
        const next = (await request("disassemble", { memoryReference: "0xFE30", instructionCount: 1 })).instructions[0];
        assert.match(next.instruction, /jsr/i);
        const exLine = counts => counts.lines.find(entry => entry.path === second && entry.line === beside.length - 1)?.cycles;
        const relaunch = async () => {
            events.length = 0;
            await request("launch", { machine: "apple2", model: "iiplus", softCard: 4, source: second, stopOnEntry: true, speed: "max" });
            await request("configurationDone");
            await stoppedOn("entry", 4);
            await request("writeMemory", { memoryReference: "0x0300", data: Buffer.from(mover).toString("base64") });
            await request("writeMemory", { memoryReference: "0x03F2", data: Buffer.from([0x00, 0x03, 0x03 ^ 0xA5]).toString("base64") });
        };

        // Run to the loop with nothing stopping the 6502 beside the Z80.
        await request("setInstructionBreakpoints", { breakpoints: [{ instructionReference: "0x0314" }] });
        await request("continue", { threadId: 4 });
        await stoppedOn("instruction breakpoint", 1);
        await request("setInstructionBreakpoints", { breakpoints: [] });
        const besideCounts = await request("retro/cycles");
        assert.ok(besideCounts.calls.find(entry => entry.path === next.location.path && entry.line === next.line)?.cycles > 0,
            JSON.stringify(besideCounts.calls));
        assert.equal(besideCounts.lines.find(entry => entry.path === next.location.path && entry.line === next.line)?.cycles, 6,
            `the JSR's line counts its 6 cycles, though it started beside the Z80 (${odd ? "odd" : "even"})`);
        assert.equal(besideCounts.lines.find(entry => entry.path === second && entry.line === 3)?.cycles, 11,
            "the Z80's LD after the 6502 gave the bus back counts, with its fetch's wait state");
        assert.equal(exLine(besideCounts), 19, "the Z80's EX counts its T-states beside the 6502 too");

        // A breakpoint on the JSR stops the 6502 as it starts beside the Z80; the Z80's EX still counts all its
        // T-states on its line, as it finishes on the 6502's steps after the stop.
        await relaunch();
        await request("setInstructionBreakpoints", { breakpoints: [{ instructionReference: "0xFE30" }] });
        await request("continue", { threadId: 4 });
        assert.equal((await stoppedOn("instruction breakpoint", 1)).instructionPointerReference, "0xFE30");
        await request("setInstructionBreakpoints", { breakpoints: [{ instructionReference: "0x0314" }] });
        await request("continue", { threadId: 1 });
        await stoppedOn("instruction breakpoint", 1);
        await request("setInstructionBreakpoints", { breakpoints: [] });
        const stoppedCounts = await request("retro/cycles");
        assert.equal(exLine(stoppedCounts), 19, "the Z80's EX counts all its T-states past the 6502's stop");
        assert.equal(stoppedCounts.lines.find(entry => entry.path === next.location.path && entry.line === next.line)?.cycles, 6);

        // Counts cleared at the JSR's stop, the EX part way run, go on to count the T-states the EX runs after it.
        await relaunch();
        await request("setInstructionBreakpoints", { breakpoints: [{ instructionReference: "0xFE30" }] });
        await request("continue", { threadId: 4 });
        await stoppedOn("instruction breakpoint", 1);
        const beforeClear = exLine(await request("retro/cycles"));
        assert.ok(beforeClear > 0 && beforeClear < 19, `the EX part way run at the JSR's stop: ${beforeClear}`);
        await request("retro/cycles", { clear: true });
        await request("setInstructionBreakpoints", { breakpoints: [{ instructionReference: "0x0314" }] });
        await request("continue", { threadId: 1 });
        await stoppedOn("instruction breakpoint", 1);
        await request("setInstructionBreakpoints", { breakpoints: [] });
        assert.equal(exLine(await request("retro/cycles")), 19 - beforeClear, "the EX's T-states after the clear");
    }

    // A source is the Z80's when a build for the 6502 would make it Z80 code, as .ifp02 around its .cpu does, and it
    // builds as that build would: code under the same .ifp02 is there.
    writeFileSync(second, ["        .ifp02", "        .cpu Z80", "start:  ld a,$12", "spin:   jr spin", "        .endif"]
        .join("\n") + "\n");
    events.length = 0;
    await request("launch", { machine: "apple2", model: "iiplus", softCard: 4, source: second, stopOnEntry: true, speed: "max" });
    await request("configurationDone");
    frame = await stoppedOn("entry", 4);
    assert.equal(frame.instructionPointerReference, "z80:0x0100");
    assert.equal(frame.line, 3);
    assert.equal((await request("evaluate", { expression: "[z80:$0100]", frameId: z80Frame })).result, "$3E (62)");

    if (!existsSync(cpm)) {
        console.log("SoftCard CP/M boot skipped: set RETROCORE_SOFTCARD_DISKS to the SoftCard CP/M disks.");
    } else {
        // CP/M: the 6502 boots the disk and hands the bus to the Z80, which starts at zero.
        events.length = 0;
        await request("launch", { machine: "apple2", model: "iiplus", softCard: 4, diskImage: cpm, stopOnEntry: false, speed: "max" });
        await request("setInstructionBreakpoints", { breakpoints: [{ instructionReference: "z80:0x0000" }] });
        await request("configurationDone");
        frame = await stoppedOn("instruction breakpoint", 4);
        assert.equal(frame.instructionPointerReference, "z80:0x0000");
        await request("setInstructionBreakpoints", { breakpoints: [] });
        await request("continue", { threadId: 4 });
        for (const end = performance.now() + 30000; !(await screen()).includes("A>");) {
            assert.ok(performance.now() < end, `CP/M's prompt never appeared:\n${await screen()}`);
            await new Promise(done => setTimeout(done, 200));
        }
    }

    console.log("SoftCard DAP integration passed.");
} catch (error) {
    console.error(error);
    process.exitCode = 1;
} finally {
    clearTimeout(timeout);
    close();
    if (existsSync(source)) unlinkSync(source);
    if (existsSync(second)) unlinkSync(second);
    if (failed()) {
        console.error(failed());
        process.exitCode = 1;
    }
}
