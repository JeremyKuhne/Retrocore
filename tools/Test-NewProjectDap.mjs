// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The projects `retrocore new` makes, built and run. The 6502 template, with a machine of each of its families, the
// enhanced IIe and the business PET, which show lowercase where their families' first machines do not, and the Apple
// II under ProDOS; the Z80 template, with the TRS-80 under each of its environments, the Kaypro II and the SoftCard;
// the 6809 template, with the Color Computer under each of its, and the 8088 template, with the IBM PC, the PCjr and
// the Tandy 1000 under each of its, each write a project that
// `retrocore build --all --allow-missing-media` builds for every target. Then each target, launched as F5 launches it,
// boots its environment from the disk, tape or hex the build wrote, or its ROM alone on a bare machine, runs the program
// to its environment's Exit, and shows the greeting on the machine's screen: in capitals where the machine has no
// lowercase, and in lowercase where it has. A target whose boot disk or ROMs are the user's own (ProDOS, LDOS, CP/M and DOS;
// the IBM PC, the PCjr and the Tandy 1000) is skipped without them, and said to be.
//
//   node tools/Test-NewProjectDap.mjs              # every target
//   node tools/Test-NewProjectDap.mjs apple3-sos   # one, or several

import { startDap } from "./DapClient.mjs";
import { resolve, join } from "node:path";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { spawnSync } from "node:child_process";
import assert from "node:assert/strict";

const root = resolve(import.meta.dirname, "..");
const host = join(root, "artifacts", "AnyCPU", "Release", "Retrocore.Debug", "net11.0", "Retrocore.Debug.dll");
const retrocore = (cwd, ...args) => process.env.RETROCORE_DAP_HOST
    ? spawnSync(resolve(process.env.RETROCORE_DAP_HOST), args, { cwd, encoding: "utf8" })
    : spawnSync("dotnet", [host, ...args], { cwd, encoding: "utf8" });

