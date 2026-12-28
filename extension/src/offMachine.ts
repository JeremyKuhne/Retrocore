// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The machine the Machine and Drives views show while no Retrocore session runs: the last one started, or the one
// Switch Machine or the Machines view picked, powered off. The language server builds it (retrocore/machine/describe
// and change), and what is changed while it is off is its machine file, or its launch configuration's saved machine,
// which its next launch restores.

import * as path from "node:path";
import * as vscode from "vscode";
import { keepResolved, resolveVariables } from "./launchVariables";
import { changesFrom, fitting } from "./hardware";
import type { Device } from "./drives";
import { languageRequest } from "./languageClient";
import { catalogMachine, hardDiskRefusal, launchConfiguration, machineById, dropsDoubleSidedDrive, groupedMachines, holdsDoubleSidedDisk, startsWithDisks, withSetting, type Machine, type MachineChoice } from "./machines";
import { activeTargetRead, withActiveTarget } from "./activeTarget";
import { entryName, entrySetup, fileLaunch, readEntry, setupFields, withFileMachine, type MachineEntry } from "./machineEntry";
import { launchesMachineFile, launchTarget, savedName, withProjectMachine } from "./project";
import type { SavedMachines } from "./savedMachine";
import { altairDiskRefusal, atariBasicRefusal, basicRomRefusal, describeSetup, dragonDiskRefusal, driveOptions, interface1Refusal, isUsable, pcodeMemoryRefusal, refusal, setupConfiguration, setupFromConfiguration, startOrigin, tandyCardRefusal, withOption, type Setup } from "./startFlow";

/** Where an off machine came from, which decides how it boots. */
export type OffSource =
    | { kind: "setup"; setup: Setup }
    | { kind: "file"; path: string }
    | { kind: "launch"; name: string; folder?: string }
    | { kind: "configuration"; folder?: string };

/** The machine shown while off: its launch configuration, resolved, and where it came from. */
export interface OffTarget {
    configuration: Record<string, unknown>;
    source: OffSource;
}

/** What the language server answers: retrocore/machine/describe's body. */
export interface OffBody {
    devices: unknown[];
    hardware: unknown[];
    configuration: unknown;
    problems: string[];
    blankRecovery?: { drive: string; snapshot: string };
}

const targetKey = "retrocore.offMachine";
const lastSetupKey = "retrocore.lastSetup";
// The machine each recovery id's session started, so its kept disks can be shown when it is in neither launch.json
// nor the last setup.
export const recoveryTargetPrefix = "retrocore.recoveryTarget:";

export function folder(): vscode.WorkspaceFolder | undefined {
    return vscode.workspace.workspaceFolders?.[0];
}

/** The workspace folder a launch came from, by its URI, or the first when it names none or that folder is gone. */
export function folderOf(uri: string | undefined): vscode.WorkspaceFolder | undefined {
    return vscode.workspace.workspaceFolders?.find(candidate => candidate.uri.toString() === uri) ?? folder();
}

/** The workspace's Retrocore launch configurations in launch.json. */
function launchConfigurations(workspace: vscode.WorkspaceFolder | undefined = folder()): Record<string, unknown>[] {
    const launch = vscode.workspace.getConfiguration("launch", workspace?.uri);
    return (launch.get<Record<string, unknown>[]>("configurations") ?? [])
        .filter(entry => entry.type === "retrocore" && entry.request === "launch" && typeof entry.name === "string");
}

/** Sets one choice in a launch.json configuration, keeping its variables as written. */
async function updateLaunch(name: string, choice: MachineChoice, value: string | number | boolean, at: string | undefined): Promise<void> {
    const workspace = folderOf(at);
    if (workspace === undefined) return;
    const launch = vscode.workspace.getConfiguration("launch", workspace.uri);
    const entries = launch.get<Record<string, unknown>[]>("configurations") ?? [];
    await launch.update("configurations",
        entries.map(entry => entry.type === "retrocore" && entry.name === name ? withSetting(entry, choice, value) : entry),
        vscode.ConfigurationTarget.WorkspaceFolder);
}

