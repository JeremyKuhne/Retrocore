// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Measures how old the recovery journal's latest committed changes get while a guest keeps writing, at the default
// checkpoint interval, and whether a fresh process recovers the latest commit after the host is killed. Not a test:
// it prints what it saw. Two workloads, on the SDK's ROMs where no dumps are found: a Color Computer whose Disk BASIC
// rewrites a file with a counter in a loop (a floppy), and a Model I whose CSAVE records a long program at the
// machine's own speed (a tape). Each commit holds different bytes, so the readback tells the latest commit from the
// earlier ones. Each host is ended with SIGKILL, as a crash ends it. Times are from just before launch; each workload
// runs for the given seconds after its guest starts writing (RUN or CSAVE typed).
//
// node tools/Measure-CheckpointAge.mjs [seconds per workload, default 100]

import { startDap } from "./DapClient.mjs";
import { spawn } from "node:child_process";
import { join, resolve } from "node:path";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";

const root = resolve(import.meta.dirname, "..");
const host = join(root, "artifacts", "AnyCPU", "Release", "Retrocore.Debug", "net11.0", "Retrocore.Debug.dll");
const seconds = Number(process.argv[2] ?? 100);

const localData = mkdtempSync(join(tmpdir(), "retrocore-checkpoint-age-"));
process.env.RETROCORE_LOCAL_DATA = localData;
delete process.env.RETROCORE_CHECKPOINT_SECONDS;

function startLanguageServer() {
    const child = spawn("dotnet", [host, "--language-server"]);
    let buffer = Buffer.alloc(0);
    let id = 1;
    const pending = new Map();
    child.stderr.on("data", data => process.stderr.write(data));
    child.stdout.on("data", data => {
        buffer = Buffer.concat([buffer, data]);
        for (;;) {
            const end = buffer.indexOf("\r\n\r\n");
            if (end < 0) return;
            const length = Number(/Content-Length:\s*(\d+)/i.exec(buffer.subarray(0, end).toString("ascii"))[1]);
            if (buffer.length < end + 4 + length) return;
            const message = JSON.parse(buffer.subarray(end + 4, end + 4 + length).toString("utf8"));
            buffer = buffer.subarray(end + 4 + length);
            const waiter = message.id === undefined ? undefined : pending.get(message.id);
            if (waiter === undefined) continue;
            pending.delete(message.id);
            if (message.error) waiter.reject(new Error(message.error.message));
            else waiter.resolve(message.result);
        }
    });
    const request = (method, params) => new Promise((resolve, reject) => {
        const message = JSON.stringify({ jsonrpc: "2.0", id, method, params });
        pending.set(id++, { resolve, reject });
        child.stdin.write(`Content-Length: ${Buffer.byteLength(message)}\r\n\r\n${message}`);
    });
    return { request, close: () => child.kill() };
}

async function screen(dap, test, what) {
    for (let index = dap.events.length - 1; index >= 0; index--) if (dap.events[index].event === "retro/frame") dap.events.splice(index, 1);
    for (;;) {
        const frame = await dap.event("retro/frame");
        if (test(frame.rows.join("\n"))) return frame;
        if (!frame.running) throw new Error(`Stopped before ${what}.`);
    }
}

async function type(dap, text) {
    for (const character of text) await dap.request("retro/key", { code: character === "\r" ? 13 : character.charCodeAt(0) });
}

const sleep = milliseconds => new Promise(resolve => setTimeout(resolve, milliseconds));

/**
 * Watches a journal until the time is up, noting each commit's time (since start), whether it was caught mid-write,
 * and its snapshot's bytes and mark. Returns the commits; report() works out the gaps.
 */
async function watch(id, start, until, mark) {
    const folder = join(localData, "Recovery", id);
    const commits = [];
    let last;
    while (Date.now() < until) {
        try {
            const entry = JSON.parse(readFileSync(join(folder, "journal.json"), "utf8")).disks[0];
            if (entry && entry.kept !== last) {
                // Read before noting it: a newer commit can remove the snapshot first, and is then read in its place.
                const bytes = readFileSync(join(folder, "Media", entry.file));
                last = entry.kept;
                commits.push({
                    at: (Date.parse(entry.kept) - start) / 1000, midWrite: entry.midWrite === true, mark: mark(bytes), bytes
                });
            }
        } catch (error) {
            if (error.code !== "ENOENT" && !(error instanceof SyntaxError)) throw error;
        }
        await sleep(50);
    }
    return commits;
}

function report(name, commits, writingFrom, killedAt, recovered) {
    console.log(`\n${name}`);
    console.log(`  guest started writing (typed) at ${writingFrom.toFixed(2)} s; host killed at ${killedAt.toFixed(2)} s`);
    let previous = writingFrom;
    let worst = 0;
    for (const commit of commits) {
        const gap = commit.at - previous;
        worst = Math.max(worst, gap);
        const how = commit.midWrite ? " midWrite" : "";
        console.log(`  commit at ${commit.at.toFixed(2)} s (+${gap.toFixed(2)})${how} ${commit.mark}`);
        previous = commit.at;
    }
    const tail = killedAt - previous;
    console.log(`  longest without a newer commit: ${Math.max(worst, tail).toFixed(2)} s`
        + ` (the first gap counts from when writing was typed; ${tail.toFixed(2)} s at the kill)`);
    console.log(`  fresh process recovered: ${recovered}`);
}

