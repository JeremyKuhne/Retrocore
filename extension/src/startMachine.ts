// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Retrocore: Start Machine, Start Last Machine and Save Last Machine as Launch Configuration: quick picks for a
// starred or recent machine, or a machine and what it runs, then Start, Options… or Save as Launch Configuration.
// startFlow.ts builds the setup; a start makes it a recent quick start, a machine file of its own (machineFiles.ts),
// and launches that.

import * as path from "node:path";
import * as vscode from "vscode";
import { entryName, entrySetup, lastMachineKey, launchName, readEntry, type MachineEntry, type MachineList } from "./machineEntry";
import { hasOddVariable, portable } from "./launchVariables";
import { samePath } from "./machineFiles";
import { packedExtensions } from "./mediaImages";
import { groupedMachines, machineById, shownChoices, type Machine } from "./machines";
import { describeSetup, optionDefault, optionValue, refusal, runChoices, setupConfiguration, withOption, type RunChoice, type Setup } from "./startFlow";

// How many recent machines Start Machine lists.
const recentShown = 5;

type MachineItem = vscode.QuickPickItem & { machine?: Machine; file?: MachineEntry };
type RunItem = vscode.QuickPickItem & { choice: RunChoice; path?: string };
type ActionItem = vscode.QuickPickItem & { action: "start" | "options" | "save" };

function folder(): vscode.WorkspaceFolder | undefined {
    return vscode.workspace.workspaceFolders?.[0];
}

/** Registers the commands. */
export function registerStartMachine(context: vscode.ExtensionContext): void {
    // The machine files; a list that cannot be read lists none, and Start Machine still offers the catalog.
    const list = async (): Promise<MachineList | undefined> => {
        try {
            return await vscode.commands.executeCommand<MachineList | undefined>("retrocore.machines.list");
        } catch {
            return undefined;
        }
    };
    // The machine file started last here, while it is still there; else the newest recent quick start: what Start
    // Last Machine starts.
    const newest = async (): Promise<MachineEntry | undefined> => {
        const last = context.workspaceState.get<string>(lastMachineKey);
        const entry = last === undefined ? undefined : readEntry(last);
        return entry ?? (await list())?.recent.find(file => file.problem === undefined);
    };

    // A setup starts as a new recent quick start, with the cards and media changed while it was off, when it was.
    const start = async (setup: Setup, machineState?: unknown): Promise<boolean> =>
        await vscode.commands.executeCommand<boolean>("retrocore.machines.startSetup", setup, machineState);
    const startFile = async (file: MachineEntry): Promise<boolean> =>
        await vscode.commands.executeCommand<boolean>("retrocore.machines.start", file.path);

    context.subscriptions.push(vscode.commands.registerCommand("retrocore.startMachine", async (given?: Setup, machineState?: unknown) => {
        if (given !== undefined) return start(given, machineState);
        const picked = await pickSetup(await list());
        if (picked === undefined) return false;
        if ("file" in picked) return startFile(picked.file);
        if (picked.action === "save") return save(setupConfiguration(picked.setup));
        return start(picked.setup);
    }));

    context.subscriptions.push(vscode.commands.registerCommand("retrocore.startLastMachine", async () => {
        const file = await newest();
        return file === undefined ? vscode.commands.executeCommand("retrocore.startMachine") : startFile(file);
    }));

    context.subscriptions.push(vscode.commands.registerCommand("retrocore.saveLaunchConfiguration", async (name?: string) => {
        // A recent quick start, which can go as newer ones come, is saved as its setup; a machine kept, as a launch of
        // its file, so its cards and media come too.
        const file = await newest();
        if (file === undefined) {
            await vscode.window.showInformationMessage("Retrocore: Start a machine first before saving a launch configuration.");
            return false;
        }
        const listed = await list();
        if (listed === undefined) {
            await vscode.window.showWarningMessage("Retrocore: Could not list machines; try again once the language server is ready.");
            return false;
        }
        if (!listed.recent.some(entry => samePath(entry.path, file.path))) {
            return save({ type: "retrocore", request: "launch", name: entryName(file), machineFile: portable(file.path, folder()?.uri.fsPath) }, name);
        }
        const setup = entrySetup(file);
        if (setup === undefined) {
            await vscode.window.showInformationMessage(`Retrocore: ${entryName(file)} cannot be saved as a launch configuration.`);
            return false;
        }
        return save(setupConfiguration(setup), name);
    }));
}

