// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Sol-20 and Sol-10 DAP integration: verifies launching without dumps reports a clear missing-ROM error, launches both
// sol20 and sol10 using either RETROCORE_SOL_ROMS or SOLOS assembled from Sdk/Roms/Sol/Solos.asm, stops at a breakpoint
// in SOLOS with Solos.asm names in disassemble and stackTrace, checks retro/frame (576x208, 64x16 rows), Chips hardware
// variables, retro/media (cassette1, cassette2, printer, serial including SAVE and GET over a recorded .wav), and warm
// reset.

import { execFileSync } from "node:child_process";
import { resolve, join } from "node:path";
import { mkdirSync, mkdtempSync, existsSync, copyFileSync, readFileSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const debugDll = join(root, "artifacts", "AnyCPU", "Release", "Retrocore.Debug", "net11.0", "Retrocore.Debug.dll");
const workDir = mkdtempSync(join(tmpdir(), "retrocore-sol-dap-"));
const emptyRoms = join(workDir, "empty-roms");
const romDir = join(workDir, "roms");
const solosPath = join(romDir, "solos.bin");
const tapeWav = join(workDir, "sol-save.wav");
const printerFile = join(workDir, "printer.txt");
const serialFile = join(workDir, "serial.txt");

const { request, event, events, fail, close, failure } = startDap(root);
let last = "";
const timeout = setTimeout(() => fail(new Error(`Sol DAP integration timed out; the screen was:\n${last}`)),
    Number(process.env.RETROCORE_DAP_TIMEOUT ?? 120000));

function drop(name) {
    for (let index = events.length - 1; index >= 0; index--) {
        if (events[index].event === name) events.splice(index, 1);
    }
}

const text = frame => frame.rows.map(row => row.trimEnd()).join("\n");

async function screen(predicate, what) {
    drop("retro/frame");
    for (;;) {
        const frame = await event("retro/frame");
        last = `${text(frame)}\n(${frame.cycles} cycles)`;
        if (predicate(text(frame))) return frame;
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
    for (const character of line) {
        await request("retro/key", { code: character.charCodeAt(0) });
    }
}

function prepareSolosRom() {
    mkdirSync(emptyRoms, { recursive: true });
    mkdirSync(romDir, { recursive: true });
    const envDir = process.env.RETROCORE_SOL_ROMS;
    if (envDir && existsSync(join(envDir, "solos.bin"))) {
        copyFileSync(join(envDir, "solos.bin"), solosPath);
        return;
    }

    const source = join(root, "artifacts", "AnyCPU", "Release", "Retrocore.Debug", "net11.0", "Sdk", "Roms", "Sol", "Solos.asm");
    execFileSync("dotnet", [debugDll, "--assemble", source, solosPath, "--cpu", "I8080", "--origin", "0xC000"], {
        stdio: "inherit"
    });
    // --assemble pads native output to the end of the 64 KB address space; trim to the 2 KB personality module window.
    const assembled = readFileSync(solosPath);
    assert.ok(assembled.length >= 0x800, `expected at least 2048 bytes, got ${assembled.length}`);
    writeFileSync(solosPath, assembled.subarray(0, 0x800));
}

try {
    prepareSolosRom();
    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });

    // Launching without dumps reports a clear missing-ROM error.
    await assert.rejects(
        () => request("launch", { machine: "sol", model: "sol20", romDirectory: emptyRoms }),
        error => /solos\.bin/i.test(error.message) && /romDirectory/i.test(error.message));

    // Launch Sol-20 and stop at Commands::Prompt ($C2F1) to verify SOLOS disassembly symbols and stack trace.
    await request("launch", {
        machine: "sol",
        model: "sol20",
        romDirectory: romDir,
        stopOnEntry: true,
        speed: "max"
    });
    await request("setExceptionBreakpoints", { filters: [] });
    const promptBp = await request("setFunctionBreakpoints", {
        breakpoints: [{ name: "Commands::Prompt" }]
    });
    assert.equal(promptBp.breakpoints[0].verified, true);
    await request("configurationDone");
    assert.equal((await event("stopped")).reason, "entry");
    assert.equal((await request("threads")).threads[0].name, "Sol-20 8080A");

    await request("continue", { threadId: 1 });
    assert.equal((await event("stopped")).reason, "function breakpoint");
    const stack = await request("stackTrace", { threadId: 1 });
    assert.match(stack.stackFrames[0].name, /Prompt/i);
    const disasm = await request("disassemble", { memoryReference: "0xC000", instructionCount: 6 });
    assert.ok(disasm.instructions.some(inst => inst.symbol && /Start|Restart/i.test(inst.symbol)),
        "expected Solos.asm symbols in disassembly");

    // Check Chips scope (hardware/port state variables).
    const scopes = await request("scopes", { frameId: stack.stackFrames[0].id });
    const chipsScope = scopes.scopes.find(scope => scope.name === "Chips");
    assert.ok(chipsScope, "expected Chips scope for Sol hardware state");
    const chips = await request("variables", { variablesReference: chipsScope.variablesReference });
    assert.deepEqual(chips.variables.map(v => v.name),
        ["Display", "Keyboard", "Serial", "Parallel", "Cassette", "System"]);

    // Verify retro/frame dimensions (576x208, 64x16 rows).
    const frame = await stoppedFrame();
    assert.equal(frame.columns, 64);
    assert.equal(frame.rows.length, 16);
    assert.equal(frame.video.width, 576);
    assert.equal(frame.video.height, 208);
    assert.equal(Buffer.from(frame.video.pixels, "base64").length, 576 * 208 * 4);

    // Clear breakpoint, continue to SOLOS prompt, and test retro/media devices (cassette1, cassette2, printer, serial).
    await request("setFunctionBreakpoints", { breakpoints: [] });
    await request("continue", { threadId: 1 });
    await screen(s => s.includes(">"), "SOLOS prompt");

    const devices = (await request("retro/devices")).devices;
    assert.deepEqual(devices.map(d => d.id), ["cassette1", "cassette2", "printer", "serial"]);

    await request("retro/media", { device: "printer", action: "record", path: printerFile });
    await request("retro/media", { device: "serial", action: "record", path: serialFile });

    // Record a .wav on cassette1 with SAVE, then insert it back and read with GET.
    await request("retro/media", { device: "cassette1", action: "record", path: tapeWav, new: true });
    await type("ENTR 1000\r12 34 56 78/\r");
    await screen(s => s.includes(":12 34 56 78/"), "ENTR input");
    await type("SAVE TST/1 1000 1003\r");
    await screen(s => (s.match(/>/g) ?? []).length >= 3, "SAVE completion");
    await request("retro/media", { device: "cassette1", action: "save" });
    await request("retro/media", { device: "cassette1", action: "insert", path: tapeWav });
    await type("ENTR 2000\r00 00 00 00/\r");
    await screen(s => s.includes(":00 00 00 00/"), "clear destination memory");
    await type("GET TST 2000\r");
    await screen(s => s.includes("TST") && s.includes("1000") && s.includes("0004"), "GET load from cassette1");
    await request("pause", { threadId: 1 });
    await event("stopped");
    const mem = await request("readMemory", { memoryReference: "0x2000", count: 4 });
    assert.equal(Buffer.from(mem.data, "base64").toString("hex").toUpperCase(), "12345678");

    // Warm reset stops at $0000 with machineReset filter.
    await request("setExceptionBreakpoints", { filters: ["machineReset"] });
    await request("retro/reset");
    await request("continue", { threadId: 1 });
    const reset = await event("stopped");
    assert.equal(reset.description, "The machine reset.");
    assert.equal((await request("evaluate", { expression: "PC" })).result, "$0 (0)");

    // Wire-level sol/key toggles UPPER CASE and triggers UPPER CASE + REPEAT hardware restart.
    await request("continue", { threadId: 1 });
    await screen(s => s.includes(">"), "SOLOS prompt after reset");
    await request("sol/key", { key: 0x130, pressed: true });  // SolKey.UpperCase (304)
    const kbdRestart = await request("sol/key", { key: 0x12E, pressed: true }); // SolKey.Repeat (302)
    assert.equal(kbdRestart.restarted, true);
    const hwReset = await event("stopped");
    assert.equal(hwReset.description, "The machine reset.");
    await request("sol/key", { key: 0x12E, pressed: false });
    await request("sol/key", { key: 0x130, pressed: false });

    await request("retro/media", { device: "printer", action: "eject" });
    await request("retro/media", { device: "serial", action: "eject" });

    // Bare source launch runs SOLOS bootSeconds first so SP is initialized in system RAM ($C87F) and CharacterOut works.
    const helloAsm = join(workDir, "hello.asm");
    writeFileSync(helloAsm, [
        ".cpu I8080",
        "    mvi b,'!'",
        "    call $C019",
        "Loop:",
        "    jmp Loop",
        ""
    ].join("\r\n"));
    events.length = 0;
    await request("launch", {
        machine: "sol",
        model: "sol20",
        romDirectory: romDir,
        source: helloAsm,
        stopOnEntry: false,
        speed: "max"
    });
    await request("setExceptionBreakpoints", { filters: [] });
    await request("configurationDone");
    await screen(s => s.includes(">!"), "bare source calling SOLOS CharacterOut");

    // Launch Sol-10 and confirm its prompt and dimensions.
    events.length = 0;
    await request("launch", {
        machine: "sol",
        model: "sol10",
        romDirectory: romDir,
        stopOnEntry: false,
        speed: "max"
    });
    await request("setExceptionBreakpoints", { filters: [] });
    await request("configurationDone");
    assert.equal((await request("threads")).threads[0].name, "Sol-10 8080A");
    const sol10Frame = await screen(s => s.includes(">"), "Sol-10 SOLOS prompt");
    assert.equal(sol10Frame.columns, 64);
    assert.equal(sol10Frame.rows.length, 16);

    // Dump-free SDK launch: roms: "sdk" ignores RETROCORE_SOL_ROMS and romDirectory-less auto builds SOLOS.
    for (const launchArgs of [
        { machine: "sol", model: "sol20", roms: "sdk", stopOnEntry: false, speed: "max" },
        { machine: "sol", model: "sol20", stopOnEntry: false, speed: "max" }
    ]) {
        if (!launchArgs.roms && process.env.RETROCORE_SOL_ROMS) continue;
        events.length = 0;
        await request("launch", launchArgs);
        await request("setExceptionBreakpoints", { filters: [] });
        await request("configurationDone");
        await screen(s => s.includes(">"), "dump-free SOLOS prompt");
    }

    // Project targets (sol20 and sol10) build a CUTS WAV tape and stop at entry from F5, then print to the screen.
    const projectDir = join(workDir, "sol-project");
    mkdirSync(join(projectDir, "src"), { recursive: true });
    writeFileSync(join(projectDir, "retrocore.json"), JSON.stringify({
        sdk: "1",
        name: "dapsol",
        cpu: "8080",
        sources: ["src/*.asm"],
        entry: "Main",
        targets: {
            sol20: { machine: "sol20", environment: "solos" },
            sol10: { machine: "sol10", environment: "solos" }
        }
    }));
    writeFileSync(join(projectDir, "src", "main.asm"), [
        ".include <machine.inc>",
        ".include <environment.inc>",
        "Main:",
        "    lxi h,Message",
        "Next:",
        "    mov a,m",
        "    ora a",
        "    jz Done",
        "    mov b,a",
        "    call CharacterOut",
        "    inx h",
        "    jmp Next",
        "Done:",
        "    jmp Done",
        "Message:",
        "    .byte \"PROJECT OK\", 0",
        ""
    ].join("\r\n"));
    for (const target of ["sol20", "sol10"]) {
        events.length = 0;
        const started = await request("launch", {
            project: projectDir,
            target,
            roms: "sdk",
            memoryGuard: "stop",
            stopOnEntry: true,
            speed: "max"
        });
        assert.equal(started.project?.model, target, `expected project model ${target}`);
        const expectedThread = target === "sol10" ? "Sol-10 8080A" : "Sol-20 8080A";
        const expectedMachineModel = target === "sol10" ? "Sol-10" : "Sol-20";
        assert.equal((await request("threads")).threads[0].name, expectedThread);
        assert.equal((await request("sol/key", {})).model, expectedMachineModel);
        await request("setExceptionBreakpoints", { filters: [] });
        await request("configurationDone");
        assert.equal((await event("stopped")).reason, "entry");
        await request("continue", { threadId: 1 });
        await screen(s => s.includes("PROJECT OK"), `${target} project output`);
    }

    await request("disconnect", {});
    console.log("Sol DAP integration passed.");
} finally {
    clearTimeout(timeout);
    await close();
    rmSync(workDir, { recursive: true, force: true, maxRetries: 20, retryDelay: 100 });
}

if (failure()) throw failure();