/** The off machine a machine file is, named for it. */
export function fileTarget(file: string, name: string): OffTarget {
    return { configuration: fileLaunch(file, name), source: { kind: "file", path: file } };
}

/** The off machine, its description, and the actions on it. */
export class OffMachine {
    private readonly changed = new vscode.EventEmitter<void>();
    readonly onDidChange = this.changed.event;
    target: OffTarget | undefined;
    body: OffBody | undefined;
    /** Why the machine could not be described, if it could not. */
    error: string | undefined;
    private shownProblems = "";
    // The work that reads or writes the saved machine, one at a time: two changes in quick succession would otherwise
    // both start from the same saved machine, and the second's answer undo the first.
    private queue: Promise<unknown> = Promise.resolve();

    private serially<T>(work: () => Promise<T>): Promise<T> {
        const run = this.queue.then(work, work);
        this.queue = run.catch(() => undefined);
        return run;
    }

    /** Waits for off-machine mutations before a launch reads its saved attachments. */
    async waitForChanges(): Promise<void> {
        await this.serially(async () => undefined);
    }

    constructor(private readonly state: vscode.Memento, private readonly saved: SavedMachines) {
        this.target = state.get<OffTarget>(targetKey);
        if (this.target === undefined) {
            const setup = state.get<Setup>(lastSetupKey);
            if (isUsable(setup)) this.target = { configuration: setupConfiguration(setup), source: { kind: "setup", setup } };
        }
    }

    /**
     * The configuration's name. Its saved machine is kept under this name, with a project launch's target added
     * (project.ts savedName).
     */
    get name(): string | undefined {
        const name = this.target?.configuration.name;
        return typeof name === "string" ? name : undefined;
    }

    /**
     * Makes a machine the off one, and describes it; with a saved machine, that becomes its cards and media.
     */
    async select(target: OffTarget, machineState?: unknown): Promise<void> {
        await this.serially(() => this.selectNow(target, machineState));
    }

    private async selectNow(target: OffTarget, machineState?: unknown): Promise<void> {
        const { machineState: _saved, ...configuration } = target.configuration;
        this.target = { ...target, configuration };
        this.body = undefined;
        if (machineState !== undefined) await this.saved.set(configuration, machineState);
        await this.state.update(targetKey, this.target);
        await this.describeNow();
    }

    /**
     * Notes the machine a session started, so the views show it, off, once it ends: from the setup Start Machine
     * last started when the names match, else the launch.json configuration of that name, else the configuration
     * as it is.
     */
    async started(session: vscode.DebugSession): Promise<void> {
        const configuration = session.configuration as Record<string, unknown>;
        const name = configuration.name;
        const setup = this.state.get<Setup>(lastSetupKey);
        const machine = catalogMachine(configuration);
        let source: OffSource = { kind: "configuration", folder: session.workspaceFolder?.uri.toString() };
        // Start Machine or the Machines view says it started a machine file; a launch tagged as Start Machine's without
        // one is a setup; otherwise a launch.json entry of its name, or a catalog machine's own.
        if (configuration[startOrigin] !== undefined && typeof configuration.machineFile === "string" && typeof name === "string") {
            source = { kind: "file", path: configuration.machineFile };
        }
        else if (configuration[startOrigin] === "startMachine" && isUsable(setup) && setupConfiguration(setup).name === name) {
            source = { kind: "setup", setup };
        }
        // Its own folder's launch.json, as a multi-root workspace can have one in each.
        else if (typeof name === "string" && launchConfigurations(session.workspaceFolder ?? folder()).some(entry => entry.name === name)) {
            source = { kind: "launch", name, folder: (session.workspaceFolder ?? folder())?.uri.toString() };
        }
        else if (machine !== undefined && launchConfiguration(machine).name === name) {
            const setup = setupFromConfiguration(configuration);
            if (setup !== undefined) source = { kind: "setup", setup };
        }
        const { machineState: _saved, [startOrigin]: _origin, ...rest } = configuration;
        // This session's machine, kept as it is here: another may be shown by the time an update below finishes. A
        // machine file's is its file again, its id the file's.
        const target: OffTarget = source.kind === "file" ? fileTarget(source.path, String(name)) : { configuration: rest, source };
        this.target = target;
        this.body = undefined;
        await this.state.update(targetKey, target);
        if (typeof rest.recoveryId === "string") await this.state.update(`${recoveryTargetPrefix}${rest.recoveryId}`, target);
    }

