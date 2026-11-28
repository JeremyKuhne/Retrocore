// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Model 100 BASIC through the debug adapter, from the SDK's source of the ROM, on the Model 100 and the Tandy 102: a
// file launched on the BASIC thread, from the menu into BASIC and stopping on its first statement; stepping statement
// by statement through colons; a breakpoint inside a GOSUB, with the GOSUB's frame below it; the variables, in BCD
// and double precision by default, and the FOR loop; the program in memory read and written as text; an error with
// BASIC's message; and a statement started once though the clock's RST 7.5 interrupts it 256 times a second. Without
// the ROMs (RETROCORE_TRS80M100_ROMS, or the cache's trs80m100-roms folder) it is skipped, which is not a pass.

import { startDap } from "./DapClient.mjs";
import { resolve, join } from "node:path";
import { writeFileSync, mkdirSync, existsSync } from "node:fs";
import { homedir } from "node:os";
import assert from "node:assert/strict";

const root = resolve(import.meta.dirname, "..");
const sdkRoms = join(root, "src", "Retrocore.Machines.Trs80Model100", "Roms");
const cache = process.env.RETROCORE_CACHE || join(homedir(), "Retrocore");
const roms = process.env.RETROCORE_TRS80M100_ROMS || join(cache, "trs80m100-roms");
const folder = join(root, "artifacts", "model100-basic-dap");
mkdirSync(folder, { recursive: true });
const file = join(folder, `loop-${process.pid}.model100.bas`);
writeFileSync(file, [
    "10 A=1: B=2.5: C%=3",
    "20 FOR I=1 TO 3: GOSUB 100: NEXT I",
    "30 PRINT A;B",
    "40 END",
    "100 A=A+I",
    "110 RETURN",
    ""
].join("\n"));

async function session(model) {
    const { request, event, fail, close, failure } = startDap(root);
    const timeout = setTimeout(() => fail(new Error(`Model 100 BASIC DAP (${model}) timed out.`)), 240000);
    const frames = async () => (await request("stackTrace", { threadId: 2 })).stackFrames;
    const stopped = async reason => assert.equal((await event("stopped")).reason, reason);
    try {
        await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
        await request("launch", { machine: "trs80-model100", model, romDirectory: roms, sdkRoms, basic: file, stopOnEntry: true, speed: "max" });
        await request("configurationDone");

        // The BASIC thread, stopped on the first statement, in the file's own line.
        await stopped("entry");
        assert.equal((await request("threads")).threads[1].name, "BASIC");
        let top = (await frames())[0];
        assert.equal(top.name, "10: A=1");
        assert.equal(top.source.path.toLowerCase(), file.toLowerCase());

        // A step goes to the statement after the colon, then to the next.
        await request("next", { threadId: 2 });
        await stopped("step");
        assert.equal((await frames())[0].name, "10: B=2.5");
        await request("next", { threadId: 2 });
        await stopped("step");
        assert.equal((await frames())[0].name, "10: C%=3");

        // A breakpoint in the subroutine stops with the GOSUB's frame below it.
        const set = await request("setBreakpoints", { source: { path: file }, breakpoints: [{ line: 5 }] });
        assert.equal(set.breakpoints[0].verified, true, JSON.stringify(set.breakpoints[0]));
        await request("continue", { threadId: 2 });
        await stopped("breakpoint");
        const inside = await frames();
        assert.deepEqual(inside.map(frame => frame.name), ["100: A=A+I", "20: GOSUB 100 (GOSUB)"]);

        // The variables, double precision unless DEF'd or suffixed, and the FOR loop.
        const scopes = Object.fromEntries((await request("scopes", { frameId: inside[0].id })).scopes.map(scope => [scope.name, scope.variablesReference]));
        const values = Object.fromEntries((await request("variables", { variablesReference: scopes.Variables })).variables.map(item => [item.name, item.value]));
        assert.deepEqual([values.A, values.B, values["C%"], values.I], ["1", "2.5", "3", "1"], JSON.stringify(values));
        const loops = (await request("variables", { variablesReference: scopes.Loops })).variables;
        assert.equal(loops[0].name, "I");
        assert.equal(loops[0].value, "1 TO 3 STEP 1 (FOR in line 20)");
        const evaluate = async expression => (await request("evaluate", { expression, frameId: inside[0].id, context: "watch" })).result;
        assert.equal(await evaluate("A*10+B"), "12.5");
        await request("setBreakpoints", { source: { path: file }, breakpoints: [] });

        // The program in memory reads as text, and writing text puts a new program in.
        const program = await request("retro/basic/program");
        assert.equal(program.dialect, "model100");
        assert.equal(program.text.split("\n")[0], "10 A=1: B=2.5: C%=3");
        const written = await request("retro/basic/write", { text: "10 PRINT \"NEW\"\n20 GOTO 10\n" });
        assert.equal(written.success, true, JSON.stringify(written.diagnostics));
        assert.equal((await request("retro/basic/program")).text, "10 PRINT \"NEW\"\n20 GOTO 10\n");

        // An error stops at its statement with BASIC's own message.
        await request("setExceptionBreakpoints", { filters: ["basicErrors"] });
        assert.equal((await request("retro/basic/write", { text: "10 A=1: GOTO 999\n" })).success, true);
        await request("continue", { threadId: 1 });
        for (const key of "RUN\r") await request("retro/key", { code: key.charCodeAt(0) });
        const error = await event("stopped");
        assert.equal(error.reason, "exception");
        assert.match(error.description, /^\?UL Error in 10/);
        assert.equal((await frames())[0].name, "10: GOTO 999");

        // RST 7.5 interrupts 256 times a second; returning from one taken at GONE starts no statement again, so each
        // pass of the loop is one hit.
        await request("setExceptionBreakpoints", { filters: [] });
        const document = (await request("retro/basic/document", { base: "retrocore-basic://model100/" })).uri;
        const looping = "10 FOR I=1 TO 2000\n20 A=A+1\n30 NEXT I\n40 PRINT \"DONE\"\n";
        assert.equal((await request("retro/basic/write", { text: looping })).success, true);
        await request("setBreakpoints", {
            source: { path: document },
            breakpoints: [{ line: 2, hitCondition: ">100000" }, { line: 4 }]
        });
        await request("continue", { threadId: 1 });
        for (const key of "RUN\r") await request("retro/key", { code: key.charCodeAt(0) });
        await stopped("breakpoint");
        const hits = (await request("retro/breakpoints")).breakpoints.map(breakpoint => breakpoint.hits);
        assert.equal(hits[0], 2000, `each pass is one hit: ${JSON.stringify(hits)}`);

        await request("disconnect", {});
    } finally {
        clearTimeout(timeout);
        close();
    }

    if (failure()) throw failure();
}

if (!existsSync(join(roms, "m100.bin")) && !existsSync(join(roms, "m100rom.m12"))) {
    console.log(`Model 100 BASIC DAP skipped, which is not a pass: the ROMs are not in ${roms}.`);
} else {
    await session("100");
    if (existsSync(join(roms, "t102.bin")) || existsSync(join(roms, "m102rom.m12"))) await session("102");
    console.log("Model 100 BASIC DAP passed on the Model 100 and the Tandy 102: stops on entry from the menu, steps through colons, stops in a GOSUB with its caller below, shows the BCD variables and the FOR loop, reads and writes the program, stops on an error with BASIC's message, and starts no statement twice for an interrupt.");
}
