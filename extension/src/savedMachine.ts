// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The machine each launch configuration last ran with: the cards in its slots and the media in its drives, as the
// debug host reports them with retro/devices, or as they were changed while the machine was off. The next launch of
// the same configuration gets them back, until the configuration's own hardware options change or Reset Saved Machine
// clears them.

import * as vscode from "vscode";
import { randomUUID } from "node:crypto";
import { fingerprint, restorable, type SavedMachine } from "./hardware";
import { launchesMachineFile, machineFileId, savedLabel, savedName, splitSavedName, withProjectMachine } from "./project";

// Each launch configuration's saved machine is under this prefix and its name (a project launch's, with its target's:
// project.ts savedName).
const prefix = "retrocore.savedMachine:";

// Each launch configuration's recovery id, which names the journal its machine keeps its unsaved disks in.
const recoveryPrefix = "retrocore.recoveryId:";
// Whose each recovery id a configuration gave itself is, by the id: a configuration given another id since still
// owns the journals of the ids it had, so they are offered and can be let go.
const ownerPrefix = "retrocore.recoveryOwner:";

/** The saved machines, by launch configuration. */
export interface SavedMachines {
    /** The saved machine a launch of this configuration restores, if any. */
    get(configuration: Record<string, unknown>): unknown;
    /** Saves the machine for later launches of this configuration. */
    set(configuration: Record<string, unknown>, machine: unknown): Promise<void>;
    /** Fires when Reset Saved Machine clears any. */
    readonly onDidReset: vscode.Event<void>;
    /**
     * The recovery id of a configuration in a workspace folder (by its URI), which names the journal its machine keeps
     * its unsaved disks in: its own, or one made the first time it is asked for.
     */
    recoveryId(configuration: Record<string, unknown>, folder: string | undefined): string | undefined;
    /**
     * The configuration a recovery id was made for: its name, a project launch's target as project/target, and its
     * workspace folder's URI, if any.
     */
    recoveryOf(id: string): { name: string; target: string | undefined; folder: string | undefined; made: boolean } | undefined;
}

