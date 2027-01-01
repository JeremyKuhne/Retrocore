// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Reads Retrocore projects (retrocore.json) as far as the extension needs them: their targets, the machine each runs
// and the launch configuration that debugs one. The debug host builds and checks them (src/Retrocore.Debug/Project);
// this only finds names, so a file it cannot read is left for the host's launch to report. Free of the vscode module,
// so the unit tests walk it.

import * as fs from "node:fs";
import * as path from "node:path";
import { machineById } from "./machines";

/** A project's file name. */
export const projectFileName = "retrocore.json";

/** A target of a project, as a launch names it. */
export interface ProjectTarget {
    /** The project's retrocore.json, a full path. */
    file: string;
    /** The project's name. */
    project: string;
    /** The target's name. */
    name: string;
    /** The target's catalog machine id, such as apple2-iiplus, as the file gives it. */
    machine: string;
    /** The CPU its code is for, its own or its project's, such as 6502; empty when the file gives none. */
    cpu: string;
    /** The target as the file gives it, which decides what the launch builds and starts. */
    definition: Record<string, unknown>;
}

/** The name that picks a target among every project of a root file: project/target. */
export function qualifiedName(target: ProjectTarget): string {
    return `${target.project}/${target.name}`;
}

/**
 * Parses JSON with comments and trailing commas, as the host reads a project file.
 * @throws SyntaxError when the text is not JSON once comments and trailing commas are left out.
 */
export function parseJsonc(text: string): unknown {
    let output = "";
    let index = 0;
    while (index < text.length) {
        const character = text[index];
        if (character === "\"") {
            // A string, kept whole with its escapes.
            const start = index++;
            while (index < text.length && text[index] !== "\"") index += text[index] === "\\" ? 2 : 1;
            output += text.slice(start, ++index);
        } else if (character === "/" && text[index + 1] === "/") {
            while (index < text.length && text[index] !== "\n") index++;
        } else if (character === "/" && text[index + 1] === "*") {
            const end = text.indexOf("*/", index + 2);
            index = end < 0 ? text.length : end + 2;
        } else {
            output += character;
            index++;
        }
    }
    // A comma before a closing bracket, with only white space between, is a trailing comma. Strings were kept whole
    // above, but a string may hold ",]" itself, so the commas are found outside strings only.
    let result = "";
    let inString = false;
    for (let at = 0; at < output.length; at++) {
        const character = output[at];
        if (inString) {
            result += character;
            if (character === "\\") result += output[++at] ?? "";
            else if (character === "\"") inString = false;
            continue;
        }
        if (character === "\"") inString = true;
        if (character === ",") {
            let next = at + 1;
            while (next < output.length && /\s/.test(output[next])) next++;
            if (output[next] === "}" || output[next] === "]") continue;
        }
        result += character;
    }
    return JSON.parse(result);
}

/** The retrocore.json a launch's project names: the file, or the one in the folder it names. */
export function projectFile(project: string): string {
    const full = path.resolve(project);
    try {
        if (fs.statSync(full).isDirectory()) return path.join(full, projectFileName);
    } catch {
        // Neither a file nor a folder: the host's launch says so.
    }
    return full;
}

function read(file: string): Record<string, unknown> {
    const value = parseJsonc(fs.readFileSync(file, "utf8"));
    if (typeof value !== "object" || value === null || Array.isArray(value)) throw new Error(`${file} is not a JSON object.`);
    return value as Record<string, unknown>;
}

function targetsOf(file: string, root: Record<string, unknown>): ProjectTarget[] {
    const project = typeof root.name === "string" ? root.name : path.basename(path.dirname(file));
    const targets = root.targets;
    if (typeof targets !== "object" || targets === null || Array.isArray(targets)) return [];
    return Object.entries(targets as Record<string, unknown>).flatMap(([name, value]) => {
        if (typeof value !== "object" || value === null || Array.isArray(value)) return [];
        const definition = value as Record<string, unknown>;
        // The ROM library builds these, and no machine starts them.
        if (definition.kind === "rom") return [];
        const cpu = definition.cpu ?? root.cpu;
        return [{
            file, project, name, machine: typeof definition.machine === "string" ? definition.machine : "",
            cpu: typeof cpu === "string" ? cpu : "", definition
        }];
    });
}

