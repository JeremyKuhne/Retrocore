// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as vscode from "vscode";
import * as path from "node:path";
import { randomBytes } from "node:crypto";
import { languageServerRuns, restartLanguageClient, shadowCopy, stopLanguageClient } from "./languageClient";
import { needDotnet, noDotnetMessage, onDidInstallDotnet } from "./dotnet";
import { defaultHost, isBundled } from "./host";
import { registerLaunchBreakpoints } from "./launchBreakpoints";
import { driveIcons, registerDevices, screenOf } from "./devices";
import { registerSerialTerminals } from "./serialTerminal";
import { registerMachineFiles } from "./machineFiles";
import { registerLibraryView } from "./libraryView";
import { registerMediaView } from "./mediaView";
import { OffMachine } from "./offMachine";
import { registerSavedMachines } from "./savedMachine";
import { registerMachineMenu } from "./machineMenu";
import { registerStartMachine } from "./startMachine";
import { registerBreakpoints } from "./breakpoints";
import { registerMemory } from "./memory";
import { registerBasic } from "./basic";
import { registerBasicLanguage } from "./basicLanguage";
import { registerActiveTarget } from "./activeTarget";
import { registerProjectLanguage } from "./projectLanguage";
import { registerInactiveRanges } from "./inactiveRanges";
import { newProject, type NewProjectAnswers } from "./newProject";
import { registerToolStatus } from "./toolStatus";
import { panelJoystick, panelKeyCode, panelKoalaPad, panelMatrixKey, panelPen, webviewHtml } from "./display";
import { panelSwitch } from "./panel";
import { movesToActive, showsFrame } from "./displayFollow";
import { registerDisassemblyStops } from "./disassemblyStops";
import { registerEndedSessions } from "./endedSessions";
import { HeldMatrixKeys, heldKeyRequest, routeMatrixKey } from "./heldKeys";
import { PictureCache } from "./pictures";
import { cycleCounts, groupCycleLines, isCycleLine, SessionCycles, type CycleLine } from "./cycles";
import { extendMarkdownIt } from "./bibliographyPreview";
import { isAdapterClosedError } from "./adapterError";
import type { Device } from "./drives";