// Each template's project, by the machines it is made for, and each of its targets, with the greeting its screen
// shows and what shows that its environment has the machine again once the program has ended: a line below the
// greeting that is the prompt AppleSoft, BASIC, BBC BASIC, Level II and Color BASIC show, ], READY. (ready. in the
// business PET's lowercase set), >, READY and OK, or that matches LDOS's prompt, CP/M's and DOS's, with the cursor
// after it; the Woz Monitor running in its ROM, at $FF00-$FFFF, where its command line waits with no prompt; nothing
// under SOS and on a bare machine, where the program waits; and ProDOS's quit code, Bitsy Bye, whose menu
// replaces the screen, by its keys line (RETURN:SELECT).
const capitals = "HELLO, WORLD!";
const lowercase = "Hello, world!";
const cpm = /^A>.?$/;
const projects = {
    "6502": {
        machines: "apple1,apple2,apple2-iie-enhanced,apple3,pet,pet4032-business,c64,vic20,bbc,apple2:prodos",
        greetings: {
            "apple1-wozmon": [capitals, 0xFF00],
            "apple2-dos": [capitals, "]"],
            "apple2-iie-enhanced-dos": [lowercase, "]"],
            "apple3-sos": [lowercase, null],
            "pet-basic": [capitals, "READY."],
            "pet4032-business-basic": [lowercase, "ready."],
            "c64-basic": [capitals, "READY."],
            "vic20-basic": [capitals, "READY."],
            "bbc-dfs": [lowercase, ">"],
            "apple2-prodos": [capitals, { shows: "RETURN:SELECT" }]
        }
    },
    "z80": {
        machines: "trs80,trs80:trsdos,trs80:cpm,kaypro,apple2",
        greetings: {
            "trs80-level2": [capitals, "READY"],
            "trs80-trsdos": [capitals, /Ready$/],
            "trs80-cpm": [capitals, cpm],
            "kaypro-cpm": [capitals, cpm],
            "apple2-cpm": [capitals, cpm]
        }
    },
    "6809": {
        machines: "coco,coco:diskbasic",
        greetings: {
            "coco-colorbasic": [capitals, "OK"],
            "coco-diskbasic": [capitals, "OK"]
        }
    },
    "8088": {
        machines: "ibmpc,ibmpc:msdos,pcjr,pcjr:msdos,tandy1000,tandy1000:msdos",
        greetings: {
            "ibmpc-bare": [lowercase, null],
            "ibmpc-dos": [lowercase, cpm],
            "pcjr-bare": [lowercase, null],
            "pcjr-dos": [lowercase, cpm],
            "tandy1000-bare": [lowercase, null],
            "tandy1000-dos": [lowercase, cpm]
        }
    }
};
// What a target needs that is the user's own, without which it is skipped.
const needs = {
    "apple2-prodos": "ProDOS 2.4.3's disk",
    "trs80-trsdos": "LDOS 5.3.1's disk",
    "trs80-cpm": "the Model 4's CP/M disk",
    "kaypro-cpm": "the Kaypro II's CP/M disk",
    "apple2-cpm": "the SoftCard's CP/M disk",
    "ibmpc-bare": "the IBM PC's ROMs",
    "ibmpc-dos": "the IBM PC's ROMs and PC DOS's disk",
    "pcjr-bare": "the PCjr's ROMs",
    "pcjr-dos": "the PCjr's ROMs and PC DOS's disk",
    "tandy1000-bare": "the Tandy 1000's ROMs",
    "tandy1000-dos": "the Tandy 1000's ROMs and MS-DOS's disk"
};
// Exit's name where the machine's own CPU does not run the program: the SoftCard's Z80, whose addresses a bare name
// would give the 6502.
const exitNames = { "apple2-cpm": "z80:Exit" };
const all = Object.values(projects).flatMap(made => Object.keys(made.greetings));
const targets = process.argv.length > 2 ? process.argv.slice(2) : all;
for (const target of targets) assert.ok(all.includes(target), `${target} is a target of the projects: ${all.join(", ")}`);

const folder = mkdtempSync(join(tmpdir(), "retrocore-new-"));
process.on("exit", () => rmSync(folder, { recursive: true, force: true }));
// Each target's project folder and its greeting and prompt.
const found = {};
for (const [template, { machines, greetings }] of Object.entries(projects)) {
    const name = `greeting${template}`;
    const project = join(folder, name);
    const made = retrocore(folder, "new", template, name, "--machines", machines);
    assert.equal(made.status, 0, `retrocore new ${template} failed:\n${made.stdout}${made.stderr}`);
    const built = retrocore(project, "build", "--all", "--allow-missing-media");
    assert.equal(built.status, 0, `retrocore build --all failed for ${template}:\n${built.stdout}${built.stderr}`);
    for (const target of Object.keys(greetings)) {
        assert.match(built.stdout, new RegExp(`^${name}/${target}: (?!note: )`, "m"), `${target} built`);
        found[target] = { project, greeting: greetings[target] };
    }
}

const { request, event, fail, close, failure } = startDap(root);
// Each boot takes the machine a few seconds; the PET's tape takes longest.
const timeout = setTimeout(() => fail(new Error("New project DAP integration timed out.")), 120000 * targets.length);

