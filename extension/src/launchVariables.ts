// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The variables a launch configuration or a machine file's paths hold, as VS Code resolves them when it starts a
// launch, and paths inside the workspace written as ${workspaceFolder}/... (portable), so a launch.json entry or a
// machine file in a repository works from another computer's copy. Free of the vscode module, so the unit tests load
// it.

import * as os from "node:os";

// A path's separators, for comparing it with the workspace's.
const slashes = (path: string): string => path.replace(/\\/g, "/");

/**
 * Writes paths inside the workspace as ${workspaceFolder}/..., anywhere in a value, so it works from another
 * computer's copy of the workspace. Windows paths compare without case.
 */
export function portable<T>(value: T, workspace: string | undefined): T {
    if (workspace === undefined) return value;
    const root = slashes(workspace).replace(/\/+$/, "");
    const caseless = /^[a-z]:/i.test(root);
    const within = (path: string): string | undefined => {
        const candidate = slashes(path);
        const head = candidate.slice(0, root.length);
        const same = caseless ? head.toLowerCase() === root.toLowerCase() : head === root;
        if (!same || (candidate.length > root.length && candidate[root.length] !== "/")) return undefined;
        return "${workspaceFolder}" + candidate.slice(root.length);
    };
    const walk = (item: unknown): unknown => {
        if (typeof item === "string") return within(item) ?? item;
        if (Array.isArray(item)) return item.map(walk);
        if (typeof item === "object" && item !== null) {
            return Object.fromEntries(Object.entries(item).map(([key, entry]) => [key, walk(entry)]));
        }
        return item;
    };
    return walk(value) as T;
}

/**
 * Substitutes the variables a launch configuration in launch.json or a machine file uses, as VS Code does when it starts
 * one: ${workspaceFolder}, ${workspaceFolderBasename}, ${userHome} and ${env:NAME}. Anything else is left as it is.
 */
export function resolveVariables<T>(value: T, workspace: string | undefined, env: NodeJS.ProcessEnv = process.env): T {
    if (typeof value === "string") {
        return value.replace(/\$\{([^}]+)\}/g, (whole, name: string) => {
            if (name === "workspaceFolder" && workspace !== undefined) return workspace;
            if (name === "workspaceFolderBasename" && workspace !== undefined) return workspace.split(/[\\/]/).pop() ?? whole;
            if (name === "userHome") return os.homedir();
            if (name.startsWith("env:")) return env[name.slice(4)] ?? "";
            return whole;
        }) as T;
    }
    if (Array.isArray(value)) return value.map(item => resolveVariables(item, workspace, env)) as T;
    if (typeof value === "object" && value !== null) {
        return Object.fromEntries(Object.entries(value).map(([key, item]) => [key, resolveVariables(item, workspace, env)])) as T;
    }
    return value;
}

// Whether a value still holds a variable only VS Code resolves when it starts a launch, such as ${file}.
function hasVariable(value: unknown): boolean {
    if (typeof value === "string") return /\$\{[^}]+\}/.test(value);
    if (Array.isArray(value)) return value.some(hasVariable);
    if (typeof value === "object" && value !== null) return Object.values(value).some(hasVariable);
    return false;
}

/**
 * Whether a launch's value has a variable other than those that a person writes a path with (the workspace's folder or its
 * name, the home folder, the environment's), such as one that runs a command: a file's name can come from anyone, as a library's do.
 */
export function hasOddVariable(value: unknown): boolean {
    if (typeof value === "string") return value.replace(/\$\{(?:workspaceFolder|workspaceFolderBasename|userHome|env:[^${}]*)\}/g, "/").includes("${");
    return typeof value === "object" && value !== null && Object.values(value).some(hasOddVariable);
}

/**
 * A launch.json entry read again, as resolved as it can be here, keeping for each option that still holds a variable
 * only a launch resolves (such as ${file}) the value it was last resolved to.
 */
export function keepResolved(fresh: Record<string, unknown>, previous: Record<string, unknown>): Record<string, unknown> {
    return Object.fromEntries(Object.entries(fresh).map(([key, value]) =>
        [key, hasVariable(value) && key in previous && !hasVariable(previous[key]) ? previous[key] : value]));
}
