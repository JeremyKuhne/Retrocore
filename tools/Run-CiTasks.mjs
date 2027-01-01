// Copyright (c) 2026 Jeremy W Kuhne
// SPDX-License-Identifier: MIT

// Runs selected DAP scripts or sample build+test tasks in parallel using a bounded worker pool,
// buffering per-task output so logs stay readable and exiting non-zero if any task fails.
//
//     node tools/Run-CiTasks.mjs dap --plan <ci-plan.json> [--concurrency N]
//     node tools/Run-CiTasks.mjs samples --plan <ci-plan.json> [--concurrency N]
//     node tools/Run-CiTasks.mjs project-dap --plan <ci-plan.json> [--concurrency N]

import { spawn } from "node:child_process";
import { readFileSync } from "node:fs";
import { availableParallelism } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const debugDll = join(root, "artifacts", "AnyCPU", "Release", "Retrocore.Debug", "net11.0", "Retrocore.Debug.dll");

const SAMPLE_STEPS = {
    adventure: [
        ["dotnet", [debugDll, "build", "--all", "--allow-missing-media"]],
        ["dotnet", [debugDll, "test", "--allow-missing-media"]],
        ["dotnet", ["run", "tools/packer.cs", "--", "play", "obj/test.bin", "games/test-win.in", "--echo", "--expect", "games/test-win.out"]],
        ["dotnet", ["run", "tools/packer.cs", "--", "play", "obj/test.bin", "games/test-fall.in", "--echo", "--expect", "games/test-fall.out"]],
        ["dotnet", ["run", "tools/packer.cs", "--", "play", "obj/test.bin", "games/test-drown.in", "--echo", "--expect", "games/test-drown.out"]],
        ["dotnet", ["run", "tools/packer.cs", "--", "play", "obj/pirate.bin", "games/pirate-win.in", "--echo", "--expect", "games/pirate-win.out"]],
        ["dotnet", ["run", "tools/packer.cs", "--", "play", "obj/pirate.bin", "games/pirate-die.in", "--echo", "--expect", "games/pirate-die.out"]]
    ],
    portable: [
        ["dotnet", [debugDll, "build", "--all"]],
        ["dotnet", [debugDll, "test"]]
    ],
    "portable-z80": [
        ["dotnet", [debugDll, "build", "--all", "--allow-missing-media"]],
        ["dotnet", [debugDll, "test", "--allow-missing-media"]]
    ],
    "portable-6809": [
        ["dotnet", [debugDll, "build", "--all"]],
        ["dotnet", [debugDll, "test"]]
    ],
    "portable-tms9900": [
        ["dotnet", [debugDll, "build", "--all"]],
        ["dotnet", [debugDll, "test"]]
    ],
    "portable-8088": [
        ["dotnet", [debugDll, "build", "--all", "--allow-missing-media"]],
        ["dotnet", [debugDll, "test", "--allow-missing-media"]]
    ],
    adlib: [
        ["dotnet", [debugDll, "build", "--all"]],
        ["dotnet", [debugDll, "test"]]
    ],
    mt32: [
        ["dotnet", [debugDll, "build", "--all"]],
        ["dotnet", [debugDll, "test"]]
    ],
    vga: [
        ["dotnet", [debugDll, "build", "--all", "--allow-missing-media"]],
        ["dotnet", [debugDll, "test", "--allow-missing-media"]]
    ],
    "basic-menu": [
        ["dotnet", [debugDll, "build", "--all", "--allow-missing-media"]],
        ["dotnet", [debugDll, "test", "--allow-missing-media"]]
    ],
    "basic-menu-commodore": [
        ["dotnet", [debugDll, "build", "--all"]],
        ["dotnet", [debugDll, "test"]]
    ],
    "basic-menu-trs80": [
        ["dotnet", [debugDll, "build", "--all"]],
        ["dotnet", [debugDll, "test"]]
    ],
    "basic-menu-coco": [
        ["dotnet", [debugDll, "build", "--all"]],
        ["dotnet", [debugDll, "test"]]
    ],
    "basic-menu-bbc": [
        ["dotnet", [debugDll, "build", "--all"]],
        ["dotnet", [debugDll, "test"]]
    ]
};

