// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import assert from "node:assert/strict";
import test from "node:test";
import { type BasicVolume, diskPrograms, diskTargets, isDiskImage } from "../basicDisk";

const volumes: BasicVolume[] = [
    { number: 1, fileSystem: "SOS", name: "BASIC", writable: true, files: [{ path: "HELLO", locked: true }, { path: "WORK/MENU", locked: false }] },
    { number: 2, fileSystem: "Apple Pascal", name: "", writable: false, files: [{ path: "GAME", locked: false }] }
];

test("Import offers every volume's programs", () => {
    assert.deepEqual(diskPrograms(volumes), [
        { label: "HELLO", description: "SOS BASIC", place: { volume: 1, file: "HELLO" } },
        { label: "WORK/MENU", description: "SOS BASIC", place: { volume: 1, file: "WORK/MENU" } },
        { label: "GAME", description: "Apple Pascal", place: { volume: 2, file: "GAME" } }
    ]);
});

test("Export offers a new file and the unlocked programs, where the disk takes them", () => {
    assert.deepEqual(diskTargets(volumes), [
        { label: "New file…", description: "SOS BASIC", place: { volume: 1 } },
        { label: "Replace WORK/MENU", description: "SOS BASIC", place: { volume: 1, file: "WORK/MENU" } }
    ]);
});

test("A disk image is told from a program by its extension", () => {
    assert.ok(isDiskImage("/disks/WORK.DSK"));
    assert.ok(isDiskImage("C:\\disks\\work.woz"));
    assert.ok(isDiskImage("/disks/work.d81"), "a Commodore 1581's");
    assert.ok(isDiskImage("/packs/work.dsk44"), "an Alto Model 44 pack");
    assert.ok(!isDiskImage("/work/PROGRAM#fc0801"));
    assert.ok(!isDiskImage("/work/program.bin"));
    assert.ok(!isDiskImage("/work/PROG.DO"), "a Model 100 text file");
});