const language = startLanguageServer();
try {
    // A Color Computer rewriting a file with a counter in a loop.
    {
        const id = `measure-coco-${process.pid}`;
        const disk = join(localData, "coco.dsk");
        writeFileSync(disk, Buffer.alloc(35 * 18 * 256, 0xFF));
        const configuration = {
            machine: "coco", model: "coco2", disks: [disk], recoveryId: id, name: "CoCo checkpoint age"
        };
        const dap = startDap(root);
        await dap.request("initialize", { adapterID: "retrocore" });
        const start = Date.now();
        await dap.request("launch", { ...configuration, stopOnEntry: false, speed: 1, sound: "off" });
        await dap.request("configurationDone");
        await screen(dap, text => text.includes("DISK EXTENDED COLOR BASIC") && /\nOK/.test(text), "Disk BASIC's OK");
        await type(dap, `10 N=N+1:OPEN "O",#1,"C/DAT":PRINT #1,"MARK";N;"END":CLOSE #1:GOTO 10\rRUN\r`);
        const writingFrom = (Date.now() - start) / 1000;
        const counter = bytes => /MARK ?(\d+) ?END/.exec(bytes.toString("latin1"))?.[1] ?? "(no counter)";
        const commits = await watch(id, start, Date.now() + seconds * 1000, bytes => `counter ${counter(bytes)}`);
        const killedAt = (Date.now() - start) / 1000;
        await dap.close("SIGKILL");
        await sleep(1000);
        const describe = await language.request("retrocore/machine/describe", { configuration });
        const drive = describe.devices.find(device => device.id === "disk0");
        const saved = await language.request("retrocore/machine/change", {
            configuration, request: "device",
            arguments: { id: "disk0", action: "save", generation: drive.media.generation, supportsRetrocoreMedia: 1 }
        });
        const image = counter(readFileSync(disk));
        const latest = commits.at(-1)?.mark;
        const matches = `counter ${image}` === latest ? "matches the latest commit" : "DOES NOT match the latest commit";
        const repeated = commits.slice(0, -1).some(commit => commit.mark === latest) ? " (an earlier commit had the same counter)" : "";
        report("CoCo floppy, speed 1", commits, writingFrom, killedAt,
            `${saved.outcome}; image has counter ${image}; latest commit ${latest}; ${matches}${repeated}`);
        await language.request("retrocore/recovery/resolve", { id, action: "recover" });
    }

    // A Model I recording a long program at its own speed.
    {
        const id = `measure-tape-${process.pid}`;
        const cassette = join(localData, "program.cas");
        const configuration = {
            machine: "trs80-model1", sdkRoms: join(root, "src", "Retrocore.Machines.Trs80", "Roms"), recoveryId: id,
            name: "Model I checkpoint age"
        };
        const dap = startDap(root);
        await dap.request("initialize", { adapterID: "retrocore" });
        const start = Date.now();
        await dap.request("launch", { ...configuration, stopOnEntry: false, speed: "max", sound: "off", fastCassette: false });
        await dap.request("configurationDone");
        await screen(dap, text => text.includes("MEM SIZE?"), "MEM SIZE?");
        await type(dap, "\r");
        await screen(dap, text => text.includes("READY"), "READY");
        // About 8 KB of program: Level II's 500 baud records it for well over the measured time.
        const line = "A".repeat(110);
        for (let number = 1; number <= 70; number++) await type(dap, `${number} PRINT "${line}"\r`);
        await screen(dap, text => text.includes("70 PRINT"), "the typed lines");
        await dap.request("retro/media", { device: "cassette", action: "record", path: cassette });
        await dap.request("retro/speed", { speed: 1 });
        await type(dap, "CSAVE \"P\"\r");
        const writingFrom = (Date.now() - start) / 1000;
        const commits = await watch(id, start, Date.now() + seconds * 1000, bytes => `${bytes.length} bytes`);
        const killedAt = (Date.now() - start) / 1000;
        const deck = (await dap.request("retro/devices")).devices.find(device => device.id === "cassette");
        await dap.close("SIGKILL");
        await sleep(1000);
        const describe = await language.request("retrocore/machine/describe", { configuration });
        const kept = describe.devices.find(device => device.id === "cassette");
        const saved = await language.request("retrocore/machine/change", {
            configuration, request: "device",
            arguments: { id: "cassette", action: "save", generation: kept.media.generation, supportsRetrocoreMedia: 1 }
        });
        const recorded = readFileSync(cassette);
        const latest = commits.at(-1);
        const matches = latest && recorded.equals(latest.bytes) ? "matches the latest commit byte for byte" : "DOES NOT match the latest commit";
        report(`Model I tape (CAS), speed 1, still ${deck.activity} at the kill`, commits, writingFrom, killedAt,
            `${saved.outcome}; file ${recorded.length} bytes; ${matches}`);
        await language.request("retrocore/recovery/resolve", { id, action: "recover" });
    }
} finally {
    language.close();
    await sleep(500);
    rmSync(localData, { recursive: true, force: true, maxRetries: 20, retryDelay: 250 });
}
