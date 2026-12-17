// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// A machine file's own media: its Disks and Tapes folders, where Save As and Record go by default, and its Unsaved
// folder, which the language server copies the machine's unsaved media into after a clean stop.

import * as path from "node:path";
import { mkdir, readdir, rmdir, stat } from "node:fs/promises";

/**
 * A launch's machine file as a full path: as given when it is one, else against the launch's folder, its
 * configuration's workspaceFolder or the one given; none for a launch without one, or a relative one with no folder.
 */
export function machineFileOf(configuration: Record<string, unknown>, folder?: string): string | undefined {
    const given = configuration.machineFile;
    if (typeof given !== "string") return undefined;
    if (path.isAbsolute(given)) return given;
    const base = typeof configuration.workspaceFolder === "string" ? configuration.workspaceFolder : folder;
    return base === undefined ? undefined : path.resolve(base, given);
}

/** The folder beside a machine file that holds what it makes of a medium: Disks or Tapes. */
export function mediaFolder(machineFile: string, medium: "disk" | "tape"): string {
    return path.join(path.dirname(machineFile), medium === "tape" ? "Tapes" : "Disks");
}

/**
 * A blank medium's fallback folder: a quick start's data folder, else an existing workspace Disks (or Tapes) folder or
 * the workspace.
 */
export async function fallbackMediaFolder(
    workspace: string | undefined,
    defaultDataFolder: string | undefined,
    quickStart: boolean,
    medium: "disk" | "tape" = "disk"
): Promise<string | undefined> {
    const leaf = medium === "tape" ? "Tapes" : "Disks";
    if (quickStart && defaultDataFolder !== undefined) return path.join(defaultDataFolder, leaf);
    if (workspace !== undefined) {
        const media = path.join(workspace, leaf);
        try {
            if ((await stat(media)).isDirectory()) return media;
        } catch (error) {
            if ((error as NodeJS.ErrnoException).code !== "ENOENT") throw error;
        }
        return workspace;
    }
    return defaultDataFolder === undefined ? undefined : path.join(defaultDataFolder, leaf);
}

/**
 * Where Save As offers to put a medium: its own name, with the format's extension when one is given, in the folder
 * given, or beside its own image when none is.
 */
export function saveTarget(own: string, format: string | undefined, folder: string | undefined): string {
    const name = format === undefined ? path.basename(own) : `${path.parse(own).name}.${format}`;
    return path.join(folder ?? path.dirname(own), name);
}

/**
 * Asks for a file with a machine's media folder there to start in: made first, as a save dialog does not open in one
 * that is not there, and removed after when it is still empty and the file chosen is not in it.
 */
export async function inMediaFolder<T>(folder: string | undefined, ask: () => Promise<T>, chosen: (answer: T) => string | undefined): Promise<T> {
    if (folder === undefined) return await ask();
    const made = await mkdir(folder, { recursive: true }).then(first => first !== undefined, () => false);
    let answer: T | undefined;
    try {
        answer = await ask();
        return answer;
    } finally {
        const file = answer === undefined ? undefined : chosen(answer);
        const inside = file !== undefined && path.relative(folder, path.dirname(file)) === "";
        if (made && !inside && (await readdir(folder).catch(() => ["?"])).length === 0) await rmdir(folder).catch(() => undefined);
    }
}

/**
 * Asks the language server to copy a machine file's unsaved media into its Unsaved folder, as its session has ended.
 * Gives why it could not, or why it left the folder as it was, for the person to read; or nothing.
 */
export async function mirrorAfterStop(machineFile: string,
    request: (method: string, args: Record<string, unknown>) => Promise<{ outcome?: string; error?: string }>): Promise<string | undefined> {
    try {
        return (await request("retrocore/machines/mirror", { machineFile })).error;
    } catch (error) {
        return `The unsaved media are not copied into the machine's Unsaved folder: ${error instanceof Error ? error.message : String(error)}`;
    }
}
