// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The media history's settings are both VS Code's (retrocore.media.history.*) and Retrocore's roaming settings.json's
// (media.history), the roaming settings Retrocore Desktop writes too. They are kept in step at the user level, both ways,
// against a merge base: the value both sides last agreed on, kept in the extension's global state.
// - One side differs from the base: that side changed, and its value is written to the other.
// - Both differ: the newer change wins, by the file's time and the time the extension saw VS Code's change; where
//   VS Code's time is unknown, as after Settings Sync applied it at start, VS Code's value wins and the other is
//   reported once.
// - A value is written only when it differs, so neither write sets off the other again.
// - A workspace value applies in that workspace only and is never written to the file.
// The file is read and written by the language server, which holds settings.json.lock while it writes, as Retrocore
// Desktop does; with the language server off, the two are not kept in step.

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
    { key: "size", fallback: 1024, valid: (value): value is Value => typeof value === "number" && Number.isInteger(value) && value >= 16 }
];

/** What retrocore/settings/get and retrocore/settings/set answer. */
interface SettingsAnswer {
    settings: string;
    modified?: number | null;
    media?: { history?: Partial<Record<Shared["key"], unknown>> };
    error?: string;
}

/** What the extension keeps between sessions: the merge base, when it saw VS Code's changes, and what it reported. */
interface Kept {
    base: Partial<Record<Shared["key"], Value>>;
    changed: Partial<Record<Shared["key"], number>>;
    reported: Partial<Record<Shared["key"], string>>;
}

const keptKey = "retrocore.sharedSettings";

/** Keeps retrocore.media.history.* and settings.json's media.history in step. */
export function registerSharedSettings(context: vscode.ExtensionContext): void {
    const kept = (): Kept => {
        const stored = context.globalState.get<Partial<Kept>>(keptKey);
        return { base: { ...stored?.base }, changed: { ...stored?.changed }, reported: { ...stored?.reported } };
    };
    const keep = (state: Kept): Thenable<void> => context.globalState.update(keptKey, state);

    // VS Code's user value, and the value it comes to with the default.
    const codeValue = (setting: Shared): { given: Value | undefined; value: Value } => {
        const inspected = vscode.workspace.getConfiguration(section).inspect(setting.key);
        const given = setting.valid(inspected?.globalValue) ? inspected.globalValue : undefined;
        const fallback = setting.valid(inspected?.defaultValue) ? inspected.defaultValue : setting.fallback;
        return { given, value: given ?? fallback };
    };

    // The user values last seen, so that a change at the user level, and only one, is timed.
    const seen = new Map<Shared["key"], Value | undefined>(shared.map(setting => [setting.key, codeValue(setting).given]));
    let writing = 0;
    let reportedError: string | undefined;
    let watcher: vscode.FileSystemWatcher | undefined;
    let watched: string | undefined;

    const watch = (file: string): void => {
        if (watched === file) return;
        watcher?.dispose();
        watched = file;
        watcher = vscode.workspace.createFileSystemWatcher(
            new vscode.RelativePattern(vscode.Uri.file(path.dirname(file)), path.basename(file)));
        watcher.onDidChange(() => schedule());
        watcher.onDidCreate(() => schedule());
        watcher.onDidDelete(() => schedule());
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
            if (reportedError !== answer.error) {
                reportedError = answer.error;
                void vscode.window.showWarningMessage(`Retrocore: VS Code's media history settings are not kept in step with ${answer.settings}, as it cannot be read: ${answer.error}`);
            }
            return;
        }
        reportedError = undefined;

        const state = kept();
        const fileTime = answer.modified ?? 0;
        const toFile: Partial<Record<Shared["key"], Value>> = {};
        const toCode: Partial<Record<Shared["key"], Value>> = {};
        for (const setting of shared) {
            const code = codeValue(setting);
            const given = answer.media?.history?.[setting.key];
            const fileGiven = setting.valid(given) ? given : undefined;
            const file = fileGiven ?? setting.fallback;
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

        if (Object.keys(toFile).length > 0) {
            try {
                await languageRequest<SettingsAnswer>("retrocore/settings/set", { media: { history: toFile } });
                for (const [key, value] of Object.entries(toFile) as [Shared["key"], Value][]) {
                    state.base[key] = value;
                    delete state.changed[key];
                }
            } catch (thrown) {
                const message = thrown instanceof Error ? thrown.message : String(thrown);
                if (reportedError !== message) {
                    reportedError = message;
                    void vscode.window.showWarningMessage(`Retrocore: VS Code's media history settings could not be written to ${answer.settings}: ${message}`);
                }
            }
        }

        if (Object.keys(toCode).length > 0) {
            const configuration = vscode.workspace.getConfiguration(section);
            writing++;
            try {
                for (const [key, value] of Object.entries(toCode) as [Shared["key"], Value][]) {
                    const setting = shared.find(entry => entry.key === key)!;
                    const inspected = configuration.inspect(key);
                    // The default is left as no value of the user's own.
                    const written = value === (inspected?.defaultValue ?? setting.fallback) ? undefined : value;
                    await configuration.update(key, written, vscode.ConfigurationTarget.Global);
                    seen.set(key, written);
                    state.base[key] = value;
                    delete state.changed[key];
                }
            } catch (thrown) {
                void vscode.window.showWarningMessage(`Retrocore: ${answer.settings}'s media history settings could not be written to VS Code's: ${thrown instanceof Error ? thrown.message : String(thrown)}`);
            } finally {
                writing--;
            }
        }

        await keep(state);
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
        if (writing === 0) {
            const state = kept();
            let timed = false;
            for (const setting of shared) {
                const given = codeValue(setting).given;
                if (seen.get(setting.key) !== given) {
                    seen.set(setting.key, given);
                    state.changed[setting.key] = Date.now();
                    timed = true;
                }
            }
            if (timed) void keep(state);
        }
        schedule();
    }));
    context.subscriptions.push(onDidStartLanguageClient(() => schedule()));
    // A change to the file a watcher missed, as when its folder was made after the watch began, is found on focus.
    context.subscriptions.push(vscode.window.onDidChangeWindowState(state => {
        if (state.focused) schedule();
    }));
    context.subscriptions.push({ dispose: () => watcher?.dispose() });
    schedule();
}
