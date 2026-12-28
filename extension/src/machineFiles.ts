// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The Machines view: the machine files (*.machine.retrocore) the language server's machine library lists
// (retrocore/machines/*): the starred ones, each data folder's, the workspace's, and the recent ones, opened last, with
// the quick starts Start Machine made. Clicking one sets it up off in the Machine and Drives views; its play button starts it. Save as
// Machine... keeps a quick start, or a launch configuration's machine, as a machine file, and the Machine view's star
// stars the machine shown. machineEntry.ts has the entry itself.

import * as fs from "node:fs";
import * as path from "node:path";
import * as vscode from "vscode";
import { languageRequest } from "./languageClient";
import { hasOddVariable } from "./launchVariables";
import { entryName, entrySetup, lastMachineKey, launchName, readEntry, setupFields, withFileMachine, type DataFolder, type MachineEntry, type MachineList } from "./machineEntry";
import { groupedMachines, machineById, type Machine } from "./machines";
import { fileTarget, folder, folderOf, recoveryTargetPrefix, type OffMachine, type OffTarget } from "./offMachine";
import { withProjectMachine } from "./project";
import type { SavedMachines } from "./savedMachine";
import { describeSetup, setupConfiguration, setupFromConfiguration, setupName, startOrigin, type Setup } from "./startFlow";

/** Whether the machine the Machine view shows is a machine file, and starred. */
export interface MachineMark {
    /** The machine file it is, if it is one. */
    file?: MachineEntry;
    starred: boolean;
}

/** The machine files, as the Machine view's star asks after them. */
export interface MachineFiles {
    mark(): MachineMark;
    readonly onDidChange: vscode.Event<void>;
}

/** The machine file Save as Machine... made of each machine, by its recovery id, for one that keeps launching with it. */
const savedKey = "retrocore.savedMachineFiles";

type Group = { group: "starred" | "workspace" | "recent" } | { folder: DataFolder };
type Node = Group | { entry: MachineEntry; under: string };

/** Whether two paths are one file, as the system's file names compare. */
export const samePath = (a: string, b: string): boolean => process.platform === "win32" || process.platform === "darwin"
    ? path.resolve(a).toLowerCase() === path.resolve(b).toLowerCase()
    : path.resolve(a) === path.resolve(b);