/** Saves each session's machine as it changes, and gives it back to the next launch of the same configuration. */
export function registerSavedMachines(context: vscode.ExtensionContext, beforeLaunch: () => Promise<void>): SavedMachines {
    const state = context.workspaceState;
    const key = (name: string): string => prefix + name;
    const reset = new vscode.EventEmitter<void>();
    context.subscriptions.push(reset);

    // retro/devices comes on each stop and as devices change while running; only a change is written.
    const last = new Map<string, string>();
    const saved: SavedMachines = {
        get(configuration) {
            // A machine file keeps its own cards and media.
            if (launchesMachineFile(configuration)) return undefined;
            const name = savedName(configuration);
            return typeof name === "string" ? restorable(state.get<SavedMachine>(key(name)), configuration) : undefined;
        },
        async set(configuration, machine) {
            if (launchesMachineFile(configuration)) return;
            const name = savedName(configuration);
            if (typeof name !== "string") return;
            // The same cards and media under other settings are saved again, under those settings' fingerprint.
            const text = JSON.stringify({ fingerprint: fingerprint(configuration), machine });
            if (last.get(name) === text) return;
            await state.update(key(name), { fingerprint: fingerprint(configuration), configuration: machine } satisfies SavedMachine);
            last.set(name, text);
        },
        onDidReset: reset.event,
        // Configurations of one name in the folders of a multi-root workspace are each their own.
        recoveryId(configuration, folder) {
            // A machine file's id is its recovery id.
            if (launchesMachineFile(configuration)) {
                return machineFileId(configuration, folder === undefined ? undefined : vscode.Uri.parse(folder).fsPath);
            }
            const name = savedName(configuration);
            if (typeof configuration.recoveryId === "string") {
                // Kept apart from the one made for the name, which still finds that id's journal.
                const ownerKey = `${ownerPrefix}${configuration.recoveryId}`;
                const owner = `${folder ?? ""}|${String(name)}`;
                if (typeof name === "string" && state.get(ownerKey) !== owner) void state.update(ownerKey, owner);
                return configuration.recoveryId;
            }
            if (typeof name !== "string") return undefined;
            const recoveryKey = `${recoveryPrefix}${folder ?? ""}|${name}`;
            let recoveryId = state.get<string>(recoveryKey);
            if (recoveryId === undefined) {
                recoveryId = randomUUID();
                void state.update(recoveryKey, recoveryId);
            }
            return recoveryId;
        },
        recoveryOf(id) {
            const made = state.keys().find(name => name.startsWith(recoveryPrefix) && state.get(name) === id)?.slice(recoveryPrefix.length);
            const rest = made ?? state.get<string>(`${ownerPrefix}${id}`);
            if (rest === undefined) return undefined;
            const bar = rest.indexOf("|");
            return { ...splitSavedName(rest.slice(bar + 1)), folder: bar > 0 ? rest.slice(0, bar) : undefined, made: made !== undefined };
        }
    };

    context.subscriptions.push(vscode.debug.registerDebugConfigurationProvider("retrocore", {
        async resolveDebugConfigurationWithSubstitutedVariables(folder, configuration) {
            await beforeLaunch();
            // A project launch's target decides its machine, which is filled in first: its session's views read it,
            // and the saved machine and recovery journal are the target's. The off machine resolves it the same way.
            configuration = withProjectMachine(configuration) as vscode.DebugConfiguration;

            // A machine file gives the machine its cards, media and recovery id, and the host writes it as they change;
            // the workspace's folder is what ${workspaceFolder} in it stands for.
            // Its recovery id goes in the session's configuration, for the kept disks to be asked about as it ends.
            if (launchesMachineFile(configuration)) {
                const workspaceFolder = configuration.workspaceFolder ?? folder?.uri.fsPath;
                const recoveryId = configuration.recoveryId ?? machineFileId(configuration, workspaceFolder);
                return {
                    ...configuration,
                    ...workspaceFolder === undefined ? {} : { workspaceFolder },
                    ...recoveryId === undefined ? {} : { recoveryId }
                };
            }

            const name = savedName(configuration);
            if (name === undefined) return configuration;

            // The machine keeps its changed disks for the next launch of the same configuration, under one id for
            // it, made the first time it launches; a configuration can give its own.
            configuration = { ...configuration, recoveryId: saved.recoveryId(configuration, folder?.uri.toString()) };
            const machine = saved.get(configuration);
            if (machine !== undefined) return { ...configuration, machineState: machine };

            // The launch's hardware changed, so what was saved for the old hardware no longer applies.
            if (state.get(key(name)) !== undefined) void state.update(key(name), undefined);
            return configuration;
        }
    }));

    context.subscriptions.push(vscode.debug.onDidReceiveDebugSessionCustomEvent(event => {
        if (event.session.type !== "retrocore" || event.event !== "retro/devices") return;
        const machine: unknown = event.body?.configuration;
        if (machine !== undefined) void saved.set(event.session.configuration, machine);
    }));

    context.subscriptions.push(vscode.commands.registerCommand("retrocore.resetSavedMachine", async () => {
        const names = state.keys().filter(name => name.startsWith(prefix)).map(name => name.slice(prefix.length));
        if (names.length === 0) {
            await vscode.window.showInformationMessage("Retrocore: no launch configuration has a saved machine.");
            return;
        }
        const all = "All launch configurations";
        const picked = await vscode.window.showQuickPick([...names.map(savedLabel), all], {
            title: "Reset the saved machine (cards and disks) of"
        });
        if (picked === undefined) return;
        for (const name of picked === all ? names : names.filter(name => savedLabel(name) === picked)) {
            last.delete(name);
            await state.update(key(name), undefined);
        }
        reset.fire();
        await vscode.window.showInformationMessage(
            "Retrocore: the next launch starts from the launch configuration's own hardware and disks.");
    }));

    return saved;
}
