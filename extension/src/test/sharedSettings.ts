// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import * as fs from "node:fs";
import * as vscode from "vscode";

async function until(what: string, probe: () => boolean, timeout = 20000): Promise<void> {
    for (const end = Date.now() + timeout; !probe();) {
        if (Date.now() > end) throw new Error(`Timed out waiting for ${what}.`);
        await new Promise(resolve => setTimeout(resolve, 100));
    }
}

/**
 * The media history's settings kept in step with the roaming settings.json: a user change in VS Code is written to
 * the file, a change in the file reaches VS Code's user settings, a workspace value stays out of the file, and the file
 * keeps what else it holds.
 */
export async function testSharedSettings(): Promise<void> {
    const file = process.env.RETROCORE_SETTINGS;
    assert.ok(file, "The tests name the roaming settings with RETROCORE_SETTINGS.");
    const settings = (): vscode.WorkspaceConfiguration => vscode.workspace.getConfiguration("retrocore.media.history");
    const held = (): Record<string, unknown> | undefined => {
        try {
            return JSON.parse(fs.readFileSync(file, "utf8")) as Record<string, unknown>;
        } catch {
            return undefined;
        }
    };
    const fileSize = (): unknown => (held()?.media as { history?: { size?: unknown } } | undefined)?.history?.size;

    await settings().update("size", 512, vscode.ConfigurationTarget.Global);
    await until("VS Code's size in settings.json", () => fileSize() === 512);

    const written = held() ?? {};
    written.desktop = { theme: "dark" };
    written.media = { history: { ...(written.media as { history?: object } | undefined)?.history, size: 2048 } };
    fs.writeFileSync(file, JSON.stringify(written, undefined, 2));
    await until("settings.json's size in VS Code", () => settings().inspect("size")?.globalValue === 2048);

    await settings().update("size", 4096, vscode.ConfigurationTarget.Workspace);
    try {
        await new Promise(resolve => setTimeout(resolve, 2000));
        assert.equal(fileSize(), 2048, "A workspace value is not written to settings.json.");
    } finally {
        await settings().update("size", undefined, vscode.ConfigurationTarget.Workspace);
    }

    await settings().update("size", undefined, vscode.ConfigurationTarget.Global);
    await until("the default size in settings.json", () => fileSize() === 1024);
    assert.equal((held()?.desktop as { theme?: unknown } | undefined)?.theme, "dark", "Retrocore Desktop's settings are kept.");
    console.log("Shared settings passed: VS Code's media history settings and settings.json's are kept in step at the user level.");
}
