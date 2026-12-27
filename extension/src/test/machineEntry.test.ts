// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import { test } from "node:test";
import { entryName, entrySetup, fileLaunch, launchName, readEntry, setupFields, withFileMachine } from "../machineEntry";
import type { Setup } from "../startFlow";

test("a machine file's entry is the setup it was made from, and back", () => {
    const setups: Setup[] = [
        { machineId: "apple2-iiplus", kind: "machine", options: { ramKilobytes: 32 } },
        { machineId: "apple2-iiplus", kind: "source", path: "C:\\work\\main.s", options: {} },
        { machineId: "apple2-iie-enhanced", kind: "dosSource", path: "C:\\work\\main.s", dos: "3.2", options: {} },
        { machineId: "apple3", kind: "basic", path: "C:\\work\\hello.bas", basicDisk: "C:\\work\\business.dsk", options: {} },
        { machineId: "adam", kind: "basic", path: "C:\\work\\hello.smartbasic.bas", basicTape: "C:\\work\\smartbas.ddp", options: {} },
        { machineId: "ti99-4a", kind: "basic", path: "C:\\work\\hello.tixb.bas", basicModule: "C:\\work\\xb.rpk", options: {} },
        { machineId: "altair", kind: "basic", path: "C:\\work\\hello.altair8k.bas", basicImage: "C:\\work\\8kbas.bin", options: {} },
        { machineId: "altair", kind: "basic", path: "C:\\work\\hello.altairdisk.bas", basicDisk: "C:\\work\\basic.dsk", options: {} }
    ];
    for (const setup of setups) {
        const entry = { path: "C:\\Machines\\Work\\Work.machine.retrocore", name: "Work", ...setupFields(setup), run: setupFields(setup).run ?? undefined };
        assert.deepEqual(entrySetup(entry), { ...setup, name: "Work" });
    }
    assert.equal(setupFields(setups[0]).run, null, "the bare machine is no run, which update takes as none");
    assert.equal(entrySetup({ path: "x", machine: "pdp10" }), undefined, "a machine the catalog lacks is no setup");
    assert.equal(entrySetup({ path: "x" }), undefined);
});

test("a machine is named by its file when its name is not there", () => {
    assert.equal(entryName({ path: "C:\\Machines\\Work\\Work.machine.retrocore", name: "Office" }), "Office");
    assert.equal(entryName({ path: path.join("Machines", "Work", "Work.machine.retrocore") }), "Work");
    assert.deepEqual(fileLaunch("C:\\Work.machine.retrocore", "Work"),
        { type: "retrocore", request: "launch", name: "Work", machineFile: "C:\\Work.machine.retrocore" });
});

test("a machine-file launch is described by its file's setup, under the launch's own keys", () => {
    const folder = fs.mkdtempSync(path.join(os.tmpdir(), "retrocore-entry-"));
    try {
        const file = path.join(folder, "Work.machine.retrocore");
        fs.writeFileSync(file, JSON.stringify({
            format: 1, id: "3c0d9a2e-6f41-4b8e-9a51-2f3d6c1e7b90", name: "Work", machine: "apple2-iiplus",
            options: { ramKilobytes: 32 }, run: { kind: "source", path: "${workspaceFolder}/main.s" }
        }));
        assert.equal(readEntry(file)?.name, "Work");
        assert.equal((readEntry(file) as Record<string, unknown> | undefined)?.format, undefined, "the format is the file's, not the machine's");
        assert.equal(readEntry(path.join(folder, "gone.machine.retrocore")), undefined);

        const described = withFileMachine({ type: "retrocore", request: "launch", name: "Work", machineFile: "Work.machine.retrocore" }, folder);
        assert.equal(described.machine, "apple2");
        assert.equal(described.model, "iiplus");
        assert.equal(described.ramKilobytes, 32);
        assert.equal(described.source, `${folder}/main.s`, "its paths are the workspace's");
        assert.equal(described.name, "Work", "the launch's own keys win");
        const plain = { type: "retrocore", name: "Plain", machine: "apple2" };
        assert.equal(withFileMachine(plain, folder), plain, "another launch is as it is");
    } finally {
        fs.rmSync(folder, { recursive: true, force: true });
    }
});

test("a machine's name has no variable that VS Code would put in, nor a command that it would run", () => {
    assert.equal(launchName("Maze ${command:workbench.action.quit} on Commodore 64"), "Maze $ {command:workbench.action.quit} on Commodore 64");
    assert.equal(launchName("$${${file}"), "$$ {$ {file}");
    assert.equal(launchName("Cash $5 {1}"), "Cash $5 {1}");
});
