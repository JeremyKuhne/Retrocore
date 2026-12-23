// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// What the memory editor's page asks of VS Code, whether it shows a machine's memory or a file on a disk image: the
// clipboard, a value to type, a choice, and local files to save bytes to and load them from.

import * as vscode from "vscode";
import { hex, intelHex, parseIntelHex } from "./memoryModel";

/** A message from the page, which an answer names by its id. */
export interface PageMessage { type: string; id?: number; [key: string]: unknown }

/** Answers the page's requests that need nothing but VS Code; undefined for the others. */
export async function answerCommon(received: PageMessage): Promise<{ result: unknown } | undefined> {
    switch (received.type) {
        case "copy":
            await vscode.env.clipboard.writeText(String(received.text));
            return { result: null };
        case "paste":
            return { result: { text: await vscode.env.clipboard.readText() } };
        case "input": {
            // A value for the page to write, such as a word from the inspector or a fill's pattern.
            const text = await vscode.window.showInputBox({
                title: String(received.title),
                prompt: typeof received.prompt === "string" ? received.prompt : undefined,
                value: typeof received.value === "string" ? received.value : ""
            });
            return { result: text === undefined ? { cancelled: true } : { text } };
        }
        case "pick": {
            // One of the page's choices, such as Copy as's forms.
            const items = (received.items as { label: string; detail?: string }[]).map((item, index) => ({ label: item.label, detail: item.detail, index }));
            const picked = await vscode.window.showQuickPick(items, { title: String(received.title) });
            return { result: picked === undefined ? { cancelled: true } : { index: picked.index } };
        }
        default:
            return undefined;
    }
}

// Saves a range the page sends its bytes for, in the form the file's extension asks: Intel HEX for .hex and .ihx,
// native assembly for .asm and .s where there is a debugger to write it, and the bytes as they are for anything else.
export async function saveRange(
    origin: number, digits: number, received: { [key: string]: unknown }, name: string,
    assembly?: (offset: number, count: number) => Promise<{ source: string; exact: boolean }>
): Promise<unknown> {
    // The offset is in the view's window; the title, file name and Intel HEX give the address.
    const offset = Number(received.offset), data = received.data as number[];
    const span = `${hex(origin + offset, digits)}-${hex(origin + offset + data.length - 1, digits)}`;
    const folder = vscode.workspace.workspaceFolders?.[0]?.uri;
    const chosen = await vscode.window.showSaveDialog({
        title: `Save $${span} (${data.length} bytes)`,
        defaultUri: folder === undefined ? undefined : vscode.Uri.joinPath(folder, `${name}-${span}.bin`),
        filters: { "Binary": ["bin"], "Intel HEX": ["hex", "ihx"], ...assembly === undefined ? {} : { "Native assembly": ["asm", "s"] }, "All files": ["*"] },
        saveLabel: "Save"
    });
    if (chosen === undefined) return { cancelled: true };
    const extension = chosen.path.slice(chosen.path.lastIndexOf(".") + 1).toLowerCase();
    let contents: Uint8Array, form: string, exact: boolean | undefined;
    if (extension === "hex" || extension === "ihx") {
        contents = Buffer.from(intelHex(data, origin + offset), "latin1");
        form = "Intel HEX";
    } else if (assembly !== undefined && (extension === "asm" || extension === "s")) {
        const exported = await assembly(offset, data.length);
        contents = Buffer.from(exported.source, "utf8");
        form = "assembly";
        exact = exported.exact;
    } else {
        contents = Uint8Array.from(data);
        form = "bytes";
    }
    await vscode.workspace.fs.writeFile(chosen, contents);
    return { path: vscode.workspace.asRelativePath(chosen), form, exact };
}

// Reads a file to load into memory: Intel HEX, by its .hex or .ihx extension, as the runs of bytes it gives
// addresses in the view's window (as offsets from its origin), or any other file's bytes as they are, which the page
// writes at the cursor.
export async function loadFile(origin: number, title: string): Promise<unknown> {
    const folder = vscode.workspace.workspaceFolders?.[0]?.uri;
    const chosen = await vscode.window.showOpenDialog({
        title,
        defaultUri: folder,
        canSelectMany: false,
        filters: { "Binary or Intel HEX": ["bin", "hex", "ihx"], "All files": ["*"] },
        openLabel: "Load"
    });
    if (chosen === undefined || chosen.length === 0) return { cancelled: true };
    const bytes = await vscode.workspace.fs.readFile(chosen[0]);
    const name = vscode.workspace.asRelativePath(chosen[0]);
    const extension = chosen[0].path.slice(chosen[0].path.lastIndexOf(".") + 1).toLowerCase();
    if (extension === "hex" || extension === "ihx") {
        const runs = parseIntelHex(Buffer.from(bytes).toString("latin1"), origin);
        if (typeof runs === "string") throw new Error(`${name}: ${runs}`);
        return { name, runs };
    }
    if (bytes.length > 0x10000) throw new Error(`${name} is ${bytes.length} bytes, more than the 64K view holds.`);
    return { name, data: Array.from(bytes) };
}
