// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Edit Bytes: a file's own bytes on a disk image, in the memory editor's page. The document has the bytes, whose edits
// VS Code undoes, redoes and saves as any document's; saving puts them in the image, as MediaFileSystem does for text.

import { createHash, randomBytes } from "node:crypto";
import * as path from "node:path";
import * as vscode from "vscode";
import { applySplices, fileWindow, invertSplices, partOf, partsOf, type Splice } from "./bytesModel";
import { fromQuery, isBytes } from "./mediaImages";
import { findPattern, hex, type PatternByte } from "./memoryModel";
import { answerCommon, loadFile, saveRange, type PageMessage } from "./memoryRequests";
import { memoryEditorHtml } from "./memoryView";

/** The view type of the editor of a file's bytes. */
export const mediaBytesViewType = "retrocore.imageBytes";

/** A file's own bytes as its image has them now. */
export interface RawFile {
    bytes: Buffer;
    editable: boolean;
    /** The address that its first byte loads at, or 0. */
    address: number;
    bigEndian: boolean;
}

/** What the editor asks of the images, of the file system itself: VS Code's would first make a folder for a file. */
export interface RawFiles {
    readFile(uri: vscode.Uri): Promise<Uint8Array>;
    writeFile(uri: vscode.Uri, content: Uint8Array): Promise<void>;
    /** Reads a file's bytes, without its document counting as opened from them. */
    raw(uri: vscode.Uri): Promise<RawFile>;
    /** Notes the bytes that a document goes on from, which saving it checks. */
    start(uri: vscode.Uri, bytes: Buffer): Promise<void>;
    /** Asks the language server about a file with its bytes as they are in the editor. */
    ask<T>(method: string, uri: vscode.Uri, parameters: Record<string, unknown>): Promise<T>;
    readonly onDidChangeFile: vscode.Event<vscode.FileChangeEvent[]>;
}

/** An editor of a document: its page, and the part of the file that shows, by the address it starts at. */
interface BytesEditor {
    panel: vscode.WebviewPanel;
    origin: number;
    tests: Map<number, (answer: { state?: unknown; error?: string }) => void>;
    ready: Promise<void>;
}

const hashOf = (bytes: Buffer): string => createHash("sha256").update(bytes).digest("hex");
const message = (error: unknown): string => error instanceof Error ? error.message : String(error);

class BytesDocument implements vscode.CustomDocument {
    readonly editors = new Set<BytesEditor>();
    bytes: Buffer;
    /** The bytes that the image has, as far as is known here. */
    stored: Buffer;
    editable = false;
    bigEndian = false;
    /** What was saved here where the image has it otherwise, as with a sector filled up: undo goes on from what it was. */
    readonly kept: { typed: Buffer; stored: Buffer }[] = [];
    /** The address of the first byte, 0 for one that shows with its offsets. */
    start = 0;

    constructor(readonly uri: vscode.Uri, now: RawFile, bytes: Buffer, private readonly gone: (document: BytesDocument) => void) {
        this.stored = now.bytes;
        this.bytes = bytes;
        this.describe(now);
    }

    get name(): string {
        return path.posix.basename(this.uri.path);
    }

    get isChanged(): boolean {
        return !this.bytes.equals(this.stored);
    }

    describe(now: RawFile): void {
        this.editable = now.editable;
        this.bigEndian = now.bigEndian;
        // Bytes that do not fit an address space at their addresses, or load before it, show at their offsets.
        // The addresses from $FFFF0000 on are those of a BBC Micro's own memory, which starts there.
        const address = now.address >= 0xFFFF0000 ? now.address - 0xFFFF0000 : now.address;
        this.start = address > 0 && address + this.bytes.length <= 0x10000 ? address : 0;
    }

    /** The bytes to undo or redo an edit from, which are those that it left, or none when they became others. */
    from(hash: string): Buffer | undefined {
        if (hashOf(this.bytes) === hash) return this.bytes;
        for (const { typed, stored } of this.kept) {
            if (stored.equals(this.bytes) && hashOf(typed) === hash) return typed;
            if (typed.equals(this.bytes) && hashOf(stored) === hash) return stored;
        }
        return undefined;
    }

    dispose(): void {
        this.gone(this);
    }
}