    /** Asks the language server for the machine with its saved cards and media. */
    async describe(): Promise<void> {
        await this.serially(() => this.describeNow());
    }

    /**
     * A launch.json machine as its entry is now, resolved, so an edit to launch.json shows and is what changes are
     * saved under; an entry that is gone keeps the last one seen.
     */
    private async reread(): Promise<void> {
        const target = this.target;
        if (target?.source.kind !== "launch") return;
        const name = target.source.name;
        const workspace = folderOf(target.source.folder);
        const entry = launchConfigurations(workspace).find(candidate => candidate.name === name);
        if (entry === undefined) return;
        // What only a launch resolves, such as ${file}, keeps the value the session it came from resolved it to.
        const { machineState: _saved, ...fresh } = resolveVariables(entry, workspace?.uri.fsPath);
        // The recovery id is launch.json's when it gives one; otherwise the one its launches are given, by its name.
        // A project launch's target gives its machine and the name its saved machine is kept under, as its session's.
        const configuration = withProjectMachine(keepResolved(fresh, target.configuration));
        if (JSON.stringify(configuration) === JSON.stringify(target.configuration)) return;
        this.target = { ...target, configuration };
        this.body = undefined;
        await this.state.update(targetKey, this.target);
    }

    private async describeNow(): Promise<void> {
        await this.reread();
        const target = this.target;
        if (target === undefined) return;
        await this.ask("retrocore/machine/describe", { configuration: this.withRecovery(target), machineState: this.saved.get(target.configuration) });
    }

    /**
     * Its configuration with the recovery id its launches use, so the language server shows and saves the disks its
     * last run kept; a machine file's also with the workspace folder its path and variables are relative to, as its
     * launches have, its recovery id being the file's id.
     */
    private withRecovery(target: OffTarget): Record<string, unknown> {
        const folder = folderOf("folder" in target.source ? target.source.folder : undefined);
        const configuration = launchesMachineFile(target.configuration) && target.configuration.workspaceFolder === undefined
            && folder !== undefined
            ? { ...target.configuration, workspaceFolder: folder.uri.fsPath }
            : target.configuration;
        const recoveryId = this.saved.recoveryId(configuration, folder?.uri.toString());
        return recoveryId === undefined ? configuration : { ...configuration, recoveryId };
    }

    /** The off machine's devices, as the language server last described them. */
    get devices(): Device[] {
        return (this.body?.devices ?? []) as Device[];
    }

    /**
     * The machine file whose id a journal has, as its session.json names it or as its last session here started it,
     * when the file is still there with that id.
     */
    private fileOf(recoveryId: string, machineFile: string | undefined): MachineEntry | undefined {
        const started = this.state.get<OffTarget>(`${recoveryTargetPrefix}${recoveryId}`);
        for (const file of [machineFile, started?.source.kind === "file" ? started.source.path : undefined]) {
            const entry = file === undefined ? undefined : readEntry(file);
            if (entry?.id === recoveryId) return entry;
        }
        return undefined;
    }

