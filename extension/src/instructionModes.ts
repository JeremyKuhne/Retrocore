// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as vscode from "vscode";

/** The command an assembled instruction's hover links to: every form of its mnemonic, for its CPU. */
export const instructionModesCommand = "retrocore.instructionModes";

const scheme = "retrocore-modes";

// The server's link, as InstructionInstance.ModesLink writes it.
const modesLink = /\[All [A-Z][A-Z0-9]{1,4} modes\]\(command:retrocore\.instructionModes\?[^()\s]+\)/;

/** The mnemonic and CPU a link names, or undefined for anything that is not one; the link is not trusted further. */
export function modesArguments(mnemonic: unknown, cpu: unknown): { mnemonic: string; cpu: string } | undefined {
    return typeof mnemonic === "string" && /^[A-Za-z][A-Za-z0-9]{1,4}$/.test(mnemonic)
        && typeof cpu === "string" && /^[A-Za-z0-9]{1,32}$/.test(cpu)
        ? { mnemonic, cpu }
        : undefined;
}

/**
 * Lets a hover with the server's link to every form of a mnemonic run that command, and no other; documentation
 * Markdown in the same hover gains nothing else.
 */
export function trustInstructionModes(hover: vscode.Hover | null | undefined): typeof hover {
    if (!hover) return hover;
    let trusted = false;
    const contents = hover.contents.map(content => {
        if (!(content instanceof vscode.MarkdownString) || content.isTrusted || !modesLink.test(content.value)) return content;
        trusted = true;
        const markdown = new vscode.MarkdownString(content.value, content.supportThemeIcons);
        markdown.baseUri = content.baseUri;
        markdown.isTrusted = { enabledCommands: [instructionModesCommand] };
        return markdown;
    });
    return trusted ? new vscode.Hover(contents, hover.range) : hover;
}

/**
 * Registers the command, which asks the server for the mnemonic's forms and shows them in a Markdown preview beside
 * the editor.
 */
export function registerInstructionModes(
    context: vscode.ExtensionContext,
    request: (method: string, params: unknown) => Promise<{ markdown?: string | null }>): void {
    const pages = new Map<string, string>();
    const changed = new vscode.EventEmitter<vscode.Uri>();
    context.subscriptions.push(changed,
        vscode.workspace.registerTextDocumentContentProvider(scheme, {
            onDidChange: changed.event,
            provideTextDocumentContent: uri => pages.get(uri.toString()) ?? ""
        }),
        vscode.commands.registerCommand(instructionModesCommand, async (mnemonic: unknown, cpu: unknown) => {
            const named = modesArguments(mnemonic, cpu);
            if (named === undefined) throw new Error("Retrocore: expected a mnemonic and a CPU's name.");
            const { markdown } = await request("retrocore/instructionModes", named);
            if (!markdown) {
                void vscode.window.showWarningMessage(`Retrocore: no forms of ${named.mnemonic} for the ${named.cpu}.`);
                return;
            }

            const uri = vscode.Uri.from({ scheme, path: `/${named.mnemonic.toUpperCase()} (${named.cpu}).md` });
            pages.set(uri.toString(), markdown);
            changed.fire(uri);
            await vscode.commands.executeCommand("markdown.showPreviewToSide", uri);
        }));
}
