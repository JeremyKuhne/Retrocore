// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// VS Code can make a debug session active after it has ended. As a machine stops at a breakpoint, VS Code opens the
// source and then makes the session active; when the session ends while the source opens, it is made active all the
// same, and stays so, with nothing to say again that it ended. The next machine started is then not made active either.

import * as vscode from "vscode";

// The Retrocore sessions that ended and have not been restarted.
const ended = new Set<string>();

/** Whether a session has ended, though VS Code may give it as the active one. */
export function hasEnded(session: vscode.DebugSession | undefined): boolean {
    return session !== undefined && ended.has(session.id);
}

/**
 * Notes the sessions that end, and has VS Code let go of one it makes active afterwards. Registered before what asks
 * hasEnded, so an end is noted by the time others hear of it.
 */
export function registerEndedSessions(context: vscode.ExtensionContext): void {
    context.subscriptions.push(vscode.debug.registerDebugAdapterTrackerFactory("retrocore", {
        createDebugAdapterTracker(session) {
            // A session restarted in place keeps its id, and starts an adapter again.
            ended.delete(session.id);
            return undefined;
        }
    }));
    context.subscriptions.push(vscode.debug.onDidTerminateDebugSession(session => {
        if (session.type === "retrocore") ended.add(session.id);
    }));
    context.subscriptions.push(vscode.debug.onDidChangeActiveDebugSession(session => {
        if (!hasEnded(session)) return;
        // Focus Session, given none, picks one that has not ended, or none when there is none.
        vscode.commands.executeCommand("workbench.action.debug.focusProcess").then(undefined,
            error => console.warn(`retrocore: VS Code kept an ended session active: ${String(error)}`));
    }));
}
