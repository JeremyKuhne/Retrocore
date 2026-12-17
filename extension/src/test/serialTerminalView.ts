// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import * as vscode from "vscode";

/** An open serial terminal as its test command gives it. */
interface TerminalText { id: string; session: string; ended: boolean; text: string }

const terminals = (): Thenable<TerminalText[]> => vscode.commands.executeCommand<TerminalText[]>("retrocore.serial.terminalText");

// Waits for a port's terminal to have shown what is wanted.
async function shown(id: string, wanted: (text: string) => boolean, what: string, timeout = 30000): Promise<TerminalText> {
    let last: TerminalText | undefined;
    for (const end = Date.now() + timeout; ;) {
        last = (await terminals()).find(candidate => candidate.id === id);
        if (last !== undefined && wanted(last.text)) return last;
        if (Date.now() > end) throw new Error(`Timed out waiting for ${what}; the terminal showed ${JSON.stringify(last?.text)}.`);
        await new Promise(resolve => setTimeout(resolve, 100));
    }
}

// A 6809 program that sets the RS-232 Pak's 6551 to 9600 baud, 8 bits, says READY and then sends back each character
// it receives.
const echo = `.cpu M6809
.org $3000
START:  orcc #$50
        lda #$1E            ; 9600 baud from the crystal, 8 data bits, 1 stop bit
        sta $FF6B
        lda #$0B            ; DTR on, no interrupts, transmitter on
        sta $FF6A
        leax HELLO,pcr
SAY:    lda ,x+
        beq ECHO
        bsr PUT
        bra SAY
ECHO:   lda $FF69
        bita #$08           ; a character received
        beq ECHO
        lda $FF68
        bsr PUT
        bra ECHO
PUT:    ldb $FF69
        bitb #$10           ; room to send
        beq PUT
        sta $FF68
        rts
HELLO:  .byte "READY", 13, 0
`;

/**
 * A serial port's terminal: Open Serial Terminal on a Color Computer with the RS-232 Pak opens the pak's, as the only
 * port that takes what is typed; it shows what a 6809 program sends through the pak, what is typed in it reaches the
 * program and comes back, and once the session ends it says so; after a restart, opening it again opens a new one.
 */
export async function testSerialTerminal(workspace: vscode.WorkspaceFolder): Promise<void> {
    const root = workspace.uri.fsPath;
    const folder = fs.mkdtempSync(path.join(os.tmpdir(), "retrocore-serial-"));
    const source = path.join(folder, "echo.asm");
    fs.writeFileSync(source, echo);
    try {
        assert.equal(await vscode.debug.startDebugging(workspace, {
            type: "retrocore", request: "launch", name: "Serial terminal", machine: "coco", model: "coco2",
            sdkRoms: path.join(root, "src", "Retrocore.Machines.Coco", "Roms"), source, rs232Pak: true, stopOnEntry: true,
            speed: "max", sound: "off",
            debugHost: path.join(root, "artifacts", "AnyCPU", "Release", "Retrocore.Debug", "net11.0", "Retrocore.Debug.dll")
        }), true);
        const session = vscode.debug.activeDebugSession;
        if (session === undefined) throw new Error("VS Code did not create a debug session.");
        const terminalName = "RS-232 Pak (Serial terminal)";
        const hasBanner = (text: string): boolean => text.includes(`${terminalName} — `);

        // The serial I/O port is on a printer's cable, so the pak is the only port to type into: it opens at once.
        await vscode.commands.executeCommand("retrocore.serial.openTerminal");
        await shown("rs232", hasBanner, "the pak's terminal");
        const terminal = vscode.window.terminals.find(candidate => candidate.name === terminalName);
        assert.ok(terminal !== undefined, `the terminal is named for its port and session: ${vscode.window.terminals.map(candidate => candidate.name).join(", ")}`);

        await session.customRequest("continue", { threadId: 1 });
        await shown("rs232", text => text.includes("READY\r\n"), "the program's READY");

        // Typed, it goes into the pak, which the program sends back.
        terminal.sendText("PING 42\r", false);
        await shown("rs232", text => text.includes("READY\r\nPING 42\r\n"), "what was typed, sent back");

        // Restarted, the session keeps its id: the old terminal says its session ended, and opening the port's
        // terminal again opens a new one in its place, which works.
        await vscode.commands.executeCommand("workbench.action.debug.restart");
        await shown("rs232", text => text.includes("The session ended."), "the old terminal saying its session ended");
        for (const end = Date.now() + 15000; vscode.debug.activeDebugSession?.id !== session.id && Date.now() < end;) {
            await new Promise(resolve => setTimeout(resolve, 50));
        }
        assert.equal(vscode.debug.activeDebugSession?.id, session.id, "a restart keeps the session's id");
        await vscode.commands.executeCommand("retrocore.serial.openTerminal");
        const again = await shown("rs232", text => hasBanner(text) && !text.includes("The session ended."), "the new terminal");
        assert.equal(again.ended, false);
        assert.equal((await terminals()).length, 1, "the new terminal takes the old one's place");
        const restarted = vscode.window.terminals.find(candidate => candidate.name === terminalName && candidate !== terminal);
        assert.ok(restarted !== undefined, "a new terminal opened");
        for (const end = Date.now() + 5000; vscode.window.terminals.includes(terminal) && Date.now() < end;) {
            await new Promise(resolve => setTimeout(resolve, 50));
        }
        assert.ok(!vscode.window.terminals.includes(terminal), "the old terminal is closed");
        const live = vscode.debug.activeDebugSession ?? session;
        await live.customRequest("continue", { threadId: 1 });
        await shown("rs232", text => text.includes("READY\r\n"), "the restarted program's READY");
        restarted.sendText("PONG\r", false);
        await shown("rs232", text => text.includes("READY\r\nPONG\r\n"), "what was typed after the restart, sent back");

        await vscode.debug.stopDebugging(live);
        const ended = await shown("rs232", text => text.includes("The session ended."), "the terminal saying the session ended");
        assert.equal(ended.ended, true);
        restarted.dispose();
        for (const end = Date.now() + 5000; (await terminals()).length !== 0 && Date.now() < end;) {
            await new Promise(resolve => setTimeout(resolve, 50));
        }
        assert.deepEqual(await terminals(), [], "closing the terminal forgets it");
        console.log("Isolated VS Code passed: a Color Computer's RS-232 Pak terminal shows what a 6809 program sends, what is typed in it reaches the program and comes back, and after a restart a new terminal does the same.");
    } finally {
        fs.rmSync(folder, { recursive: true, force: true });
    }
}