const skipped = [];
try {
    await request("initialize", { adapterID: "retrocore", linesStartAt1: true, columnsStartAt1: true });
    for (const target of targets) {
        const { project, greeting: [greeting, prompt] } = found[target];
        try {
            await request("launch", { project, target, stopOnEntry: false, speed: "max", sound: "off", checkContracts: "stop", memoryGuard: "stop" });
        } catch (error) {
            if (!needs[target] || !/was not found by its hash|needs its ROMs/.test(error.message)) throw error;
            console.log(`SKIPPED ${target}, which needs ${needs[target]}: ${error.message}`);
            skipped.push(target);
            continue;
        }
        // Exit by name: under TRSDOS its first line is the Model 4's .if, which assembles nothing on the Model III.
        const set = await request("setFunctionBreakpoints", { breakpoints: [{ name: exitNames[target] ?? "Exit" }] });
        assert.equal(set.breakpoints[0].verified, true, `${target}: a breakpoint at Exit binds`);
        await request("configurationDone");

        const stop = await event("stopped");
        assert.equal(stop.reason, "function breakpoint", `${target}: the program reaches Exit: ${JSON.stringify(stop)}`);
        const screen = async () => ((await request("retro/display")).rows ?? (await request("retro/text")).rows).join("\n");
        const shown = await screen();
        assert.ok(shown.includes(greeting), `${target}: the screen shows "${greeting}":\n${shown}`);

        // The environment takes over again: the Woz Monitor runs in its ROM, and the others show their prompts on a line
        // below the greeting.
        if (typeof prompt === "number") {
            await request("setFunctionBreakpoints", { breakpoints: [] });
            await request("continue", { threadId: 1 });
            await new Promise(done => setTimeout(done, 1000));
            await request("pause", { threadId: 1 });
            await event("stopped");
            const frame = (await request("stackTrace", { threadId: 1 })).stackFrames[0];
            const address = parseInt(frame.instructionPointerReference, 16);
            assert.ok(address >= prompt, `${target}: the machine runs the Monitor's ROM again, at ${frame.instructionPointerReference}`);
        } else if (prompt !== null && typeof prompt === "object" && !(prompt instanceof RegExp)) {
            // A menu that replaces the screen, found by what it shows.
            await request("setFunctionBreakpoints", { breakpoints: [] });
            await request("continue", { threadId: 1 });
            let last = "";
            for (const end = performance.now() + 20000; performance.now() < end && !(last = await screen()).includes(prompt.shows);) {
                await new Promise(done => setTimeout(done, 100));
            }
            assert.ok(last.includes(prompt.shows), `${target}: the screen shows "${prompt.shows}" once the program has quit:\n${last}`);
            await request("pause", { threadId: 1 });
            await event("stopped");
        } else if (prompt !== null) {
            await request("setFunctionBreakpoints", { breakpoints: [] });
            await request("continue", { threadId: 1 });
            const below = text => text.slice(text.indexOf(greeting) + greeting.length).split("\n")
                .some(line => prompt instanceof RegExp ? prompt.test(line.trimEnd()) : line.trimEnd() === prompt);
            let last = "";
            for (const end = performance.now() + 20000; performance.now() < end && !below(last = await screen());) {
                await new Promise(done => setTimeout(done, 100));
            }
            assert.ok(below(last), `${target}: the screen shows "${prompt}" below the greeting:\n${last}`);
            await request("pause", { threadId: 1 });
            await event("stopped");
        }
        const after = prompt === null ? "" : typeof prompt === "number" ? ", then the Monitor" : prompt instanceof RegExp ? `, then ${prompt.source}` : typeof prompt === "object" ? `, then ${prompt.shows}` : `, then ${prompt}`;
        console.log(`${target}: reached Exit with "${greeting}" on the screen${after}.`);
    }

    await request("disconnect");
    const ran = targets.filter(target => !skipped.includes(target));
    if (ran.length !== 0) console.log(`New project DAP passed: retrocore new's 6502, Z80, 6809 and 8088 projects build every target, and ${ran.join(", ")} each boot, run to Exit and show the greeting, and all but apple3-sos and the bare ones, which wait, go back to their environments (apple2-prodos to ProDOS's quit code).`);
    if (skipped.length !== 0) console.log(`New project DAP skipped ${skipped.join(", ")}: not run, so not passed, as the disks or ROMs they need were not found.`);
} finally {
    clearTimeout(timeout);
    close();
}
if (failure()) throw failure();