class BytesEditors implements vscode.CustomEditorProvider<BytesDocument> {
    private readonly changed = new vscode.EventEmitter<vscode.CustomDocumentEditEvent<BytesDocument>>();
    readonly onDidChangeCustomDocument = this.changed.event;
    readonly documents = new Set<BytesDocument>();

    constructor(private readonly icons: vscode.Uri, private readonly files: RawFiles) {}

    async openCustomDocument(uri: vscode.Uri, open: vscode.CustomDocumentOpenContext): Promise<BytesDocument> {
        if (!isBytes(fromQuery(uri.query)?.show)) throw new Error("Use Edit Bytes in the Disk Images view to edit this file's bytes.");
        // Reading it as a file says what the document started from, which saving checks. One brought back with changes
        // started from what it was before.
        const bytes = open.backupId === undefined
            ? await this.files.readFile(uri)
            : await vscode.workspace.fs.readFile(vscode.Uri.parse(open.backupId));
        const document = new BytesDocument(uri, await this.files.raw(uri), Buffer.from(bytes), gone => this.documents.delete(gone));
        this.documents.add(document);
        return document;
    }

    async saveCustomDocument(document: BytesDocument): Promise<void> {
        const saved = document.bytes;
        await this.files.writeFile(document.uri, saved);
        document.stored = saved;
        await this.readAgain(document);
        if (!document.stored.equals(saved)) document.kept.push({ typed: saved, stored: document.stored });
    }

    async saveCustomDocumentAs(document: BytesDocument, destination: vscode.Uri): Promise<void> {
        await vscode.workspace.fs.writeFile(destination, document.bytes);
    }

    async revertCustomDocument(document: BytesDocument): Promise<void> {
        document.bytes = document.stored;
        await this.readAgain(document);
        this.show(document);
    }

    async backupCustomDocument(document: BytesDocument, backup: vscode.CustomDocumentBackupContext): Promise<vscode.CustomDocumentBackup> {
        await vscode.workspace.fs.writeFile(backup.destination, document.bytes);
        return { id: backup.destination.toString(), delete: () => void vscode.workspace.fs.delete(backup.destination).then(undefined, () => undefined) };
    }

    /** Reads a file that may have changed in its image. One with changes here keeps them, and saving it asks. */
    async readAgain(document: BytesDocument): Promise<void> {
        if (document.isChanged) return;
        const before = document.bytes;
        const now = await this.files.raw(document.uri);
        // One changed here meanwhile did not start from these.
        if (document.bytes !== before) return;
        const { bytes } = now;
        document.stored = document.bytes = bytes;
        document.describe(now);
        this.show(document);
        await this.files.start(document.uri, bytes);
    }

    /** Changes a document as one edit. */
    private change(document: BytesDocument, splices: Splice[]): void {
        if (!document.editable) throw new Error(`${document.name} is read-only.`);
        const { bytes, done } = applySplices(document.bytes, splices);
        if (document.start !== 0 && document.start + bytes.length > 0x10000) {
            throw new Error("The file would load past $FFFF.");
        }
        if (bytes.equals(document.bytes)) return;
        const [before, after] = [hashOf(document.bytes), hashOf(bytes)];
        const step = (splices: Splice[], hash: string): void => {
            const from = document.from(hash);
            if (from === undefined) throw new Error("The file changed in its image since this edit.");
            document.bytes = applySplices(from, splices).bytes;
            this.show(document, document.start + splices[splices.length - 1].offset);
            // With no changes left, it follows its image again.
            void this.readAgain(document).catch(() => undefined);
        };
        document.bytes = bytes;
        this.show(document);
        this.changed.fire({ document, label: "Edit Bytes", undo: () => step(invertSplices(done), after), redo: () => step(done, before) });
    }

    private static describe(document: BytesDocument, origin: number): Record<string, unknown> {
        return {
            bank: null, label: document.name, readOnly: !document.editable, bigEndian: document.bigEndian, origin,
            ...fileWindow(document.start, document.bytes.length, origin)
        };
    }