    /**
     * Shows the machine whose journal has a recovery id, off, with the disks its last run kept: the one shown, the
     * machine file it is the id of, or the launch configuration or Start Machine setup it was made for. Says whether
     * it could.
     */
    async showRecovery(recoveryId: string, machineFile?: string): Promise<boolean> {
        if (this.recoveryId !== recoveryId) {
            const owner = this.saved.recoveryOf(recoveryId);
            const file = owner === undefined ? this.fileOf(recoveryId, machineFile) : undefined;
            if (file !== undefined) {
                await this.select(fileTarget(file.path, entryName(file)));
                return this.recoveryId === recoveryId;
            }
            if (owner === undefined) return false;
            const workspace = folderOf(owner.folder);
            const entry = launchConfigurations(workspace).find(candidate => candidate.name === owner.name);
            const setup = this.state.get<Setup>(lastSetupKey);
            // What only a launch resolves, such as ${file}, keeps the value its session resolved it to.
            const started = this.state.get<OffTarget>(`${recoveryTargetPrefix}${recoveryId}`);
            if (entry !== undefined) {
                // A project launch's journal is its target's, whatever target the entry names now.
                const fresh = { ...resolveVariables(entry, workspace?.uri.fsPath), ...owner.target === undefined ? {} : { target: owner.target } };
                await this.select({ configuration: { ...withProjectMachine(keepResolved(fresh, started?.configuration ?? {})), recoveryId },
                    source: { kind: "launch", name: owner.name, folder: workspace?.uri.toString() } });
            } else if (isUsable(setup) && setupConfiguration(setup).name === owner.name) {
                await this.select({ configuration: { ...setupConfiguration(setup), recoveryId }, source: { kind: "setup", setup } });
            } else {
                // The machine as its session started it.
                if (started === undefined) return false;
                await this.select({ ...started, configuration: { ...started.configuration, recoveryId } });
            }
        } else {
            await this.describe();
        }
        return this.recoveryId === recoveryId;
    }

    /**
     * Whether the machine file, launch configuration or Start Machine setup a journal was made for still launches with
     * its recovery id, so its next launch puts the disks back: one given another id in launch.json since does not.
     */
    launchesWith(recoveryId: string, machineFile?: string): boolean {
        const owner = this.saved.recoveryOf(recoveryId);
        if (owner === undefined) return this.fileOf(recoveryId, machineFile) !== undefined;
        const workspace = folderOf(owner.folder);
        const entry = launchConfigurations(workspace).find(candidate => candidate.name === owner.name);
        if (entry !== undefined) {
            const fresh = { ...resolveVariables(entry, workspace?.uri.fsPath), ...owner.target === undefined ? {} : { target: owner.target } };
            return this.saved.recoveryId(fresh, workspace?.uri.toString()) === recoveryId;
        }
        const setup = this.state.get<Setup>(lastSetupKey);
        if (isUsable(setup) && setupConfiguration(setup).name === owner.name) {
            return this.saved.recoveryId(setupConfiguration(setup), folderOf(undefined)?.uri.toString()) === recoveryId;
        }
        // A machine launched from neither: launched again as its session started it, it has this id; and any launch
        // of its name that gives no id of its own gets the id made for the name.
        return this.state.get(`${recoveryTargetPrefix}${recoveryId}`) !== undefined || owner.made;
    }

    /** The recovery id of the machine shown, whose journal keeps the disks its last run did not save. */
    get recoveryId(): string | undefined {
        const target = this.target;
        return target === undefined ? undefined : this.withRecovery(target).recoveryId as string | undefined;
    }

    /** Changes the machine as retro/hardware or retro/device would, and saves the result for its next launch. */
    async change(request: "hardware" | "device", args: Record<string, unknown>): Promise<void> {
        await this.request(request, args);
    }

    /**
     * Changes the machine as retro/hardware or retro/device would, saves the result for its next launch, and gives
     * the language server's body, with media's answer beside the devices when there is one. Given the machine it is
     * for (its recovery id, or its name), it is refused when another is shown by the time its turn comes. A guard
     * can also bind it to a particular selection and configuration.
     */
    async request(request: "hardware" | "device", args: Record<string, unknown>, shown?: string, still?: () => boolean): Promise<OffBody & Record<string, unknown>> {
        // The saved machine is read once the change before has saved its own.
        return await this.serially(async () => {
            await this.reread();
            const target = this.target;
            if (target === undefined) throw new Error("No machine selected.");
            if (still !== undefined && !still()) {
                throw new Error("Machine state changed; action canceled.");
            }
            if (shown !== undefined && (this.recoveryId ?? this.name) !== shown) {
                throw new Error("Active machine changed; action canceled.");
            }
            const configuration = this.withRecovery(target);
            if (request === "device" && args.action === "createBlank"
                && !launchesMachineFile(configuration) && savedName(configuration) === undefined) {
                throw new Error("Cannot persist media attachment: name the launch configuration or use a machine file.");
            }
            const body = await languageRequest<OffBody & Record<string, unknown>>("retrocore/machine/change", {
                configuration, machineState: this.saved.get(target.configuration), request, arguments: args
            });
            if (body.outcome !== "changed") {
                try {
                    await this.saved.set(target.configuration, body.configuration);
                } catch (error) {
                    if (args.action !== "createBlank") throw error;
                    throw new Error(`The blank image at ${String(args.path)} was created but its attachment could not be saved: ${String(error)}`);
                }
                if (body.blankRecovery !== undefined) {
                    try {
                        const kept = await languageRequest<{ problems?: string[] }>("retrocore/machine/blankKept", {
                            recoveryId: configuration.recoveryId, ...body.blankRecovery
                        });
                        body.problems.push(...(kept.problems ?? []));
                    } catch (error) {
                        body.problems.push(`The blank image was attached, but the recovery journal could not be updated: ${String(error)}`);
                    }
                }
            }
            if (target === this.target) {
                this.body = body;
                this.error = undefined;
                this.showProblems(body);
                this.changed.fire();
            }
            return body;
        });
    }

