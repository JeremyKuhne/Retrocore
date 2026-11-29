// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The benchmark compares batched runs with steps even when a step advances more than one machine-clock cycle.
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, mkdirSync, rmSync, rmdirSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";

const root = resolve(import.meta.dirname, "..");
const desktop = join(root, "artifacts", "AnyCPU", "Release", "Retrocore.Desktop", "net11.0", "retrocore-desktop.dll");
const scratch = mkdtempSync(join(tmpdir(), "retrocore-desktop-benchmark-"));
const atari = join(scratch, "atari");
const bbc = join(scratch, "bbc");
mkdirSync(atari);
mkdirSync(bbc);

const atariOs = Buffer.alloc(0x1000);
atariOs.set([0x4C, 0x00, 0xE0]);
const atariVectors = Buffer.alloc(0x1000);
atariVectors[0xFFD] = 0xE0;
const bbcOs = Buffer.alloc(0x4000);
bbcOs.set([0xAD, 0x40, 0xFE, 0x4C, 0x00, 0xC0]);
bbcOs[0x3FFD] = 0xC0;
const files = [
    [join(atari, "co12399b.rom"), Buffer.alloc(0x800)],
    [join(atari, "co12499b.rom"), atariOs],
    [join(atari, "co14599b.rom"), atariVectors],
    [join(bbc, "os12.rom"), bbcOs],
    [join(bbc, "basic2.rom"), Buffer.alloc(0x4000)],
    [join(bbc, "saa5050"), Buffer.alloc(960)]
];

try {
    for (const [path, bytes] of files) writeFileSync(path, bytes);
    for (const configuration of [
        { machine: "atari800", basicCartridge: "none", romDirectory: atari },
        { machine: "bbc", diskInterface: false, romDirectory: bbc }
    ]) {
        const run = spawnSync("dotnet", [desktop, "--machine", JSON.stringify(configuration), "--benchmark", "0.001"], {
            encoding: "utf8", timeout: 120000
        });
        assert.ifError(run.error);
        assert.equal(run.status, 0, `${configuration.machine}:\n${run.stdout}\n${run.stderr}`);
        assert.match(run.stdout, /^RunCycles ends where stepping does: yes$/m, configuration.machine);
        console.log(`${configuration.machine}: stepped and batched execution match.`);
    }
} finally {
    for (const [path] of files) rmSync(path, { force: true });
    rmdirSync(atari);
    rmdirSync(bbc);
    rmdirSync(scratch);
}
