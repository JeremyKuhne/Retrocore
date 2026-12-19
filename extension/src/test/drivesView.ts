// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import * as vscode from "vscode";
import type { Device } from "../drives";
import { languageRequest } from "../languageClient";

/** A History row as the Drives view draws it. */
interface HistoryRow { id: string; label: string; description: string; contextValue: string; tooltip: string }

/** A drive's History rows, listed afresh, and the history's id. */
const historyRows = (id: string): Thenable<{ history?: string; rows: HistoryRow[] } | undefined> =>
    vscode.commands.executeCommand("retrocore.device.historyRows", id);

/** A drive row as the Drives view draws it. */
interface DriveRow { id: string; label: string; description: string; contextValue: string; icon?: string; mark: string; tooltip: string }

const driveRows = (): Thenable<DriveRow[]> => vscode.commands.executeCommand<DriveRow[]>("retrocore.device.driveRows");

// Waits for a drive's row to be as wanted, as the host's retro/devices events redraw it.
async function row(id: string, wanted: (row: DriveRow) => boolean, what: string, timeout = 20000): Promise<DriveRow> {
    let last: DriveRow | undefined;
    for (const end = Date.now() + timeout; ;) {
        last = (await driveRows()).find(candidate => candidate.id === id);
        if (last !== undefined && wanted(last)) return last;
        if (Date.now() > end) throw new Error(`Timed out waiting for ${what}; the row was ${JSON.stringify(last)}.`);
        await new Promise(resolve => setTimeout(resolve, 100));
    }
}

// Waits for a drive's History rows to be as wanted.
async function history(id: string, wanted: (rows: HistoryRow[]) => boolean, what: string, timeout = 20000): Promise<{ history?: string; rows: HistoryRow[] }> {
    let last: { history?: string; rows: HistoryRow[] } | undefined;
    for (const end = Date.now() + timeout; ;) {
        last = await historyRows(id);
        if (last !== undefined && wanted(last.rows)) return last;
        if (Date.now() > end) throw new Error(`Timed out waiting for ${what}; the rows were ${JSON.stringify(last)}.`);
        await new Promise(resolve => setTimeout(resolve, 100));
    }
}

// Drive 0's disk's History: a manifest damaged in the store, which runTest.ts moves apart with RETROCORE_LOCAL_DATA,
// shows as a damaged row, and is deleted through the request the row's Delete sends.
async function testDamagedVersion(): Promise<void> {
    const localData = process.env.RETROCORE_LOCAL_DATA;
    assert.ok(localData, "the tests' hosts keep their local data apart");
    const kept = await history("disk0", rows => rows.some(row => row.contextValue.includes("mediaVersion")), "the disk's first version");
    assert.ok(kept.history, "the disk keeps a history");
    const damagedId = "20200101T000000000-0000dead";
    const manifest = path.join(localData, "History", "Media", kept.history, `${damagedId}.json`);
    fs.writeFileSync(manifest, "{\"id\": ");

    const listed = await history("disk0", rows => rows.some(row => row.contextValue === "damagedVersion"), "the damaged version's row");
    const damaged = listed.rows.find(row => row.contextValue === "damagedVersion");
    assert.equal(damaged?.description, "damaged");
    assert.equal(damaged?.id, `disk0/history/${damagedId}`);
    assert.match(damaged?.tooltip ?? "", /damaged, so it cannot be restored/);
    assert.equal(listed.rows.at(-1)?.contextValue, "damagedVersion", "the oldest row, as its id's time is the oldest");

    await vscode.commands.executeCommand("retrocore.machine.change", "device", { id: "disk0", action: "deleteVersion", version: damagedId });
    const after = await history("disk0", rows => !rows.some(row => row.contextValue === "damagedVersion"), "the damaged version deleted");
    assert.ok(after.rows.some(row => row.contextValue.includes("mediaVersion")), "the readable versions are kept");
    assert.equal(fs.existsSync(manifest), false);
}

