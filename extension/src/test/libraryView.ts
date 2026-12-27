// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import * as vscode from "vscode";
import type { Device } from "../drives";

interface Row { node: unknown; label: string; description?: string; contextValue: string }

const rows = (node?: unknown): Thenable<Row[]> => vscode.commands.executeCommand<Row[]>("retrocore.libraries.rows", node);
const run = <T>(name: string, ...parameters: unknown[]): Thenable<T> => vscode.commands.executeCommand<T>(`retrocore.libraries.${name}`, ...parameters);

/** Waits for what a probe gives, as the language server or a machine may still be starting. */
async function until<T>(what: string, probe: () => Promise<T | undefined>): Promise<T> {
    for (const end = Date.now() + 60000; ;) {
        const value = await probe();
        if (value !== undefined) return value;
        if (Date.now() > end) throw new Error(`Timed out waiting for ${what}.`);
        await new Promise(resolve => setTimeout(resolve, 100));
    }
}

/** A 1541 disk with one BASIC program, 10 PRINT. */
function commodoreDisk(name: string): Buffer {
    const sectors = (track: number): number => track <= 17 ? 21 : track <= 24 ? 19 : track <= 30 ? 18 : 17;
    const at = (track: number, sector: number): number => {
        let before = 0;
        for (let each = 1; each < track; each++) before += sectors(each);
        return (before + sector) * 256;
    };
    const disk = Buffer.alloc(at(36, 0));
    const map = at(18, 0);
    disk.set([18, 1, 0x41, 0], map);
    for (let track = 1; track <= 35; track++) {
        const used = track === 18 ? 0b11 : track === 17 ? 0b1 : 0;
        const free = (1 << sectors(track)) - 1 & ~used;
        disk.set([sectors(track) - (track === 18 ? 2 : track === 17 ? 1 : 0), free & 0xFF, free >> 8 & 0xFF, free >> 16 & 0xFF], map + track * 4);
    }
    disk.fill(0xA0, map + 0x90, map + 0xAB);
    disk.write(name, map + 0x90, "latin1");
    disk.write("RC", map + 0xA2, "latin1");
    disk.write("2A", map + 0xA5, "latin1");
    const directory = at(18, 1);
    disk.set([0, 0xFF, 0x82, 17, 0], directory);
    disk.fill(0xA0, directory + 5, directory + 21);
    disk.write(name, directory + 5, "latin1");
    disk[directory + 30] = 1;
    disk.set([0, 9, 0x01, 0x08, 0x07, 0x08, 10, 0, 0x99, 0, 0, 0], at(17, 0));
    return disk;
}

/**
 * The Libraries view: a library added, its title and all that is under it listed, its cheat sheet opened, its release
 * started in a new machine that Continue then leads back to, and an image inserted in that machine's drive.
 */
export async function testLibraryView(): Promise<void> {
    const folder = fs.mkdtempSync(path.join(os.tmpdir(), "retrocore-library-"));
    try {
        const root = path.join(folder, "Sample Games");
        fs.mkdirSync(path.join(root, "Maze"), { recursive: true });
        fs.writeFileSync(path.join(root, "Maze", "maze.d64"), commodoreDisk("MAZE"));
        fs.writeFileSync(path.join(root, "loose.d64"), commodoreDisk("LOOSE"));
        fs.writeFileSync(path.join(root, "Maze", "keys.md"), "| | |\n|---|---|\n| `N` | Go north |\n| `SAVE` | Save your game |\n\n## Hints\n\n- Take the **lamp**.\n");
        fs.writeFileSync(path.join(root, "library.retrocore"), JSON.stringify({
            format: 2, id: "5d3c4c5e6f7a4b8c9d0e1f2a3b4c5d6e", name: "Sample Games", archive: true,
            titles: [{
                id: "a1b2c3d4e5f60718293a4b5c6d7e8f90", name: "Maze", publisher: "Example Software", year: 1984,
                releases: [{
                    id: "b1b2c3d4e5f60718293a4b5c6d7e8f90", platform: "Commodore 64", name: "1.0",
                    images: [{ id: "c1b2c3d4e5f60718293a4b5c6d7e8f90", path: "Maze/maze.d64" }]
                }],
                extras: [{ id: "d1b2c3d4e5f60718293a4b5c6d7e8f90", kind: "cheat-sheet", path: "Maze/keys.md" }]
            }]
        }));

        await vscode.commands.executeCommand("retrocore.libraries.focus");
        assert.equal(await run("add", root), root);
        const library = await until("the library", async () => (await rows()).find(row => row.label === "Sample Games"));
        assert.deepEqual([library.description, library.contextValue], ["archive", "library"]);
        const [maze, loose, ...more] = await rows(library.node);
        assert.deepEqual([maze.label, maze.description, maze.contextValue, loose.label, more.length],
            ["Maze", "Example Software, 1984", "title startable", "In no title (1)", 0]);
        const [release, sheet, ...others] = await rows(maze.node);
        assert.deepEqual([release.label, release.description, sheet.label, others.length], ["Commodore 64, 1.0", "on Commodore 64", "Cheat sheet", 0]);
        assert.deepEqual((await rows(release.node)).map(row => [row.label, row.contextValue]), [["maze.d64", "libraryImage"]]);

        assert.equal((await run<{ type: string }>("openExtra", sheet.node)).type, "text");

        assert.equal(await run("start", maze.node), true);
        const session = await until("the machine", async () => vscode.debug.activeDebugSession);
        assert.equal(session.name, "Maze on Commodore 64");
        // It types what loads the disk.
        await until("RUN on its screen", async () => {
            // The workspace's breakpoint settings apply to every session, such as stopping at the reset as it powers on.
            const { running } = await session.customRequest("retro/display") as { running?: boolean };
            if (running === false) await session.customRequest("continue", { threadId: 1 });
            const { rows: screen } = await session.customRequest("retro/text") as { rows?: string[] };
            return screen?.some(line => /^RUN\b/.test(line)) === true ? true : undefined;
        });
        const again = await until("Continue", async () => (await rows(maze.node)).find(row => row.contextValue === "titleMachine"));
        assert.equal(again.label, "Continue Maze on Commodore 64");

        const [image] = await rows(loose.node);
        assert.equal(await run("insert", image.node), true);
        await until("the other disk", async () => {
            const devices = await vscode.commands.executeCommand<Device[]>("retrocore.device.list");
            return devices.some(device => device.media?.source?.path?.endsWith("loose.d64") === true) ? true : undefined;
        });

        const ended = new Promise<void>(resolve => {
            const listening = vscode.debug.onDidTerminateDebugSession(() => { listening.dispose(); resolve(); });
        });
        await vscode.debug.stopDebugging(session);
        await ended;
    } finally {
        await vscode.commands.executeCommand("workbench.action.closeAllEditors");
        fs.rmSync(folder, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
    }
}