    /**
     * Asks the language server about the media history of the machine shown, as retro/mediaHistory does for a running
     * one: a drive's disk's versions or a comparison, by the drive's id. The off machine reads the history and never
     * adds to it, so the saved machine does not change.
     */
    async history(args: Record<string, unknown>): Promise<Record<string, unknown>> {
        return await this.serially(async () => {
            await this.reread();
            const target = this.target;
            if (target === undefined) throw new Error("No machine is set up.");
            return await languageRequest<Record<string, unknown>>("retrocore/machine/history", {
                configuration: this.withRecovery(target), machineState: this.saved.get(target.configuration), arguments: args
            });
        });
    }

    /**
     * The machine file the off machine runs: its own, or its launch's (a launch.json entry's machineFile, or its
     * project target's), resolved against the launch's folder; none for another machine.
     */
    filePath(): string | undefined {
        const target = this.target;
        if (target === undefined || target.source.kind === "setup") return undefined;
        if (target.source.kind === "file") return target.source.path;
        const given = withProjectMachine(target.configuration).machineFile;
        if (typeof given !== "string") return undefined;
        const base = this.baseFolder();
        const resolved = resolveVariables(given, base);
        return path.isAbsolute(resolved) || base === undefined ? resolved : path.resolve(base, resolved);
    }

    /** The folder the off machine's launch came from, which its relative paths and variables are of. */
    private baseFolder(): string | undefined {
        const target = this.target;
        const given = target?.configuration.workspaceFolder;
        if (typeof given === "string") return given;
        return (target !== undefined && "folder" in target.source ? folderOf(target.source.folder) : folder())?.uri.fsPath;
    }

    /** The machine file the off machine runs, as it is now; none for another machine, or a file that cannot be read. */
    get file(): MachineEntry | undefined {
        const file = this.filePath();
        return file === undefined ? undefined : readEntry(file);
    }

    /** The setup the off machine is: Start Machine's, or its machine file's, its paths resolved; none for another. */
    private setup(): Setup | undefined {
        const source = this.target?.source;
        if (source?.kind === "setup") return source.setup;
        const file = this.file;
        return file === undefined ? undefined : entrySetup(resolveVariables(file, this.baseFolder()));
    }

    /**
     * The off machine's configuration with what its machine file makes it, for what reads its machine and settings;
     * another's as it is.
     */
    get shownConfiguration(): Record<string, unknown> | undefined {
        const target = this.target;
        return target === undefined ? undefined : withFileMachine(target.configuration, this.baseFolder());
    }

    /** The catalog machine the off machine is, whose choices are its settings. */
    get machine(): Machine | undefined {
        const target = this.target;
        if (target === undefined) return undefined;
        const setup = this.setup();
        return setup !== undefined ? machineById(setup.machineId) : catalogMachine(target.configuration);
    }

