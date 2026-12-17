// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The media history's settings, whether disks and tapes keep a history and how large it may grow, are owned by
// Retrocore's roaming settings.json (media.history), which Retrocore Desktop and every host read. VS Code has no
// settings of its own for them: the Drives view reads and writes the file through the language server, and the hosts
// read it themselves as a session starts and with each history request.

import * as vscode from "vscode";
import { languageRequest, onDidStartLanguageClient } from "./languageClient";

/** The history's settings as the file gives them, with their defaults where it does not. */
export interface HistorySettings {
    readonly enabled: boolean;
    readonly size: number;
}

/** The fewest megabytes the history's size can be, as the hosts allow. */
export const minimumHistorySize = 16;

/** What retrocore/settings/get and retrocore/settings/set answer. */
interface SettingsAnswer {
    settings: string;
    media?: { history?: { enabled?: unknown; size?: unknown } };
    error?: string;
}

const defaults: HistorySettings = { enabled: true, size: 1024 };

// The settings last read, kept so that the clock is right from the start and while the language server is off.
const lastReadKey = "retrocore.mediaHistorySettings";

/** The history's settings in settings.json, read through the language server. */
export class MediaHistorySettings implements vscode.Disposable {
    private current: HistorySettings;
    private readonly changed = new vscode.EventEmitter<HistorySettings>();
    private readonly subscriptions: vscode.Disposable[] = [this.changed];

    /** Fires when the settings read differ from those read before, as when Retrocore Desktop changed them. */
    readonly onDidChange = this.changed.event;

    constructor(private readonly state: vscode.Memento) {
        const kept = state.get<Partial<HistorySettings>>(lastReadKey);
        this.current = {
            enabled: typeof kept?.enabled === "boolean" ? kept.enabled : defaults.enabled,
            size: typeof kept?.size === "number" ? kept.size : defaults.size
        };
        this.subscriptions.push(onDidStartLanguageClient(() => void this.refresh()));
        // A change Retrocore Desktop made while VS Code was in the background is found on coming back.
        this.subscriptions.push(vscode.window.onDidChangeWindowState(window => {
            if (window.focused) void this.refresh();
        }));
        void this.publish();
        void this.refresh();
    }

    /** The settings as last read. */
    get settings(): HistorySettings {
        return this.current;
    }

    /** Reads the settings again; they stay as they were while the language server is off. */
    async refresh(): Promise<void> {
        try {
            this.take(await languageRequest<SettingsAnswer>("retrocore/settings/get", {}));
        } catch {
            // The language server is off or not yet running; its start reads them.
        }
    }

    /** Writes settings into settings.json, keeping what else it holds. */
    async update(change: Partial<HistorySettings>): Promise<void> {
        let answer: SettingsAnswer;
        try {
            answer = await languageRequest<SettingsAnswer>("retrocore/settings/set", { media: { history: change } });
        } catch (error) {
            const message = error instanceof Error ? error.message : String(error);
            throw new Error(`The media history settings could not be written to settings.json: ${message}`);
        }
        this.take(answer);
    }

    dispose(): void {
        for (const subscription of this.subscriptions) subscription.dispose();
    }

    // A file that cannot be read leaves the settings as they were.
    private take(answer: SettingsAnswer): void {
        if (answer.error !== undefined) return;
        const history = answer.media?.history;
        const read: HistorySettings = {
            enabled: typeof history?.enabled === "boolean" ? history.enabled : defaults.enabled,
            size: typeof history?.size === "number" ? history.size : defaults.size
        };
        if (read.enabled === this.current.enabled && read.size === this.current.size) return;
        this.current = read;
        void this.state.update(lastReadKey, read);
        void this.publish();
        this.changed.fire(read);
    }

    // The Drives view's title shows the clock that turns the history off while it is on, and the one that turns it on
    // while it is off.
    private publish(): Thenable<unknown> {
        return vscode.commands.executeCommand("setContext", "retrocore.mediaHistoryEnabled", this.current.enabled);
    }
}
