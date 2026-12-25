// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Model I DAP integration: boots Level II to READY, stops at a breakpoint in the SDK's Level II source with the
// Z80 call stack, saves and loads a program on tape, stops where RUN and CONT start and where the machine resets,
// boots NEWDOS/80 from a JV1 image when one is present, and debugs a Level I program on the BASIC thread.
// The ROMs are the host's choice: MAME's dumps from RETROCORE_TRS80_ROMS or the cache's trs80-roms/extract, or the
// SDK's build of the same chips, which the checks share; the last checks launch on stand-in dumps of their own.

import { resolve, join, relative, isAbsolute, sep } from "node:path";
import { readFileSync, existsSync, unlinkSync, statSync, writeFileSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir, homedir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const sdkRoms = join(root, "src", "Retrocore.Machines.Trs80", "Roms");
const level2 = join(sdkRoms, "Level2.asm");
const cache = process.env.RETROCORE_CACHE || join(homedir(), "Retrocore");
const dos = process.env.RETROCORE_TRS80_DOS ?? join(cache, "trs80-disks", "NEWDOS_80sssd_jv1.DSK");

// An image in the cache, which saves only as another file, or a read-only file mounts write-protected; any other
// mounts writable.
const within = relative(resolve(cache), resolve(dos));
const dosCached = within !== "" && within !== ".." && !within.startsWith(".." + sep) && !isAbsolute(within);
const dosLocked = existsSync(dos) && (dosCached || (statSync(dos).mode & 0o200) === 0);

const { request, event, events, fail, close, failure } = startDap(root);
let last = "";
const timeout = setTimeout(() => fail(new Error(`Model I DAP integration timed out; the screen was:
${last}`)), Number(process.env.RETROCORE_DAP_TIMEOUT ?? 240000));
const verbose = process.env.RETROCORE_DAP_VERBOSE === "1";
function phase(text) { if (verbose) console.log(`${new Date().toISOString()} ${text}`); }

// The line after a label: its first instruction.
function lineOf(label) {
    const lines = readFileSync(level2, "utf8").split(/\r?\n/);
    const index = lines.findIndex(line => line === `${label}:`);
    assert.ok(index >= 0, `${label} is in Level2.asm`);
    return index + 2;
}

// Waits for a running frame whose screen satisfies a test, while the machine runs.
async function screen(test, what) {
    phase(`waiting for ${what}`);
    drop("retro/frame");
    for (;;) {
        const frame = await event("retro/frame");
        last = `${frame.rows.join("\n")}\n(${frame.cycles} cycles)`;
        if (test(frame.rows.join("\n"))) return frame;
        if (!frame.running) throw new Error(`Stopped before ${what}.`);
    }
}

// Whether a queued retro/devices event showed a device in a state, such as a drive reading.
function sawDevice(id, test) {
    return events.some(message => message.event === "retro/devices"
        && message.body.devices.some(device => device.id === id && test(device)));
}

// Forgets queued events of a kind, so a wait sees only what happens next.
function drop(name) {
    for (let index = events.length - 1; index >= 0; index--) {
        if (events[index].event === name) events.splice(index, 1);
    }
}

// Waits for the cassette motor to go on and then off.
async function tape() {
    phase("waiting for the tape");
    drop("retro/media");
    let on = false;
    for (;;) {
        const media = await event("retro/media");
        last = (await request("retro/display")).rows.join("\n");
        if (media.cassette.motor) on = true;
        else if (on) return;
    }
}

async function type(text) {
    for (const character of text) await request("retro/key", { code: character === "\r" ? 13 : character.charCodeAt(0) });
}

async function launch(args, filters) {
    events.length = 0;
    phase("launching");
    // Each launch waits for its own configurationDone, so its filters are set after the launch and before that.
    await request("launch", { machine: "trs80-model1", sdkRoms, stopOnEntry: false, speed: "max", ...args });
    await request("setExceptionBreakpoints", { filters: filters ?? [] });
    phase("launched");
    await request("configurationDone");
    phase("configured");
}

// Waits for a stop, checking its reason, thread and description, and returns the top frame on that thread.
async function stoppedAt(reason, threadId, description) {
    const stopped = await event("stopped");
    assert.equal(stopped.reason, reason);
    assert.equal(stopped.threadId, threadId);
    assert.equal(stopped.description ?? undefined, description);
    return (await request("stackTrace", { threadId })).stackFrames[0];
}

// Waits for the debug console to say something, while the machine runs.
async function consoleSays(pattern) {
    phase(`waiting for the console to say ${pattern}`);
    for (;;) {
        const output = await event("output");
        if (pattern.test(output.output)) return output.output;
    }
}

const cassette = join(tmpdir(), `retrocore-${process.pid}.cas`);
const levelOneTape = join(tmpdir(), `retrocore-${process.pid}-level1.cas`);
const levelOneImage = join(tmpdir(), `retrocore-${process.pid}-level1.bin`);
const levelOneFile = join(tmpdir(), `retrocore-${process.pid}.level1.bas`);
const levelTwoFile = join(tmpdir(), `retrocore-${process.pid}.level2.bas`);
const otherRoms = mkdtempSync(join(tmpdir(), "retrocore-level1-"));
try {
    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    phase("initialized");

    // Boot: Level II asks the memory size, and ENTER sizes all 48K.
    await launch({});
    await screen(text => text.includes("MEM SIZE?"), "MEM SIZE?");
    await type("\r");
    await screen(text => text.includes("READY"), "READY");
    assert.equal((await request("threads")).threads[0].name, "Model I Z80");
    let hardware = Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
    assert.deepEqual(Object.keys(hardware), ["model", "rom", "memory", "cassette", "expansion", "printer", "disk", "lowercase"]);
    assert.match(hardware.rom.value, /^Level II BASIC 1\.3(, from the SDK's sources)?$/);
    assert.equal(hardware.memory.value, "48 KB");
    assert.equal(hardware.expansion.value, "installed");
    assert.equal(hardware.disk.value, "none", "no disks, so no controller");
    assert.deepEqual(hardware.cassette.devices, ["cassette"]);

    // Speed: 1x keeps to the Model I's 1.774 MHz clock, 2x runs twice as many cycles, and the running frames carry
    // what the host measures. The rest of the script runs at max.
    const clock = 1_774_080;
    const rate = async () => {
        const start = (await request("retro/display")).cycles;
        const time = performance.now();
        await new Promise(resolve => setTimeout(resolve, 1500));
        return ((await request("retro/display")).cycles - start) / ((performance.now() - time) / 1000) / clock;
    };
    // Other scripts run beside this one on CI, and a busy computer can hold the machine back for a while. So a speed
    // that is off is measured again; a wrong clock, or a computer that stays too busy, is off every time.
    let single;
    let double;
    for (let attempt = 0; attempt < 5; attempt++) {
        assert.deepEqual(await request("retro/speed", { speed: 1 }), { speed: 1 });
        single = await rate();
        await request("retro/speed", { speed: 2 });
        double = await rate();
        if (single > 0.85 && single < 1.15 && double / single > 1.7 && double / single < 2.3) break;
    }
    assert.ok(single > 0.85 && single < 1.15, `1x ran at ${single.toFixed(2)}x the clock`);
    assert.ok(double / single > 1.7 && double / single < 2.3, `2x ran ${(double / single).toFixed(2)} times as fast as 1x`);
    drop("retro/frame");
    let measured;
    while (typeof (measured = (await event("retro/frame")).speed).actual !== "number") { /* the first half second */ }
    // Each frame reports the speed, so these are some seconds of them.
    for (let frame = 0; frame < 300 && !(measured.actual > 1.7 && measured.actual < 2.3); frame++) {
        const { speed } = await event("retro/frame");
        if (typeof speed?.actual === "number") measured = speed;
    }
    assert.equal(measured.setting, 2);
    assert.ok(measured.actual > 1.7 && measured.actual < 2.3, `the frame reported ${measured.actual}x`);
    assert.ok(Math.abs(measured.hertz - measured.actual * clock) < clock / 100);
    await assert.rejects(request("retro/speed", { speed: 3 }), /speed must be 1, 2, 4, 8 or "max"/);
    assert.deepEqual(await request("retro/speed", { speed: "max" }), { speed: "max" });

    // At READY the picture holds still, so running frames leave out its pixels; a stop always sends them.
    drop("retro/frame");
    const still = [];
    while (still.length < 4) still.push(await event("retro/frame"));
    assert.ok(still.every(frame => frame.running), "the frames are from the running machine");
    assert.ok(still.slice(1).every(frame => frame.video.pixels === undefined), "a still picture is sent once");
    assert.equal(still[0].video.width, 384);
    await request("pause", { threadId: 1 });
    await event("stopped");
    const paused = await event("retro/frame");
    assert.equal(paused.running, false);
    assert.equal(Buffer.from(paused.video.pixels, "base64").length, 384 * 192 * 4);
    await request("continue", { threadId: 1 });

    // A breakpoint in a ROM routine: each echoed key reaches DISPLAY_CHAR through OUTDO's CALL.
    const display = lineOf("DISPLAY_CHAR");
    const set = await request("setBreakpoints", { source: { path: level2 }, breakpoints: [{ line: display }] });
    assert.equal(set.breakpoints[0].verified, true);
    await type("A");
    let stopped = await event("stopped");
    assert.equal(stopped.reason, "breakpoint");
    let stack = await request("stackTrace", { threadId: 1 });
    assert.equal(stack.stackFrames[0].line, display);
    assert.equal(stack.stackFrames[0].name, "DISPLAY_CHAR");
    assert.ok(stack.totalFrames >= 2, "the caller is on the call stack");
    const caller = stack.stackFrames[1];
    assert.equal(caller.source.path.toLowerCase(), level2.toLowerCase());
    assert.equal((await request("evaluate", { expression: "A" })).result, "$41 (65)");
    const scopes = await request("scopes", { frameId: 1 });
    const registers = await request("variables", { variablesReference: scopes.scopes[0].variablesReference });
    assert.ok(registers.variables.some(variable => variable.name === "HL"));
    await request("stepOut", { threadId: 1 });
    assert.equal((await event("stopped")).reason, "step");
    stack = await request("stackTrace", { threadId: 1 });
    assert.equal(stack.stackFrames[0].name, caller.name, "step out returns to the caller");
    await request("setBreakpoints", { source: { path: level2 }, breakpoints: [] });
    await request("continue", { threadId: 1 });

    // Pasting counts what the Model I has no key for, such as a bracket, as left out.
    assert.deepEqual(await request("retro/type", { text: "[" }), { typed: 0, skipped: 1 });

    // A cassette: CSAVE records onto a tape whose file is written blank as the recording starts; the recording is a
    // changed tape, which an eject holds back until it is saved, and CLOAD reads it back.
    await type("\r10 PRINT \"SAVED\";6*7\r");
    await screen(text => text.includes("10 PRINT \"SAVED\";6*7"), "the typed line");
    await request("retro/media", { device: "cassette", action: "record", path: cassette });
    drop("retro/devices");
    await type("CSAVE \"A\"\r");
    await tape();
    assert.ok(sawDevice("cassette", device => device.transport.mode === "recording" && device.activity === "writing"),
        "the cassette showed as writing while CSAVE ran");
    const recorder = (await request("retro/devices")).devices.find(device => device.id === "cassette");
    assert.equal(recorder.media.changed, true, JSON.stringify(recorder.media));
    assert.deepEqual(recorder.saveFormats, ["cas"]);
    assert.equal((await request("retro/media", { device: "cassette", action: "eject" })).outcome, "changed", "a changed medium is asked about, not lost");
    const held = await request("retro/device", { id: "cassette", action: "eject" });
    assert.equal(held.outcome, "changed", JSON.stringify(held));
    const saved = await request("retro/device", { id: "cassette", action: "save", generation: held.generation });
    assert.equal(saved.outcome, "saved", JSON.stringify(saved));
    await request("retro/media", { device: "cassette", action: "eject" });
    assert.ok(readFileSync(cassette).includes(0xA5), "the recording is saved, with its sync byte");
    await screen(text => /CSAVE "A"\s*\n\s*READY/.test(text), "CSAVE's READY");
    // BASIC does not scan the keyboard while it carries out a command, so each command waits for READY. NEW
    // clears the screen first.
    await type("NEW\r");
    await screen(text => text.startsWith("READY") && !text.includes("CSAVE"), "NEW's READY");
    await request("retro/media", { device: "cassette", action: "insert", path: cassette });
    await type("CLOAD \"A\"\r");
    await tape();
    await screen(text => /CLOAD "A"\s*\n\s*READY/.test(text), "CLOAD's READY");
    await type("RUN\r");
    // READY too: a frame can show the output before the program ends, and the end-of-program stop set next would
    // then stop it, with no frame to wait on.
    await screen(text => /SAVED 42\s*\n\s*READY/.test(text), "the loaded program's output and READY");

    // BASIC program start stops on the BASIC thread at the first statement RUN runs, and where CONT resumes.
    await request("setExceptionBreakpoints", { filters: ["machineReset", "basicStart", "basicStop"] });
    await type("NEW\r");
    await screen(text => /^READY\s*\n>/.test(text), "NEW's prompt before RUN");
    for (const line of ["10 A=1", "20 STOP", "30 A=3"]) {
        await type(`${line}\r`);
        await screen(text => text.includes(`>${line}`), line);
    }
    await type("RUN\r");
    assert.equal((await stoppedAt("breakpoint", 2, "RUN starts at 10.")).name, "10: A=1");
    await request("continue", { threadId: 2 });
    assert.equal((await event("stopped")).description, "STOP in 20.");
    await request("continue", { threadId: 2 });
    await screen(text => text.includes("BREAK IN 20"), "the STOP's BREAK");
    await type("CONT\r");
    assert.equal((await stoppedAt("breakpoint", 2, "CONT resumes at 30.")).name, "30: A=3");
    await request("setExceptionBreakpoints", { filters: ["machineReset"] });
    await request("continue", { threadId: 2 });
    await new Promise(resolve => setTimeout(resolve, 300));

    // The reset button raises the Z80's NMI: Machine reset stops at its handler, once, and BASIC restarts with the
    // program kept, as no disk controller answers.
    await request("retro/reset");
    const nmi = await stoppedAt("breakpoint", 1, "The machine reset.");
    assert.equal(nmi.name, "NMI");
    assert.equal(nmi.line, lineOf("NMI"));
    await request("continue", { threadId: 1 });
    await type("PRINT 77*2\r");
    await screen(text => text.includes("154"), "BASIC answering after the reset");
    await type("LIST\r");
    await screen(text => /LIST[\s\S]*30 A=3/.test(text), "the program kept through the reset");
    await request("setExceptionBreakpoints", { filters: [] });

    // A disks value that is not a list, or an entry that is neither a path nor null, is refused, rather than
    // launching with the drives empty.
    await assert.rejects(request("launch", { machine: "trs80-model1", sdkRoms, disks: dos }), /disks must be a list/);
    await assert.rejects(
        request("launch", { machine: "trs80-model1", sdkRoms, disks: [null, { path: dos }] }),
        /disks\[1\] must be an image's path/);

    // Machine reset stops as the machine powers on, at the ROM's first instruction.
    await launch({}, ["machineReset"]);
    const powerOn = await stoppedAt("breakpoint", 1, "The machine reset as it powered on.");
    assert.equal(powerOn.source.path.toLowerCase(), level2.toLowerCase());
    assert.equal((await request("evaluate", { expression: "PC" })).result, "$0 (0)");
    await request("continue", { threadId: 1 });
    await screen(text => text.includes("MEM SIZE?"), "MEM SIZE? after the power-on stop");

    // A Z80 source: stepping into its ROM call goes into Level2.asm, and stepping out comes back.
    const hello = join(root, "sample", "trs80", "hello.asm");
    const call = readFileSync(hello, "utf8").split(/\r?\n/).findIndex(line => line.trim() === "CALL DISPLAY_CHAR") + 1;

    // Without stopOnEntry, Machine reset stops a loaded program at its entry; with it, the entry stop is the only one.
    await launch({ source: hello }, ["machineReset"]);
    const entry = await stoppedAt("breakpoint", 1, "The machine reset as it powered on, and is at the program's entry.");
    assert.equal(entry.source.path.toLowerCase(), hello.toLowerCase());
    events.length = 0;
    await request("launch", { machine: "trs80-model1", sdkRoms, source: hello, stopOnEntry: true, speed: "max" });
    assert.equal((await request("setBreakpoints", { source: { path: hello }, breakpoints: [{ line: call }] })).breakpoints[0].verified, true);
    await request("setExceptionBreakpoints", { filters: ["machineReset"] });
    await request("configurationDone");
    assert.equal((await event("stopped")).reason, "entry");
    await request("continue", { threadId: 1 });
    assert.equal((await event("stopped")).reason, "breakpoint");
    assert.equal((await request("evaluate", { expression: "A" })).result, "$48 (72)");
    await request("stepIn", { threadId: 1 });
    assert.equal((await event("stopped")).reason, "step");
    stack = await request("stackTrace", { threadId: 1 });
    assert.equal(stack.stackFrames[0].name, "DISPLAY_CHAR");
    assert.equal(stack.stackFrames[0].source.path.toLowerCase(), level2.toLowerCase());
    assert.equal(stack.stackFrames[1].line, call);
    await request("stepOut", { threadId: 1 });
    assert.equal((await event("stopped")).reason, "step");
    stack = await request("stackTrace", { threadId: 1 });
    assert.equal(stack.stackFrames[0].source.path.toLowerCase(), hello.toLowerCase());
    assert.equal(stack.stackFrames[0].line, call + 1);
    await request("setBreakpoints", { source: { path: hello }, breakpoints: [] });
    await request("setExceptionBreakpoints", { filters: [] });
    await request("continue", { threadId: 1 });
    await screen(text => text.includes("HELLO FROM THE Z80"), "the sample's message");

    // A DOS from a JV1 image, through the Percom doubler NEWDOS/80 expects.
    if (existsSync(dos)) {
        await launch({ doubler: "percom", disks: [dos] });
        await screen(text => text.includes("NEWDOS/80 READY"), "NEWDOS/80 READY");

        // The devices: the cassette, four drives and the Expansion Interface's printer, drive 0 holding the image and
        // seen reading as it booted.
        let devices = (await request("retro/devices")).devices;
        assert.deepEqual(devices.map(device => device.id), ["cassette", "disk0", "disk1", "disk2", "disk3", "printer"]);
        hardware = Object.fromEntries((await request("retro/devices")).hardware.map(row => [row.id, row]));
        assert.equal(hardware.disk.value, "FD1771, with a Percom doubler");
        assert.deepEqual(hardware.disk.devices, ["disk0", "disk1", "disk2", "disk3"]);
        const drive = devices[1];
        assert.equal(drive.kind, "floppyDrive");
        assert.match(drive.controller, /Percom/);
        assert.deepEqual(drive.operations, ["insert", "eject", "writeProtect", "save"]);
        assert.deepEqual(drive.saveFormats, ["jv3", "dmk", "imd", "dsk", "jv1", "hfe"]);
        assert.equal(drive.media.format, "JV1");
        assert.equal(drive.media.label.toLowerCase(), resolve(dos).toLowerCase());
        assert.equal(drive.media.writeProtected, dosLocked);
        assert.equal(devices[2].media, null);
        assert.ok(sawDevice("disk0", device => device.activity === "reading" && device.head.selected && device.head.motor),
            "drive 0 showed as reading while NEWDOS booted");
        assert.ok(sawDevice("disk0", device => device.head.track > 0), "drive 0's head moved off track 0");
        devices = (await request("retro/device", { id: "disk0", action: "writeProtect", writeProtected: !dosLocked }))
            .devices;
        assert.equal(devices[1].media.writeProtected, !dosLocked);

        await type("DIR 0\r");
        await screen(text => text.includes("SUPERZAP/CMD"), "the directory");
        const media = await request("retro/media", { device: "disk", action: "eject", drive: 0 });
        assert.equal(media.disks[0].mounted, false);
        assert.equal((await request("retro/devices")).devices[1].media, null);
        await assert.rejects(
            request("retro/device", { id: "cassette", action: "writeProtect", writeProtected: true }),
            /does not support/);
    } else {
        console.log(`Skipped the DOS boot: ${dos} is missing.`);
    }

    // The lowercase modification boots with the lowercase kit's character generator from the SDK.
    await launch({ lowercase: true });
    await screen(text => text.includes("MEM SIZE?"), "MEM SIZE? with the lowercase kit");

    // At real speed, the fast cassette runs the machine as fast as it can while the motor turns, so the tape loads in
    // a fraction of its playing time; the boot and typing still run at the machine's clock.
    await launch({ speed: 1, cassette });
    await screen(text => text.includes("MEM SIZE?"), "MEM SIZE? at real speed");
    await type("\r");
    await screen(text => text.includes("READY"), "READY at real speed");
    await type("CLOAD \"A\"\r");
    const start = performance.now();
    await tape();
    const seconds = (performance.now() - start) / 1000;
    const playing = statSync(cassette).size * 8 * 0.002;
    // Paced to the clock the load cannot beat the tape's playing time, so beating it shows the acceleration even
    // on a loaded machine.
    assert.ok(seconds < playing * 0.9, `the fast cassette loaded in ${seconds.toFixed(1)} s, not faster than the tape's ${playing.toFixed(1)} s`);
    await screen(text => /CLOAD "A"\s*\n\s*READY/.test(text), "the fast CLOAD's READY");

    // A tape for the other Level goes in, and the console and the cassette's media say once that the ROM cannot
    // read it: Level II's recording in Level I, put back by a saved machine as a change of ROM's restart does it, and
    // a Level I tape put in Level II.
    await launch({ rom: "level1", machineState: { media: { cassette: { path: cassette, writeProtected: true } } } });
    await screen(text => text.includes("READY"), "Level I's READY");
    await consoleSays(/Cassette: .*\.cas: This tape was recorded by Level II BASIC \(500 baud\); Level I can't read it\. Switch the ROM to Level II\./);
    let deck = (await request("retro/devices")).devices.find(device => device.id === "cassette");
    assert.equal(deck.media?.label, cassette, "the saved machine's tape is in Level I's deck");
    assert.equal(deck.media.contents, "Level II BASIC program (500 baud)");
    assert.match(deck.media.warning, /Level I can't read it/);
    await type("PRINT 6*7\r");
    await screen(text => text.includes("42"), "Level I running with the tape in");
    assert.equal(events.filter(message => message.event === "output" && /can't read it/.test(message.body.output)).length, 0,
        "the warning is said once");

    writeFileSync(levelOneTape, Buffer.from([...new Array(128).fill(0), 0xA5, 0x42, 0x00, 0x42, 0x02, 0x0D, 0x0D, 0xE6]));
    await launch({});
    await screen(text => text.includes("MEM SIZE?"), "MEM SIZE? before the Level I tape");
    await request("retro/media", { device: "cassette", action: "insert", path: levelOneTape });
    await consoleSays(/This tape was recorded by Level I BASIC \(250 baud\); Level II can't read it\. Switch the ROM to Level I\./);
    deck = (await request("retro/devices")).devices.find(device => device.id === "cassette");
    assert.equal(deck.media.contents, "Level I tape (250 baud)");
    await request("retro/media", { device: "cassette", action: "insert", path: cassette });
    deck = (await request("retro/devices")).devices.find(device => device.id === "cassette");
    assert.deepEqual([deck.media.contents, deck.media.warning], ["Level II BASIC program (500 baud)", undefined], "Level II's own tape is fine");

    // Level I has a BASIC thread: BASIC program start stops where RUN starts, a step goes to the statement after a
    // colon, a line breakpoint stops in a GOSUB with its caller below, the variables read in Level I's formats, and
    // STOP stops where it is. The program goes out to a Level I tape and back in.
    await launch({ rom: "level1", ramKilobytes: 16 }, ["basicStart", "basicStop", "basicErrors"]);
    await screen(text => text.includes("READY"), "Level I's READY for its BASIC thread");
    assert.deepEqual((await request("threads")).threads.map(thread => thread.name), ["Model I Z80", "BASIC"]);
    const document = (await request("retro/basic/document", { base: "retrocore-basic://trs80/" })).uri;
    assert.match(document, /Program\.level1\.bas$/);
    const levelOneProgram = "10 A=5\n20 P. A*2: B=A+1\n30 GOSUB 100\n40 STOP\n100 A(2)=B: RETURN\n";
    const written = await request("retro/basic/write", { text: levelOneProgram });
    assert.equal(written.success, true, JSON.stringify(written.diagnostics));
    let basic = await request("retro/basic/program");
    assert.deepEqual([basic.dialect, basic.displayName, basic.text], ["level1", "Level I BASIC", levelOneProgram]);
    const bound = await request("setBreakpoints", { source: { path: document }, breakpoints: [{ line: 5 }] });
    assert.equal(bound.breakpoints[0].verified, true, JSON.stringify(bound.breakpoints[0]));
    await type("RUN\r");
    assert.equal((await stoppedAt("breakpoint", 2, "RUN starts at 10.")).name, "10: A=5");
    await request("next", { threadId: 2 });
    assert.equal((await stoppedAt("step", 2, undefined)).name, "20: P. A*2");
    await request("next", { threadId: 2 });
    assert.equal((await stoppedAt("step", 2, undefined)).name, "20: B=A+1");
    await request("continue", { threadId: 2 });
    await stoppedAt("breakpoint", 2, undefined);
    const inside = (await request("stackTrace", { threadId: 2 })).stackFrames;
    assert.deepEqual(inside.map(frame => frame.name), ["100: A(2)=B", "30: GOSUB 100 (GOSUB)"]);
    assert.equal(inside[0].source.path, document);
    const basicScopes = Object.fromEntries((await request("scopes", { frameId: inside[0].id })).scopes
        .map(scope => [scope.name, scope.variablesReference]));
    const values = Object.fromEntries((await request("variables", { variablesReference: basicScopes.Variables })).variables
        .map(item => [item.name, item.value]));
    assert.deepEqual([values.A, values.B], ["5", "6"]);
    const evaluate = async expression => (await request("evaluate", { expression, frameId: inside[0].id, context: "watch" })).result;
    assert.equal(await evaluate("A*2+B"), "16");
    await request("setBreakpoints", { source: { path: document }, breakpoints: [] });
    await request("continue", { threadId: 2 });
    await stoppedAt("exception", 2, "STOP in 40.");
    assert.equal(await evaluate("A(2)"), "6");
    await request("continue", { threadId: 2 });
    await screen(text => text.includes("BREAK AT 40"), "Level I's BREAK AT");

    await request("retro/basic/export", { path: levelOneTape, format: "tape" });
    assert.equal((await request("retro/basic/write", { text: "10 P. 1\n" })).success, true);
    await request("retro/basic/import", { path: levelOneTape });
    basic = await request("retro/basic/program");
    assert.equal(basic.text, levelOneProgram, "the program came back from its Level I tape");

    // A Level I image has no zero byte when its line numbers have none, as from 1000 up; it imports as an image.
    const numbered = "1000 P. 1\n1010 GOTO 1000\n";
    assert.equal((await request("retro/basic/write", { text: numbered })).success, true);
    await request("retro/basic/export", { path: levelOneImage, format: "tokenized" });
    assert.ok(!readFileSync(levelOneImage).includes(0), "the image has no zero byte");
    assert.equal((await request("retro/basic/write", { text: "10 P. 1\n" })).success, true);
    await request("retro/basic/import", { path: levelOneImage });
    assert.equal((await request("retro/basic/program")).text, numbered, "the image came back as Level I lines");

    // An error in a DATA item that READ is taking stops in the READ's line: Level I's current line is 0 while it reads
    // the item, and the READ line is on the stack.
    assert.equal((await request("retro/basic/write", { text: "10 READ A\n20 P. A\n30 DATA 1+\n" })).success, true);
    await type("RUN\r");
    await stoppedAt("breakpoint", 2, "RUN starts at 10.");
    await request("continue", { threadId: 2 });
    assert.equal((await stoppedAt("exception", 2, "WHAT? in 10 (code 2).")).name, "10: READ A");
    const z80 = (await request("stackTrace", { threadId: 1 })).stackFrames[0];
    const readStored = /\((\d+)\)/.exec((await request("evaluate", { expression: "READ_STORED", frameId: z80.id, context: "watch" })).result)[1];
    await request("continue", { threadId: 2 });
    await screen(text => text.includes("WHAT?"), "Level I's WHAT? for the DATA item");

    // After STOP the stack keeps the FOR loops saved; one whose limit is READ_STORED's address, with its line above
    // it, is not taken for READ's frame, so BASIC at the prompt is not running.
    const loops = `10 FOR I=1 TO ${readStored}\n20 FOR J=1 TO 2\n30 STOP\n`;
    assert.equal((await request("retro/basic/write", { text: loops })).success, true);
    await type("RUN\r");
    await stoppedAt("breakpoint", 2, "RUN starts at 10.");
    await request("continue", { threadId: 2 });
    await stoppedAt("exception", 2, "STOP in 30.");
    await request("continue", { threadId: 2 });
    await screen(text => text.includes("BREAK AT 30"), "Level I's BREAK AT in the loops");
    assert.equal((await request("retro/basic/program")).running, false, "BASIC is at its prompt");

    // A basic launch of a Level I file loads it into Level I and stops at its first statement, in the file; a Level
    // II file is refused.
    writeFileSync(levelOneFile, "10 A=5\n20 P. A*2\n30 END\n");
    await launch({ rom: "level1", basic: levelOneFile, stopOnEntry: true });
    const fileEntry = await stoppedAt("entry", 2, undefined);
    assert.deepEqual([fileEntry.name, fileEntry.source?.path, fileEntry.line], ["10: A=5", levelOneFile, 1]);
    writeFileSync(levelTwoFile, "10 PRINT 1\n");
    await assert.rejects(request("launch", { machine: "trs80-model1", sdkRoms, rom: "level1", basic: levelTwoFile }),
        /is Level II BASIC, and the machine runs Level I BASIC/);

    // A level1.rom dump that is not the SDK's build gets no BASIC thread, as Level1.asm's addresses are not its own.
    // The stand-in is a jump to itself, at $0000.
    const standIn = Buffer.alloc(0x1000);
    standIn.set([0x18, 0xFE]);
    writeFileSync(join(otherRoms, "level1.rom"), standIn);
    await launch({ rom: "level1", romDirectory: otherRoms }, ["basicStart"]);
    assert.deepEqual((await request("threads")).threads.map(thread => thread.name), ["Model I Z80"]);

    // So does a Level II dump that has 1.3's power-up message, MEM SIZE at $0105, but not 1.3's bytes.
    const levelTwo = Buffer.alloc(0x3000);
    levelTwo.set([0x18, 0xFE]);
    levelTwo.write("MEM SIZE\0", 0x0105, "latin1");
    writeFileSync(join(otherRoms, "rom-a_alt.z1"), levelTwo.subarray(0, 0x1000));
    writeFileSync(join(otherRoms, "rom-b_alt.z2"), levelTwo.subarray(0x1000, 0x2000));
    writeFileSync(join(otherRoms, "rom-c_alt.z3"), levelTwo.subarray(0x2000, 0x3000));
    await launch({ romDirectory: otherRoms }, ["basicStart"]);
    assert.deepEqual((await request("threads")).threads.map(thread => thread.name), ["Model I Z80"]);
    const romRow = async () => (await request("retro/devices")).hardware.find(row => row.id === "rom").value;
    assert.equal(await romRow(), "Level II BASIC 1.3", "the message names the revision");

    // A Level II dump with neither revision's message is named without one.
    writeFileSync(join(otherRoms, "rom-a_alt.z1"), levelTwo.fill(0, 0x0105, 0x0111).subarray(0, 0x1000));
    await launch({ romDirectory: otherRoms }, ["basicStart"]);
    assert.equal(await romRow(), "Level II BASIC");

    await request("disconnect");
    console.log("Model I DAP passed: boot to READY, a Level II source breakpoint with the Z80 call stack, a cassette round trip, RUN and CONT stops, the reset button, power-on and entry stops, 1x and 2x speed, stepping from a Z80 source into Level2.asm"
        + (existsSync(dos) ? ", a NEWDOS/80 boot" : "") + ", a fast cassette load at real speed, tapes for the other Level warned of, and Level I's BASIC thread: RUN's start, steps, a line breakpoint in a GOSUB, its variables, STOP, a Level I tape round trip, an error in a DATA item, a Level I file's basic launch, no BASIC thread for another Level I or Level II ROM, and a Level II ROM named without a revision when it has neither message.");
} finally {
    clearTimeout(timeout);
    close();
    for (const file of [cassette, levelOneTape, levelOneImage, levelOneFile, levelTwoFile]) if (existsSync(file)) unlinkSync(file);
    rmSync(otherRoms, { recursive: true, force: true });
}
if (failure()) throw failure();