    /**
     * Changes one of the settings while the machine is off: in its machine file, in Start Machine's setup, in the
     * launch.json configuration, or in the configuration itself. The cards and media someone changed
     * stay on top of the new setting, where the whole saved machine would put back what the setting replaced.
     */
    async setSetting(option: string, value: string | number | boolean): Promise<void> {
        await this.serially(() => this.setSettingNow(option, value));
    }

    /**
     * Why the machine shown cannot take a setting, if it cannot: it has no such setting; its disks need their
     * controller, and the Model I's controller its Expansion Interface; a 128 with a .d71 or .g71, at its start or
     * in its drives, keeps its 1571; a cartridge holds BASIC's slot or a
     * Dragon's one port; a TI-99/4A's P-Code card keeps its memory expansion; a Microdrive cartridge the ZX Interface 1; Level I
     * cannot read the disk a Start Machine setup starts from; or the BASIC file it runs names its dialect, which
     * keeps the ROM whose BASIC that is.
     */
    refusal(option: string, value: string | number | boolean): string | undefined {
        const target = this.target;
        const machine = this.machine;
        const choice = machine?.choices.find(candidate => candidate.option === option);
        if (target === undefined || machine === undefined || choice === undefined) return `${this.name ?? "The machine"} has no setting ${option}.`;
        const configuration = this.shownConfiguration ?? target.configuration;
        const hardDisksOut = hardDiskRefusal(this.name ?? "The machine", choice, configuration, value);
        if (hardDisksOut !== undefined) return hardDisksOut;
        const interface1In = interface1Refusal(this.name ?? "The machine", configuration, option, value);
        if (interface1In !== undefined) return interface1In;
        if (driveOptions.has(option) && value === false && startsWithDisks(configuration)) {
            return `${this.name ?? "The machine"} starts with disks in its drives, so it keeps its ${choice.label.toLowerCase()}.`;
        }
        if (dropsDoubleSidedDrive(configuration, option, value)) {
            return `${this.name ?? "The machine"} starts with a double-sided disk, so it keeps its 1571.`;
        }
        // A disk put in while it ran is in its machine file's media, or in the saved machine of its configuration.
        if (holdsDoubleSidedDisk(this.file ?? this.saved.get(target.configuration), option, value)) {
            return `${this.name ?? "The machine"} has a double-sided disk in a drive, so it keeps its 1571.`;
        }
        // A cartridge holds the left slot, where BASIC would go, or covers an XL's or XE's built-in BASIC.
        const basicOut = atariBasicRefusal(this.name ?? "The machine", configuration, option, value);
        if (basicOut !== undefined) return basicOut;
        const diskOut = dragonDiskRefusal(this.name ?? "The machine", configuration, option, value)
            ?? altairDiskRefusal(this.name ?? "The machine", configuration, option, value);
        if (diskOut !== undefined) return diskOut;
        const memoryOut = pcodeMemoryRefusal(this.name ?? "The machine", configuration, option, value)
            ?? tandyCardRefusal(this.name ?? "The machine", configuration, option, value);
        if (memoryOut !== undefined) return memoryOut;
        // A launch of a machine file that gives the setting itself keeps it, as the host puts what a launch gives over
        // the file. A project target's launch of a machine file is refused outright: the host gives it its target's catalog machine and
        // options, over the file, in more ways than are worth following here.
        const shown = this.shownConfiguration;
        if (target.source.kind !== "file" && target.source.kind !== "setup" && this.file !== undefined && shown !== undefined) {
            const changed = withSetting(shown, choice, value);
            const touched = [...new Set([...Object.keys(shown), ...Object.keys(changed)])].filter(key => changed[key] !== shown[key]);
            if (touched.length !== 0 && launchTarget(target.configuration) !== undefined) {
                return `${this.name ?? "This machine"} is controlled by a project target; change settings in its machine file or retrocore.json.`;
            }
            const own = touched.filter(key => key in target.configuration && key !== "machineFile");
            if (own.length !== 0) {
                const where = target.source.kind === "launch" ? "launch.json entry" : "launch configuration";
                return `${this.name ?? "This machine"} overrides ${own.join(", ")} in its ${where}; update or remove it there.`;
            }
        }
        if (this.file?.readOnly === true) {
            return `${this.name ?? "This machine"} uses a newer file format and is read-only.`;
        }
        const setup = this.setup();
        if (setup !== undefined) return refusal(machine, setup, option, value);
        // A launch that runs a BASIC file that names its dialect keeps the ROM whose BASIC that is.
        if (option === "rom" && typeof target.configuration.basic === "string") {
            return basicRomRefusal(this.name ?? "The machine", target.configuration.basic, withSetting(target.configuration, choice, value));
        }
        return undefined;
    }

