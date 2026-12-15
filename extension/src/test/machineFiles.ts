// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import * as fs from "node:fs";
import * as path from "node:path";
import * as vscode from "vscode";
import type { MachineEntry, MachineList } from "../machineEntry";

interface Row { id: string; value: string }
interface Mark { file?: string; starred: boolean }

async function until<T>(what: string, probe: () => Promise<T | undefined> | T | undefined, timeout = 20000): Promise<T> {
    for (const end = Date.now() + timeout; ;) {
        const value = await probe();
        if (value !== undefined) return value;
        if (Date.now() > end) throw new Error(`Timed out waiting for ${what}.`);
        await new Promise(resolve => setTimeout(resolve, 100));
    }
}

const list = (): Thenable<MachineList> => vscode.commands.executeCommand<MachineList>("retrocore.machines.list");
const every = (machines: MachineList): MachineEntry[] => [...machines.dataFolders.flatMap(data => data.machines), ...machines.files, ...machines.recent];
const named = async (name: string): Promise<MachineEntry | undefined> => every(await list()).find(entry => entry.name === name);
const mark = (): Thenable<Mark> => vscode.commands.executeCommand<Mark>("retrocore.machines.mark");
const rows = (): Thenable<Row[]> => vscode.commands.executeCommand<Row[]>("retrocore.device.hardware");
const read = (file: string): Record<string, unknown> => JSON.parse(fs.readFileSync(file, "utf8")) as Record<string, unknown>;

// Waits for the views to show this off machine with a row that is wanted.
async function offRow(name: string, id: string, wanted: (row: Row) => boolean, what: string): Promise<void> {
    await until(what, async () => {
        if (await vscode.commands.executeCommand<string | undefined>("retrocore.machine.off") !== name) return undefined;
        const row = (await rows()).find(candidate => candidate.id === id);
        return row !== undefined && wanted(row) ? true : undefined;
    });
}

/**
 * Machine files: the off II Plus with a card added saved as a machine, starred from the Machine view, a setting
 * changed in its file while off, started, described and renamed; a recent quick start kept with Save as Machine; a
 * new machine made; and each removed.
 */