// The picks: a starred or recent machine, or the machine, what it runs, then Start, Options… or Save.
async function pickSetup(list: MachineList | undefined): Promise<{ setup: Setup; action: "start" | "save" } | { file: MachineEntry } | undefined> {
    const items: MachineItem[] = [];
    const entry = (icon: string, file: MachineEntry): MachineItem => {
        const setup = entrySetup(file);
        return { label: `$(${icon}) ${entryName(file)}`, description: file.description,
            detail: setup === undefined ? file.problem : describeSetup({ ...setup, name: undefined }), file };
    };
    const every = list === undefined ? [] : [...list.dataFolders.flatMap(data => data.machines), ...list.files, ...list.recent];
    const starred = every.filter(file => file.starred === true && file.problem === undefined);
    const recent = (list?.opened ?? []).filter(file => file.starred !== true && file.problem === undefined).slice(0, recentShown);
    if (starred.length !== 0) items.push({ label: "Starred", kind: vscode.QuickPickItemKind.Separator }, ...starred.map(file => entry("star-full", file)));
    if (recent.length !== 0) items.push({ label: "Recent", kind: vscode.QuickPickItemKind.Separator }, ...recent.map(file => entry("history", file)));
    for (const group of groupedMachines()) {
        items.push({ label: group.label, kind: vscode.QuickPickItemKind.Separator }, ...group.machines.map(machine => ({ label: machine.label, detail: machine.detail, machine })));
    }
    const chosen = await vscode.window.showQuickPick(items, { title: "Start Machine", placeHolder: "Select a machine" });
    if (chosen === undefined) return undefined;
    if (chosen.file !== undefined) return { file: chosen.file };
    const machine = chosen.machine;
    if (machine === undefined) return undefined;

    const run = await pickRun(machine);
    if (run === undefined) return undefined;
    let setup: Setup = { machineId: machine.id, kind: run.kind, path: run.path, basicDisk: run.basicDisk, basicTape: run.basicTape, basicImage: run.basicImage, options: {} };

    // Start or save, after any options. A change of ROM makes it the other Level's machine.
    for (;;) {
        const current = machineById(setup.machineId) ?? machine;
        const actions: ActionItem[] = [{ label: "$(play) Start", detail: describeSetup(setup), action: "start" }];
        const choices = shownChoices(current.choices, setupConfiguration(setup));
        if (choices.length !== 0) {
            actions.push({ label: "$(settings-gear) Options…", detail: "Configure " + choices.map(choice => choice.label.toLowerCase()).join(", "), action: "options" });
        }

        actions.push({ label: "$(save) Save as Launch Configuration", detail: "Add to workspace launch.json", action: "save" });
        const action = await vscode.window.showQuickPick(actions, { title: `Start ${current.label}` });
        if (action === undefined) return undefined;
        if (action.action !== "options") return { setup, action: action.action };
        setup = await pickOptions(setup);
    }
}

