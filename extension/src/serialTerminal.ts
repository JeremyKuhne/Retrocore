// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// A serial port's terminal: one of VS Code's terminals for each port of a running machine, as the other end of the
// port's line. What is typed or pasted goes into the port (retro/device's send), and what the port sends shows
// (retro/device's watch, then retro/serial events).

import * as vscode from "vscode";
import type { Device } from "./drives";
import { terminalChoices, terminalInput, terminalOutput, type SerialPortChoice } from "./serialText";

/** A port's open terminal: the session and port it is for, and its display. */
interface SerialTerminal {
    session: vscode.DebugSession;
    id: string;
    name: string;
    terminal: vscode.Terminal;
    write: vscode.EventEmitter<string>;
    afterCr: { afterCr: boolean };
    ended: boolean;
    /** What it has shown, its last characters, for the editor tests. */
    shown: string;
}

/** How much of what a terminal showed it keeps for the editor tests. */
const keptShown = 16 * 1024;

const key = (session: vscode.DebugSession, id: string): string => `${session.id}\n${id}`;

const message = (error: unknown): string => error instanceof Error ? error.message : String(error);

/** Registers Open Serial Terminal, from a serial port's row in the Drives view or the Command Palette. */
export function registerSerialTerminals(context: vscode.ExtensionContext): void {
    const open = new Map<string, SerialTerminal>();

    // Shows text in a port's terminal, keeping its last characters for the editor tests.
    const show = (entry: SerialTerminal, text: string): void => {
        if (text.length === 0) return;
        entry.shown = (entry.shown + text).slice(-keptShown);
        entry.write.fire(text);
    };

    const watch = (entry: SerialTerminal, watching: boolean): Thenable<unknown> =>
        entry.session.customRequest("retro/device", { id: entry.id, action: "watch", watching });

    const openTerminal = async (session: vscode.DebugSession, port: SerialPortChoice): Promise<void> => {
        // A terminal from a session that ended gives way to a new one: VS Code restarts a session under the same id.
        const existing = open.get(key(session, port.id));
        if (existing !== undefined && !existing.ended) {
            existing.terminal.show();
            return;
        }

        existing?.terminal.dispose();

        const emitter = new vscode.EventEmitter<string>();
        const entry: SerialTerminal = {
            session, id: port.id, name: port.name, write: emitter, afterCr: { afterCr: false }, ended: false, shown: "",
            terminal: undefined as unknown as vscode.Terminal
        };
        const say = (text: string): void => show(entry, text);
        const pty: vscode.Pseudoterminal = {
            onDidWrite: emitter.event,
            open: () => {
                if (entry.ended) {
                    say("\x1b[2mThe session ended.\x1b[0m\r\n");
                    return;
                }

                const note = port.refusal
                    ? `Input disabled: ${port.refusal}`
                    : "Typed or pasted text is sent at the port's baud rate (Enter sends CR).";
                say(`\x1b[2m${port.name} (${session.name}) — ${note}\x1b[0m\r\n`);
                void Promise.resolve(watch(entry, true)).catch(error => say(`\r\n\x1b[31m${message(error)}\x1b[0m\r\n`));
            },
            close: () => {
                if (open.get(key(session, port.id)) === entry) open.delete(key(session, port.id));
                if (!entry.ended) void Promise.resolve(watch(entry, false)).catch(() => undefined);
                emitter.dispose();
            },
            handleInput: data => {
                if (entry.ended || port.refusal) {
                    say("\x07");
                    return;
                }

                void Promise.resolve(session.customRequest("retro/device", { id: port.id, action: "send", text: terminalInput(data) }))
                    .catch(error => say(`\r\n\x1b[31m${message(error)}\x1b[0m\r\n`));
            }
        };
        entry.terminal = vscode.window.createTerminal({ name: `${port.name} (${session.name})`, pty, iconPath: new vscode.ThemeIcon("plug") });
        open.set(key(session, port.id), entry);
        entry.terminal.show();
    };

    // The running machine's serial ports, as its devices give them.
    const ports = async (session: vscode.DebugSession): Promise<SerialPortChoice[]> => {
        const body = await session.customRequest("retro/devices", {}) as { devices?: Device[] };
        return (body.devices ?? []).filter(device => device.kind === "serialPort")
            .map(device => ({ id: device.id, name: device.name, refusal: device.input ? device.input.refusal : "The port takes no input from the host." }));
    };

    context.subscriptions.push(vscode.commands.registerCommand("retrocore.serial.openTerminal", async (node?: { device?: Device }) => {
        const session = vscode.debug.activeDebugSession;
        if (session?.type !== "retrocore") {
            void vscode.window.showInformationMessage("Retrocore: Start a debug session before opening a serial terminal.");
            return;
        }

        try {
            const choices = terminalChoices(await ports(session));
            const named = node?.device === undefined ? undefined : choices.find(choice => choice.id === node.device?.id);
            if (named !== undefined) {
                await openTerminal(session, named);
                return;
            }

            if (choices.length === 0) {
                void vscode.window.showInformationMessage("Retrocore: This machine has no serial ports.");
                return;
            }

            const ready = choices.filter(choice => !choice.refusal);
            const pick = ready.length === 1 ? ready[0] : (await vscode.window.showQuickPick(
                choices.map(choice => ({ label: choice.name, description: choice.refusal ?? undefined, choice })),
                { title: "Open Serial Terminal", placeHolder: "Select a serial port" }))?.choice;
            if (pick !== undefined) await openTerminal(session, pick);
        } catch (error) {
            void vscode.window.showErrorMessage(`Retrocore: ${message(error)}`);
        }
    }));

    context.subscriptions.push(vscode.debug.onDidReceiveDebugSessionCustomEvent(event => {
        if (event.event !== "retro/serial") return;
        const body = event.body as { id?: string; data?: string };
        const entry = body.id === undefined ? undefined : open.get(key(event.session, body.id));
        if (entry === undefined || body.data === undefined) return;
        show(entry, terminalOutput(Buffer.from(body.data, "base64"), entry.afterCr));
    }));

    // What each open terminal has shown, for the editor tests: its port, the session's name and its last characters.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.serial.terminalText", () =>
        [...open.values()].map(entry => ({ id: entry.id, session: entry.session.name, ended: entry.ended, text: entry.shown }))));

    // The terminal stays, with what it showed, once its session ends; typing in it then only rings.
    context.subscriptions.push(vscode.debug.onDidTerminateDebugSession(ended => {
        for (const entry of open.values()) {
            if (entry.session.id !== ended.id || entry.ended) continue;
            entry.ended = true;
            show(entry, "\r\n\x1b[2mThe session ended.\x1b[0m\r\n");
        }
    }));
}