function runCommand(cmd, args, cwd) {
    return new Promise(resolve => {
        const child = spawn(cmd, args, { cwd, env: process.env, stdio: ["ignore", "pipe", "pipe"] });
        let output = "";
        child.stdout.on("data", chunk => { output += chunk.toString(); });
        child.stderr.on("data", chunk => { output += chunk.toString(); });
        child.on("error", err => resolve({ code: 1, output: `${output}\n${err.message}` }));
        child.on("close", code => resolve({ code: code ?? 1, output }));
    });
}

async function runTask(task) {
    const started = Date.now();
    let combined = "";
    for (const [cmd, args] of task.commands) {
        const result = await runCommand(cmd, args, task.cwd);
        if (result.output) combined += result.output;
        if (result.code !== 0) {
            return { name: task.name, ok: false, code: result.code, seconds: (Date.now() - started) / 1000, output: combined };
        }
    }
    return { name: task.name, ok: true, code: 0, seconds: (Date.now() - started) / 1000, output: combined };
}

async function runPool(tasks, concurrency) {
    if (tasks.length === 0) {
        console.log("No tasks selected.");
        return [];
    }
    const results = [];
    let nextIndex = 0;
    const workers = Array.from({ length: Math.min(concurrency, tasks.length) }, async () => {
        while (true) {
            const idx = nextIndex++;
            if (idx >= tasks.length) break;
            const res = await runTask(tasks[idx]);
            results.push(res);
            const status = res.ok ? "PASS" : `FAIL (exit ${res.code})`;
            console.log(`${status} ${res.name} (${res.seconds.toFixed(1)}s)`);
            if (res.output.trim()) {
                const log = res.ok ? console.log : console.error;
                log(`--- Output from ${res.name} ---\n${res.output.trim()}\n--- End ${res.name} ---`);
            }
        }
    });
    await Promise.all(workers);
    return results;
}

async function main() {
    const args = process.argv.slice(2);
    const kind = args[0];
    let planPath = null;
    // Dynamically match the runner's available CPU parallelism (respects Linux cgroup quotas),
    // capped at 8 to avoid spawning excessive simultaneous .NET hosts on large dev machines.
    const detectedCores = Math.max(1, availableParallelism());
    let concurrency = Math.min(detectedCores, 8);

    for (let i = 1; i < args.length; i++) {
        switch (args[i]) {
            case "--plan": planPath = args[++i]; break;
            case "--concurrency": concurrency = Number(args[++i]); break;
            default:
                console.error(`Unknown argument: ${args[i]}`);
                process.exit(1);
        }
    }

    if (!planPath || !["dap", "samples", "project-dap"].includes(kind) || !Number.isInteger(concurrency) || concurrency < 1) {
        console.error("Usage: node tools/Run-CiTasks.mjs <dap|samples|project-dap> --plan <ci-plan.json> [--concurrency N]");
        process.exit(1);
    }

    const plan = JSON.parse(readFileSync(planPath, "utf8"));
    let tasks = [];

    if (kind === "dap") {
        tasks = (plan.dapScripts ?? []).map(script => ({
            name: script,
            cwd: root,
            commands: [[process.execPath, [script]]]
        }));
    } else if (kind === "project-dap") {
        tasks = (plan.projectDapScripts ?? []).map(script => ({
            name: script,
            cwd: root,
            commands: [[process.execPath, [script]]]
        }));
    } else if (kind === "samples") {
        tasks = (plan.samples ?? []).map(name => {
            const commands = SAMPLE_STEPS[name];
            if (!commands) throw new Error(`Unknown sample: ${name}`);
            return { name: `sample/${name}`, cwd: join(root, "sample", name), commands };
        });
    }

    console.log(`Running ${tasks.length} ${kind} task(s) with concurrency ${Math.min(concurrency, Math.max(tasks.length, 1))} (detected ${detectedCores} core(s))...`);
    const results = await runPool(tasks, concurrency);
    const failed = results.filter(r => !r.ok);
    if (failed.length > 0) {
        console.error(`${failed.length} of ${results.length} ${kind} task(s) failed: ${failed.map(f => f.name).join(", ")}`);
        process.exit(1);
    }
    console.log(`All ${results.length} ${kind} task(s) passed.`);
}

main();