    private async setSettingNow(option: string, value: string | number | boolean): Promise<void> {
        await this.reread();
        const refused = this.refusal(option, value);
        if (refused !== undefined) throw new Error(refused);
        const target = this.target;
        const machine = this.machine;
        const choice = machine?.choices.find(candidate => candidate.option === option);
        if (target === undefined || machine === undefined || choice === undefined) throw new Error(`${this.name ?? "The machine"} has no setting ${option}.`);

        // A machine file's setting goes into it, whether the machine is the file or a launch of it.
        const file = this.filePath();
        if (file !== undefined && this.file !== undefined) {
            await this.setFileSetting(file, machine, option, value);
            await this.selectNow(target);
            return;
        }

        let next: OffTarget;
        if (target.source.kind === "setup") {
            const setup = withOption(machine, target.source.setup, option, value);
            next = { configuration: setupConfiguration(setup), source: { kind: "setup", setup } };
            await this.state.update(lastSetupKey, setup);
        } else {
            if (target.source.kind === "launch") await updateLaunch(target.source.name, choice, value, target.source.folder);
            next = { configuration: withSetting(target.configuration, choice, value), source: target.source };
        }

        // What the new machine has no drive for, such as the disks Level I has none for, is left out. It is described
        // with the changes, so the drives of cards added to it are there to keep theirs.
        const saved = this.saved.get(target.configuration);
        if (saved !== undefined) {
            const base = await languageRequest<OffBody>("retrocore/machine/describe", { configuration: target.configuration });
            const changes = changesFrom(saved, base.configuration);
            const fresh = await languageRequest<OffBody>("retrocore/machine/describe", { configuration: next.configuration, machineState: changes });
            await this.saved.set(next.configuration, fitting(changes, fresh.configuration));
        }

        await this.selectNow(next);
    }

    /**
     * Sets one of a machine file's settings. The cards and media it keeps that differ from what its setup gives stay
     * on top of the new setting, as a saved machine's do, and what the new machine has no drive for is left out.
     */
    private async setFileSetting(file: string, machine: Machine, option: string, value: string | number | boolean): Promise<void> {
        const entry = readEntry(file);
        const setup = entry === undefined ? undefined : entrySetup(entry);
        if (entry === undefined || setup === undefined) throw new Error(`${this.name ?? "The machine"}'s file cannot be read.`);
        const next = withOption(machine, setup, option, value);
        const update: Record<string, unknown> = { path: file, ...setupFields(next) };
        if (entry.cards !== undefined || entry.media !== undefined) {
            const workspace = this.baseFolder();
            const state = { cards: entry.cards, media: entry.media };
            const base = await languageRequest<OffBody>("retrocore/machine/describe", { configuration: setupConfiguration(resolveVariables(setup, workspace)) });
            const changes = changesFrom(state, base.configuration);
            const fresh = await languageRequest<OffBody>("retrocore/machine/describe",
                { configuration: setupConfiguration(resolveVariables(next, workspace)), machineState: changes });
            // A card's own settings stay with it.
            update.machineState = { ...fitting(changes, fresh.configuration), ...entry.settings === undefined ? {} : { settings: entry.settings } };
        }
        await languageRequest("retrocore/machines/update", update);
    }

