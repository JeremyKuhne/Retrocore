// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Commodore 128 BASIC 7.0 through the debug adapter, on the ROMs the debug host chooses (MAME's c128 set in
// RETROCORE_C128_ROMS or the cache's c128-roms/extract, never committed, or the SDK's build of the same chips), for both
// years' ROMs, with BASIC's addresses taken from the SDK's C128/Basic7.asm: a file launched on the BASIC thread,
// stopping on its first statement; stepping through colons; a breakpoint inside a GOSUB inside a FOR inside a DO, with
// the GOSUB's frame below it; the variables, which BASIC 7.0 keeps in RAM bank 1, and the FOR loop past the DO entry;
// the program in memory read and written as text; an error with BASIC's message, found by number, with the stack as
// the statement began, and one a TRAP takes; STOP, END and the RUN/STOP key; a statement started once though an
// interrupt returns to XEQCM; and, after GO64, the 64's BASIC, with an error inside a GOSUB.

import { startDap } from "./DapClient.mjs";
import { resolve, join } from "node:path";
import { writeFileSync, unlinkSync, mkdirSync } from "node:fs";
import assert from "node:assert/strict";

const root = resolve(import.meta.dirname, "..");
const sdkRoms = join(root, "src", "Retrocore.Machines.Commodore", "Roms");

const folder = join(root, "artifacts", "c128-basic-dap");
mkdirSync(folder, { recursive: true });
const file = join(folder, `loop-${process.pid}.basic7.bas`);
writeFileSync(file, [
    "10 A=1: B$=\"HI\"",
    "20 DO",
    "30 FOR I=1 TO 3: GOSUB 100: NEXT I",
    "40 LOOP UNTIL A>5",
    "50 PRINT A;B$",
    "60 END",
    "100 A=A+I",
    "110 RETURN",
    ""
].join("\n"));

