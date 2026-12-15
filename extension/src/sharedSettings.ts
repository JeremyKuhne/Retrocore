// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The media history's settings are both VS Code's (retrocore.media.history.*) and Retrocore's roaming settings.json's
// (media.history), the roaming settings Retrocore Desktop writes too. They are kept in step at the user level, both
// ways, against a merge base: the value both sides last agreed on, kept in the extension's global state.
// - One side differs from the base: that side changed, and its value is written to the other.
// - Both differ: the newer change wins, by the file's time and the time the extension saw VS Code's change; where
//   VS Code's time is unknown, as for a change made while the extension was not running (Settings Sync applying one at
//   start among them) or one not yet in step when VS Code last closed, VS Code's value wins and the other is reported
//   once. A change made while it runs is timed as it is seen, for that session only.
// - A value is written only when it differs, so neither write sets off the other again.
// - A workspace value applies in that workspace only and is never written to the file. A VS Code user value the setting
//   cannot be is left out both ways; a file value it cannot be is read as none, VS Code's default.
// The file is read and written by the language server, which holds settings.json.lock while it writes, as Retrocore
// Desktop does; with the language server off, the two are not kept in step.

import * as fs from "fs";
import * as path from "path";
import * as vscode from "vscode";
import { languageRequest, onDidStartLanguageClient } from "./languageClient";

type Value = boolean | number;

/** A setting kept in step: its name under retrocore.media.history and media.history, and the values it can be. */
interface Shared {
    readonly key: "enabled" | "size";
    readonly fallback: Value;
    readonly valid: (value: unknown) => value is Value;
}

const section = "retrocore.media.history";

const shared: readonly Shared[] = [
    { key: "enabled", fallback: true, valid: (value): value is Value => typeof value === "boolean" },
    // The hosts read the size as a 32-bit whole number of megabytes.
    { key: "size", fallback: 1024, valid: (value): value is Value => typeof value === "number" && Number.isInteger(value) && value >= 16 && value <= 2147483647 }
];

/** What retrocore/settings/get and retrocore/settings/set answer. */
interface SettingsAnswer {
    settings: string;
    modified?: number | null;
    media?: { history?: Partial<Record<Shared["key"], unknown>> };
    error?: string;
}

/** What the extension keeps between sessions: the merge base and what it reported. */
interface Kept {
    base: Partial<Record<Shared["key"], Value>>;
    reported: Partial<Record<Shared["key"], string>>;
}

/** What the extension holds while it runs: what it keeps, and when it saw VS Code's changes this session. */
interface Held extends Kept {
    changed: Partial<Record<Shared["key"], number>>;
}

const keptKey = "retrocore.sharedSettings";

