// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import * as vscode from "vscode";

// The session the panel shows, as the extension's test hook gives it.
const shown = (): Thenable<string | undefined> => vscode.commands.executeCommand<string | undefined>("retrocore.display.session");

// Waits until the panel shows the session wanted, or Machine off for undefined, failing after a while.
async function waitShown(wanted: vscode.DebugSession | undefined, what: string): Promise<void> {
    for (const end = Date.now() + 20000; await shown() !== wanted?.id;) {
        if (Date.now() > end) {
            throw new Error(`${what}: the panel shows ${await shown()}, not ${wanted?.id}; VS Code's active session is `
                + `${vscode.debug.activeDebugSession?.id}.`);
        }
        await new Promise(resolve => setTimeout(resolve, 100));
    }
}

// Starts a machine and keeps it running past the workspace's breakpoint settings, such as the stop at the reset as it
// powers on.
async function start(workspace: vscode.WorkspaceFolder, configuration: vscode.DebugConfiguration): Promise<vscode.DebugSession> {
    // The session this starts, which VS Code need not make active while another runs.
    let started: vscode.DebugSession | undefined;
    const listener = vscode.debug.onDidStartDebugSession(session => {
        if (session.name === configuration.name) started = session;
    });
    try {
        assert.ok(await vscode.debug.startDebugging(workspace, configuration), `${configuration.name} starts`);
    } finally {
        listener.dispose();
    }

    const session = started;
    if (session?.type !== "retrocore") throw new Error(`${configuration.name} did not start a Retrocore session.`);
    try {
        for (const end = Date.now() + 5000; Date.now() < end;) {
            const display = await session.customRequest("retro/display") as { running?: boolean };
            if (display.running === false) await session.customRequest("continue", { threadId: 1 });
            await new Promise(resolve => setTimeout(resolve, 200));
        }
    } catch (error) {
        await stop(session);
        throw error;
    }

    return session;
}

// Stops a session and waits for it to end, for at most ten seconds, as one that ended already sends no end again.
async function stop(session: vscode.DebugSession): Promise<void> {
    let listener: vscode.Disposable | undefined;
    const ended = new Promise<void>(resolve => {
        listener = vscode.debug.onDidTerminateDebugSession(stopped => {
            if (stopped.id === session.id) resolve();
        });
        setTimeout(resolve, 10000);
    });
    try {
        await vscode.debug.stopDebugging(session);
        await ended;
    } finally {
        listener?.dispose();
    }
}

/**
 * With two machines running at once, the panel stays on one rather than moving with each frame, and after the one it
 * shows ends, moves to the other at its next frame. (Its move to the session VS Code makes active, as choosing it in
 * the Call Stack view does, which a test cannot do, is in displayFollow.test.ts.)
 */
export async function testTwoMachines(workspace: vscode.WorkspaceFolder): Promise<void> {
    const configurations = await vscode.commands.executeCommand<vscode.DebugConfiguration[]>("retrocore.machine.configurations");
    const plus = configurations.find(configuration => configuration.model === "iiplus");
    const model1 = configurations.find(configuration => configuration.machine === "trs80-model1" && configuration.rom === undefined);
    assert.ok(plus && model1);
    let first: vscode.DebugSession | undefined;
    let second: vscode.DebugSession | undefined;
    try {
        first = await start(workspace, plus);
        await waitShown(first, "the first machine");
        second = await start(workspace, model1);
        assert.notEqual(second.id, first.id);

        // Both run, sending frames; the panel stays on the first, which VS Code keeps active (VS Code 1.146, which
        // runTest.ts downloads, makes neither a session starting beside one running nor its pause active).
        for (let sample = 0; sample < 20; sample++) {
            assert.equal(await shown(), first.id, "the panel does not move with the second machine's frames");
            await new Promise(resolve => setTimeout(resolve, 50));
        }

        // The editors' source cycle counts are those of the session the panel shows. The panel's BASIC button names
        // that session to retrocore.basic.open, which opens the program of the session it is given though another is
        // active: here, given the second, at Level II's READY once its memory size is answered.
        assert.equal(await vscode.commands.executeCommand<string | undefined>("retrocore.display.cycles"), first.id);
        await second.customRequest("retro/type", { text: "\r" });
        for (const end = Date.now() + 20000; ;) {
            const display = await second.customRequest("retro/display") as { rows?: string[] };
            if ((display.rows ?? []).some(row => row.startsWith("READY"))) break;
            if (Date.now() > end) throw new Error(`Level II never came to READY:\n${(display.rows ?? []).join("\n")}`);
            await new Promise(resolve => setTimeout(resolve, 200));
        }
        const program = await vscode.commands.executeCommand<vscode.Uri | undefined>("retrocore.basic.open", undefined, second);
        assert.equal(program?.authority, second.id, "the program opened is the named session's");
        assert.equal(vscode.debug.activeDebugSession?.id, first.id, "while the first is VS Code's active session");
        await vscode.commands.executeCommand("workbench.action.closeActiveEditor");

        // A pause does not make the second active while the first runs, so the panel stays.
        await second.customRequest("pause", { threadId: 1 });
        await new Promise(resolve => setTimeout(resolve, 500));
        assert.equal(await shown(), first.id, "a machine paused beside one running does not take the panel");
        await second.customRequest("continue", { threadId: 1 });

        // The one shown ending, the panel moves to the other as it sends its next frame.
        await stop(first);
        first = undefined;
        await waitShown(second, "the second machine, after the first ended");
        assert.equal(await vscode.commands.executeCommand<string | undefined>("retrocore.display.cycles"), second.id,
            "the cycle counts follow the panel to the second");
    } finally {
        if (second !== undefined) await stop(second);
        if (first !== undefined) await stop(first);
    }
}