export function activate(context: vscode.ExtensionContext): { extendMarkdownIt: typeof extendMarkdownIt } {
    const targets = registerActiveTarget(context);
    registerProjectLanguage(context, targets);
    // The first start, queued as a restart is, so a restart asked for during it waits for it.
    restartLanguageClient(context, targets).catch(error => console.error(`retrocore: the language server did not start: ${String(error)}`));
    registerToolStatus(context, () => restartLanguageClient(context, targets));
    context.subscriptions.push(onDidInstallDotnet(() => {
        if (languageServerRuns()) return;
        restartLanguageClient(context, targets).catch(error => console.error(`retrocore: the language server did not start: ${String(error)}`));
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.restartLanguageServer",
        async () => await needDotnet() !== undefined && await restartLanguageClient(context, targets)));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.newProject",
        (answers?: NewProjectAnswers) => newProject(context, answers)));
    registerInactiveRanges(context, targets);
    registerLaunchBreakpoints(context);
    registerDisassemblyStops(context);
    registerEndedSessions(context);
    const basic = registerBasic(context);
    const saved = registerSavedMachines(context, () => off.waitForChanges());
    const off = new OffMachine(context.workspaceState, saved);
    const icons = driveIcons(context.globalStorageUri);
    registerMediaView(context, icons);
    registerLibraryView(context, icons);
    registerDevices(context, basic, saved, off, registerMachineFiles(context, off, saved), icons);
    registerSerialTerminals(context);
    registerMachineMenu(context);
    registerStartMachine(context);
    registerBreakpoints(context);
    registerMemory(context);
    registerBasicLanguage(context);
    let panel: vscode.WebviewPanel | undefined;
    // Which screen the panel's tab icon shows, so a run of frames does not set it again each time.
    let panelScreen: string | undefined;
    let displaySession: vscode.DebugSession | undefined;
    // The machine in the latest frame the screen showed: what the page judges its keys by, and what the debug host
    // runs, whatever the launch configuration names.
    let displayMachine: unknown;
    // The session the panel last showed, once it has ended: Restart starts its launch again.
    let endedSession: { name: string; configuration: vscode.DebugConfiguration; folder: vscode.WorkspaceFolder | undefined } | undefined;
    // Whether the panel's BASIC button shows, as it was last told.
    let panelBasic: boolean | undefined;
    const showBasicButton = (): void => {
        const available = displaySession !== undefined && basic.summary(displaySession) !== undefined;
        if (panel === undefined || panelBasic === available) return;
        panelBasic = available;
        void panel.webview.postMessage({ basic: available }).then(undefined, showError);
    };
    context.subscriptions.push(basic.onDidChange(showBasicButton));
    // Each session's last picture, so the screen moving to a session shows it whole at once, and its last frame, so
    // the screen can move to a stopped machine, which sends no more.
    const pictures = new Map<string, PictureCache>();
    const lastFrames = new Map<string, unknown>();
    // The sessions asked to end, or stopping, whose end the screen waits for before it moves.
    const endingSessions = new Set<string>();
    // The sessions VS Code has not yet ended.
    const liveSessions = new Set<string>();
    // The Model II's keys the screen holds down, and the session each went to.
    const heldMatrix = new HeldMatrixKeys<vscode.DebugSession>();
    const cycleSessions = new Set<string>();
    let cycleLines: CycleLine[] = [];
    let callLines: CycleLine[] = [];
    // Each session's counts; the editors show the session the screen shows.
    const sessionCycles = new SessionCycles<string>();
    // The session whose counts the editors show.
    let cyclesShown: string | undefined;
    const showCycles = (session: vscode.DebugSession | undefined): void => {
        cyclesShown = session?.id;
        ({ lines: cycleLines, calls: callLines } = sessionCycles.get(cyclesShown));
        annotate();
    };
    const cycleDecorations = new Map<number, vscode.TextEditorDecorationType>();
    // A call line's latest call, a JSR's or a Z80 CALL's, goes after the line's text, where it moves nothing, and
    // carries the hover.
    const callDecoration = vscode.window.createTextEditorDecorationType({
        after: { color: new vscode.ThemeColor("editorCodeLens.foreground"), margin: "0 0 0 2em" }
    });
    context.subscriptions.push(callDecoration, { dispose: () => {
        for (const decoration of cycleDecorations.values()) decoration.dispose();
    } });
    const annotate = (): void => {
        const grouped = groupCycleLines(cycleLines);
        const counts = new Set(Array.from(grouped.values()).flatMap(lines => Array.from(lines.keys())));
        for (const [count, decoration] of cycleDecorations) {
            if (!counts.has(count)) { decoration.dispose(); cycleDecorations.delete(count); }
        }
        for (const count of counts) {
            if (!cycleDecorations.has(count)) {
                const label = count > 999 ? "999+" : String(count);
                cycleDecorations.set(count, vscode.window.createTextEditorDecorationType({
                    gutterIconPath: vscode.Uri.parse("data:image/svg+xml;base64," + Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"><text x="8" y="12" text-anchor="middle" fill="#888888" font-family="monospace" font-size="${label.length > 2 ? 6 : 10}">${label}</text></svg>`).toString("base64")),
                    gutterIconSize: "contain"
                }));
            }
        }
        for (const editor of vscode.window.visibleTextEditors) {
            const lines = grouped.get(editor.document.uri.fsPath.toLowerCase());
            for (const [count, decoration] of cycleDecorations) {
                editor.setDecorations(decoration, (lines?.get(count) ?? [])
                .filter(line => line.line <= editor.document.lineCount)
                // Only the gutter shows the count: text inserted in the line would shift the source, and VS Code
                // attaches a decoration's hover to line text, never to its gutter icon.
                .map((line): vscode.DecorationOptions => ({ range: new vscode.Range(line.line - 1, 0, line.line - 1, 0) })));
            }
            editor.setDecorations(callDecoration, callLines
                .filter(line => line.path.toLowerCase() === editor.document.uri.fsPath.toLowerCase() && line.line <= editor.document.lineCount)
                .map((line): vscode.DecorationOptions => {
                    const end = editor.document.lineAt(line.line - 1).range.end;
                    return {
                        range: new vscode.Range(end, end),
                        hoverMessage: `Last call took ${line.cycles.toLocaleString()} cycles (including called subroutines and return).`,
                        renderOptions: { after: { contentText: `⤷ ${line.cycles.toLocaleString()}c` } }
                    };
                }));
        }
    };
    const showError = (error: unknown) => vscode.window.showErrorMessage(`Retrocore: ${String(error)}`);
    // Restart starts the ended session's launch again. Its configuration is the one VS Code resolved, so the machine
    // it saved is dropped: resolving again restores the one saved since.
    const changedMediaSpeeds = new Map<string, Partial<Record<"tapeSpeed" | "diskSpeed", string>>>();
    const restartingMediaSessions = new Set<string>();
    const restart = async (): Promise<boolean> => {
        if (endedSession === undefined) return false;
        const { machineState: _saved, ...configuration } = endedSession.configuration;
        return vscode.debug.startDebugging(endedSession.folder, configuration as vscode.DebugConfiguration);
    };
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.display.restart", restart));
    // Types text into the machine on the display, the clipboard's unless the panel sent its own: Ctrl+V on the
    // screen and the screen's Paste menu item.
    const paste = async (text?: string): Promise<void> => {
        const session = displaySession;
        if (session === undefined) return;
        const value = text ?? await vscode.env.clipboard.readText();
        if (value !== "") await session.customRequest("retro/type", { text: value });
    };
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.display.paste", () => paste().then(undefined, showError)));
    // For the tests: the name of the ended session the panel offers to restart, if it does.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.display.ended", () =>
        panel !== undefined && displaySession === undefined ? endedSession?.name : undefined));
    // For the tests: the id of the session whose source cycle counts the editors show.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.display.cycles", () => cyclesShown));
    // For the tests: the id of the session the panel shows, if it shows one.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.display.session", () =>
        panel !== undefined ? displaySession?.id : undefined));
    context.subscriptions.push(vscode.window.onDidChangeVisibleTextEditors(annotate));
    context.subscriptions.push(vscode.debug.onDidTerminateDebugSession(session => {
        cycleSessions.delete(session.id);
        sessionCycles.clear(session.id);
        heldMatrix.ended(session);
        pictures.delete(session.id);
        lastFrames.delete(session.id);
        endingSessions.delete(session.id);
        liveSessions.delete(session.id);
        const mediaSpeeds = changedMediaSpeeds.get(session.id);
        if (!restartingMediaSessions.has(session.id)) changedMediaSpeeds.delete(session.id);
        if (displaySession?.id === session.id) {
            displaySession = undefined;
            endedSession = { name: session.name, configuration: { ...session.configuration, ...mediaSpeeds }, folder: session.workspaceFolder };
            if (panel !== undefined) {
                panel.iconPath = machineIcon(context.extensionUri, "off");
                panelScreen = "off";
                panelBasic = false;
                if (vscode.workspace.getConfiguration("retrocore").get<string>("display.onSessionEnd") === "close") {
                    panel.dispose();
                } else {
                    void panel.webview.postMessage({ ended: { name: session.name } }).then(undefined, showError);
                }
            }
        }

        // Its counts go with it, whether the screen showed it or, with the screen at Machine off, they were shown. (A
        // move of the screen always shows its session's counts, so cyclesShown is the shown session's while it shows
        // one.)
        if (cyclesShown === session.id) showCycles(undefined);
    }));
    // Clears the counts the editors show: the session the screen shows, or else the active one.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.clearCycles", async () => {
        const session = displaySession ?? vscode.debug.activeDebugSession;
        if (session?.type !== "retrocore") { await showError("No active Retrocore debug session."); return; }
        try {
            sessionCycles.clearAsked(session.id);
            let reply: unknown;
            try {
                reply = await session.customRequest("retro/cycles", { clear: true });
            } catch (error) {
                sessionCycles.clearFailed(session.id);
                throw error;
            }

            sessionCycles.cleared(session.id, cycleCounts(reply));
            showCycles(session);
        } catch (error) { await showError(error); }
    }));
    // Model I media: each command acts on a drive of the active session through the Drives view's command, which asks
    // about a changed disk or tape that would leave rather than losing it. A disk command asks which drive when there are several.
    const onDrive = async (command: string, kind: "cassette" | "disk"): Promise<void> => {
        const session = vscode.debug.activeDebugSession;
        if (session?.type !== "retrocore") { await showError("No active Retrocore debug session."); return; }
        let body: { devices: Device[] };
        try {
            body = await session.customRequest("retro/devices") as { devices: Device[] };
        } catch (error) {
            if (vscode.debug.activeDebugSession?.id === session.id) await showError(error);
            return;
        }
        if (vscode.debug.activeDebugSession?.id !== session.id) return;
        const drives = kind === "cassette"
            ? body.devices.filter(device => device.id === "cassette")
            : body.devices.filter(device => device.kind === "floppyDrive");
        if (drives.length === 0) { await showError(`The active Retrocore machine has no ${kind} drive.`); return; }
        const device = drives.length === 1
            ? drives[0]
            : (await vscode.window.showQuickPick(drives.map(drive => ({ label: drive.name, drive })), { title: "Drive" }))?.drive;
        // The Drives view's commands act on the active session, so one that changed during the pick gets nothing.
        if (device !== undefined && vscode.debug.activeDebugSession?.id === session.id) {
            await vscode.commands.executeCommand(command, { device, owner: session });
        }
    };
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.insertCassette", () => onDrive("retrocore.device.insert", "cassette")));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.recordCassette", () => onDrive("retrocore.device.record", "cassette")));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.ejectCassette", () => onDrive("retrocore.device.eject", "cassette")));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.insertDisk", () => onDrive("retrocore.device.insert", "disk")));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.ejectDisk", () => onDrive("retrocore.device.eject", "disk")));
    context.subscriptions.push(vscode.debug.registerDebugAdapterDescriptorFactory("retrocore", {
        async createDebugAdapterDescriptor(session) {
            // First, as the host chosen depends on which ones run.
            const dotnet = await needDotnet();
            if (dotnet === undefined) throw new Error(noDotnetMessage);
            const host: unknown = session.configuration.debugHost;
            const filename = typeof host === "string" ? host : await defaultHost(context);
            if (filename === undefined) {
                throw new Error("Retrocore: no debug host. Reinstall the extension, build the repository, or set debugHost.");
            }
            // Like the language server, a built adapter runs from a copy so the host can be rebuilt during a session;
            // its SDK sources stay the original's, so breakpoints set in them bind.
            let adapter = filename;
            try {
                if (!isBundled(context, filename)) adapter = shadowCopy(filename, context.globalStorageUri.fsPath, "debug-adapter");
            } catch (error) {
                console.warn(`retrocore: running the debug adapter in place: ${String(error)}`);
            }
            return new vscode.DebugAdapterExecutable(dotnet, [adapter, "--sdk-roms", path.join(path.dirname(filename), "Sdk", "Roms")]);
        }
    }));
    context.subscriptions.push(vscode.debug.registerDebugConfigurationProvider("retrocore", {
        resolveDebugConfiguration(_folder, configuration) {
            const defaults: Partial<Record<"tape" | "disk", string>> = {};
            for (const kind of ["tape", "disk"] as const) {
                const mode = context.workspaceState.get<unknown>(`retrocore.${kind}Speed`);
                if (isMediaSpeed(mode)) defaults[kind] = mode;
            }
            if (Object.keys(defaults).length !== 0) configuration.mediaSpeedDefaults = defaults;
            return configuration;
        }
    }));
    // Lets go of every key held on the session the screen showed last, whose machine displayMachine still names.
    function releaseKeys(left: vscode.DebugSession): void {
        const request = heldKeyRequest(displayMachine);
        if (request !== undefined) void left.customRequest(request.command, request.args).then(undefined, showError);
    }
    // Shows a session's frame, moving the screen to the session if it showed another or none: the keys held on the
    // one it leaves are let go there, and the frame's picture is whole.
    function showFrame(session: vscode.DebugSession, body: unknown, picture: PictureCache): void {
        const moved = displaySession !== session;
        if (moved) {
            // The keys the screen held down on the session it leaves are let go there, and on the screen.
            const left = heldMatrix.show(session);
            if (left !== undefined) {
                releaseKeys(left);
                if (panel !== undefined) void panel.webview.postMessage({ matrixReleased: true }).then(undefined, showError);
            }
        }
        displaySession = session;
        endedSession = undefined;
        if (moved) showCycles(session);
        const machine = typeof body === "object" && body !== null && "machine" in body ? body.machine : undefined;
        displayMachine = machine;
        const model = typeof body === "object" && body !== null && "model" in body && typeof body.model === "string" ? body.model : undefined;
        const standard = typeof body === "object" && body !== null && "standard" in body ? body.standard : undefined;
        const title = machine === "trs80-model1" ? "TRS-80 Model I"
            : (machine === "trs80-model3" || machine === "trs80-model2") && model !== undefined ? `TRS-80 ${model}`
                : machine === "apple1" ? "Apple-1"
                    : machine === "pet" ? petTitle(model)
                    : machine === "vic20" ? (standard === "pal" ? "Commodore VIC-20 (PAL)" : "Commodore VIC-20")
                    : machine === "c64" ? (standard === "pal" ? "Commodore 64 (PAL)" : "Commodore 64")
                    : machine === "c128" ? (standard === "pal" ? "Commodore 128 (PAL)" : "Commodore 128")
                        : machine === "bbc" ? `BBC Micro ${model ?? "Model B"}`
                            : machine === "atari800" ? model ?? "Atari 800"
                                : machine === "atarist" ? model ?? "Atari ST"
                                : machine === "altair" ? "Altair 8800"
                                : machine === "imsai" ? "IMSAI 8080"
                                : machine === "sol" ? model ?? "Sol-20"
                                : machine === "lisa" ? "Apple Lisa 2"
                                : machine === "adam" ? "Coleco Adam"
                                : machine === "apple2gs" ? "Apple IIgs"
                                : machine === "msx" ? (model === "NMS 8250" ? "Philips NMS 8250" : model === "FS-A1WX" || model === "FS-A1ST" ? `Panasonic ${model}` : model?.startsWith("CX5M") ? `Yamaha ${model}` : `Spectravideo ${model ?? "SVI-728"}`)
                                : machine === "spectrum" ? model ?? "ZX Spectrum"
                                : machine === "zx81" ? model ?? "Sinclair ZX81"
                                : machine === "jupiterace" ? "Jupiter Ace"
                                : machine === "cpc" ? model ?? "Amstrad CPC"
                                : machine === "ibmpc" ? model ?? "IBM PC"
                                : machine === "pcjr" ? model ?? "IBM PCjr"
                                : machine === "tandy1000" ? model ?? "Tandy 1000"
                                : machine === "alto" ? `Xerox ${model ?? "Alto II"}`
                                    : machine === "osi400" ? `OSI Model 400 (${model ?? "6502"})` : model ?? "Apple IIe";
        // The screen glows in the machine's phosphor while it runs, and goes dark when it stops.
        const running = typeof body === "object" && body !== null && "running" in body && body.running === true;
        const screen = running ? screenOf(machine) : "off";
        const icon = machineIcon(context.extensionUri, screen);
        if (panel !== undefined && panel.title !== title) panel.title = title;
        if (panel !== undefined && panelScreen !== screen) {
            panel.iconPath = icon;
            panelScreen = screen;
        }
        const newPanel = panel === undefined;
        if (panel === undefined) {
            // The page is kept while another editor covers it, as the BASIC program's editor can: else
            // VS Code reloads it on return, without its picture, sound, BASIC button or Machine off. A
            // first frame of a stopped machine, as a stop on entry sends just after its stopped event,
            // opens the screen without its focus, so the stop's source keeps it whichever VS Code shows
            // first. A running machine's first frame gives the screen the keyboard; a stop after it, as a
            // BASIC file's first statement can be, then takes the focus back to its source.
            panel = vscode.window.createWebviewPanel("retrocore", title,
                { viewColumn: vscode.ViewColumn.Beside, preserveFocus: !running },
                { enableScripts: true, retainContextWhenHidden: true });
            panel.iconPath = icon;
            context.subscriptions.push(panel);
            const nonce = randomBytes(16).toString("hex");
            // The page focuses its screen as it loads only when the panel takes the keyboard: a page
            // that loads after VS Code has shown a stop's source would otherwise take its focus.
            panel.webview.html = webviewHtml(nonce, running);
            panel.onDidDispose(() => {
                panel = undefined;
                panelBasic = undefined;
                // The screen's keys can no longer come up, so they are let go now.
                const left = heldMatrix.show(undefined);
                if (left !== undefined) releaseKeys(left);
            }, undefined, context.subscriptions);
            panel.webview.onDidReceiveMessage((input: unknown) => {
                if (panelKeyCode(input) !== undefined) {
                    if (displaySession !== undefined) {
                        void displaySession.customRequest("retro/key", { code: panelKeyCode(input) }).then(undefined, showError);
                    }
                } else if (panelMatrixKey(input) !== undefined) {
                    // The Model II's, the Apple IIgs's, the Macintosh's, the Atari ST's, the IBM PC's, the Tandy 1000's and the Alto's keyset's keys, held
                    // while the screen's are down. A key let go goes only to the session it went down on.
                    const key = panelMatrixKey(input);
                    const to = key === undefined ? undefined : routeMatrixKey(heldMatrix, displaySession, displayMachine, key);
                    const request = heldKeyRequest(displayMachine, key);
                    if (to !== undefined && request !== undefined) {
                        void to.customRequest(request.command, request.args).then(undefined, showError);
                    }
                } else if (panelJoystick(input) !== undefined) {
                    // The 64's, the Atari's, the TI-99/4A's, the MSX's, the Spectrum's, the CPC's, the IBM PC's or the Tandy 1000's joystick, from the numeric keypad, or the ColecoVision's first controller.
                    if (displaySession !== undefined) {
                        void displaySession.customRequest("retro/joystick", panelJoystick(input)).then(undefined, showError);
                    }
                } else if (panelSwitch(input) !== undefined) {
                    // A switch of the Altair's or the IMSAI's front panel.
                    if (displaySession !== undefined) {
                        void displaySession.customRequest("retro/panel", panelSwitch(input)).then(undefined, showError);
                    }
                } else if (typeof input === "object" && input !== null && "lookBack" in input && typeof input.lookBack === "number") {
                    // A Teletype's paper, looked back along with the wheel.
                    if (displaySession !== undefined) {
                        void displaySession.customRequest("retro/paper", { back: input.lookBack }).then(undefined, showError);
                    }
                } else if (panelKoalaPad(input) !== undefined) {
                    if (displaySession !== undefined) {
                        void displaySession.customRequest("retro/koalaPad", panelKoalaPad(input)).then(undefined, showError);
                    }
                } else if (panelPen(input) !== undefined) {
                    if (displaySession !== undefined && displayMachine === "atari800") {
                        void displaySession.customRequest("atari/pen", panelPen(input)).then(undefined, showError);
                    }
                } else if (typeof input === "object" && input !== null && "button" in input && typeof input.button === "number"
                    && Number.isInteger(input.button) && input.button >= 0 && input.button <= 1
                    && "pressed" in input && typeof input.pressed === "boolean") {
                    if (displaySession !== undefined) {
                        void displaySession.customRequest(`${applePrefix(displaySession)}/button`, { button: input.button, pressed: input.pressed }).then(undefined, showError);
                    }
                } else if (typeof input === "object" && input !== null && "mouse" in input
                    && typeof input.mouse === "object" && input.mouse !== null) {
                    // The mouse card's movement and button, or the Lisa's, the Alto's, the Macintosh's,
                    // the Apple IIc's or IIgs's, the Atari ST's, the IBM PC's or the Tandy 1000's mouse's steps, or Commodore's 1351's,
                    // from the display's locked pointer.
                    const mouse = input.mouse as Record<string, unknown>;
                    const args: Record<string, unknown> = {};
                    for (const axis of ["dx", "dy"]) {
                        const value = mouse[axis];
                        if (typeof value === "number" && Number.isInteger(value) && Math.abs(value) <= 4096) args[axis] = value;
                    }
                    if (typeof mouse.pressed === "boolean") args.pressed = mouse.pressed;
                    if (typeof mouse.button === "number" && [0, 1, 2].includes(mouse.button)) args.button = mouse.button;
                    if (displaySession !== undefined && Object.keys(args).length !== 0) {
                        const request = displayMachine === "lisa" ? "lisa/mouse"
                            : displayMachine === "mac128k" || displayMachine === "mac512k" || displayMachine === "macplus" || displayMachine === "macse" ? "mac/mouse"
                            : displayMachine === "alto" ? "alto/mouse"
                            : displayMachine === "apple2gs" ? "apple2gs/mouse"
                            : displayMachine === "atarist" ? "atarist/mouse"
                            : displayMachine === "ibmpc" ? "ibmpc/mouse"
                            : displayMachine === "tandy1000" ? "tandy1000/mouse"
                            : displayMachine === "c64" || displayMachine === "c128" ? "retro/mouse1351" : "apple2/mouse";
                        void displaySession.customRequest(request, args).then(undefined, showError);
                    }
                } else if (typeof input === "object" && input !== null && "command" in input && input.command === "screen"
                    && "screen" in input && (input.screen === "color" || input.screen === "composite" || input.screen === "tv" || input.screen === "rgb" || input.screen === "white" || input.screen === "green" || input.screen === "amber")) {
                    if (displaySession !== undefined) {
                        void displaySession.customRequest("retro/screen", { screen: input.screen }).then(undefined, showError);
                    }
                } else if (typeof input === "object" && input !== null && "command" in input && input.command === "hiresColors"
                    && "hiresColors" in input && (input.hiresColors === "iigs" || input.hiresColors === "iie")) {
                    if (displaySession !== undefined) {
                        void displaySession.customRequest("retro/hiresColors", { hiresColors: input.hiresColors }).then(undefined, showError);
                    }
                } else if (typeof input === "object" && input !== null && "command" in input && input.command === "paste") {
                    // Ctrl+V sends no text, and the clipboard is read here; a paste event sends its own.
                    void paste("text" in input && typeof input.text === "string" ? input.text : undefined).then(undefined, showError);
                } else if (typeof input === "object" && input !== null && "command" in input && input.command === "reset") {
                    if (displaySession !== undefined) {
                        // Shift with BREAK is the BBC Micro's SHIFT-BREAK, which boots its disk.
                        const shift = "shift" in input && input.shift === true;
                        void displaySession.customRequest("retro/reset", shift ? { shift } : undefined).then(undefined, showError);
                    }
                } else if (typeof input === "object" && input !== null && "command" in input && input.command === "panelLayout") {
                    // Where the lights and switches of the machine shown are, for the page to draw its front panel.
                    const session = displaySession;
                    const machine = displayMachine;
                    if (session !== undefined) {
                        void session.customRequest("retro/panel").then((reply: unknown) => {
                            if (typeof reply !== "object" || reply === null || !("layout" in reply)) return undefined;
                            return panel?.webview.postMessage({ panelLayout: reply.layout, machine });
                        }).then(undefined, showError);
                    }
                } else if (typeof input === "object" && input !== null && "command" in input && input.command === "clearScreen") {
                    if (displaySession !== undefined) {
                        // The Apple-1's CLEAR SCREEN button, or the Altair's, IMSAI's or Model 400's terminal's.
                        const machine = displaySession.configuration.machine;
                        const clear = machine === "altair" || machine === "imsai" || machine === "osi400" ? machine : "apple1";
                        void displaySession.customRequest(`${clear}/clearScreen`).then(undefined, showError);
                    }
                } else if (typeof input === "object" && input !== null && "command" in input && input.command === "sound"
                    && "mode" in input && (input.mode === "off" || input.mode === "speaker" || input.mode === "mockingboard")) {
                    if (displaySession !== undefined) {
                        void displaySession.customRequest(soundRequest(displaySession), { mode: input.mode }).then(undefined, showError);
                    }
                } else if (typeof input === "object" && input !== null && "command" in input && input.command === "mediaSpeed"
                    && "kind" in input && (input.kind === "tape" || input.kind === "disk")
                    && "mode" in input && isMediaSpeed(input.mode)) {
                    const session = displaySession;
                    if (session !== undefined) {
                        const { kind, mode } = input;
                        void session.customRequest("retro/mediaSpeed", { kind, mode }).then(undefined, showError);
                    }
                } else if (typeof input === "object" && input !== null && "command" in input && input.command === "mediaSpeedHelp") {
                    void vscode.env.openExternal(vscode.Uri.parse("https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Devices.md#media-speed")).then(undefined, showError);
                } else if (typeof input === "object" && input !== null && "command" in input && input.command === "speed"
                    && "speed" in input && (input.speed === "max" || input.speed === 1 || input.speed === 2 || input.speed === 4 || input.speed === 8)) {
                    if (displaySession !== undefined) {
                        void displaySession.customRequest("retro/speed", { speed: input.speed }).then(undefined, showError);
                    }
                } else if (typeof input === "object" && input !== null && "command" in input && input.command === "restart") {
                    void restart().then(undefined, showError);
                } else if (typeof input === "object" && input !== null && "command" in input && input.command === "startMachine") {
                    void vscode.commands.executeCommand("retrocore.startMachine").then(undefined, showError);
                } else if (typeof input === "object" && input !== null && "command" in input && input.command === "close") {
                    panel?.dispose();
                } else if (typeof input === "object" && input !== null && "command" in input && input.command === "basic") {
                    if (displaySession !== undefined) {
                        const column = panel?.viewColumn === vscode.ViewColumn.One ? vscode.ViewColumn.Two : vscode.ViewColumn.One;
                        void vscode.commands.executeCommand("retrocore.basic.open", column, displaySession).then(undefined, showError);
                    }
                } else if (typeof input === "object" && input !== null && "error" in input && typeof input.error === "string") {
                    void showError(input.error);
                }
            }, undefined, context.subscriptions);
        }
        void panel.webview.postMessage(picture.frame(body, newPanel || moved)).then(undefined, showError);
        showBasicButton();
    }
    // An open screen moves to the session VS Code makes active, as choosing it in the Call Stack view does, showing its
    // last frame: a stopped machine sends no more, and the frame of its stop may have come first. Not
    // from Machine off, though: VS Code makes another session active as the one shown ends, which this cannot tell
    // from a choice, and Machine off keeps its Restart until the other machine sends a frame.
    context.subscriptions.push(vscode.debug.onDidChangeActiveDebugSession(active => {
        const shownEnding = displaySession !== undefined && endingSessions.has(displaySession.id);
        if (panel === undefined || active === undefined || !movesToActive(displaySession, active, shownEnding)) return;
        const body = lastFrames.get(active.id);
        const picture = pictures.get(active.id);
        if (body !== undefined && picture !== undefined) showFrame(active, body, picture);
    }));
    context.subscriptions.push(vscode.debug.registerDebugAdapterTrackerFactory("retrocore", {
        createDebugAdapterTracker(session) {
            const pendingMediaChoices = new Map<number, { option: "tapeSpeed" | "diskSpeed"; mode: string }>();
            let ending = false;
            liveSessions.add(session.id);
            return {
                onWillStopSession() { endingSessions.add(session.id); },
                // The adapter's process can exit after VS Code has ended the session, which then needs no mark.
                onExit() { if (liveSessions.has(session.id)) endingSessions.add(session.id); },
                onWillReceiveMessage(message: unknown) {
                    if (typeof message !== "object" || message === null || !("command" in message)) return;
                    const args = "arguments" in message && typeof message.arguments === "object" && message.arguments !== null
                        ? message.arguments : undefined;
                    // A session restarted in place launches again, running.
                    if (message.command === "launch") endingSessions.delete(session.id);
                    // VS Code stops the adapter after a disconnect or terminate request even when it fails, so the
                    // session ends either way.
                    if (message.command === "disconnect" || message.command === "terminate") {
                        ending = true;
                        endingSessions.add(session.id);
                        if (args !== undefined && "restart" in args && args.restart === true) restartingMediaSessions.add(session.id);
                        else restartingMediaSessions.delete(session.id);
                    } else if (message.command === "launch" && restartingMediaSessions.delete(session.id) && args !== undefined) {
                        Object.assign(args, changedMediaSpeeds.get(session.id));
                    } else if (message.command === "retro/mediaSpeed" && "seq" in message && typeof message.seq === "number"
                        && args !== undefined && "kind" in args && (args.kind === "tape" || args.kind === "disk")
                        && "mode" in args && isMediaSpeed(args.mode)) {
                        pendingMediaChoices.set(message.seq, { option: args.kind === "tape" ? "tapeSpeed" : "diskSpeed", mode: args.mode });
                    }
                },
                onDidSendMessage(message: unknown) {
                    if (typeof message === "object" && message !== null && "request_seq" in message && typeof message.request_seq === "number") {
                        const choice = pendingMediaChoices.get(message.request_seq);
                        if (choice !== undefined) {
                            pendingMediaChoices.delete(message.request_seq);
                            if ("success" in message && message.success === true) {
                                changedMediaSpeeds.set(session.id, { ...changedMediaSpeeds.get(session.id), [choice.option]: choice.mode });
                                void context.workspaceState.update(`retrocore.${choice.option}`, choice.mode).then(undefined, showError);
                            }
                        }
                    }
                    if (typeof message !== "object" || message === null || !("event" in message) || !("body" in message)) {
                        return;
                    }
                    if (message.event === "retro/cycles") {
                        if (typeof message.body !== "object" || message.body === null || !("lines" in message.body) || !Array.isArray(message.body.lines) || !message.body.lines.every(isCycleLine)) {
                            void showError("Invalid source-cycle event from the debug host.");
                            return;
                        }
                        sessionCycles.set(session.id, cycleCounts(message.body));
                        // Another session's counts wait until the screen shows it; at Machine off, any session's show.
                        if (displaySession === undefined || displaySession === session) showCycles(session);
                        return;
                    }
                    if (message.event === "retro/audio") {
                        // Sound while running, played by the panel; without a panel there is nothing to hear it, and
                        // a machine the screen does not show is not heard.
                        if (panel !== undefined && isAudio(message.body) && (displaySession === undefined || displaySession === session)) {
                            void panel.webview.postMessage({ audio: message.body }).then(undefined, showError);
                        }
                        return;
                    }
                    if (message.event !== "retro/frame") return;
                    if (!cycleSessions.has(session.id)) {
                        cycleSessions.add(session.id);
                        void session.customRequest("retro/cycles", { changesOnly: true }).then(undefined, showError);
                    }
                    let picture = pictures.get(session.id);
                    if (picture === undefined) {
                        picture = new PictureCache();
                        pictures.set(session.id, picture);
                    }

                    lastFrames.set(session.id, message.body);

                    // With two machines running, the screen stays on the one it shows until VS Code makes the other
                    // active or the one shown ends; the other's frames only keep its picture.
                    const shownEnding = displaySession !== undefined && endingSessions.has(displaySession.id);
                    if (!showsFrame(displaySession, session, vscode.debug.activeDebugSession, shownEnding)) {
                        picture.frame(message.body, false);
                        return;
                    }

                    showFrame(session, message.body, picture);
                },
                // A session that ends closes the host's output, which VS Code passes on as an error. It is shown
                // when the output closes before a disconnect or terminate request, as when the host fails or its
                // input closes.
                onError(error) { if (!(ending && isAdapterClosedError(error))) void showError(error); }
            };
        }
    }));
    return { extendMarkdownIt };
}