    /** Has the editors of a document show it as it is now, the one in use with its cursor at an address. */
    private show(document: BytesDocument, address?: number): void {
        for (const editor of document.editors) {
            const at = editor.panel.active ? address : undefined;
            const { length } = document.bytes;
            if (partOf(at ?? editor.origin, document.start, length) !== editor.origin) {
                void this.open(document, editor, at ?? document.start + length);
                continue;
            }
            void editor.panel.webview.postMessage({
                type: "file",
                info: BytesEditors.describe(document, editor.origin),
                address: at === undefined ? undefined : at - editor.origin
            });
        }
    }

    /** Shows the part of the file that an address is in, with the cursor there. */
    private async open(document: BytesDocument, editor: BytesEditor, address: number, size = 1): Promise<void> {
        const at = Math.max(document.start, Math.min(document.start + document.bytes.length, address));
        editor.origin = partOf(at, document.start, document.bytes.length);
        await editor.panel.webview.postMessage({
            type: "init", address: at - editor.origin, size, info: BytesEditors.describe(document, editor.origin), bookmarks: []
        });
    }

    resolveCustomEditor(document: BytesDocument, panel: vscode.WebviewPanel): void {
        let ready!: () => void;
        let disposed = false;
        const editor: BytesEditor = {
            panel, origin: partOf(document.start, document.start, document.bytes.length), tests: new Map(),
            ready: new Promise<void>(resolve => { ready = resolve; })
        };
        document.editors.add(editor);
        panel.onDidDispose(() => {
            disposed = true;
            document.editors.delete(editor);
            for (const settle of editor.tests.values()) settle({});
            ready();
        });
        panel.webview.options = { enableScripts: true, localResourceRoots: [this.icons] };
        panel.webview.onDidReceiveMessage(async (received: PageMessage) => {
            if (received.type === "ready") {
                await this.open(document, editor, document.start);
                ready();
                return;
            }
            if (received.type === "testDone") {
                editor.tests.get(received.id ?? 0)?.(received as { state?: unknown; error?: string });
                editor.tests.delete(received.id ?? 0);
                return;
            }
            // A closed editor's page is gone, and its webview throws if posted to.
            const post = async (answer: Record<string, unknown>): Promise<void> => {
                if (!disposed) await panel.webview.postMessage({ type: "reply", id: received.id, ...answer });
            };
            try {
                const common = await answerCommon(received);
                await post({ result: common === undefined ? await this.answer(document, editor, received) : common.result });
            } catch (error) {
                await post({ error: message(error) });
            }
        });
        panel.webview.html = memoryEditorHtml(randomBytes(16).toString("hex"), {
            cspSource: panel.webview.cspSource,
            codicons: panel.webview.asWebviewUri(vscode.Uri.joinPath(this.icons, "codicon.css")).toString()
        }, "file");
    }

