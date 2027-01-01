// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Finds the `dotnet` that runs Retrocore.Debug.dll, which is packaged without a runtime. The one on PATH is used when it
// has the version the host needs. Otherwise Microsoft's .NET Install Tool extension is asked, if it is there, which also
// knows the runtimes it installed for other extensions. When neither has one, the person is asked before anything is
// installed.

import * as childProcess from "node:child_process";
import * as vscode from "vscode";
import { runsHost, runtimeVersion } from "./dotnetRuntime";

const installTool = "ms-dotnettools.vscode-dotnet-runtime";
const downloadPage = `https://dotnet.microsoft.com/download/dotnet/${runtimeVersion}`;
const major = runtimeVersion.split(".")[0];

const installed = new vscode.EventEmitter<void>();

/** Fires when the runtime was installed from here, so what could not run without it can start. */
export const onDidInstallDotnet = installed.event;

let found: Promise<string | undefined> | undefined;
let installing: Promise<string | undefined> | undefined;
let offered = false;

/** The `dotnet` to run the host with, or undefined when none has the runtime. Asks the person nothing. */
export function findDotnet(): Promise<string | undefined> {
    if (found === undefined) {
        const search = find();
        found = search;
        // None is looked for again next time, as one may have been installed since.
        void search.then(dotnet => { if (dotnet === undefined && found === search) found = undefined; });
    }
    return found;
}

/**
 * The `dotnet` to run the host with, for something the person asked for: a dialog offers to install the runtime when
 * there is none. Undefined when it was not installed.
 */
export async function needDotnet(): Promise<string | undefined> {
    await installing;
    return await findDotnet() ?? await offer(true);
}

/**
 * Offers to install the runtime in a notification, once in a window, for what starts by itself. What needs it starts
 * on onDidInstallDotnet, as a notification can stay unanswered.
 */
export function offerDotnet(): void {
    if (offered) return;
    offered = true;
    void offer(false);
}

/** Why debugging did not start when needDotnet found none. VS Code sees a new PATH only once it is restarted. */
export const noDotnetMessage = `Retrocore: Debugging needs the .NET ${major} runtime. After you install it, restart VS Code.`;

async function find(): Promise<string | undefined> {
    const runtimes = await new Promise<string>(resolve => {
        childProcess.execFile("dotnet", ["--list-runtimes"], { encoding: "utf8", timeout: 20000 },
            (error, stdout) => resolve(error === null ? stdout : ""));
    });
    if (runsHost(runtimes)) return "dotnet";
    const tool = vscode.extensions.getExtension(installTool);
    if (tool === undefined) return undefined;
    try {
        // Its commands are there once it runs, which it does only after VS Code's own start.
        await tool.activate();
        return pathIn(await vscode.commands.executeCommand("dotnet.findPath",
            { acquireContext: request, versionSpecRequirement: "equal", rejectPreviews: true }));
    } catch (error) {
        console.warn(`retrocore: the .NET Install Tool could not look for a runtime: ${String(error)}`);
        return undefined;
    }
}

const request = { version: runtimeVersion, requestingExtensionId: "KlutzyNinja.retrocore", mode: "runtime", architecture: process.arch };

function pathIn(result: unknown): string | undefined {
    const dotnet = (result as { dotnetPath?: unknown } | undefined)?.dotnetPath;
    return typeof dotnet === "string" && dotnet !== "" ? dotnet : undefined;
}

async function offer(modal: boolean): Promise<string | undefined> {
    const answer = await vscode.window.showWarningMessage(
        `Retrocore needs the .NET ${major} runtime for language features and debugging, and it was not found. Install gets it for VS Code alone, with Microsoft's .NET Install Tool extension.`,
        { modal }, "Install", "Download Page");
    if (answer === "Download Page") await vscode.env.openExternal(vscode.Uri.parse(downloadPage));
    return answer === "Install" ? await (installing ??= install().finally(() => { installing = undefined; })) : undefined;
}

async function install(): Promise<string | undefined> {
    // A notification can be answered long after the runtime was installed another way.
    const there = await findDotnet();
    if (there !== undefined) {
        installed.fire();
        return there;
    }
    try {
        const dotnet = await vscode.window.withProgress(
            { location: vscode.ProgressLocation.Notification, title: `Installing the .NET ${major} runtime` },
            async () => {
                if (vscode.extensions.getExtension(installTool) === undefined) {
                    await vscode.commands.executeCommand("workbench.extensions.installExtension", installTool);
                }
                await (await installedTool()).activate();
                return pathIn(await vscode.commands.executeCommand("dotnet.acquire", { ...request, rethrowError: true }));
            });
        if (dotnet === undefined) throw new Error("the .NET Install Tool named no runtime");
        found = Promise.resolve(dotnet);
        installed.fire();
        return dotnet;
    } catch (error) {
        void vscode.window.showErrorMessage(`Retrocore: The .NET ${major} runtime was not installed: ${String(error)}`, "Download Page")
            .then(choice => { if (choice !== undefined) void vscode.env.openExternal(vscode.Uri.parse(downloadPage)); });
        return undefined;
    }
}

/** The .NET Install Tool, which can take a moment to be there after it is installed. */
async function installedTool(): Promise<vscode.Extension<unknown>> {
    for (let wait = 0; wait < 50; wait++) {
        const tool = vscode.extensions.getExtension(installTool);
        if (tool !== undefined) return tool;
        await new Promise(resolve => setTimeout(resolve, 200));
    }
    throw new Error("the .NET Install Tool extension is not there");
}