/** The prefix of an Apple session's own requests: apple3 for the Apple III, apple2 for the II family. */
// The display's title for a PET model.
function petTitle(model: string | undefined): string {
    switch (model) {
        case "pet2001": return "Commodore PET 2001";
        case "pet4032": return "Commodore PET 4032";
        case "pet4032-business": return "Commodore PET 4032 (business keyboard)";
        default: return "Commodore PET 2001 (BASIC 2)";
    }
}

function isMediaSpeed(value: unknown): value is "normal" | "fast" | "skip" {
    return value === "normal" || value === "fast" || value === "skip";
}

function applePrefix(session: vscode.DebugSession): string {
    return session.configuration.machine === "apple3" ? "apple3" : "apple2";
}

/**
 * The request that changes what the panel hears: the Apple II's and Apple III's own (a launch naming no machine is an
 * Apple II), and the others' retro/sound.
 */
function soundRequest(session: vscode.DebugSession): string {
    const machine: unknown = session.configuration.machine;
    const apple = machine === undefined || machine === "apple2" || machine === "apple2e" || machine === "apple3";
    return apple ? `${applePrefix(session)}/sound` : "retro/sound";
}

/**
 * The display panel's tab icon: a CRT monitor whose screen, as screenOf picks it, glows while the machine runs and is
 * dark (off) when it stops.
 */
function machineIcon(extension: vscode.Uri, screen: string): { light: vscode.Uri; dark: vscode.Uri } {
    const name = screen === "off" ? "crt-off" : screen;
    return {
        light: vscode.Uri.joinPath(extension, "media", `${name}-light.svg`),
        dark: vscode.Uri.joinPath(extension, "media", `${name}-dark.svg`)
    };
}

/** A chunk of sound from the debug host: base64 16-bit PCM at a rate, mono or interleaved stereo. */
interface AudioChunk { rate: number; channels: number; samples: string; }

function isAudio(value: unknown): value is AudioChunk {
    return typeof value === "object" && value !== null
        && "rate" in value && typeof value.rate === "number" && value.rate > 0
        && "channels" in value && (value.channels === 1 || value.channels === 2)
        && "samples" in value && typeof value.samples === "string";
}


export function deactivate(): Promise<void> {
    return stopLanguageClient();
}
