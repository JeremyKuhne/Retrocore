// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// UCSD p-System IV.0 DAP integration, on a TI-99/4A with the P-Code card: starts the p-System, stops on the Pascal
// thread at a pascal function breakpoint in the procedure that reads the command line's key, reads its frames, scopes
// and the p-machine's registers, steps over a p-code and out to its caller, and checks what the debugger refuses.
// The ROMs are TI's, MAME's ti99_4a and ti99_pcode sets, each unzipped in its folder in RETROCORE_TI99_ROMS (by
// default <cache>\ti99-roms\extract); without them the test is skipped, as the SDK has no source for the card's.

import { resolve, join } from "node:path";
import { existsSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";
import { buildDisk, code, listing, source, textFile } from "./PSystemSample.mjs";

const root = resolve(import.meta.dirname, "..");
const cache = process.env.RETROCORE_CACHE ?? join(process.env.USERPROFILE ?? "", "Retrocore");
const roms = process.env.RETROCORE_TI99_ROMS ?? join(cache, "ti99-roms", "extract");
const needed = ["ti99_4a", "ti99_pcode"].map(folder => join(roms, folder));
if (!needed.every(folder => existsSync(folder))) {
    console.log(`Skipped the p-System: ${needed.join(" or ")} is missing.`);
    process.exit(0);
}

const { request, event, fail, close } = startDap(root);
const timeout = setTimeout(() => fail(new Error("p-System DAP integration timed out.")), Number(process.env.RETROCORE_DAP_TIMEOUT ?? 120000));

const folder = mkdtempSync(join(tmpdir(), "retrocore-psystem-"));
const stop = () => event("stopped");
const stack = async () => (await request("stackTrace", { threadId: 3 })).stackFrames;

// A scope's variables of a frame, by name.
async function values(frame, name) {
    const scope = (await request("scopes", { frameId: frame.id })).scopes.find(candidate => candidate.name === name);
    const { variables } = await request("variables", { variablesReference: scope.variablesReference });
    return Object.fromEntries(variables.map(variable => [variable.name, variable.value]));
}

// Executes a compiled program from a disk that has its listing, and stops at lines of its source.
async function sourceBreakpoints(reader) {
    const disk = join(folder, "work.dsk");
    const path = join(folder, "sample.pas");
    writeFileSync(path, source);
    writeFileSync(disk, buildDisk("WORK", [
        { name: "SAMPLE.CODE", kind: 2, data: code },
        { name: "SAMPLE.LST.TEXT", kind: 3, data: textFile(listing) }
    ]));

    await request("launch", {
        machine: "ti99-4a", roms: "dumps", pcodeCard: true, disks: [disk], stopOnEntry: false, speed: "max"
    });
    await request("setExceptionBreakpoints", { filters: [] });
    await request("setFunctionBreakpoints", { breakpoints: [{ name: `pascal ${reader}` }] });
    const line = text => source.split("\n").findIndex(candidate => candidate.trim() === text) + 1;
    const lines = [line("L := K + C;"), line("WRITELN('FAR ', Q)"), line("VAR K, L: INTEGER;")];
    const set = await request("setBreakpoints", { source: { path }, breakpoints: lines.map(at => ({ line: at })) });
    assert.deepEqual(set.breakpoints.map(breakpoint => breakpoint.verified), [true, true, false]);
    assert.match(set.breakpoints[2].message, /has no code on line/);
    await request("configurationDone");

    // At the command line, execute the program.
    assert.equal((await stop()).reason, "function breakpoint");
    await request("setFunctionBreakpoints", { breakpoints: [] });
    await request("continue", { threadId: 3 });
    await request("retro/type", { text: "x" });
    await new Promise(done => setTimeout(done, 1000));
    await request("retro/type", { text: "WORK:SAMPLE\r" });

    let stopped = await stop();
    assert.equal(stopped.threadId, 3);
    assert.equal(stopped.reason, "breakpoint");
    let frames = await stack();
    assert.match(frames[0].name, /^SHOW \(SAMPLE\.2\+\$0005\): /);
    assert.equal(frames[0].line, lines[0]);
    assert.equal(frames[0].source.path, path);
    assert.match(frames[1].name, /^SAMPLE \(SAMPLE\.1\+/);
    assert.equal(frames[1].line, line("SHOW(I, 10, J);"));

    const locals = await values(frames[0], "Locals");
    assert.deepEqual([locals.A, locals.C, locals.K], ["1", "10", "2"]);
    const globals = await values(frames[0], "Globals");
    assert.deepEqual([globals.S, globals.B, globals.I], ["'HELLO'", "TRUE", "1"]);

    // Step Over goes to the next line, and a VAR parameter shows the caller's variable.
    await request("next", { threadId: 3 });
    assert.equal((await stop()).reason, "step");
    frames = await stack();
    assert.equal(frames[0].line, line("R := L;"));
    assert.equal((await values(frames[0], "Locals")).L, "12");
    await request("next", { threadId: 3 });
    await stop();
    frames = await stack();
    assert.equal((await values(frames[0], "Locals")).R, "12");
    assert.equal((await request("evaluate", { expression: "J", frameId: frames[0].id, context: "watch" })).result, "12");

    // The outer block's variables are globals, not in its frame.
    assert.equal((await request("evaluate", { expression: "J", frameId: frames[1].id, context: "watch" })).result, "12");

    // The segment procedure is in a segment of its own, and its globals are the program's.
    await request("continue", { threadId: 3 });
    await stop();
    frames = await stack();
    assert.match(frames[0].name, /^FAR \(FAR\.1\+/);
    assert.equal(frames[0].line, lines[1]);
    assert.deepEqual(await values(frames[0], "Locals"), { X: "12", Q: "24" });
    assert.equal((await values(frames[0], "Globals")).S, "'HELLO'");
}

try {
    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", { machine: "ti99-4a", roms: "dumps", pcodeCard: true, stopOnEntry: false, speed: "max" });
    await request("setExceptionBreakpoints", { filters: [] });

    // The procedure is named as the frames name it; a segment has no number of its own.
    const reader = "PASCALIO.17";
    const set = await request("setFunctionBreakpoints", { breakpoints: [{ name: `pascal ${reader}` }, { name: "pascal 7.1" }] });
    assert.deepEqual(set.breakpoints.map(breakpoint => breakpoint.verified), [true, false]);
    assert.match(set.breakpoints[1].message, /UCSD p-System IV\.0 .*name the segment/);
    const unlisted = await request("setBreakpoints", { source: { path: join(root, "hello.pas") }, breakpoints: [{ line: 1 }] });
    assert.match(unlisted.breakpoints[0].message, /No compiler listing for hello\.pas/);
    await request("setFunctionBreakpoints", { breakpoints: [{ name: `pascal ${reader}` }] });
    await request("configurationDone");

    const stopped = await stop();
    assert.equal(stopped.threadId, 3);
    assert.equal(stopped.reason, "function breakpoint");
    assert.equal(stopped.description, `${reader}+$0000`);
    const threads = (await request("threads")).threads.map(thread => thread.name);
    assert.ok(threads.includes("Pascal"), threads.join(", "));

    let frames = await stack();
    assert.match(frames[0].name, /^PASCALIO\.17\+\$0000: [A-Z]/);
    assert.ok(frames.length > 4, frames.map(frame => frame.name).join("; "));
    assert.match(frames.at(-1).name, /^KERNEL\.1\+\$[0-9A-F]{4}$/, "the kernel's outer block is at the bottom");

    const scopes = (await request("scopes", { frameId: frames[0].id })).scopes;
    assert.equal(scopes[0].name, "Locals");
    assert.equal(scopes.at(-1).name, "P-machine");
    const registers = (await request("variables", { variablesReference: scopes.at(-1).variablesReference })).variables;
    assert.deepEqual(registers.map(register => register.name), ["IPC", "MP", "SP", "BASE", "SEG", "EREC"]);
    assert.match(registers[0].value, /^P-Code card GROM \$[0-9A-F]{4}$/);

    // A local's memory reference reads the word the Locals show, the high byte first.
    const locals = (await request("variables", { variablesReference: scopes[0].variablesReference })).variables;
    assert.equal(locals.length, scopes[0].namedVariables);
    const reference = (await request("retro/memory/variable", { variablesReference: scopes[0].variablesReference, name: "1" })).memoryReference;
    const word = Buffer.from((await request("readMemory", { memoryReference: reference, count: 2 })).data, "base64").readUInt16BE(0);
    assert.ok(locals[0].value.endsWith(`($${word.toString(16).toUpperCase().padStart(4, "0")})`), `${locals[0].value} at ${reference} reads ${word}`);

    // Step Over runs one p-code of the procedure, and Step Out runs to the p-code after its caller's call, once a key
    // comes.
    await request("next", { threadId: 3 });
    assert.equal((await stop()).reason, "step");
    const after = (await stack())[0].name;
    assert.match(after, /^PASCALIO\.17\+\$0*[1-9A-F][0-9A-F]*: /, after);
    await request("setFunctionBreakpoints", { breakpoints: [] });
    const caller = frames[1].name;
    await request("stepOut", { threadId: 3 });
    await request("retro/type", { text: "?" });
    assert.equal((await stop()).reason, "step");
    frames = await stack();
    assert.ok(frames[0].name.startsWith(`${caller}: `), `${frames[0].name} is after ${caller}'s call`);

    await sourceBreakpoints(reader);
    await request("disconnect");
    console.log("p-System DAP passed: the Pascal thread, a pascal function breakpoint, its frames, scopes and registers, "
        + "Step Over and Step Out; source breakpoints, steps by line and variables through a compiler listing.");
} finally {
    clearTimeout(timeout);
    rmSync(folder, { recursive: true, force: true });
    close();
}
