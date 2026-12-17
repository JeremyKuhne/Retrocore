// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import * as vscode from "vscode";

interface Row { id: string; description: string; contextValue: string; tooltip: string }
interface Device { id: string; mountGeneration: number; launchOnly: boolean; resetRequired: boolean }

const rows = (): Thenable<Row[]> => vscode.commands.executeCommand<Row[]>("retrocore.device.driveRows");

async function row(id: string, wanted: (row: Row) => boolean): Promise<Row> {
    for (let attempt = 0; attempt < 100; attempt++) {
        const found = (await rows()).find(candidate => candidate.id === id);
        if (found !== undefined && wanted(found)) return found;
        await new Promise(resolve => setTimeout(resolve, 100));
    }
    throw new Error(`The cartridge row ${id} did not reach the wanted state.`);
}

async function start(workspace: vscode.WorkspaceFolder, machine: string, args: Record<string, unknown>): Promise<vscode.DebugSession> {
    const root = workspace.uri.fsPath;
    assert.equal(await vscode.debug.startDebugging(workspace, {
        type: "retrocore", request: "launch", name: `Cartridge ${machine}`, machine, roms: "sdk",
        controllers: false, stopOnEntry: true, sound: "off",
        debugHost: path.join(root, "artifacts", "AnyCPU", "Release", "Retrocore.Debug", "net11.0", "Retrocore.Debug.dll"),
        ...args
    }), true);
    const session = vscode.debug.activeDebugSession;
    if (session === undefined) throw new Error("The cartridge session did not start.");
    return session;
}

/** The real Drives view shows cartridge commands, reset state and launch-only fallback. */
export async function testCartridgeView(workspace: vscode.WorkspaceFolder): Promise<void> {
    const folder = fs.mkdtempSync(path.join(os.tmpdir(), "retrocore-cartridge-view-"));
    const first = path.join(folder, "first.rom");
    const second = path.join(folder, "second.rom");
    fs.writeFileSync(first, Buffer.from([0x55, 0xAA, 0x12]));
    fs.writeFileSync(second, Buffer.from([0xAA, 0x55, 0x34]));
    await vscode.commands.executeCommand("workbench.view.extension.retrocore");
    try {
        let session = await start(workspace, "coco", {});
        const coco = await row("cartridge", candidate => candidate.contextValue.includes("insert"));
        assert.doesNotMatch(coco.contextValue, /\beject\b/);
        const listed = (await session.customRequest("retro/devices") as { devices: Device[] }).devices;
        const empty = listed.find(device => device.id === "cartridge");
        assert.ok(empty);
        assert.equal(await vscode.commands.executeCommand("retrocore.machine.change", "device",
            { id: "cartridge", action: "insert", path: first, generation: empty.mountGeneration }), true);
        const mounted = await row("cartridge", candidate => candidate.description.includes("reset to start"));
        assert.match(mounted.contextValue, /\beject\b/);
        assert.match(mounted.contextValue, /\bresetCartridge\b/);
        assert.match(mounted.tooltip, /ROM-only; not saved back/);
        const current = (await vscode.commands.executeCommand<Device[]>("retrocore.device.list")).find(device => device.id === "cartridge");
        assert.ok(current);
        await vscode.commands.executeCommand("retrocore.device.reset", { device: current });
        const reset = await row("cartridge", candidate => !candidate.description.includes("reset to start"));
        assert.doesNotMatch(reset.contextValue, /\bresetCartridge\b/);
        await vscode.commands.executeCommand("retrocore.device.eject", { device: current });
        await row("cartridge", candidate => candidate.description.includes("empty") && candidate.description.includes("reset to start"));
        await vscode.debug.stopDebugging(session);

        session = await start(workspace, "colecovision", { cartridge: [first, second] });
        const fixed = await row("cartridge", candidate => candidate.description.includes("launch-only"));
        assert.match(fixed.contextValue, /\blaunchOnly\b/);
        assert.doesNotMatch(fixed.contextValue, /\binsert\b|\beject\b/);
        assert.match(fixed.tooltip, /Launch-only/);
        const coleco = (await session.customRequest("retro/devices") as { devices: Device[] }).devices.find(device => device.id === "cartridge");
        assert.equal(coleco?.launchOnly, true);
        await vscode.debug.stopDebugging(session);
        console.log("Isolated VS Code passed: cartridge rows show Insert/Eject, reset to start, and launch-only fallback.");
    } finally {
        fs.rmSync(folder, { recursive: true, force: true });
    }
}
