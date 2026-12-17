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
 * The media history's settings are settings.json's alone: VS Code has none of its own, and the Drives view's clock
 * writes the file, keeping what else it holds.
 */
export async function testHistorySettings(): Promise<void> {
    const file = process.env.RETROCORE_SETTINGS;
    assert.ok(file, "The tests name the roaming settings with RETROCORE_SETTINGS.");
    const inspected = vscode.workspace.getConfiguration("retrocore.media.history").inspect("enabled");
    assert.ok(inspected?.defaultValue === undefined && inspected?.globalValue === undefined,
        "VS Code has no media history settings of its own.");
    const held = (): Record<string, unknown> | undefined => {
        try {
            return JSON.parse(fs.readFileSync(file, "utf8")) as Record<string, unknown>;
        } catch {
            return undefined;
        }
    };
    const enabled = (): unknown => (held()?.media as { history?: { enabled?: unknown } } | undefined)?.history?.enabled;

    const written = held() ?? {};
    written.desktop = { theme: "dark" };
    written.media = { history: { enabled: false, size: 2048 } };
    fs.writeFileSync(file, JSON.stringify(written, undefined, 2));

    await vscode.commands.executeCommand("retrocore.media.history.toggleOn");
    await until("the clock's choice in settings.json", () => enabled() === true);
    assert.equal((held()?.media as { history?: { size?: unknown } } | undefined)?.history?.size, 2048, "The size is kept.");
    assert.equal((held()?.desktop as { theme?: unknown } | undefined)?.theme, "dark", "Retrocore Desktop's settings are kept.");
    console.log("History settings passed: the Drives view writes the media history settings into settings.json.");
}