/** Whether a project file is a root file, which lists other projects' folders. */
export function isRootFile(file: string): boolean {
    try {
        return "projects" in read(file);
    } catch {
        return false;
    }
}

/**
 * The targets a launch's project names: a project's, or each of a root file's projects' in the order it lists them.
 * A project's are in its file's order, as the host lists them, except that here names that are whole numbers come
 * first, as JSON.parse orders them.
 * @throws Error when a file cannot be read or is not JSON.
 */
export function loadTargets(project: string): ProjectTarget[] {
    const file = projectFile(project);
    const root = read(file);
    if (!("projects" in root)) return targetsOf(file, root);
    // The host refuses a root whose projects are not a list of folders, or an empty one.
    if (!Array.isArray(root.projects)) return [];
    return root.projects.flatMap(folder => {
        if (typeof folder !== "string") return [];
        const member = path.join(path.resolve(path.dirname(file), folder), projectFileName);
        return targetsOf(member, read(member));
    });
}

/** The one target a launch's target names, by its name or as project/target, as the host chooses it; none when no target, or more than one, has that name. */
export function findTarget(targets: readonly ProjectTarget[], name: string): ProjectTarget | undefined {
    const named = targets.filter(target => target.name === name || qualifiedName(target) === name);
    return named.length === 1 ? named[0] : undefined;
}

/** Whether a file is in a project's folder or below it, by the folders of the workspace's project files. */
export function inProject(file: string, projectFolders: readonly string[]): boolean {
    const key = (name: string): string => process.platform === "win32" ? path.resolve(name).toLowerCase() : path.resolve(name);
    const own = key(file);
    return projectFolders.some(folder => {
        const relative = path.relative(key(folder), own);
        return relative !== "" && relative !== ".." && !relative.startsWith(`..${path.sep}`) && !path.isAbsolute(relative);
    });
}

/** The launch configuration that builds and debugs a target: F5's, in a workspace with no launch.json. */
export function projectLaunch(target: ProjectTarget): { type: string; request: string; name: string; project: string; target: string } {
    return {
        type: "retrocore", request: "launch", name: `${target.project} · ${target.name} (Retrocore)`,
        project: target.file, target: qualifiedName(target)
    };
}

/**
 * The retrocore/activeTarget notification's parameters: the active target's retrocore.json and name, so the server
 * assembles the open sources with that target's settings (its SDK paths, defines, CPU and platform folders); both
 * null without one, when the server uses each source's first target that assembles it.
 */
export function activeTargetParams(target: ProjectTarget | undefined): { project: string | null; target: string | null } {
    return { project: target?.file ?? null, target: target?.name ?? null };
}

/** The target a project launch configuration names, if the extension can read it; else the host's launch reports why. */
export function launchTarget(configuration: Record<string, unknown>): ProjectTarget | undefined {
    if (typeof configuration.project !== "string" || typeof configuration.target !== "string") return undefined;
    try {
        return findTarget(loadTargets(configuration.project), configuration.target);
    } catch {
        return undefined;
    }
}

/**
 * The launch property a project launch's resolved target goes in: its file, its qualified name and what the file
 * gives it, so the saved machine follows the target and changes with it. The debug host ignores it.
 */
export const projectTargetKey = "retrocoreTarget";

/**
 * A project launch configuration with the machine its target runs filled in, as the catalog configures it, so what
 * reads a session's machine reads the target's (the host sets the same from the target, replacing these), and its
 * saved machine is kept for that target. A configuration that is not a project launch, or names no target the
 * extension can find, is returned as it is.
 */