/** Keeps retrocore.media.history.* and settings.json's media.history in step. */
export function registerSharedSettings(context: vscode.ExtensionContext): void {
    // Held here and kept after each change, so that the step and a configuration change never write over each other.
    const stored = context.globalState.get<Partial<Kept>>(keptKey);
    // When VS Code's changes were seen is this session's only, so a change not yet in step when VS Code closed, or made
    // while the extension was not running, has no time.
    const state: Held = { base: { ...stored?.base }, changed: {}, reported: { ...stored?.reported } };
    const keep = (): Thenable<void> => context.globalState.update(keptKey, { base: state.base, reported: state.reported } satisfies Kept);

    // VS Code's user value, the value it comes to with the default, and whether a user value is one it cannot be.
    const codeValue = (setting: Shared): { given: Value | undefined; value: Value; fallback: Value; invalid: boolean } => {
        const inspected = vscode.workspace.getConfiguration(section).inspect(setting.key);
        const given = setting.valid(inspected?.globalValue) ? inspected.globalValue : undefined;
        const fallback = setting.valid(inspected?.defaultValue) ? inspected.defaultValue : setting.fallback;
        return { given, value: given ?? fallback, fallback, invalid: inspected?.globalValue !== undefined && given === undefined };
    };

    // VS Code's user value as it stands, valid or not, as text: none, as for a value taken away, is undefined.
    const raw = (key: Shared["key"]): string | undefined =>
        JSON.stringify(vscode.workspace.getConfiguration(section).inspect(key)?.globalValue);
    // The user values last seen, so that a change at the user level, and only one, is timed, even from a value the
    // setting cannot be to none.
    const seen = new Map<Shared["key"], string | undefined>(shared.map(setting => [setting.key, raw(setting.key)]));
    // The extension's own writes into VS Code while they are made: the user value before and the value written, either
    // of which a configuration change may show until the write is done.
    const writes = new Map<Shared["key"], { before: string | undefined; written: string | undefined }>();
    let disposed = false;
    let reportedUnreadable = false;
    let reportedFileWrite: string | undefined;
    let reportedCodeWrite: string | undefined;
    // The file's folder is watched with Node's watch, which files.watcherExclude does not touch; a folder not there
    // yet, as before the first write makes it, is watched once a step finds it.
    let watcher: fs.FSWatcher | undefined;
    let watched: string | undefined;

    const watch = (file: string): void => {
        if (disposed) return;
        if (watched === file && watcher !== undefined) return;
        watcher?.close();
        watcher = undefined;
        watched = file;
        try {
            const name = path.basename(file).toLowerCase();
            watcher = fs.watch(path.dirname(file), (_event, changed) => {
                if (changed === null || changed.toString().toLowerCase() === name) schedule();
            });
            watcher.on("error", () => {
                watcher?.close();
                watcher = undefined;
            });
        } catch {
            // The folder is not there yet.
        }
    };

    const step = async (): Promise<void> => {
        let answer: SettingsAnswer;
        try {
            answer = await languageRequest<SettingsAnswer>("retrocore/settings/get", {});
        } catch {
            // The language server is off or not yet running; its start runs this again.
            return;
        }
        watch(answer.settings);
        if (answer.error !== undefined) {
            // Once while it cannot be read, however its error moves as it is edited.
            if (!reportedUnreadable) {
                reportedUnreadable = true;
                void vscode.window.showWarningMessage(`Retrocore: VS Code's media history settings are not kept in step with ${answer.settings}, as it cannot be read: ${answer.error}`);
            }
            return;
        }
        reportedUnreadable = false;

        const fileTime = answer.modified ?? 0;
        const toFile: Partial<Record<Shared["key"], Value>> = {};
        const toCode: Partial<Record<Shared["key"], Value>> = {};
        // VS Code's user values as this step read them.
        const read: Partial<Record<Shared["key"], string | undefined>> = {};
        for (const setting of shared) {
            const code = codeValue(setting);
            read[setting.key] = raw(setting.key);
            if (code.invalid) continue;
            const given = answer.media?.history?.[setting.key];
            const fileGiven = setting.valid(given) ? given : undefined;
            const file = fileGiven ?? code.fallback;
            if (code.value === file) {
                state.base[setting.key] = file;
                delete state.changed[setting.key];
                continue;
            }
            // With no base yet, a side that gives no value of its own has not changed.
            const base = state.base[setting.key]
                ?? (code.given === undefined ? code.value : fileGiven === undefined ? file : undefined);
            if (base === code.value) {
                toCode[setting.key] = file;
            } else if (base === file) {
                toFile[setting.key] = code.value;
            } else {
                const codeTime = state.changed[setting.key];
                if (codeTime !== undefined && codeTime < fileTime) {
                    toCode[setting.key] = file;
                } else {
                    toFile[setting.key] = code.value;
                    const report = `${String(code.value)}|${String(file)}`;
                    if (codeTime === undefined && state.reported[setting.key] !== report) {
                        state.reported[setting.key] = report;
                        void vscode.window.showInformationMessage(`Retrocore: retrocore.media.history.${setting.key} was changed both in VS Code and in ${answer.settings}; VS Code's ${String(code.value)} is kept over ${String(file)}.`);
                    }
                }
            }
        }

        // Another writer's change to the same setting between this step's read and this write is written over, its
        // window being the language server's two requests.
        if (Object.keys(toFile).length > 0) {
            // A change VS Code makes while the file is written keeps its time.
            const timed = { ...state.changed };
            try {
                await languageRequest<SettingsAnswer>("retrocore/settings/set", { media: { history: toFile } });
                reportedFileWrite = undefined;
                watch(answer.settings);
                for (const [key, value] of Object.entries(toFile) as [Shared["key"], Value][]) {
                    state.base[key] = value;
                    if (state.changed[key] === timed[key]) delete state.changed[key];
                }
            } catch (thrown) {
                const message = thrown instanceof Error ? thrown.message : String(thrown);
                if (reportedFileWrite !== message) {
                    reportedFileWrite = message;
                    void vscode.window.showWarningMessage(`Retrocore: VS Code's media history settings could not be written to ${answer.settings}: ${message}`);
                }
            }
        }

        if (Object.keys(toCode).length > 0) {
            const configuration = vscode.workspace.getConfiguration(section);
            const entries = (Object.entries(toCode) as [Shared["key"], Value][]).map(([key, value]) => {
                const setting = shared.find(entry => entry.key === key)!;
                // The default is left as no value of the user's own.
                const written = value === codeValue(setting).fallback ? undefined : value;
                writes.set(key, { before: read[key], written: JSON.stringify(written) });
                return { key, value, written };
            });
            for (const { key, value, written } of entries) {
                // A value the user changed since the step read it is left for the next step, which that change asked
                // for; a change to another key during the write keeps its time, while one to this key during its own
                // write is written over.
                if (raw(key) !== writes.get(key)?.before) {
                    writes.delete(key);
                    seen.set(key, raw(key));
                    continue;
                }
                const timed = state.changed[key];
                try {
                    await configuration.update(key, written, vscode.ConfigurationTarget.Global);
                    writes.delete(key);
                    seen.set(key, JSON.stringify(written));
                    reportedCodeWrite = undefined;
                    state.base[key] = value;
                    if (state.changed[key] === timed) delete state.changed[key];
                } catch (thrown) {
                    for (const entry of entries) writes.delete(entry.key);
                    seen.set(key, raw(key));
                    const message = thrown instanceof Error ? thrown.message : String(thrown);
                    if (reportedCodeWrite !== message) {
                        reportedCodeWrite = message;
                        void vscode.window.showWarningMessage(`Retrocore: ${answer.settings}'s media history settings could not be written to VS Code's: ${message}`);
                    }
                    break;
                }
            }
        }

        await keep();
    };

    // One step at a time, and one more after a step if anything asked for it meanwhile.
    let running: Promise<void> | undefined;
    let again = false;
    const schedule = (): void => {
        if (running !== undefined) {
            again = true;
            return;
        }
        running = (async () => {
            do {
                again = false;
                await step().catch(error => console.warn(`retrocore: the shared settings were not kept in step: ${String(error)}`));
            } while (again);
            running = undefined;
        })();
    };

    context.subscriptions.push(vscode.workspace.onDidChangeConfiguration(event => {
        if (!event.affectsConfiguration(section)) return;
        for (const setting of shared) {
            const given = raw(setting.key);
            const write = writes.get(setting.key);
            if (write !== undefined && (given === write.before || given === write.written)) continue;
            if (seen.get(setting.key) !== given) {
                seen.set(setting.key, given);
                state.changed[setting.key] = Date.now();
            }
        }
        schedule();
    }));
    context.subscriptions.push(onDidStartLanguageClient(() => schedule()));
    // A change to the file the watch missed, as before its folder was made, is found on focus.
    context.subscriptions.push(vscode.window.onDidChangeWindowState(state => {
        if (state.focused) schedule();
    }));
    context.subscriptions.push({
        dispose: () => {
            disposed = true;
            watcher?.close();
        }
    });
    schedule();
}