async function session(romYear) {
    const { request, event, events, fail, close, failure } = startDap(root);
    const timeout = setTimeout(() => fail(new Error(`C128 BASIC DAP (${romYear}) timed out.`)), 180000);
    const basicThread = async () => (await request("threads")).threads.find(thread => thread.name === "BASIC").id;
    const stopped = async reason => {
        const body = await event("stopped");
        assert.equal(body.reason, reason, JSON.stringify(body));
        return body;
    };

    try {
        await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
        await request("launch", { machine: "c128", romYear, sdkRoms, sound: "off", basic: file, stopOnEntry: true, speed: "max" });
        await request("configurationDone");

        // The BASIC thread, stopped on the first statement, in the file's own line, with BASIC's exception filters.
        await stopped("entry");
        const filters = events.filter(message => message.event === "capabilities").at(-1)
            .body.capabilities.exceptionBreakpointFilters.map(filter => filter.filter);
        for (const filter of ["basicErrors", "basicHandledErrors", "basicStop"]) assert.ok(filters.includes(filter), filters.join());
        const basic = await basicThread();
        const frames = async () => (await request("stackTrace", { threadId: basic })).stackFrames;
        let top = (await frames())[0];
        assert.equal(top.name, "10: A=1");
        assert.equal(top.source.path.toLowerCase(), file.toLowerCase());

        // A step goes to the statement after the colon, then to the next line.
        await request("next", { threadId: basic });
        await stopped("step");
        assert.equal((await frames())[0].name, "10: B$=\"HI\"");
        await request("next", { threadId: basic });
        await stopped("step");
        assert.equal((await frames())[0].name, "20: DO");

        // A breakpoint in the subroutine stops with the GOSUB's frame below it; the walk passes the FOR and the DO.
        const set = await request("setBreakpoints", { source: { path: file }, breakpoints: [{ line: 7 }] });
        assert.equal(set.breakpoints[0].verified, true, JSON.stringify(set.breakpoints[0]));
        await request("continue", { threadId: basic });
        await stopped("breakpoint");
        const inside = await frames();
        assert.deepEqual(inside.map(frame => frame.name), ["100: A=A+I", "30: GOSUB 100 (GOSUB)"]);

        // The variables, from bank 1, and the FOR loop.
        const scopes = Object.fromEntries((await request("scopes", { frameId: inside[0].id })).scopes.map(scope => [scope.name, scope.variablesReference]));
        const values = Object.fromEntries((await request("variables", { variablesReference: scopes.Variables })).variables.map(item => [item.name, item.value]));
        assert.deepEqual([values.A, values.I, values.B$], ["1", "1", "\"HI\""], JSON.stringify(values));
        const loops = (await request("variables", { variablesReference: scopes.Loops })).variables;
        assert.equal(loops.length, 1, JSON.stringify(loops));
        assert.equal(loops[0].name, "I");
        assert.equal(loops[0].value, "1 TO 3 STEP 1 (FOR in line 30)");
        const evaluate = async expression => (await request("evaluate", { expression, frameId: inside[0].id, context: "watch" })).result;
        assert.equal(await evaluate("A*10+I"), "11");
        await request("setVariable", { variablesReference: scopes.Variables, name: "A", value: "5" });
        assert.equal(await evaluate("A"), "5");
        await request("setBreakpoints", { source: { path: file }, breakpoints: [] });

        // The program in memory reads as text, and writing text puts a new program in.
        const program = await request("retro/basic/program");
        assert.equal(program.dialect, "basic7");
        assert.equal(program.text.split("\n")[0], "10 A=1: B$=\"HI\"");
        const written = await request("retro/basic/write", { text: "10 PRINT \"NEW\"\n20 GOTO 10\n" });
        assert.equal(written.success, true, JSON.stringify(written.diagnostics));
        assert.equal((await request("retro/basic/program")).text, "10 PRINT \"NEW\"\n20 GOTO 10\n");

        // An error stops at its statement with BASIC's own message.
        await request("setExceptionBreakpoints", { filters: ["basicErrors"] });
        assert.equal((await request("retro/basic/write", { text: "10 A=1: GOTO 999\n" })).success, true);
        await request("continue", { threadId: 1 });
        for (const key of "RUN\r") await request("retro/key", { code: key.charCodeAt(0) });
        let error = await stopped("exception");
        assert.match(error.description, /^\?UNDEF'D STATEMENT ERROR in 10/);
        assert.equal((await frames())[0].name, "10: GOTO 999");

        // GOSUB pushes its entry before it looks for the line: the error's frames are the stack as the statement began.
        assert.equal((await request("retro/basic/write", { text: "10 A=1: GOSUB 999\n" })).success, true);
        await request("continue", { threadId: 1 });
        for (const key of "RUN\r") await request("retro/key", { code: key.charCodeAt(0) });
        error = await stopped("exception");
        assert.match(error.description, /^\?UNDEF'D STATEMENT ERROR in 10/);
        assert.deepEqual((await frames()).map(frame => frame.name), ["10: GOSUB 999"]);

        // STOP, END and the RUN/STOP key, which passes neither statement's label, all stop at STOP_1.
        await request("setExceptionBreakpoints", { filters: ["basicStop"] });
        for (const [text, description] of [["10 A=1: STOP\n", "STOP in 10."], ["10 A=1: END\n", "END in 10."]]) {
            assert.equal((await request("retro/basic/write", { text })).success, true);
            await request("continue", { threadId: 1 });
            for (const key of "RUN\r") await request("retro/key", { code: key.charCodeAt(0) });
            assert.equal((await stopped("exception")).description, description);
        }

        assert.equal((await request("retro/basic/write", { text: "10 A=A+1: GOTO 10\n" })).success, true);
        await request("continue", { threadId: 1 });
        for (const key of "RUN\r") await request("retro/key", { code: key.charCodeAt(0) });
        await new Promise(done => setTimeout(done, 500));
        await request("retro/key", { code: 3 });
        assert.equal((await stopped("exception")).description, "Ctrl-C in 10.");

        // One a TRAP takes is a handled error, which stops only for its own filter.
        await request("setExceptionBreakpoints", { filters: ["basicHandledErrors"] });
        assert.equal((await request("retro/basic/write", { text: "10 TRAP 30: A=1/0\n20 END\n30 PRINT ER: END\n" })).success, true);
        await request("continue", { threadId: 1 });
        for (const key of "RUN\r") await request("retro/key", { code: key.charCodeAt(0) });
        error = await stopped("exception");
        assert.match(error.description, /^\?DIVISION BY ZERO ERROR in 10 \(code 20\); the error handler will take it\./);
        await request("setExceptionBreakpoints", { filters: [] });

        // The IRQ comes every frame; returning from one taken at XEQCM starts no statement again, so each pass of the
        // loop is one hit.
        const looping = "10 FOR I=1 TO 2000\n20 A=A+1\n30 NEXT I\n40 PRINT \"DONE\"\n";
        assert.equal((await request("retro/basic/write", { text: looping })).success, true);
        const document = (await request("retro/basic/document", { base: "retrocore-basic://c128/" })).uri;
        await request("setBreakpoints", {
            source: { path: document },
            breakpoints: [{ line: 2, hitCondition: ">100000" }, { line: 4 }]
        });
        await request("continue", { threadId: 1 });
        for (const key of "RUN\r") await request("retro/key", { code: key.charCodeAt(0) });
        await stopped("breakpoint");
        const hits = (await request("retro/breakpoints")).breakpoints.map(breakpoint => breakpoint.hits);
        assert.equal(hits[0], 2000, `each pass is one hit: ${JSON.stringify(hits)}`);

        // After GO64 the BASIC thread follows the 64's BASIC: its program, its errors, and GOSUB's entries on the
        // 8502's stack.
        await request("setBreakpoints", { source: { path: document }, breakpoints: [] });
        await request("continue", { threadId: 1 });
        for (const key of "GO64\rY\r") await request("retro/key", { code: key.charCodeAt(0) });
        for (;;) {
            const frame = await event("retro/frame");
            const rows = frame.rows.map(row => row.trimEnd());
            if (rows.some(row => row.includes("COMMODORE 64 BASIC V2")) && rows.includes("READY.")) break;
        }

        assert.equal((await request("retro/basic/program")).dialect, "cbmbasic", "the 64's BASIC after GO64");
        await request("setExceptionBreakpoints", { filters: ["basicErrors"] });
        assert.equal((await request("retro/basic/write", { text: "10 GOSUB 20\n20 PRINT 1/0\n" })).success, true);
        for (const key of "RUN\r") await request("retro/key", { code: key.charCodeAt(0) });
        error = await stopped("exception");
        assert.match(error.description, /^\?DIVISION BY ZERO ERROR in 20/);
        assert.deepEqual((await frames()).map(frame => frame.name), ["20: PRINT 1/0", "10: GOSUB 20 (GOSUB)"]);

        await request("disconnect", {});
    } finally {
        clearTimeout(timeout);
        close();
    }

    if (failure()) throw failure();
}

try {
    await session(1986);
    await session(1985);
    console.log("C128 BASIC DAP passed for both years' ROMs: stops on entry, steps through colons, stops in a GOSUB inside FOR and DO with its caller below, shows bank 1's variables and the FOR loop, reads and writes the program, stops on an error with BASIC's message, on one a TRAP takes, on STOP, END and RUN/STOP, starts no statement twice for an interrupt, and follows the 64's BASIC after GO64.");
} finally {
    unlinkSync(file);
}
