// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// UCSD p-System IV.0 DAP integration, on a TI-99/4A with the P-Code card: starts the p-System, stops on the Pascal
// thread at a pascal function breakpoint in the procedure that reads the command line's key, reads its frames, scopes
// and the p-machine's registers, steps over a p-code and out to its caller, and checks what the debugger refuses.
// The ROMs are TI's, MAME's ti99_4a and ti99_pcode sets, each unzipped in its folder in RETROCORE_TI99_ROMS (by
// default <cache>\ti99-roms\extract); without them the test is skipped, as the SDK has no source for the card's.

import { resolve, join } from "node:path";
import { existsSync } from "node:fs";
import assert from "node:assert/strict";
import { startDap } from "./DapClient.mjs";

const root = resolve(import.meta.dirname, "..");
const cache = process.env.RETROCORE_CACHE ?? join(process.env.USERPROFILE ?? "", "Retrocore");
const roms = process.env.RETROCORE_TI99_ROMS ?? join(cache, "ti99-roms", "extract");
const needed = ["ti99_4a", "ti99_pcode"].map(folder => join(roms, folder));
if (!needed.every(folder => existsSync(folder))) {
    console.log(`Skipped the p-System: ${needed.join(" or ")} is missing.`);
    process.exit(0);
}

const { request, event, fail, close } = startDap(root);
const timeout = setTimeout(() => fail(new Error("p-System DAP integration timed out.")), Number(process.env.RETROCORE_DAP_TIMEOUT ?? 60000));

const stop = () => event("stopped");
const stack = async () => (await request("stackTrace", { threadId: 3 })).stackFrames;

try {
    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    await request("launch", { machine: "ti99-4a", roms: "dumps", pcodeCard: true, stopOnEntry: false, speed: "max" });
    await request("setExceptionBreakpoints", { filters: [] });

    // The procedure is named as the frames name it; a segment has no number of its own.
    const reader = "PASCALIO.17";
    const set = await request("setFunctionBreakpoints", { breakpoints: [{ name: `pascal ${reader}` }, { name: "pascal 7.1" }] });
    assert.deepEqual(set.breakpoints.map(breakpoint => breakpoint.verified), [true, false]);
    assert.match(set.breakpoints[1].message, /UCSD p-System IV\.0 .*name the segment/);
    const source = await request("setBreakpoints", { source: { path: join(root, "hello.pas") }, breakpoints: [{ line: 1 }] });
    assert.match(source.breakpoints[0].message, /does not read UCSD p-System IV\.0's listings/);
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

    await request("disconnect");
    console.log("p-System DAP passed: the Pascal thread, a pascal function breakpoint, its frames, scopes and registers, "
        + "Step Over and Step Out.");
} finally {
    clearTimeout(timeout);
    close();
}