export function withProjectMachine(configuration: Record<string, unknown>): Record<string, unknown> {
    const target = launchTarget(configuration);
    if (target === undefined) return configuration;
    const machine = machineById(target.machine);
    const { machine: _machine, model: _model, rom: _rom, ...rest } = configuration;
    // The target's machine file, relative to its project's folder, unless the launch gives its own, so the off
    // machine describes it, as the host does for the launch.
    const machineFile = typeof target.definition.machineFile === "string" && rest.machineFile === undefined
        ? { machineFile: path.resolve(path.dirname(target.file), target.definition.machineFile) }
        : {};
    // A Color Computer or a Dragon whose target's code is for the 6309 has one, as the host launches it; a cpu the launch gives
    // stays, for the host to refuse the 6809.
    const cpu = target.cpu === "6309" && rest.cpu === undefined 
        && (machine?.configuration.machine === "coco" || machine?.configuration.machine === "dragon")
        ? { cpu: target.cpu }
        : {};
    return {
        ...rest,
        ...(machine?.configuration ?? {}),
        ...cpu,
        ...machineFile,
        [projectTargetKey]: { file: target.file, target: qualifiedName(target), definition: target.definition }
    };
}

/**
 * Whether a launch runs on a machine file, its own machineFile or its project target's: the file keeps the machine's
 * cards, media and recovery id, so the launch gets no saved machine or recovery id of its own.
 */
export function launchesMachineFile(configuration: Record<string, unknown>): boolean {
    if (typeof configuration.machineFile === "string") return true;
    const resolved = configuration[projectTargetKey];
    const definition = typeof resolved === "object" && resolved !== null && "definition" in resolved ? resolved.definition : undefined;
    if (typeof definition === "object" && definition !== null && "machineFile" in definition) return typeof definition.machineFile === "string";
    return typeof configuration.project === "string" && typeof launchTarget(configuration)?.definition.machineFile === "string";
}

/**
 * A machine-file launch's recovery id: the id its machine file gives, the file relative to the workspace folder when
 * its path is not a full one; none when the launch gives no machine file, a relative one with no workspace folder,
 * or one that cannot be read.
 */
export function machineFileId(configuration: Record<string, unknown>, workspaceFolder: string | undefined): string | undefined {
    const given = configuration.machineFile;
    if (typeof given !== "string") return undefined;
    const folder = typeof configuration.workspaceFolder === "string" ? configuration.workspaceFolder : workspaceFolder;
    if (!path.isAbsolute(given) && folder === undefined) return undefined;
    const file = folder === undefined ? given : path.resolve(folder, given);
    try {
        const read: unknown = JSON.parse(fs.readFileSync(file, "utf8"));
        const id = typeof read === "object" && read !== null && "id" in read ? read.id : undefined;
        return typeof id === "string" ? id : undefined;
    } catch {
        return undefined;
    }
}

/** What separates a project launch's name from its target's in the name its saved machine is kept under. */
export const targetSeparator = "";

/**
 * The name a launch configuration's saved machine and recovery journal are kept under: its own name, or for a project
 * launch its name and its target's as project/target (separated by targetSeparator), so each target of a launch
 * whose target is a variable keeps its own, whether the launch names it by name or as project/target.
 */
export function savedName(configuration: Record<string, unknown>): string | undefined {
    const name = configuration.name;
    if (typeof name !== "string") return undefined;
    const resolved = configuration[projectTargetKey];
    if (typeof resolved === "object" && resolved !== null && "target" in resolved && typeof resolved.target === "string") {
        return `${name}${targetSeparator}${resolved.target}`;
    }
    if (typeof configuration.project !== "string" || typeof configuration.target !== "string") return name;
    // A target the extension cannot find keeps the name it is given, as the host reports it.
    const target = launchTarget(configuration);
    return `${name}${targetSeparator}${target === undefined ? configuration.target : qualifiedName(target)}`;
}

/** A saved name as it is shown: a project launch's as its name · project/target. */
export function savedLabel(saved: string): string {
    return saved.replace(targetSeparator, " · ");
}

/** A saved name's launch configuration name and, for a project launch, its target as project/target. */
export function splitSavedName(saved: string): { name: string; target: string | undefined } {
    const at = saved.indexOf(targetSeparator);
    return at < 0 ? { name: saved, target: undefined } : { name: saved.slice(0, at), target: saved.slice(at + 1) };
}