export async function testMachineFiles(): Promise<void> {
    await vscode.commands.executeCommand("workbench.view.extension.retrocore");
    await vscode.commands.executeCommand("retrocore.machines.focus");
    const plus = "Apple II Plus (Retrocore)";
    const name = "Retrocore test: II Plus with a Disk II";
    await offRow(plus, "memory", row => row.value === "32 KB", "the II Plus the off machine's test left");
    const before = await list();
    assert.ok(before.recent.some(entry => entry.name === plus), "Start Machine's II Plus is a recent quick start");
    assert.equal(before.dataFolders[0]?.default, true, "the default data folder comes first");
    const data = before.dataFolders[0].path;

    // Saved with its setting and the card added off, in the default data folder, in a folder of its own.
    await vscode.commands.executeCommand("retrocore.machine.change", "hardware", { id: "slot5", action: "addDiskII", sectors: 16 });
    await offRow(plus, "slot5", row => /Disk II/.test(row.value), "the Disk II in slot 5");
    assert.deepEqual(await mark(), { file: undefined, starred: false }, "a setup is no machine file");
    const saved = await vscode.commands.executeCommand<string | undefined>("retrocore.machines.saveAs", undefined, name);
    assert.equal(saved, path.join(data, "Machines", name.replace(/:/g, "_"), `${name.replace(/:/g, "_")}.machine.retrocore`));
    const file = saved ?? "";
    const kept = read(file);
    assert.equal(kept.machine, "apple2-iiplus");
    assert.deepEqual(kept.options, { ramKilobytes: 32 });
    assert.equal((kept.cards as Record<string, string> | undefined)?.["5"], "diskII16", "with the card");
    await offRow(name, "slot5", row => /Disk II/.test(row.value), "the saved machine shown off");
    assert.equal((await mark()).file, file);

    // The Machine view's star stars the machine shown, in the roaming settings. VS Code gives an inline button's
    // command the row it is on, as here.
    const row = { machine: (await rows()).find(candidate => candidate.id === "model") };
    assert.ok(await vscode.commands.executeCommand<boolean>("retrocore.machines.star", row, [row]));
    await until("the machine starred", async () => (await mark()).starred ? true : undefined);
    assert.equal((await named(name))?.starred, true);

    // A setting changed off is its file's, and the card stays.
    await vscode.commands.executeCommand("retrocore.machine.setting", "ramKilobytes", 16);
    await offRow(name, "memory", row => row.value === "16 KB", "16 KB, off");
    assert.match((await rows()).find(row => row.id === "slot5")?.value ?? "", /Disk II/, "the card stays");
    assert.deepEqual(read(file).options, { ramKilobytes: 16 });

    // Started, it has them, under its own name.
    assert.ok(await vscode.commands.executeCommand<boolean>("retrocore.machine.boot"));
    const session = vscode.debug.activeDebugSession;
    if (session?.type !== "retrocore") throw new Error("The machine did not start a Retrocore session.");
    try {
        assert.equal(session.name, name);
        const hardware = (await session.customRequest("retro/devices") as { hardware: Row[] }).hardware;
        assert.match(hardware.find(row => row.id === "slot5")?.value ?? "", /Disk II/, "the started machine has its card");
        assert.equal(hardware.find(row => row.id === "memory")?.value, "16 KB");
        assert.equal(await vscode.commands.executeCommand<boolean>("retrocore.machines.rename", file, "Not while it runs"), false,
            "a running machine is not renamed");
    } finally {
        await vscode.debug.stopDebugging(session);
    }
    await offRow(name, "slot5", row => /Disk II/.test(row.value), "the machine off again");

    // Described and renamed: its folder follows its name, and the view shows it there.
    assert.ok(await vscode.commands.executeCommand<boolean>("retrocore.machines.describe", file, "DOS 3.3 in slot 5"));
    assert.equal((await named(name))?.description, "DOS 3.3 in slot 5");
    const renamed = "Retrocore test, renamed";
    assert.ok(await vscode.commands.executeCommand<boolean>("retrocore.machines.rename", file, renamed));
    const moved = path.join(data, "Machines", renamed, `${renamed}.machine.retrocore`);
    assert.ok(fs.existsSync(moved), "the file and its folder have the new name");
    assert.equal(fs.existsSync(path.dirname(file)), false, "and the old folder is gone");
    await offRow(renamed, "slot5", row => /Disk II/.test(row.value), "the renamed machine shown off");
    assert.deepEqual(await mark(), { file: moved, starred: true }, "still starred");

    // A recent quick start kept with Save as Machine moves into the data folder, out of the recent ones.
    const quick = (await list()).recent.find(entry => entry.name === plus);
    assert.ok(quick);
    const keptQuick = await vscode.commands.executeCommand<string | undefined>("retrocore.machines.saveAs", quick.path, "Retrocore test: kept");
    assert.equal(keptQuick, path.join(data, "Machines", "Retrocore test_ kept", "Retrocore test_ kept.machine.retrocore"));
    const after = await list();
    assert.equal(after.recent.some(entry => entry.path === quick.path), false, "no longer a quick start");
    assert.equal(every(after).find(entry => entry.path === keptQuick)?.id, quick.id, "the same machine, its id kept");

    // New Machine makes a catalog machine in the data folder.
    const made = await vscode.commands.executeCommand<string | undefined>("retrocore.machines.new", "apple2-iie", "Retrocore test: IIe");
    assert.equal(read(made ?? "").machine, "apple2-iie");
    await offRow("Retrocore test: IIe", "model", () => true, "the new machine set up off");

    // Each removed, and the II Plus set up again for the tests after.
    for (const gone of [moved, keptQuick ?? "", made ?? ""]) {
        assert.ok(await vscode.commands.executeCommand<boolean>("retrocore.machines.remove", gone, true));
        assert.equal(fs.existsSync(path.dirname(gone)), false, "its folder is gone");
    }
    assert.equal(every(await list()).some(entry => entry.starred === true), false, "a machine removed is unstarred");
    await vscode.commands.executeCommand("retrocore.machine.switch", {
        configuration: { type: "retrocore", request: "launch", name: plus, machine: "apple2", model: "iiplus", ramKilobytes: 32 },
        source: { kind: "setup", setup: { machineId: "apple2-iiplus", kind: "machine", options: { ramKilobytes: 32 } } }
    });
    await offRow(plus, "memory", row => row.value === "32 KB", "the II Plus again");
    // Its saved machine still has the card added at the start, which the tests after do not expect.
    await vscode.commands.executeCommand("retrocore.machine.change", "hardware", { id: "slot5", action: "removeCard" });
    await offRow(plus, "slot5", row => row.value === "empty", "slot 5 empty again");

    console.log("Machine files passed: a machine set up off is saved as one with its setting and card, starred, changed off in its file, started, described and renamed; a quick start is kept, a new machine made, and each removed.");
}
