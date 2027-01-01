// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Tries the SDK with every ROM and program in sdk/RomSources.props as symbols only: builds every target of the sample
// projects with a copy of the built debug host that has no source the list can leave out, and starts every machine of VS
// Code's list with none of its ROMs, which must name what is missing. Run it after building src/Retrocore.Debug in
// Release. The repository's own files and build stay as they are.
//
//     node tools/Test-SymbolsOnly.mjs [--keep]
//
// --keep leaves the copy, and prints where it is, to try something else with it.

import { execFile } from "node:child_process";
import { cpSync, existsSync, mkdirSync, mkdtempSync, readdirSync, rmdirSync, rmSync } from "node:fs";
import { availableParallelism, tmpdir } from "node:os";
import { dirname, join, relative, sep } from "node:path";
import { fileURLToPath } from "node:url";
import { promisify } from "node:util";
import { machines } from "../extension/src/machines.ts";
import { startDap } from "./DapClient.mjs";

const run = promisify(execFile);
const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const built = join(root, "artifacts", "AnyCPU", "Release", "Retrocore.Debug", "net11.0");
const keep = process.argv.includes("--keep");
const folder = mkdtempSync(join(tmpdir(), "retrocore-symbols-only-"));
const host = join(folder, "host");
let failed = false;

try {
    // What the build itself says it ships with the switch on.
    const { stdout } = await run("dotnet", ["msbuild", join(root, "src", "Retrocore.Hosting", "Retrocore.Hosting.csproj"),
        "-getItem:None", "-p:Configuration=Release", "-p:RetrocoreRomSource=symbols"], { maxBuffer: 1 << 28 });
    const ships = new Set(JSON.parse(stdout).Items.None.map(item => item.Link?.replaceAll("\\", "/")).filter(link => link?.startsWith("Sdk/")));

    cpSync(built, host, { recursive: true });
    let left = 0;
    for (const entry of readdirSync(join(host, "Sdk"), { recursive: true, withFileTypes: true })) {
        if (!entry.isFile()) continue;
        const path = join(entry.parentPath, entry.name);
        if (ships.has(relative(host, path).split(sep).join("/"))) continue;
        rmSync(path);
        left++;
    }

    removeEmpty(join(host, "Sdk"));
    console.log(`${ships.size} files of the SDK ship, and ${left} are left out.`);
    if (left < 1000) throw new Error("The list leaves out too few files: is it read?");
    for (const needed of ["Sdk/Roms/Apple2/System/IIeEquates.asm", "Sdk/Roms/Apple2/System/Symbols/Monitor.Enhanced.asm"]) {
        if (!existsSync(join(host, needed))) throw new Error(`${needed} must ship.`);
    }

    cpSync(join(root, "sample"), join(folder, "sample"), {
        recursive: true,
        filter: source => !["obj", "artifacts", "node_modules"].includes(source.split(sep).at(-1))
    });

    const projects = readdirSync(join(folder, "sample")).filter(name => existsSync(join(folder, "sample", name, "retrocore.json")));
    let next = 0;
    await Promise.all(Array.from({ length: Math.min(availableParallelism(), 8) }, async () => {
        while (next < projects.length) {
            const name = projects[next++];
            try {
                const result = await run("dotnet", [join(host, "Retrocore.Debug.dll"), "build", "--all", "--allow-missing-media"],
                    { cwd: join(folder, "sample", name), maxBuffer: 1 << 26 });
                console.log(`PASS sample/${name}\n${result.stdout.split("\n").filter(line => line.includes(": no image, as ")).join("\n")}`.trimEnd());
            } catch (error) {
                failed = true;
                console.error(`FAIL sample/${name}\n${error.stdout ?? ""}${error.stderr ?? error}`);
            }
        }
    }));

    // The same for every machine's start, with no ROMs of the user's own either.
    for (const name of Object.keys(process.env)) {
        if (/^RETROCORE_.*_ROMS$/.test(name)) delete process.env[name];
    }

    process.env.RETROCORE_CACHE = join(folder, "cache");
    mkdirSync(process.env.RETROCORE_CACHE);
    process.env.RETROCORE_DAP_HOST = join(host, "Retrocore.Debug.dll");
    const starts = [];
    next = 0;
    await Promise.all(Array.from({ length: Math.min(availableParallelism(), 8) }, async () => {
        while (next < machines.length) {
            const machine = machines[next++];
            const message = await start(machine.configuration);
            if (message === null) starts.push(machine.label);
            else if (!/has no source (to build|of it)|is missing (a ROM|\d+ ROMs)\./.test(message)) {
                failed = true;
                console.error(`FAIL starting ${machine.label}: ${message}`);
            }
        }
    }));

    console.log(`PASS ${machines.length} machines; ${starts.length} start with no ROMs: ${starts.join(", ")}.`);
} catch (error) {
    failed = true;
    console.error(String(error.stack ?? error));
} finally {
    if (keep) console.log(`Kept in ${folder}`);
    else rmSync(folder, { recursive: true, force: true, maxRetries: 20, retryDelay: 100 });
}

if (failed) process.exit(1);
console.log("Every sample builds with symbols only, and every machine starts or says which ROMs it needs.");

// An installation has no folder for what it doesn't have.
function removeEmpty(directory) {
    for (const entry of readdirSync(directory, { withFileTypes: true })) {
        if (entry.isDirectory()) removeEmpty(join(directory, entry.name));
    }

    if (readdirSync(directory).length === 0) rmdirSync(directory);
}

// Why a machine doesn't start, or null when it does.
async function start(configuration) {
    const dap = startDap(root);
    let timer;
    try {
        const late = new Promise((_, reject) => { timer = setTimeout(() => reject(new Error("no answer in 60 seconds")), 60000); });
        await dap.request("initialize", { adapterID: "retrocore" });
        await Promise.race([dap.request("launch", { ...configuration, stopOnEntry: true }), late]);
        return null;
    } catch (error) {
        return String(error.message ?? error).split("\n")[0];
    } finally {
        clearTimeout(timer);
        dap.fail(new Error("done"));
        await dap.close();
    }
}