const escape = (text: string): string => text.replace(/[\\`*_[\]<>]/g, "\\$&");

/** The machine files: the data folders', the workspace's, the recent quick starts and those opened last. */
export async function listMachines(): Promise<MachineList> {
    // No exclude, so files.exclude applies (one given would replace it); node_modules is still walked, as the file
    // search is quick, and its files left out after, by their path inside the workspace.
    const found = (await vscode.workspace.findFiles("**/*.machine.retrocore"))
        .filter(uri => !vscode.workspace.asRelativePath(uri, false).split(/[\\/]/).includes("node_modules"));
    return await languageRequest<MachineList>("retrocore/machines/list", { files: found.map(uri => uri.fsPath) });
}

/** Every machine a list gives, once. */
function everyEntry(list: MachineList): MachineEntry[] {
    return [...list.dataFolders.flatMap(data => data.machines), ...list.files, ...list.recent];
}

/** A machine's hover: its name, description, machine and what it runs, its cards and media, and where it is. */
function tooltip(entry: MachineEntry): vscode.MarkdownString {
    const text = new vscode.MarkdownString(`**${escape(entryName(entry))}**`);
    if (entry.problem !== undefined) {
        text.appendMarkdown(`\n\nCannot read file: ${escape(entry.problem)}`);
    } else {
        if (entry.description !== undefined) text.appendMarkdown(`\n\n${escape(entry.description)}`);
        const setup = entrySetup(entry);
        text.appendMarkdown(`\n\n${escape(setup === undefined ? entry.machine ?? "" : describeSetup({ ...setup, name: undefined }))}`);
        const cards = Object.entries(entry.cards ?? {}).filter(([, card]) => card !== "empty");
        if (cards.length !== 0) text.appendMarkdown(`\n\nCards: ${cards.map(([slot, card]) => `${escape(String(card))} (slot ${slot})`).join(", ")}`);
        for (const [drive, media] of Object.entries(entry.media ?? {})) {
            if (media?.path !== undefined) text.appendMarkdown(`\n\n- ${escape(drive)}: ${escape(media.path)}`);
        }
        if (entry.readOnly === true) text.appendMarkdown("\n\nRead-only (newer file format).");
    }
    text.appendMarkdown(`\n\n${escape(entry.path)}`);
    return text;
}

class MachinesTree implements vscode.TreeDataProvider<Node> {
    private readonly changed = new vscode.EventEmitter<Node | undefined>();
    readonly onDidChangeTreeData = this.changed.event;
    list: MachineList | undefined;

    // The machine shown, worked out once rather than for each row and kept until redraw(); a change the view is not
    // told of shows after the next redraw().
    private drawnShown: { file: string | undefined } | undefined;

    constructor(private readonly shownFile: () => string | undefined) {}

    private shown(): string | undefined {
        this.drawnShown ??= { file: this.shownFile() };
        return this.drawnShown.file;
    }

    redraw(): void {
        this.drawnShown = undefined;
        this.changed.fire(undefined);
    }

    getChildren(node?: Node): Node[] {
        const list = this.list;
        if (list === undefined) return [];
        if (node === undefined) {
            const groups: Node[] = [];
            if (everyEntry(list).some(entry => entry.starred === true)) groups.push({ group: "starred" });
            // A data folder shows once it has machines, or when it is not there; none at all leaves the welcome.
            for (const data of list.dataFolders) if (data.machines.length !== 0 || data.missing) groups.push({ folder: data });
            if (list.files.length !== 0) groups.push({ group: "workspace" });
            if (list.opened.length !== 0) groups.push({ group: "recent" });
            return groups;
        }
        if ("entry" in node) return [];
        const under = this.key(node);
        const entries = "folder" in node ? node.folder.machines
            : node.group === "starred" ? everyEntry(list).filter(entry => entry.starred === true)
                : node.group === "workspace" ? list.files : list.opened;
        return entries.map(entry => ({ entry, under }));
    }

    private key(group: Group): string {
        return "folder" in group ? group.folder.path : group.group;
    }

    getTreeItem(node: Node): vscode.TreeItem {
        if (!("entry" in node)) {
            if ("folder" in node) {
                const data = node.folder;
                const item = new vscode.TreeItem(path.basename(data.path) || data.path, vscode.TreeItemCollapsibleState.Expanded);
                item.id = `folder/${data.path}`;
                item.description = [data.default ? "default" : undefined, data.missing ? "unavailable" : undefined].filter(part => part !== undefined).join(" · ");
                item.tooltip = data.missing ? `${data.path} (unavailable)` : data.path;
                item.iconPath = new vscode.ThemeIcon(data.missing ? "warning" : "folder");
                item.contextValue = "dataFolder";
                return item;
            }
            const labels = { starred: "Starred", workspace: "Workspace", recent: "Recent" };
            const tips = {
                starred: "Starred machines",
                workspace: "Machine files in this workspace",
                recent: "Recently opened machines. Use Save as Machine... to save one that is not saved."
            };
            const item = new vscode.TreeItem(labels[node.group], vscode.TreeItemCollapsibleState.Expanded);
            item.id = `group/${node.group}`;
            item.tooltip = tips[node.group];
            return item;
        }

        const { entry } = node;
        const item = new vscode.TreeItem(entryName(entry), vscode.TreeItemCollapsibleState.None);
        item.id = `machine/${node.under}/${entry.path}`;
        const shown = this.shown();
        const state = shown !== undefined && samePath(shown, entry.path)
            ? vscode.debug.activeDebugSession?.type === "retrocore" ? "running" : "current"
            : undefined;
        const machine = entry.machine === undefined ? undefined : machineById(entry.machine)?.label ?? entry.machine;
        const quick = this.list?.recent.some(recent => samePath(recent.path, entry.path)) === true;
        item.description = [entry.description ?? machine, quick ? "not saved" : undefined, state].filter(part => part !== undefined).join(" · ");
        item.tooltip = tooltip(entry);
        item.iconPath = new vscode.ThemeIcon(entry.problem !== undefined ? "warning" : entry.starred === true ? "star-full" : "vm");
        item.contextValue = entry.problem !== undefined
            ? "machineFile problem"
            : ["machineFile", entry.starred === true ? "starred" : "unstarred", quick ? "quickStart" : "kept", entry.readOnly === true ? "readOnly" : "writable"].join(" ");
        item.resourceUri = vscode.Uri.file(entry.path);
        if (entry.problem === undefined) item.command = { command: "retrocore.machines.load", title: "Open Machine", arguments: [node] };
        return item;
    }
}

/** Registers the Machines view and its actions, and gives the Machine view's star what it asks. */
export function registerMachineFiles(context: vscode.ExtensionContext, off: OffMachine, saved: SavedMachines): MachineFiles {
    const changed = new vscode.EventEmitter<void>();
    context.subscriptions.push(changed);

    // The machine file the Machine view shows: the running session's, or the off one's, its own or its launch's (a
    // launch.json entry's machineFile or its project target's); else the one Save as Machine... last made of it,
    // which a machine that keeps launching with its own recovery id is known by. A file that is not there is no
    // machine shown, so the star saves the machine as one.
    // The Machines view's marks and the running check take only the file itself (made: false): a file Save as
    // Machine... made of a launch is not what the launch runs.
    const shownFile = (made = true): string | undefined => {
        const session = vscode.debug.activeDebugSession;
        const target = off.target;
        const resolve = (configuration: Record<string, unknown>, workspace: unknown): string | undefined => {
            const given = configuration.machineFile;
            if (typeof given !== "string") return undefined;
            const base = typeof workspace === "string" ? workspace : folder()?.uri.fsPath;
            const file = path.isAbsolute(given) || base === undefined ? given : path.resolve(base, given);
            return fs.existsSync(file) ? file : undefined;
        };
        let recoveryId: unknown;
        if (session?.type === "retrocore") {
            const configuration = session.configuration as Record<string, unknown>;
            const file = resolve(configuration, configuration.workspaceFolder ?? session.workspaceFolder?.uri.fsPath);
            if (file !== undefined) return file;
            recoveryId = configuration.recoveryId;
        } else {
            if (target === undefined) return undefined;
            if (target.source.kind === "file") return fs.existsSync(target.source.path) ? target.source.path : undefined;
            const own = "folder" in target.source ? target.source.folder : undefined;
            const file = resolve(withProjectMachine(target.configuration), target.configuration.workspaceFolder ?? folderOf(own)?.uri.fsPath);
            if (file !== undefined) return file;
            recoveryId = off.recoveryId;
        }
        const copy = made && typeof recoveryId === "string" ? context.workspaceState.get<Record<string, string>>(savedKey)?.[recoveryId] : undefined;
        return copy !== undefined && fs.existsSync(copy) ? copy : undefined;
    };
    // A machine file's path changed by keeping or renaming it: what remembers it follows.
    const moved = async (from: string, to: string): Promise<void> => {
        if (samePath(from, to)) return;
        const last = context.workspaceState.get<string>(lastMachineKey);
        if (last !== undefined && samePath(last, from)) await context.workspaceState.update(lastMachineKey, to);
        const made = context.workspaceState.get<Record<string, string>>(savedKey) ?? {};
        const keys = Object.keys(made).filter(key => samePath(made[key], from));
        if (keys.length !== 0) await context.workspaceState.update(savedKey, { ...made, ...Object.fromEntries(keys.map(key => [key, to])) });
        // The machine a crashed session's journal is offered with, by the recovery id it started with.
        for (const key of context.workspaceState.keys().filter(candidate => candidate.startsWith(recoveryTargetPrefix))) {
            const target = context.workspaceState.get<OffTarget>(key);
            if (target?.source.kind === "file" && samePath(target.source.path, from)) {
                await context.workspaceState.update(key, { ...target, configuration: { ...target.configuration, machineFile: to }, source: { kind: "file", path: to } });
            }
        }
    };

    const tree = new MachinesTree(() => shownFile(false));
    // The ids starred, as the list last gave them and as starring here has set them since.
    const starredIds = new Set<string>();
    const view = vscode.window.createTreeView("retrocore.machines", { treeDataProvider: tree, showCollapseAll: true });
    context.subscriptions.push(view);

    // The list is read when the view comes into sight, and again as machine files change.
    let reading: Promise<MachineList | undefined> | undefined;
    // Why the list last could not be read.
    let listError: string | undefined;
    // One retry at a time of a list that failed while shown, a minute's worth at most each time it is shown.
    let retry: ReturnType<typeof setTimeout> | undefined;
    let tries = 0;
    context.subscriptions.push({ dispose: () => clearTimeout(retry) });
    // When the Machine view's star last asked for a list there was none.
    let lastTry = 0;
    const refresh = async (): Promise<MachineList | undefined> => {
        const read = (async () => {
            try {
                return await listMachines();
            } catch (error) {
                listError = error instanceof Error ? error.message : String(error);
                return undefined;
            }
        })();
        reading = read;
        const list = await read;
        if (reading !== read) return list;
        // Said only where it is seen; the Machine view's star asks before the language server may be up. Tried again
        // while it is seen, as the language server may still be starting.
        if (list === undefined && view.visible) {
            view.message = `Could not list machines: ${listError}`;
            if (retry === undefined && tries < 12) {
                tries++;
                retry = setTimeout(() => {
                    retry = undefined;
                    if (view.visible && tree.list === undefined) void refresh();
                }, 5000);
            }
        }
        if (list !== undefined) {
            tries = 0;
            tree.list = list;
            // The list's machines say whether they are starred; a star set here on a file no list has stays.
            for (const entry of everyEntry(list)) {
                if (entry.id === undefined) continue;
                if (entry.starred === true) starredIds.add(entry.id);
                else starredIds.delete(entry.id);
            }
            view.message = list.locationsError === undefined ? undefined : `Could not read locations.json: ${list.locationsError}`;
        }
        tree.redraw();
        changed.fire();
        return list;
    };
    const current = async (): Promise<MachineList | undefined> => tree.list ?? await refresh();
    if (view.visible) void refresh();
    context.subscriptions.push(view.onDidChangeVisibility(event => {
        if (!event.visible) return;
        // Each showing tries for a minute again, starting now.
        clearTimeout(retry);
        retry = undefined;
        tries = 0;
        void refresh();
    }));
    // Each machine file a session starts, from here, Start Machine or launch.json, is the one Start Last Machine starts.
    context.subscriptions.push(vscode.debug.onDidStartDebugSession(session => {
        const given = (session.configuration as Record<string, unknown>).machineFile;
        if (session.type !== "retrocore" || typeof given !== "string") return;
        const workspace = session.configuration.workspaceFolder ?? session.workspaceFolder?.uri.fsPath ?? folder()?.uri.fsPath;
        void context.workspaceState.update(lastMachineKey, path.isAbsolute(given) || typeof workspace !== "string" ? given : path.resolve(workspace, given));
    }));
    const watcher = vscode.workspace.createFileSystemWatcher("**/*.machine.retrocore");
    context.subscriptions.push(watcher, watcher.onDidCreate(() => void refresh()), watcher.onDidDelete(() => void refresh()));
    context.subscriptions.push(off.onDidChange(() => tree.redraw()));
    context.subscriptions.push(vscode.debug.onDidChangeActiveDebugSession(() => {
        tree.redraw();
        changed.fire();
    }));
    // A machine that ran was used: it comes first among the recent ones.
    context.subscriptions.push(vscode.debug.onDidTerminateDebugSession(() => void refresh()));

    const error = (message: string): void => { void vscode.window.showErrorMessage(`Retrocore: ${message}`); };
    const failure = (thrown: unknown): string => thrown instanceof Error ? thrown.message : String(thrown);
    // A machine given by its view's row, its entry, or its file's path, as the tests and other commands give it.
    const find = async (given: unknown): Promise<MachineEntry | undefined> => {
        const file = typeof given === "string" ? given
            : typeof given === "object" && given !== null && "entry" in given ? (given as { entry: MachineEntry }).entry.path
                : typeof given === "object" && given !== null && "path" in given ? String((given as { path: unknown }).path)
                    : undefined;
        if (file === undefined) return undefined;
        const list = await current();
        // One no list has, as a launch's file elsewhere, is read as the list would give it.
        return (list === undefined ? undefined : everyEntry(list).find(entry => samePath(entry.path, file)))
            ?? (await refresh().then(fresh => fresh === undefined ? undefined : everyEntry(fresh).find(entry => samePath(entry.path, file))))
            ?? readEntry(file);
    };
    // Whether a machine file runs now, so it is not renamed, moved or removed under its session.
    const running = (file: string): boolean => {
        if (vscode.debug.activeDebugSession?.type !== "retrocore") return false;
        const shown = shownFile(false);
        return shown !== undefined && samePath(shown, file);
    };

    // Puts a machine first among the recent ones.
    const used = async (file: string): Promise<void> => {
        try {
            await languageRequest("retrocore/machines/used", { path: file });
        } catch {
            // Its place among the recent ones is not worth not opening it for.
        }
    };

    const load = async (given?: unknown): Promise<boolean> => {
        const entry = await find(given);
        if (entry === undefined || entry.problem !== undefined) return false;
        await off.select(fileTarget(entry.path, entryName(entry)));
        await used(entry.path);
        await refresh();
        tree.redraw();
        changed.fire();
        return true;
    };
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machines.load", load));

    // Starts a machine file, as Start Machine and the off machine's Start do: it comes first among the recent
    // ones.
    const start = async (file: string, name: string, origin = "machines"): Promise<boolean> => {
        if (hasOddVariable(file)) {
            error(`Could not start ${name}: its path, ${file}, has a \${…} that VS Code would replace. Rename the file or its folder first.`);
            return false;
        }
        await used(file);
        const configuration = { type: "retrocore", request: "launch", name: launchName(name), machineFile: file, [startOrigin]: origin };
        return await vscode.debug.startDebugging(folder(), configuration as vscode.DebugConfiguration);
    };
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machines.start", async (given?: unknown) => {
        const entry = await find(given);
        if (entry === undefined || entry.problem !== undefined) return false;
        return await start(entry.path, entryName(entry));
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machines.refresh", () => refresh()));

    // A setup made a quick start, and started, as Start Machine does: with the cards and media changed while it was
    // off, when it was.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machines.startSetup", async (setup: Setup, machineState?: unknown) => {
        const machine = machineById(setup.machineId);
        if (machine === undefined) return false;
        const name = setupName(machine, setup);
        let entry: MachineEntry;
        try {
            entry = await languageRequest<MachineEntry>("retrocore/machines/create", {
                name, ...setupFields(setup), recent: true, ...machineState === undefined ? {} : { machineState }
            });
        } catch (thrown) {
            error(`Could not start ${name}: ${failure(thrown)}`);
            return false;
        }
        void refresh();
        return await start(entry.path, name, "startMachine");
    }));

    // New Machine...: a catalog machine in the default data folder, under a name; the tests give both.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machines.new", async (machineId?: unknown, given?: unknown) => {
        const items = groupedMachines().flatMap((group): (vscode.QuickPickItem & { machine?: Machine })[] => [
            { label: group.label, kind: vscode.QuickPickItemKind.Separator },
            ...group.machines.map(machine => ({ label: machine.label, detail: machine.detail, machine }))
        ]);
        const chosen = typeof machineId === "string" ? machineById(machineId)
            : (await vscode.window.showQuickPick(items,
                { title: "New Machine", placeHolder: "Select a machine" }))?.machine;
        if (chosen === undefined) return undefined;
        const name = typeof given === "string" ? given
            : await vscode.window.showInputBox({ title: "New Machine", prompt: "Machine name", value: chosen.label, validateInput: text => text.trim() === "" ? "Enter a machine name." : undefined });
        if (name === undefined || name.trim() === "") return undefined;
        try {
            const entry = await languageRequest<MachineEntry>("retrocore/machines/create", { name: name.trim(), machine: chosen.id });
            await refresh();
            await load(entry.path);
            return entry.path;
        } catch (thrown) {
            error(`Could not create machine: ${failure(thrown)}`);
            return undefined;
        }
    }));

    // What the Machine view shows that is not a machine file, as Save as Machine... keeps it: its setup, the cards and
    // media changed from it, its recovery id, and the launch.json entry it came from.
    const unsaved = (): { setup: Setup; machineState: unknown; recoveryId: unknown; launch?: { name: string; folder?: string }; project: boolean } | undefined => {
        const session = vscode.debug.activeDebugSession;
        if (session?.type === "retrocore") {
            const configuration = session.configuration as Record<string, unknown>;
            const shown = off.target;
            const setup = off.name === session.name && shown?.source.kind === "setup" ? shown.source.setup : setupFromConfiguration(configuration);
            const launch = off.name === session.name && shown?.source.kind === "launch" ? { name: shown.source.name, folder: shown.source.folder } : undefined;
            return setup === undefined ? undefined
                : { setup, machineState: saved.get(configuration), recoveryId: configuration.recoveryId, launch, project: typeof configuration.project === "string" };
        }
        const shown = off.target;
        if (shown === undefined) return undefined;
        const setup = shown.source.kind === "setup" ? shown.source.setup : setupFromConfiguration(shown.configuration);
        const launch = shown.source.kind === "launch" ? { name: shown.source.name, folder: shown.source.folder } : undefined;
        // As described, every card and drive; the saved machine can be only what differs from the launch's own.
        return setup === undefined ? undefined : {
            setup, machineState: off.body?.configuration ?? saved.get(shown.configuration), recoveryId: off.recoveryId, launch,
            project: typeof shown.configuration.project === "string"
        };
    };

    // Puts a machine file in a launch.json entry in place of the machine it described. What the file now holds (the
    // machine, its settings and what it runs) goes; the entry keeps its name and what the file has no place for: how
    // it debugs, stops and runs, and launch options such as its own ROMs or files, which the host takes as overrides.
    const launchFromFile = async (launch: { name: string; folder?: string }, file: string, held: Set<string>): Promise<void> => {
        const workspace = vscode.workspace.workspaceFolders?.find(candidate => candidate.uri.toString() === launch.folder) ?? folder();
        if (workspace === undefined) return;
        const configuration = vscode.workspace.getConfiguration("launch", workspace.uri);
        const entries = configuration.get<Record<string, unknown>[]>("configurations") ?? [];
        const inside = path.relative(workspace.uri.fsPath, file);
        const given = inside.startsWith("..") || path.isAbsolute(inside) ? file : "${workspaceFolder}/" + inside.split(path.sep).join("/");
        await configuration.update("configurations", entries.map(entry => entry.type !== "retrocore" || entry.name !== launch.name ? entry
            : { ...Object.fromEntries(Object.entries(entry).filter(([key]) => launchKeys.has(key) || (!held.has(key) && key !== "recoveryId"))), machineFile: given }),
        vscode.ConfigurationTarget.WorkspaceFolder);
    };

    // Save as Machine...: a quick start moved into the default data folder, under a name; or the machine a launch
    // configuration or setup describes made a machine file there, its kept disks with it. The stop notice passes the
    // quick start's file; the tests give a name, and whether a launch configuration takes the file.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machines.saveAs", async (given?: unknown, said?: unknown, useFile?: unknown) => {
        const file = typeof given === "string" ? given : typeof given === "object" && given !== null && "entry" in given ? (given as { entry: MachineEntry }).entry.path : shownFile();
        const named = typeof said === "string" ? said : undefined;
        const ask = async (value: string): Promise<string | undefined> => named ?? (await vscode.window.showInputBox({
            title: "Save as Machine", prompt: "Machine name", value,
            validateInput: text => text.trim() === "" ? "Enter a machine name." : undefined
        }))?.trim();

        if (file !== undefined) {
            const entry = await find(file);
            const list = await current();
            if (list === undefined) {
                error(`Could not list machines${listError === undefined ? "." : `: ${listError}`}`);
                return undefined;
            }
            if (entry === undefined) {
                error(`Cannot read machine file: ${file}`);
                return undefined;
            }
            if (!list.recent.some(recent => samePath(recent.path, entry.path))) {
                void vscode.window.showInformationMessage(`Retrocore: ${entryName(entry)} is already saved in ${path.dirname(entry.path)}.`);
                return entry.path;
            }
            const name = await ask(entryName(entry));
            if (name === undefined || name === "") return undefined;
            try {
                const kept = await languageRequest<MachineEntry>("retrocore/machines/keep", { path: entry.path, name });
                await moved(entry.path, kept.path);
                await refresh();
                if (off.target?.source.kind === "file" && samePath(off.target.source.path, entry.path)) await off.select(fileTarget(kept.path, entryName(kept)));
                if (named === undefined) void vscode.window.showInformationMessage(`Retrocore: Saved ${entryName(kept)} to ${path.dirname(kept.path)}.`);
                return kept.path;
            } catch (thrown) {
                error(`Could not save ${entryName(entry)}: ${failure(thrown)}`);
                return undefined;
            }
        }

        const machine = unsaved();
        if (machine === undefined) {
            error("No compatible machine is selected to save.");
            return undefined;
        }
        // What only a launch resolves, such as ${file}, no machine file keeps: a setup that still has one is not saved,
        // and a launch.json entry that gives one keeps launching as it is rather than from the file.
        const launchOnly = (value: unknown): boolean =>
            /\$\{(?!workspaceFolder\}|workspaceFolderBasename\}|userHome\}|env:)[^}]*\}/.test(JSON.stringify(value) ?? "");
        if (launchOnly(setupFields(machine.setup))) {
            error(`${machine.setup.name ?? "This machine"} uses dynamic launch variables that cannot be saved to a machine file.`);
            return undefined;
        }
        // What the file holds, which its launch.json entry gives up when it launches the file: what the setup writes, the
        // machine and its ROM, and every setting, default or not, with a Macintosh's former option for its printer. (A Multi-Pak's slots stay, as the disks and cards a
        // launch gives may not be the file's; the host then takes them as overrides.)
        const held = new Set([
            ...Object.keys(setupConfiguration(machine.setup)), "machine", "model", "rom", "revision", "imageWriter",
            ...machineById(machine.setup.machineId)?.choices.map(choice => choice.option) ?? []
        ]);
        let movable = true;
        if (machine.launch !== undefined) {
            const workspace = vscode.workspace.workspaceFolders?.find(candidate => candidate.uri.toString() === machine.launch?.folder) ?? folder();
            const given = (vscode.workspace.getConfiguration("launch", workspace?.uri).get<Record<string, unknown>[]>("configurations") ?? [])
                .find(candidate => candidate.type === "retrocore" && candidate.name === machine.launch?.name);
            movable = !Object.entries(given ?? {}).some(([key, value]) => held.has(key) && !launchKeys.has(key) && launchOnly(value));
        }
        const catalog = machineById(machine.setup.machineId);
        const name = await ask(machine.setup.name ?? (catalog === undefined ? "Machine" : setupName(catalog, { ...machine.setup, name: undefined }).replace(/ \(Retrocore\)$/, "")));
        if (name === undefined || name === "") return undefined;
        // A launch configuration's machine takes its recovery id, and so its kept disks, along only when the
        // configuration launches the file from then on; otherwise, as for a setup or another configuration, which
        // keep launching with theirs, both would launch with one journal. A project target names its machine file
        // itself.
        const launch = machine.launch;
        const moves = launch === undefined || machine.project || !movable ? false
            : typeof useFile === "boolean" ? useFile
                : await vscode.window.showInformationMessage(`Update "${launch.name}" in launch.json to use the new machine file?`,
                    { modal: true, detail: "Yes points the launch configuration at the new machine file and carries over unsaved media. No leaves launch.json unchanged." },
                    "Yes", "No") === "Yes";
        const id = moves && typeof machine.recoveryId === "string" ? machine.recoveryId : undefined;
        try {
            const entry = await languageRequest<MachineEntry>("retrocore/machines/create", {
                name, ...setupFields(machine.setup), ...machine.machineState === undefined ? {} : { machineState: machine.machineState },
                ...id === undefined ? {} : { id }
            });
            if (moves && launch !== undefined) await launchFromFile(launch, entry.path, held);
            // The machine is known as this file's from now on, by the recovery id it launched with, so its star shows
            // the file rather than saving it again, whether or not its launch moved to it.
            if (typeof machine.recoveryId === "string") {
                await context.workspaceState.update(savedKey, { ...context.workspaceState.get<Record<string, string>>(savedKey), [machine.recoveryId]: entry.path });
            }
            await refresh();
            if (vscode.debug.activeDebugSession?.type !== "retrocore") await off.select(fileTarget(entry.path, entryName(entry)));
            if (named === undefined) void vscode.window.showInformationMessage(`Retrocore: Saved ${entryName(entry)} to ${path.dirname(entry.path)}.`);
            return entry.path;
        } catch (thrown) {
            error(`Could not save ${name}: ${failure(thrown)}`);
            return undefined;
        }
    }));

    const star = async (given: unknown, starred: boolean): Promise<boolean> => {
        // A Machines view row or a file's path names the machine; the Machine view's star passes its own row, which
        // means the machine shown.
        const named = typeof given === "string" || (typeof given === "object" && given !== null && "entry" in given);
        let entry = named ? await find(given) : undefined;
        // The Machine view's star: the machine shown, saved as a machine first when it is not one.
        if (!named) {
            const shown = shownFile();
            entry = shown === undefined ? undefined : await find(shown);
            if (shown !== undefined && entry?.id === undefined) {
                error(entry?.problem === undefined ? `Cannot read machine file: ${shown}`
                    : `Cannot read ${shown}: ${entry.problem.replace(/(?<![.!?])$/, ".").replace(/^\s*\.$/, "invalid machine file.")}`);
                return false;
            }
            if (entry === undefined && starred) {
                const kept = await vscode.commands.executeCommand<string | undefined>("retrocore.machines.saveAs");
                entry = kept === undefined ? undefined : await find(kept);
            }
        }
        if (entry?.id === undefined) return false;
        try {
            await languageRequest("retrocore/machines/star", { id: entry.id, starred });
            if (starred) starredIds.add(entry.id);
            else starredIds.delete(entry.id);
        } catch (thrown) {
            error(`Could not ${starred ? "star" : "unstar"} ${entryName(entry)}: ${failure(thrown)}`);
            return false;
        }
        await refresh();
        return true;
    };
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machines.star", (given?: unknown) => star(given, true)));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machines.unstar", (given?: unknown) => star(given, false)));

    const update = async (entry: MachineEntry, fields: Record<string, unknown>): Promise<MachineEntry | undefined> => {
        try {
            const updated = await languageRequest<MachineEntry>("retrocore/machines/update", { path: entry.path, ...fields });
            await moved(entry.path, updated.path);
            await refresh();
            if (off.target?.source.kind === "file" && samePath(off.target.source.path, entry.path)) await off.select(fileTarget(updated.path, entryName(updated)));
            return updated;
        } catch (thrown) {
            error(`Could not update ${entryName(entry)}: ${failure(thrown)}`);
            return undefined;
        }
    };

    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machines.rename", async (given?: unknown, text?: unknown) => {
        // A menu passes the selected rows second; only the tests give the name.
        const entry = await find(given);
        if (entry === undefined) return false;
        if (running(entry.path)) {
            error(`Stop ${entryName(entry)} before renaming it.`);
            return false;
        }
        const name = typeof text === "string" ? text : await vscode.window.showInputBox({
            title: `Rename ${entryName(entry)}`, value: entryName(entry), validateInput: value => value.trim() === "" ? "Enter a machine name." : undefined
        });
        if (name === undefined || name.trim() === "" || name.trim() === entryName(entry)) return false;
        return await update(entry, { name: name.trim() }) !== undefined;
    }));

    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machines.describe", async (given?: unknown, text?: unknown) => {
        const entry = await find(given);
        if (entry === undefined) return false;
        const said = typeof text === "string" ? text : await vscode.window.showInputBox({
            title: `Describe ${entryName(entry)}`, prompt: "Optional description (leave empty to clear)", value: entry.description ?? ""
        });
        if (said === undefined) return false;
        return await update(entry, { description: said.trim() === "" ? null : said.trim() }) !== undefined;
    }));

    // Remove: the machine's folder, when it is its own, or its file, to the trash. Where there is no trash, as on a
    // Linux system with none, it is deleted only once asked again; confirmed, as the tests give it, skips both.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machines.remove", async (given?: unknown, confirmed?: unknown) => {
        const entry = await find(given);
        if (entry === undefined) return false;
        if (running(entry.path)) {
            error(`Stop ${entryName(entry)} before removing it.`);
            return false;
        }
        const list = await current();
        const parent = path.dirname(entry.path);
        const quick = list?.recent.some(recent => samePath(recent.path, entry.path)) === true;
        // A folder that holds another machine file is not this one's alone, as the language server judges a rename.
        const alone = (() => {
            try {
                return fs.readdirSync(parent).filter(name => /\.machine\.retrocore$/i.test(name)).length === 1;
            } catch {
                return false;
            }
        })();
        const own = alone && (quick || (path.basename(path.dirname(parent)).toLowerCase() === "machines"
            && path.basename(parent).toLowerCase() === path.basename(entry.path).replace(/\.machine\.retrocore$/i, "").toLowerCase()));
        const target = own ? parent : entry.path;
        if (confirmed !== true) {
            const remove = "Move to Trash";
            const answer = await vscode.window.showWarningMessage(`Remove ${entryName(entry)}?`,
                { modal: true, detail: own ? `Moves ${target} and its media files to the trash.` : `Moves ${target} to the trash.` }, remove);
            if (answer !== remove) return false;
        }
        try {
            await vscode.workspace.fs.delete(vscode.Uri.file(target), { recursive: true, useTrash: true });
        } catch (trashed) {
            const remove = "Delete";
            if (confirmed !== true && await vscode.window.showWarningMessage(`Could not move ${entryName(entry)} to the trash: ${failure(trashed)}`,
                { modal: true, detail: `Permanently delete ${target}? This cannot be undone.` }, remove) !== remove) return false;
            try {
                await vscode.workspace.fs.delete(vscode.Uri.file(target), { recursive: true, useTrash: false });
            } catch (thrown) {
                error(`Could not remove ${entryName(entry)}: ${failure(thrown)}`);
                return false;
            }
        }
        if (entry.id !== undefined && entry.starred === true) {
            try {
                await languageRequest("retrocore/machines/star", { id: entry.id, starred: false });
            } catch {
                // A star left for a machine that is gone lists nothing.
            }
        }
        await refresh();
        return true;
    }));

    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machines.openFile", async (given?: unknown) => {
        const entry = await find(given);
        if (entry !== undefined) await vscode.window.showTextDocument(vscode.Uri.file(entry.path));
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machines.revealFile", async (given?: unknown) => {
        const entry = await find(given);
        if (entry !== undefined) await vscode.commands.executeCommand("revealFileInOS", vscode.Uri.file(entry.path));
    }));

    // The list, and the shown machine's star, for the tests and Start Machine.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machines.list", () => refresh()));
    // A machine file no list has, as a launch's elsewhere, is read itself, its star as this window last set it.
    const mark = (): MachineMark => {
        const shown = shownFile();
        const list = tree.list;
        // The Machine view's star needs the list whether or not this view has been shown: read once it is asked for,
        // and drawn again when it comes; tried again a few seconds on, as the language server may still be starting.
        if (list === undefined && Date.now() - lastTry > 5000) {
            lastTry = Date.now();
            void refresh();
        }
        const listed = shown === undefined || list === undefined ? undefined : everyEntry(list).find(entry => samePath(entry.path, shown));
        const file = listed ?? (shown === undefined ? undefined : readEntry(shown));
        return { file, starred: listed?.starred === true || (listed === undefined && file?.id !== undefined && starredIds.has(file.id)) };
    };
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machines.mark", async () => {
        await current();
        const found = mark();
        return { file: found.file?.path, starred: found.starred };
    }));

    return { mark, onDidChange: changed.event };
}

/** A launch configuration's keys that name it and say how it debugs, which stay whatever its machine file holds. */
const launchKeys: ReadonlySet<string> = new Set(["type", "request", "name", "stopOnEntry"]);

/** The setup a launch's machine file makes it, for describing the machine a session runs; another launch's as it is. */
export function sessionConfiguration(session: vscode.DebugSession): Record<string, unknown> {
    const configuration = session.configuration as Record<string, unknown>;
    return withFileMachine(configuration, session.workspaceFolder?.uri.fsPath ?? folder()?.uri.fsPath);
}