    /**
     * Boots the machine as it came: its machine file, Start Machine's setup (with the cards and media changed while it
     * was off), the launch.json configuration, or the configuration.
     */
    async boot(): Promise<boolean> {
        // Changes sent before it are saved first, so the launch restores them and its start finds none in flight.
        await this.waitForChanges();
        const target = this.target;
        if (target === undefined) return false;
        switch (target.source.kind) {
            case "file":
                return await vscode.commands.executeCommand<boolean>("retrocore.machines.start", target.source.path);
            case "setup":
                return await vscode.commands.executeCommand<boolean>("retrocore.startMachine", target.source.setup,
                    this.saved.get(target.configuration));
            case "launch":
                return await vscode.debug.startDebugging(folderOf(target.source.folder), target.source.name);
            default:
                return await vscode.debug.startDebugging(folderOf(target.source.folder), target.configuration as vscode.DebugConfiguration);
        }
    }

    /**
     * Switch Machine…: the starred and recent machines given, the workspace's launch configurations,
     * then the catalog's machines.
     */
    async pick(starred: MachineEntry[] = [], recent: MachineEntry[] = []): Promise<{ target: OffTarget } | undefined> {
        type Item = vscode.QuickPickItem & { target?: OffTarget };
        const items: Item[] = [];
        const entry = (icon: string, file: MachineEntry): Item => {
            const setup = entrySetup(file);
            return { label: `$(${icon}) ${entryName(file)}`, description: file.description,
                detail: setup === undefined ? file.problem : describeSetup({ ...setup, name: undefined }), target: fileTarget(file.path, entryName(file)) };
        };
        if (starred.length !== 0) items.push({ label: "Starred", kind: vscode.QuickPickItemKind.Separator }, ...starred.map(file => entry("star-full", file)));
        if (recent.length !== 0) items.push({ label: "Recent", kind: vscode.QuickPickItemKind.Separator }, ...recent.map(file => entry("history", file)));
        // Each folder's launch.json, resolved against that folder, as a multi-root workspace has one in each; an
        // entry whose target is the active target's gets it once the workspace's projects are read.
        await activeTargetRead();
        const folders = vscode.workspace.workspaceFolders ?? [];
        for (const workspace of folders) {
            const launches = launchConfigurations(workspace);
            if (launches.length === 0) continue;
            items.push({ label: folders.length > 1 ? `launch.json: ${workspace.name}` : "launch.json", kind: vscode.QuickPickItemKind.Separator });
            for (const entry of launches) {
                const name = String(entry.name);
                const configuration = withProjectMachine(withActiveTarget(resolveVariables(entry, workspace.uri.fsPath)));
                items.push({ label: name, description: String(configuration.machine ?? ""),
                    target: { configuration, source: { kind: "launch", name, folder: workspace.uri.toString() } } });
            }
        }
        for (const group of groupedMachines()) {
            items.push({ label: group.label, kind: vscode.QuickPickItemKind.Separator });
            for (const machine of group.machines) {
                const setup: Setup = { machineId: machine.id, kind: "machine", options: {} };
                items.push({ label: machine.label, detail: machine.detail,
                    target: { configuration: setupConfiguration(setup), source: { kind: "setup", setup } } });
            }
        }
        const current = this.name;
        for (const item of items) if (item.target?.configuration.name === current) item.description = "$(check) " + (item.description ?? "");
        const picked = await vscode.window.showQuickPick(items, { title: "Switch Machine", placeHolder: "Select a machine" });
        return picked?.target === undefined ? undefined : { target: picked.target };
    }

    /** Says what of the machine could not be set up, once for the same problems. */
    private showProblems(body: OffBody): void {
        const problems = body.problems.join("\n");
        if (problems !== "" && problems !== this.shownProblems) {
            void vscode.window.showWarningMessage(`Retrocore: ${this.name ?? "Machine"} setup warning: ${body.problems.join(" ")}`);
        }
        this.shownProblems = problems;
    }

    private async ask(method: string, params: Record<string, unknown>, save = false): Promise<void> {
        const target = this.target;
        try {
            const body = await languageRequest<OffBody>(method, params);
            if (target !== this.target) return;
            this.body = body;
            this.error = undefined;
            if (save && target !== undefined) await this.saved.set(target.configuration, body.configuration);
            this.showProblems(body);
        } catch (error) {
            if (target !== this.target) return;
            if (save) throw error;
            this.body = undefined;
            this.error = error instanceof Error ? error.message : String(error);
        }
        this.changed.fire();
    }
}