    /** Answers a page, which gives and takes addresses as offsets in the part of the file it shows. */
    private async answer(document: BytesDocument, editor: BytesEditor, received: PageMessage): Promise<unknown> {
        const { bytes, start } = document;
        const { origin } = editor;
        // Where the page's offset 0 is in the file, below it for a file that starts within the page.
        const base = origin - start;
        const { digits, first, end } = fileWindow(start, bytes.length, origin);
        switch (received.type) {
            case "read": {
                const offset = Number(received.offset), count = Number(received.count);
                const data = Buffer.alloc(count);
                const from = Math.min(offset + count, Math.max(offset, first)), to = Math.max(from, Math.min(offset + count, end));
                bytes.copy(data, from - offset, base + from, base + to);
                const unreadable = [{ offset: 0, count: from - offset }, { offset: to - offset, count: offset + count - to }].filter(gap => gap.count > 0);
                return { data: data.toString("base64"), unreadable, readOnly: [] };
            }
            case "undo":
            case "redo":
                await vscode.commands.executeCommand(received.type);
                return null;
            case "splice":
                this.change(document, (received.edits as { offset: number; remove: number; data: number[] }[])
                    .map(edit => ({ offset: base + edit.offset, remove: edit.remove, data: Buffer.from(edit.data) })));
                return null;
            case "listing": {
                const address = Number(received.address);
                const from = Math.max(0, base + address);
                const { lines } = await this.files.ask<{ lines: { offset: number; size: number; text: string; target?: number; kind: string }[] }>(
                    "retrocore/media/disassemble", document.uri, {
                        data: bytes.toString("base64"), offset: from, count: Math.max(0, base + address + Number(received.count) - from),
                        starts: (received.starts as number[]).map(offset => base + offset)
                    });
                return {
                    lines: lines.map(({ offset, target, ...line }) =>
                        ({ ...line, address: offset - base, target: typeof target === "number" ? target - base : null, guess: false }))
                };
            }
            case "find": {
                const { offset, size, text } = await this.files.ask<{ offset?: number; size?: number; text?: string }>("retrocore/media/find", document.uri, {
                    data: bytes.toString("base64"), pattern: received.pattern, from: base + Number(received.from), backward: received.backward
                });
                return { address: offset === undefined ? null : offset - base, size, text };
            }
            case "search": {
                // The nearest of several patterns, around from the other end.
                const backward = received.backward === true;
                const asked = base + Number(received.from);
                const from = !backward && asked >= bytes.length ? 0 : asked;
                const readable = new Uint8Array(bytes.length).fill(1);
                let nearest = { index: -1, address: 0 }, distance = Infinity;
                for (const [index, pattern] of (received.patterns as PatternByte[][]).entries()) {
                    const at = findPattern(bytes, readable, pattern, from, backward);
                    if (at < 0) continue;
                    const away = ((backward ? from - at : at - from) + 2 * bytes.length) % bytes.length;
                    if (away < distance) [nearest, distance] = [{ index, address: at - base }, away];
                }
                return nearest;
            }
            case "goto": {
                const digitsOnly = /^\s*(?:\$|0x)?([0-9a-f]+)\s*$/i.exec(String(received.text));
                if (digitsOnly === null) throw new Error("Type an address in hex, such as $0400.");
                const address = parseInt(digitsOnly[1], 16);
                if (address < start || address > start + bytes.length) {
                    throw new Error(`$${hex(address, digits)} is not in the file, which is $${hex(start, digits)}-$${hex(Math.max(start, start + bytes.length - 1), digits)}.`);
                }
                return partOf(address, start, bytes.length) === origin ? { address: address - origin } : { elsewhere: address };
            }
            case "window":
                await this.open(document, editor, Number(received.address), Number(received.size ?? 1));
                return null;
            case "banks":
                return { banks: [], spaces: partsOf(start, bytes.length) };
            case "switch":
                await this.open(document, editor, Number(received.bank));
                return null;
            case "numbers":
                // A BASIC's floats are the debugger's to know.
                return { formats: [] };
            case "save":
                return saveRange(origin, digits, received, path.posix.parse(document.name).name);
            case "load":
                return loadFile(origin, `Load into ${document.name}`);
            default:
                throw new Error(`A file's bytes have no ${received.type}.`);
        }
    }

    /** Has the editor of a document do things as keys do, for the tests. */
    async test(uri: string, actions: unknown[]): Promise<unknown> {
        const editor = [...this.documents].filter(document => document.uri.toString() === uri).flatMap(document => [...document.editors])[0];
        if (editor === undefined) throw new Error(`No editor has ${uri}.`);
        await editor.ready;
        const id = editor.tests.size + 1;
        const answer = new Promise<{ state?: unknown; error?: string }>(resolve => editor.tests.set(id, resolve));
        await editor.panel.webview.postMessage({ type: "test", id, actions });
        const { state, error } = await answer;
        if (error !== undefined) throw new Error(error);
        return state;
    }
}

/** Registers the editor of a file's bytes. */
export function registerMediaBytes(context: vscode.ExtensionContext, files: RawFiles): void {
    const editors = new BytesEditors(vscode.Uri.joinPath(context.extensionUri, "media", "codicons"), files);
    context.subscriptions.push(
        vscode.window.registerCustomEditorProvider(mediaBytesViewType, editors, {
            webviewOptions: { retainContextWhenHidden: true },
            supportsMultipleEditorsPerDocument: true
        }),
        files.onDidChangeFile(changes => {
            for (const document of editors.documents) {
                if (!changes.some(change => change.uri.toString() === document.uri.toString())) continue;
                // A file that is gone keeps showing as it was.
                void editors.readAgain(document).catch(() => undefined);
            }
        }),
        vscode.commands.registerCommand("retrocore.images.testBytes", (uri: string, actions: unknown[]) => editors.test(uri, actions)));
}