// What the machine runs: a choice, and the file for every choice but the bare machine. The active editor's file comes
// first when the machine can run it.
async function pickRun(machine: Machine): Promise<{ kind: RunChoice["kind"]; path?: string; basicDisk?: string; basicTape?: string; basicImage?: string } | undefined> {
    const active = vscode.window.activeTextEditor?.document.uri;
    const activeExtension = active?.scheme === "file" ? path.extname(active.fsPath).slice(1).toLowerCase() : "";
    const items: RunItem[] = [];
    for (const choice of runChoices(machine)) {
        if (active !== undefined && choice.kind !== "dosSource" && choice.extensions.includes(activeExtension)) {
            items.push({ label: `$(file) ${path.basename(active.fsPath)}`, detail: `${choice.label} (active editor)`, choice, path: active.fsPath });
        }
    }

    for (const choice of runChoices(machine)) items.push({ label: choice.label, detail: choice.detail, choice });
    const picked = await vscode.window.showQuickPick(items, { title: `Start ${machine.label}`, placeHolder: "Select startup target" });
    if (picked === undefined) return undefined;
    let file = picked.path;
    if (picked.choice.kind !== "machine" && file === undefined) {
        const files = await vscode.window.showOpenDialog({
            title: picked.choice.label,
            canSelectMany: false,
            defaultUri: folder()?.uri,
            filters: { [picked.choice.label]: ["disk", "tape", "cartridge"].includes(picked.choice.kind) ? [...picked.choice.extensions, ...packedExtensions] : picked.choice.extensions }
        });

        file = files?.[0]?.fsPath;
        if (file === undefined) return undefined;
    }

    // A BASIC loaded from disk, as the Apple III's Business BASIC is, or from tape, as the Adam's SmartBASIC is, needs
    // that disk or tape as well, and one that is a program in RAM, as the Altair's is, its memory image.
    if (picked.choice.kind !== "basic") return { kind: picked.choice.kind, path: file };
    const title = machine.basicDisk ?? machine.basicTape ?? machine.basicImage;
    if (title === undefined) return { kind: picked.choice.kind, path: file };
    const media = await vscode.window.showOpenDialog({
        title,
        canSelectMany: false,
        defaultUri: folder()?.uri,
        filters: { [title]: machine.basicDisk !== undefined ? machine.diskFormats : machine.basicTape !== undefined ? machine.tapeFormats : machine.basicImageFormats ?? ["bin"] }
    });

    const medium = media?.[0]?.fsPath;
    if (medium === undefined) return undefined;
    // The Altair's can be a disk with Disk BASIC instead of an image.
    const bootable = machine.basicImage !== undefined && machine.diskFormats.includes(path.extname(medium).slice(1).toLowerCase());
    return machine.basicDisk !== undefined || bootable
        ? { kind: picked.choice.kind, path: file, basicDisk: medium }
        : machine.basicTape !== undefined
            ? { kind: picked.choice.kind, path: file, basicTape: medium }
            : { kind: picked.choice.kind, path: file, basicImage: medium };
}

// One option at a time: which, then its value; back to Start when nothing more is picked.
async function pickOptions(setup: Setup): Promise<Setup> {
    let current = setup;
    for (;;) {
        const machine = machineById(current.machineId);
        if (machine === undefined) return current;
        const items = shownChoices(machine.choices, setupConfiguration(current)).map(choice => {
            const value = optionValue(machine, current, choice.option);
            return { label: choice.label, description: choice.values.find(candidate => candidate.value === value)?.label, choice };
        });

        const picked = await vscode.window.showQuickPick(items, { title: `${machine.label} Options`, placeHolder: "Select an option to change (Esc when done)" });
        if (picked === undefined) return current;
        const value = await vscode.window.showQuickPick(
            picked.choice.values.map(candidate => ({
                label: candidate.label,
                detail: candidate.detail,
                description: candidate.value === optionDefault(machine, current, picked.choice.option) ? "default" : undefined,
                picked: candidate.value === optionValue(machine, current, picked.choice.option),
                value: candidate.value
            })),
            { title: picked.choice.label });

        if (value === undefined) continue;
        // The disk it starts from needs a drive, a cartridge holds BASIC's slot, Level I runs no disk, and a BASIC file
        // that names its dialect keeps the ROM whose BASIC that is.
        const refused = refusal(machine, current, picked.choice.option, value.value);
        if (refused !== undefined) {
            void vscode.window.showWarningMessage(refused);
            continue;
        }

        current = withOption(machine, current, picked.choice.option, value.value);
    }
}

// Adds a setup to the workspace's launch.json, under a name the user confirms; a configuration of that name is
// replaced.
async function save(configuration: Record<string, unknown>, given?: string): Promise<boolean> {
    const workspace = folder();
    if (workspace === undefined) {
        await vscode.window.showWarningMessage("Retrocore: Open a workspace folder before saving a launch configuration.");
        return false;
    }

    if (hasOddVariable({ ...configuration, name: undefined })) {
        await vscode.window.showWarningMessage("Retrocore: The machine can't be saved as a launch configuration, as the name of one of its files has a ${…} that VS Code would replace. Rename the file first.");
        return false;
    }

    const name = given ?? await vscode.window.showInputBox({ title: "Save as Launch Configuration", prompt: "Configuration name", value: launchName(String(configuration.name)) });
    if (name === undefined || name.trim().length === 0) return false;
    configuration.name = name.trim();
    const launch = vscode.workspace.getConfiguration("launch", workspace.uri);
    const existing = (launch.get<Record<string, unknown>[]>("configurations") ?? []).filter(entry => entry.name !== configuration.name);
    await launch.update("configurations", [...existing, configuration], vscode.ConfigurationTarget.WorkspaceFolder);
    if (given === undefined) {
        await vscode.window.showInformationMessage(`Retrocore: Saved "${configuration.name}" to launch.json.`);
    }

    return true;
}