async function testBbcCassetteProtection(workspace: vscode.WorkspaceFolder, folder: string): Promise<void> {
    const root = workspace.uri.fsPath;
    const tape = path.join(folder, "program.uef");
    fs.writeFileSync(tape, Buffer.concat([Buffer.from("UEF File!\0"), Buffer.from([10, 0, 0x10, 0x01, 2, 0, 0, 0, 0xFF, 0xFF])]));
    assert.equal(await vscode.debug.startDebugging(workspace, {
        type: "retrocore", request: "launch", name: "BBC cassette protection", machine: "bbc", model: "bbcb",
        sdkRoms: path.join(root, "src", "Retrocore.Machines.Acorn", "Roms"), cassette: tape, stopOnEntry: true,
        speed: "max", sound: "off",
        debugHost: path.join(root, "artifacts", "AnyCPU", "Release", "Retrocore.Debug", "net11.0", "Retrocore.Debug.dll")
    }), true);
    const session = vscode.debug.activeDebugSession;
    assert.ok(session);
    try {
        const cassette = await row("cassette", candidate => candidate.description.includes("program.uef"), "the BBC UEF cassette");
        const device = (await vscode.commands.executeCommand<Device[]>("retrocore.device.list")).find(candidate => candidate.id === "cassette");
        assert.equal(device?.media?.writeProtected, true);
        assert.ok(!device?.operations.includes("writeProtect"), "the BBC cassette reports protection but cannot toggle it");
        assert.match(cassette.description, /write-protected/);
        assert.match(cassette.tooltip, /Guest write protection \(Locked: the machine cannot write it\)/);
        assert.doesNotMatch(cassette.contextValue, /\b(locked|unlocked)\b/, "no lock toggle is offered");
    } finally {
        await vscode.debug.stopDebugging(session);
    }
}

/**
 * The Drives view: a Color Computer's disk drive shows its picture with its lock badge and the image's state, and the
 * image changing on disk or being marked read-only shows in its row as the host's watcher sees it.
 */
