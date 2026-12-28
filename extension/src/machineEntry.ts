// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// A machine file as the language server lists it (retrocore/machines/list), and what Start Machine's setups and
// launches make of one. Free of the vscode module, so the unit tests load it.

import * as fs from "node:fs";
import * as path from "node:path";
import { machineById } from "./machines";
import { resolveVariables } from "./launchVariables";
import { setupConfiguration, type RunKind, type Setup } from "./startFlow";

/** The machine file format this version writes, as MachineFile.CurrentFormat in Retrocore.Hosting gives it. */
const currentFormat = 1;

/** The machine file started last in this workspace, which Start Last Machine starts. */
export const lastMachineKey = "retrocore.lastMachineFile";

/** What a machine file runs, as it keeps it. */
export interface MachineRun { kind: RunKind; path?: string; basicDisk?: string; basicTape?: string; basicModule?: string; basicImage?: string; dos?: "3.2" }

/**
 * A machine as retrocore/machines/list gives it: its file's own keys but its format, with its path, whether it is
 * starred and whether it is of a newer format; or, for a file that cannot be read, its path and the problem.
 */
export interface MachineEntry {
    path: string;
    id?: string;
    name?: string;
    description?: string;
    /** The catalog machine, such as apple2-iiplus. */
    machine?: string;
    options?: Record<string, string | number | boolean>;
    run?: MachineRun;
    cards?: Record<string, unknown>;
    settings?: Record<string, unknown>;
    media?: Record<string, { path?: string } | null>;
    starred?: boolean;
    readOnly?: boolean;
    problem?: string;
}

/** A data folder as retrocore/machines/list gives it. */
export interface DataFolder {
    path: string;
    default: boolean;
    missing: boolean;
    machines: MachineEntry[];
}

/** retrocore/machines/list's answer. */
export interface MachineList {
    dataFolders: DataFolder[];
    files: MachineEntry[];
    /** The quick starts, which aren't saved. */
    recent: MachineEntry[];
    /** The machines opened last, saved or not, the last first. */
    opened: MachineEntry[];
    locationsError?: string;
}

/** The machine file's name for an entry: its own, else its file's. */
export function entryName(entry: MachineEntry): string {
    return entry.name ?? path.basename(entry.path).replace(/\.machine\.retrocore$/i, "");
}

/** The setup a machine file is, named for it: its catalog machine, its settings and what it runs. */
export function entrySetup(entry: MachineEntry): Setup | undefined {
    if (entry.machine === undefined || machineById(entry.machine) === undefined) return undefined;
    const setup: Setup = { name: entryName(entry), machineId: entry.machine, kind: entry.run?.kind ?? "machine", options: { ...entry.options } };
    if (entry.run?.path !== undefined) setup.path = entry.run.path;
    if (entry.run?.basicDisk !== undefined) setup.basicDisk = entry.run.basicDisk;
    if (entry.run?.basicTape !== undefined) setup.basicTape = entry.run.basicTape;
    if (entry.run?.basicModule !== undefined) setup.basicModule = entry.run.basicModule;
    if (entry.run?.basicImage !== undefined) setup.basicImage = entry.run.basicImage;
    if (entry.run?.dos === "3.2") setup.dos = "3.2";
    return setup;
}

/** What retrocore/machines/create and update take of a setup: its catalog machine, its settings and what it runs. */
export function setupFields(setup: Setup): { machine: string; options: Record<string, string | number | boolean>; run: MachineRun | null } {
    let run: MachineRun | null = null;
    if (setup.kind !== "machine") {
        run = { kind: setup.kind };
        if (setup.path !== undefined) run.path = setup.path;
        if (setup.basicDisk !== undefined) run.basicDisk = setup.basicDisk;
        if (setup.basicTape !== undefined) run.basicTape = setup.basicTape;
        if (setup.basicModule !== undefined) run.basicModule = setup.basicModule;
        if (setup.basicImage !== undefined) run.basicImage = setup.basicImage;
        if (setup.dos !== undefined) run.dos = setup.dos;
    }
    return { machine: setup.machineId, options: { ...setup.options }, run };
}

/** The launch configuration that starts a machine file, named for it. */
export function fileLaunch(file: string, name: string): Record<string, unknown> {
    return { type: "retrocore", request: "launch", name, machineFile: file };
}

/**
 * A machine file read from disk, as the list would give it, for a machine shown off whose file is not listed yet; none
 * for a file that cannot be read.
 */
export function readEntry(file: string): MachineEntry | undefined {
    try {
        const read: unknown = JSON.parse(fs.readFileSync(file, "utf8"));
        if (typeof read !== "object" || read === null || Array.isArray(read)) return undefined;
        // A newer format than this version writes is read-only, as the list marks it.
        const { format, ...rest } = read as Record<string, unknown>;
        return { ...rest, path: file, ...typeof format === "number" && format > currentFormat ? { readOnly: true } : {} } as MachineEntry;
    } catch {
        return undefined;
    }
}

/**
 * A machine-file launch's configuration with what its file makes it, for what reads a configuration's machine and
 * settings, such as the Machine view's settings: the setup the file is, under the launch's own keys. Another launch,
 * or one whose file cannot be read, is given as it is.
 */
export function withFileMachine(configuration: Record<string, unknown>, workspaceFolder?: string): Record<string, unknown> {
    const given = configuration.machineFile;
    if (typeof given !== "string") return configuration;
    const folder = typeof configuration.workspaceFolder === "string" ? configuration.workspaceFolder : workspaceFolder;
    const file = path.isAbsolute(given) || folder === undefined ? given : path.resolve(folder, given);
    const entry = readEntry(file);
    const setup = entry === undefined ? undefined : entrySetup(resolveVariables(entry, folder));
    return setup === undefined ? configuration : { ...setupConfiguration(setup), ...configuration };
}

/**
 * A machine's name as a launch's: VS Code replaces the variables in every part of a launch, and even runs the command that one names,
 * while a machine's name can come from anyone, as a library's title does.
 */
export function launchName(name: string): string {
    return name.replaceAll("${", "$ {");
}
