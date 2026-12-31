// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as vscode from "vscode";

/**
 * Goes back to the source when a session stops where there is some. A stop in code without source opens VS Code's
 * Disassembly view, which then takes every later stop; the view it opened is closed at the next stop with source, and one
 * the user opened is left alone.
 */
export function registerDisassemblyStops(context: vscode.ExtensionContext): void {
    // The view has no input an extension can name, so it is known as the tab without one that opens after such a stop.
    // It opens at once, so a tab of another kind that the user opens later isn't taken for it.
    let awaitedUntil = 0;
    let opened: string | undefined;
    context.subscriptions.push(
        vscode.window.tabGroups.onDidChangeTabs(change => {
            const tab = Date.now() < awaitedUntil ? change.opened.find(candidate => candidate.input === undefined) : undefined;
            if (tab !== undefined) {
                opened = tab.label;
                awaitedUntil = 0;
            }
            if (change.closed.some(candidate => candidate.input === undefined && candidate.label === opened)) opened = undefined;
        }),
        vscode.debug.registerDebugAdapterTrackerFactory("retrocore", {
            createDebugAdapterTracker: () => ({
                onDidSendMessage(message: { event?: string; body?: { retroSource?: boolean } }) {
                    if (message.event !== "stopped") return;
                    const isOpen = vscode.window.tabGroups.all.some(group => group.tabs.some(tab => tab.input === undefined));
                    awaitedUntil = message.body?.retroSource === false && !isOpen ? Date.now() + 3000 : 0;
                    if (message.body?.retroSource !== true || opened === undefined) return;
                    const tabs = vscode.window.tabGroups.all.flatMap(group => group.tabs)
                        .filter(tab => tab.input === undefined && tab.label === opened);
                    if (tabs.length > 0) void vscode.window.tabGroups.close(tabs, true);
                }
            })
        }));
}