export async function testDrivesView(workspace: vscode.WorkspaceFolder): Promise<void> {
    const root = workspace.uri.fsPath;
    const folder = fs.mkdtempSync(path.join(os.tmpdir(), "retrocore-drives-"));
    const disk = path.join(folder, "work.dsk");
    const blank = Buffer.alloc(35 * 18 * 256, 0xFF);
    fs.writeFileSync(disk, blank);
    await vscode.commands.executeCommand("workbench.view.extension.retrocore");
    try {
        assert.equal(await vscode.debug.startDebugging(workspace, {
            type: "retrocore", request: "launch", name: "Drives view", machine: "coco", model: "coco2",
            sdkRoms: path.join(root, "src", "Retrocore.Machines.Coco", "Roms"), disks: [disk], stopOnEntry: true,
            speed: "max", sound: "off",
            debugHost: path.join(root, "artifacts", "AnyCPU", "Release", "Retrocore.Debug", "net11.0", "Retrocore.Debug.dll")
        }), true);

        // The disk as read: unlocked, the same as its image, with Save As in its menu and the lock toggle.
        const read = await row("disk0", candidate => candidate.description.startsWith("work.dsk"), "drive 0's disk");
        assert.equal(read.mark, "", "the disk is the same as its image");
        assert.match(read.contextValue, /\bunlocked\b/);
        assert.match(read.contextValue, /\bsave\b/);
        assert.match(read.contextValue, /\breplace\b/, "loaded media has a visible Replace action");
        assert.doesNotMatch(read.contextValue, /\bchanged/);
        assert.match(path.basename(read.icon ?? ""), /^floppy525-unlocked-idle-light-[0-9a-f]{8}\.svg$/);
        assert.ok(fs.existsSync(read.icon ?? ""), "the icon is written out");
        assert.match(read.tooltip, /The same as its image/);
        assert.match(read.tooltip, /Guest write protection \(Unlocked: the machine can write it\)/);
        assert.ok((await vscode.commands.getCommands(true)).includes("retrocore.device.replace"), "Replace is registered in the editor");
        const device = (await vscode.commands.executeCommand<Device[]>("retrocore.device.list")).find(candidate => candidate.id === "disk0");
        assert.ok(device);
        const data = process.env.RETROCORE_DATA_FOLDER;
        assert.ok(data, "the editor test keeps its libraries apart");
        const library = path.join(data, "Software");
        fs.mkdirSync(library, { recursive: true });
        const picker = path.join(library, "picker.dsk");
        fs.copyFileSync(disk, picker);
        const images = await languageRequest<{ images: { file: string }[] }>("retrocore/libraries/images", { formats: device.formats, machine: "coco" });
        assert.ok(images.images.some(image => image.file === picker), "Replace has a library pick, so cancel closes the picker rather than a native dialog");
        const replacing = vscode.commands.executeCommand("retrocore.device.replace", { device, owner: vscode.debug.activeDebugSession });
        await new Promise(resolve => setTimeout(resolve, 200));
        await vscode.commands.executeCommand("workbench.action.closeQuickOpen");
        await replacing;
        assert.equal(path.basename((await vscode.commands.executeCommand<Device[]>("retrocore.device.list")).find(candidate => candidate.id === "disk0")?.media?.label ?? ""), "work.dsk",
            "cancelling Replace leaves the mounted image alone");

        // A version whose manifest cannot be read has a row of its own in the disk's History, with Delete alone in
        // its menu, and the delete request takes it away.
        await testDamagedVersion();

        // Written by something else: the row marks the image stale and says so.
        const outside = Buffer.from(blank);
        outside[0] = 0x55;
        fs.writeFileSync(disk, outside);
        const stale = await row("disk0", candidate => candidate.mark === "stale", "the image changed on disk");
        assert.match(stale.description, /image changed on disk/);
        assert.match(stale.tooltip, /Image changed on disk: .*when read/);

        // Reverted, the disk is the image as it is now, so the mark goes; a disk the machine did not change leaves
        // nothing for Undo.
        await vscode.commands.executeCommand("retrocore.machine.change", "device", { id: "disk0", action: "revert" });
        const reverted = await row("disk0", candidate => candidate.mark === "", "the disk read again from its image");
        assert.doesNotMatch(reverted.description, /image changed on disk/);

        // Marked read-only: a read-only image.
        fs.chmodSync(disk, 0o444);
        const readOnly = await row("disk0", candidate => /read-only image/.test(candidate.description), "the read-only image");
        assert.match(readOnly.tooltip, /Host image \(Read-only file/);

        // Locked from the menu: the badge closes.
        await vscode.commands.executeCommand("retrocore.machine.change", "device", { id: "disk0", action: "writeProtect", writeProtected: true });
        const locked = await row("disk0", candidate => /\blocked\b/.test(candidate.contextValue), "the locked disk");
        assert.match(path.basename(locked.icon ?? ""), /^floppy525-locked-/);
        assert.match(locked.description, /write-protected.*read-only image/, "guest protection and host read-only state are both shown");
        assert.match(locked.tooltip, /Guest write protection \(Locked: the machine cannot write it\)/);
        assert.match(locked.tooltip, /Host image \(Read-only file/);

        const session = vscode.debug.activeDebugSession;
        if (session !== undefined) await vscode.debug.stopDebugging(session);
        await testBbcCassetteProtection(workspace, folder);
        console.log("Isolated VS Code passed: Replace is visible and cancellable; guest and host protection are distinct, including a BBC UEF cassette without a toggle; image changes, revert and damaged history still work.");
    } finally {
        try { fs.chmodSync(disk, 0o644); } catch { /* Gone. */ }
        fs.rmSync(folder, { recursive: true, force: true });
    }
}
