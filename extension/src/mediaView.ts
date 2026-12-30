// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The Disk Images view: images opened from anywhere, with their volumes, directories and files. A file opens as a
// document (retrocore-media:/<image>/<volume>/<file>, read and written through the language server), files and
// directories are copied out to a folder and into images, and renamed, deleted and locked. The language server has an
// image's changes until they are saved to its file.

import { createHash } from "node:crypto";
import * as os from "node:os";
import * as path from "node:path";
import * as vscode from "vscode";
import { basicLanguageOf } from "./basicLanguage";
import { mediaBytesViewType, registerMediaBytes, type RawFile, type RawFiles } from "./mediaBytes";
import { mediumIcon, type DrawnIcons } from "./devices";
import { languageClientStarts, languageRequest, onDidStartLanguageClient } from "./languageClient";
import { registerMediaTools } from "./mediaTools";
import {
    addedMessage, copiedMessage, describeFile, describeImage, describeVolume, fileDetails, fileUri, fromQuery, imageExtensions, imageProblems, isBytes, areSizes, kilobytesOf, onePerDisk, packedExtensions, plain, volumesOf,
    type ChangeResult, type CopyResult, type FileAddress, type ImageKind, type MediaFile, type MediaImage, type MediaVolume, type Shown
} from "./mediaImages";

export const mediaScheme = "retrocore-media";
const openKey = "retrocore.images";
const startedKey = "retrocore.images.started";

interface ImageNode { kind: "image"; path: string; image?: MediaImage; problem?: string }
interface VolumeNode { kind: "volume"; image: MediaImage; volume: MediaVolume }
interface FileNode { kind: "file"; address: FileAddress; file: MediaFile; on: Traits }
interface NoteNode { kind: "note"; under: string; text: string }
type Node = ImageNode | VolumeNode | FileNode | NoteNode;
/** A row of the view. */
export type MediaNode = Node;

/** What can be done on a volume: change its files, make directories, and see its map; and whether it is a tape. */
type Traits = Pick<MediaVolume, "editable" | "makesDirectories" | "mapped" | "tape">;

const message = (error: unknown): string => error instanceof Error ? error.message : String(error);
const samePath = (left: string, right: string): boolean =>
    process.platform === "linux" ? left === right : left.toLowerCase() === right.toLowerCase();

/**
 * Sends a request to the language server, once a start under way is over: an editor that VS Code brings back is read
 * before the server runs.
 */
async function request<T>(method: string, params: unknown): Promise<T> {
    await languageClientStarts();
    return languageRequest<T>(method, params);
}

/** A tooltip of plain lines, whose names cannot be taken for Markdown. */
function tooltip(...lines: string[]): vscode.MarkdownString {
    const text = new vscode.MarkdownString();
    lines.forEach((line, index) => {
        if (index !== 0) text.appendMarkdown("\n\n");
        text.appendText(line);
    });
    return text;
}

class ImagesTree implements vscode.TreeDataProvider<Node> {
    private readonly changed = new vscode.EventEmitter<Node | undefined>();
    readonly onDidChangeTreeData = this.changed.event;

    constructor(private readonly paths: () => string[], private readonly icons: DrawnIcons) {}

    redraw(): void {
        this.changed.fire(undefined);
    }

    async getChildren(node?: Node): Promise<Node[]> {
        if (node === undefined) return Promise.all(this.paths().map(file => ImagesTree.read(file)));
        if (node.kind === "image") {
            if (node.image === undefined) return [];
            const volumes = volumesOf(node.image);
            // One volume's files are the image's, with no row between.
            if (volumes.length === 1) return ImagesTree.list(node.image.path, 1, "", ImagesTree.can(node.image, volumes[0]));
            return volumes.map((volume): Node => ({ kind: "volume", image: node.image as MediaImage, volume }));
        }
        if (node.kind === "volume") return ImagesTree.list(node.image.path, node.volume.number, "", ImagesTree.can(node.image, node.volume));
        if (node.kind === "file" && node.file.directory) {
            return ImagesTree.list(node.address.image, node.address.volume, node.file.path, node.on);
        }
        return [];
    }

    private static async read(file: string): Promise<Node> {
        try {
            return { kind: "image", path: file, image: await request<MediaImage>("retrocore/media/open", { path: file }) };
        } catch (error) {
            return { kind: "image", path: file, problem: message(error) };
        }
    }

    private static can(image: MediaImage, volume: MediaVolume): Traits {
        const editable = volume.editable && image.readOnly === undefined;
        return { editable, makesDirectories: editable && volume.makesDirectories, mapped: volume.mapped, tape: volume.tape };
    }

    /** The words of a volume's row, for its menu. */
    private static words(image: MediaImage, volume: MediaVolume): string {
        const { editable, makesDirectories, mapped, tape } = ImagesTree.can(image, volume);
        return ["files", editable ? "takes" : "", makesDirectories ? "makes" : "", mapped ? "mapped" : "", volume.recoverable ? "recoverable" : "", tape ? "tape" : ""]
            .filter(word => word.length !== 0).join(" ");
    }

    private static async list(image: string, volume: number, directory: string, on: Traits): Promise<Node[]> {
        const under = JSON.stringify([image, volume, directory]);
        try {
            const { files } = await request<{ files: MediaFile[] }>("retrocore/media/list", { path: image, volume, directory });
            if (files.length === 0) return [{ kind: "note", under, text: "No files" }];
            return files.map(file => ({ kind: "file", address: { image, volume, directory, file: file.path }, file, on }));
        } catch (error) {
            return [{ kind: "note", under, text: message(error) }];
        }
    }

    getTreeItem(node: Node): vscode.TreeItem {
        const { Collapsed, None } = vscode.TreeItemCollapsibleState;
        if (node.kind === "note") {
            const item = new vscode.TreeItem("", None);
            item.id = `note/${node.under}`;
            item.description = node.text;
            return item;
        }
        if (node.kind === "image") {
            const { image, problem } = node;
            const volumes = image === undefined ? [] : volumesOf(image);
            const item = new vscode.TreeItem(path.basename(node.path), volumes.length === 0 ? None : Collapsed);
            const problems = image === undefined ? [] : imageProblems(image);
            item.id = `image/${node.path}`;
            item.description = image === undefined ? problem : describeImage(image);
            item.tooltip = tooltip(
                node.path,
                ...(image === undefined ? [problem ?? ""] : [image.readings.map(reading => reading.format).join(", "), ...volumes.map(describeVolume), ...problems,
                    image.readOnly ?? "", image.undo === undefined ? "" : `Last change: ${image.undo}`])
                    .filter(line => line.length !== 0));
            item.iconPath = image === undefined || problems.length !== 0 ? new vscode.ThemeIcon("warning") : mediumIcon(image.medium, this.icons);
            item.contextValue = [
                "image", image === undefined ? "unread" : volumes.length === 1 ? ImagesTree.words(image, volumes[0]) : "container",
                image !== undefined && !volumes.some(volume => volume.tape) ? "disk" : undefined, image?.partitions === true ? "partitioned" : undefined, image?.changed === true ? "unsaved" : undefined, image?.undo !== undefined ? "undo" : undefined, image?.redo !== undefined ? "redo" : undefined
            ].filter(word => word !== undefined).join(" ");
            return item;
        }
        if (node.kind === "volume") {
            const { volume } = node;
            const item = new vscode.TreeItem(volume.name.length === 0 ? `Volume ${volume.number}` : volume.name, Collapsed);
            item.id = `volume/${JSON.stringify([node.image.path, volume.number])}`;
            item.description = describeVolume({ ...volume, name: "" });
            item.tooltip = tooltip(describeVolume(volume), ...volume.problems);
            item.iconPath = new vscode.ThemeIcon(volume.problems.length !== 0 ? "warning" : "database");
            item.contextValue = `volume ${ImagesTree.words(node.image, volume)}`;
            return item;
        }
        const { file, on } = node;
        const item = new vscode.TreeItem(file.name, file.directory ? Collapsed : None);
        item.id = `file/${JSON.stringify(Object.values(node.address))}`;
        item.description = describeFile(file);
        item.tooltip = tooltip(file.path, ...fileDetails(file));
        item.iconPath = new vscode.ThemeIcon(file.problem !== undefined ? "warning" : file.directory ? "folder" : "file");
        item.contextValue = [
            file.directory ? "directory" : "file", "files", on.editable ? "editable" : undefined, on.editable && file.directory ? "takes" : undefined,
            on.makesDirectories && file.directory ? "makes" : undefined, on.mapped && !file.directory ? "mapped" : undefined, on.tape ? "tape" : undefined, !on.editable ? undefined : file.locked ? "locked" : "unlocked"
        ].filter(word => word !== undefined).join(" ");
        if (!file.directory) item.command = { command: "retrocore.images.openFile", title: "Open", arguments: [node] };
        return item;
    }
}

/** The files in the images as documents. Saving one changes its image, which is then saved by itself. */
class MediaFileSystem implements vscode.FileSystemProvider, RawFiles {
    private readonly changes = new vscode.EventEmitter<vscode.FileChangeEvent[]>();
    readonly onDidChangeFile = this.changes.event;
    /** The language of each document that is a BASIC program's listing, by its address, as last read. */
    readonly languages = new Map<string, string>();
    // Each document's contents as last read, and since when they are those: a change to another file of the image is
    // none to this one, whose editor would else ask about it.
    private readonly times = new Map<string, { bytes: Buffer; since: number }>();

    /**
     * @param changed Is told what a document's save did.
     * @param state Keeps what each document's editor started from, for one with changes that VS Code brings back.
     */
    constructor(private readonly changed: (result: ChangeResult) => void, private readonly state: vscode.Memento) {}

    // The length and hash of a document's contents as its editor last read or wrote them.
    private started(uri: vscode.Uri): string | undefined {
        return this.state.get<Record<string, string>>(startedKey)?.[uri.toString()];
    }

    async start(uri: vscode.Uri, bytes: Buffer): Promise<void> {
        const hash = hashOf(bytes);
        if (this.started(uri) === hash) return;
        // Those of documents that are no longer open are dropped.
        const open = new Set([...vscode.workspace.textDocuments.map(document => document.uri), ...tabsOf().map(([, tab]) => tab)].map(each => each.toString()));
        const kept = Object.entries(this.state.get<Record<string, string>>(startedKey) ?? {}).filter(([document]) => open.has(document));
        await this.state.update(startedKey, { ...Object.fromEntries(kept), [uri.toString()]: hash });
    }

    watch(): vscode.Disposable {
        // changedImage tells of every open document, watched or not: VS Code watches only those in sight.
        return new vscode.Disposable(() => undefined);
    }

    /** Has the open documents of an image's files read again, or of every image's. */
    changedImage(image?: string): void {
        // The bytes' editor's document is no text document, and is found by its tab.
        const open = [...vscode.workspace.textDocuments.map(document => document.uri), ...tabsOf(image).map(([, uri]) => uri)];
        const uris = [...new Map(open.filter(uri => isOf(uri, image)).map(uri => [uri.toString(), uri])).values()];
        if (uris.length !== 0) this.changes.fire(uris.map(uri => ({ type: vscode.FileChangeType.Changed, uri })));
    }

    private static named(uri: vscode.Uri): Record<string, unknown> {
        const named = fromQuery(uri.query);
        if (named === undefined) throw vscode.FileSystemError.FileNotFound(uri);
        const { address, show } = named;
        return { path: address.image, volume: address.volume, directory: address.directory, file: address.file, show };
    }

    private async view(uri: vscode.Uri): Promise<RawFile & { since: number }> {
        const named = MediaFileSystem.named(uri);
        let view: { text?: string; data?: string; dialect?: string; editable: boolean; address?: number; bigEndian?: boolean };
        try {
            view = await request("retrocore/media/view", named);
        } catch (error) {
            throw vscode.FileSystemError.Unavailable(message(error));
        }
        const key = uri.toString();
        const language = view.dialect === undefined ? undefined : basicLanguageOf(view.dialect);
        if (language === undefined) this.languages.delete(key);
        else this.languages.set(key, language);
        const bytes = view.data !== undefined ? Buffer.from(view.data, "base64") : Buffer.from(view.text ?? "", "utf8");
        const before = this.times.get(key);
        const since = before === undefined ? Date.now() : before.bytes.equals(bytes) ? before.since : Math.max(Date.now(), before.since + 1);
        this.times.set(key, { bytes, since });
        return { bytes, since, editable: view.editable, address: view.address ?? 0, bigEndian: view.bigEndian ?? false };
    }

    raw(uri: vscode.Uri): Promise<RawFile> {
        return this.view(uri);
    }

    ask<T>(method: string, uri: vscode.Uri, parameters: Record<string, unknown>): Promise<T> {
        return request<T>(method, { ...MediaFileSystem.named(uri), ...parameters });
    }

    async stat(uri: vscode.Uri): Promise<vscode.FileStat> {
        const { bytes, since, editable } = await this.view(uri);
        return { type: vscode.FileType.File, ctime: 0, mtime: since, size: bytes.length, permissions: editable ? undefined : vscode.FilePermission.Readonly };
    }

    async readFile(uri: vscode.Uri): Promise<Uint8Array> {
        const { bytes } = await this.view(uri);
        await this.start(uri, bytes);
        return bytes;
    }

    async writeFile(uri: vscode.Uri, content: Uint8Array): Promise<void> {
        const named = MediaFileSystem.named(uri);
        const show = fromQuery(uri.query)?.show;
        const bytes = Buffer.from(content);
        const started = this.started(uri);
        const { bytes: now } = await this.view(uri);
        // For a text document VS Code itself asks when the contents have another length now, so this asks when they have the
        // same, and always for the bytes' editor, for which VS Code does not.
        if (started !== undefined && started !== hashOf(now) && (isBytes(show) || started.startsWith(`${now.length}:`))) {
            const answer = await vscode.window.showWarningMessage(
                plain(`${path.posix.basename(uri.path)} changed in its image since it was opened here. Replace it with yours?`), { modal: true }, "Replace");
            if (answer !== "Replace") throw vscode.FileSystemError.Unavailable("The file changed in its image, and is left as it is.");
        }
        let result: ChangeResult;
        try {
            result = await request("retrocore/media/write", { ...named, ...isBytes(show) ? { data: bytes.toString("base64") } : { text: bytes.toString("utf8") } });
        } catch (error) {
            throw vscode.FileSystemError.Unavailable(message(error));
        }
        try {
            await this.start(uri, (await this.view(uri)).bytes);
        } finally {
            // Whether or not what was written still reads.
            this.changed(result);
        }
    }

    readDirectory(uri: vscode.Uri): [string, vscode.FileType][] {
        throw vscode.FileSystemError.FileNotADirectory(uri);
    }

    createDirectory(uri: vscode.Uri): void {
        throw vscode.FileSystemError.NoPermissions(uri);
    }

    delete(uri: vscode.Uri): void {
        throw vscode.FileSystemError.NoPermissions(uri);
    }

    rename(uri: vscode.Uri): void {
        throw vscode.FileSystemError.NoPermissions(uri);
    }
}

/** What tells contents from others: their length and hash. */
function hashOf(bytes: Buffer): string {
    return `${bytes.length}:${createHash("sha256").update(bytes).digest("hex")}`;
}

/** Whether a document is of a file in an image, or in any when none is given. */
function isOf(uri: vscode.Uri, image?: string): boolean {
    const from = uri.scheme === mediaScheme ? fromQuery(uri.query)?.address.image : undefined;
    return from !== undefined && (image === undefined || samePath(from, image));
}

/** The tabs of an image's files, or of every image's, with their documents. */
function tabsOf(image?: string): [vscode.Tab, vscode.Uri][] {
    return vscode.window.tabGroups.all.flatMap(group => group.tabs).flatMap((tab): [vscode.Tab, vscode.Uri][] =>
        (tab.input instanceof vscode.TabInputText || tab.input instanceof vscode.TabInputCustom) && isOf(tab.input.uri, image) ? [[tab, tab.input.uri]] : []);
}

/** Refuses a change that can give an image's volumes other numbers while an editor of something on it has changes. */
function checkEditors(image: string): void {
    const open = vscode.window.tabGroups.all.flatMap(group => group.tabs).find(({ input, isDirty }) => {
        const uris = input instanceof vscode.TabInputText || input instanceof vscode.TabInputCustom ? [input.uri]
            : input instanceof vscode.TabInputTextDiff ? [input.original, input.modified] : [];
        return isDirty && uris.some(uri => isOf(uri, image));
    });
    if (open !== undefined) throw new Error(`Save or close ${open.label} first: this can give ${path.basename(image)}'s volumes other numbers.`);
}

const treeMime = "application/vnd.code.tree.retrocore.images";

/** Rows dragged onto a volume or directory are copied there, as are local files; images dropped elsewhere open. */
class ImagesDrop implements vscode.TreeDragAndDropController<Node> {
    readonly dragMimeTypes = [treeMime];
    readonly dropMimeTypes = [treeMime, "text/uri-list"];

    constructor(
        private readonly add: (to: Node, nodes: Node[], files: string[]) => Promise<unknown>,
        private readonly open: (files: string[]) => Promise<unknown>) {}

    handleDrag(source: readonly Node[], data: vscode.DataTransfer): void {
        data.set(treeMime, new vscode.DataTransferItem(source));
    }

    async handleDrop(target: Node | undefined, data: vscode.DataTransfer): Promise<void> {
        const dragged = data.get(treeMime)?.value as unknown;
        if (Array.isArray(dragged)) {
            if (target !== undefined) await this.add(target, dragged as Node[], []);
            return;
        }
        const list = await data.get("text/uri-list")?.asString() ?? "";
        const files = list.split(/\r?\n/).filter(line => line.length !== 0 && !line.startsWith("#"))
            .map(line => vscode.Uri.parse(line)).filter(uri => uri.scheme === "file").map(uri => uri.fsPath);
        if (files.length === 0) return;
        if (target === undefined) await this.open(files);
        else await this.add(target, [], files);
    }
}

/** Where files go that are added on a row: its volume or directory, or the directory that a file is in. */
function placeOf(node: Node | undefined): { path: string; volume: number; directory: string } | undefined {
    if (node?.kind === "image" && node.image !== undefined && volumesOf(node.image).length === 1) return { path: node.image.path, volume: 1, directory: "" };
    if (node?.kind === "volume") return { path: node.image.path, volume: node.volume.number, directory: "" };
    if (node?.kind !== "file") return undefined;
    return { path: node.address.image, volume: node.address.volume, directory: node.file.directory ? node.file.path : node.address.directory };
}

/** Registers the Disk Images view, its actions, and the documents of the files in them. */
export function registerMediaView(context: vscode.ExtensionContext, icons: DrawnIcons): void {
    const paths = (): string[] => (context.workspaceState.get<unknown[]>(openKey) ?? []).filter(file => typeof file === "string");
    const tree = new ImagesTree(paths, icons);
    const files = new MediaFileSystem(result => changed(result), context.workspaceState);
    const drop = new ImagesDrop(
        (to, nodes, local) => attempt(() => add(to, nodes, local, false)),
        local => attempt(() => openImages(local)));
    const view = vscode.window.createTreeView("retrocore.images", { treeDataProvider: tree, showCollapseAll: true, canSelectMany: true, dragAndDropController: drop });
    context.subscriptions.push(view, onDidStartLanguageClient(() => {
        tree.redraw();
        files.changedImage();
    }));
    context.subscriptions.push(vscode.workspace.registerFileSystemProvider(mediaScheme, files, { isCaseSensitive: true }));
    registerMediaBytes(context, files);

    // A listing gets its dialect's colors, also in an editor that VS Code brings back.
    const color = async (document: vscode.TextDocument): Promise<void> => {
        const language = files.languages.get(document.uri.toString());
        if (document.uri.scheme === mediaScheme && language !== undefined && document.languageId !== language) {
            await vscode.languages.setTextDocumentLanguage(document, language);
        }
    };
    context.subscriptions.push(vscode.workspace.onDidOpenTextDocument(document => void color(document)));

    // An image that something else writes, such as a machine's Save, is read again.
    const watchers = new Map<string, vscode.Disposable>();
    context.subscriptions.push({ dispose: () => watchers.forEach(watcher => watcher.dispose()) });
    const watch = (): void => {
        const open = paths();
        for (const [file, watcher] of watchers) {
            if (open.includes(file)) continue;
            watcher.dispose();
            watchers.delete(file);
        }
        for (const file of open) {
            if (watchers.has(file)) continue;
            const name = path.basename(file).replace(/[[\]{}*?]/g, "[$&]");
            const watcher = vscode.workspace.createFileSystemWatcher(new vscode.RelativePattern(vscode.Uri.file(path.dirname(file)), name));
            const again = (): void => {
                tree.redraw();
                files.changedImage(file);
            };
            watchers.set(file, vscode.Disposable.from(watcher, watcher.onDidChange(again), watcher.onDidCreate(again), watcher.onDidDelete(again)));
        }
    };
    watch();

    const keep = async (open: string[]): Promise<void> => {
        await context.workspaceState.update(openKey, open);
        watch();
        tree.redraw();
    };

    const attempt = async (action: () => unknown): Promise<unknown> => {
        try {
            return await action();
        } catch (error) {
            void vscode.window.showErrorMessage(plain(`Retrocore: ${message(error)}`));
            return undefined;
        }
    };
    const register = (name: string, action: (...parameters: never[]) => unknown): void => {
        context.subscriptions.push(vscode.commands.registerCommand(`retrocore.images.${name}`, (...parameters: never[]) => attempt(() => action(...parameters))));
    };

    // Adds images to the view that are not in it.
    const list = async (images: string[]): Promise<void> => {
        const open = paths();
        const added = images.filter((file, index) =>
            !open.some(other => samePath(other, file)) && images.findIndex(other => samePath(other, file)) === index);
        await keep([...open, ...added]);
    };

    // Shows what a change did to the images. One that is not in the view is listed there, as only its row can save it: an
    // editor can be of an image that was closed, and files can have moved to one of another workspace.
    const changed = (result: ChangeResult): void => {
        if ((result.changed?.length ?? 0) !== 0) {
            tree.redraw();
            void attempt(() => list(result.changed ?? []));
            for (const image of result.changed ?? []) files.changedImage(image);
        }
        if (result.note !== undefined) void vscode.window.showWarningMessage(plain(`Retrocore: ${result.note}`));
    };

    const openImages = async (images: string[]): Promise<void> => {
        const open = paths();
        await list(onePerDisk([...open, ...images]).filter(file => !open.includes(file)));
        await vscode.commands.executeCommand("retrocore.images.focus");
    };

    // From the view's title or the Command Palette, which ask for the images; from the Explorer, with those selected; or
    // with their paths.
    register("open", async (first?: unknown, selected?: unknown) => {
        // The view's title gives the row that has the focus, which is no image to open.
        const given = (Array.isArray(selected) && selected.length !== 0 ? selected : [first])
            .filter((each): each is vscode.Uri | string => typeof each === "string" || each instanceof vscode.Uri);
        const uris = given.length !== 0 ? given : await vscode.window.showOpenDialog({
            title: "Open Disk Images", openLabel: "Open", canSelectMany: true, filters: { "Disk and tape images": [...imageExtensions, ...packedExtensions], "All files": ["*"] }
        });
        if (uris === undefined) return;
        await openImages(uris.map(uri => typeof uri === "string" ? uri : uri.fsPath));
    });

    register("refresh", () => {
        tree.redraw();
        files.changedImage();
    });

    // The rows an action is on: every one selected when the menu's is among them.
    const chosen = (node?: Node, selected?: Node[]): Node[] => {
        const all = selected ?? view.selection;
        return node === undefined ? [...view.selection] : all.includes(node) ? [...all] : [node];
    };

    const show = async (node: Node | undefined, selected: Node[] | undefined, how: Shown): Promise<void> => {
        const nodes = chosen(node, selected).filter((each): each is FileNode => each.kind === "file" && !each.file.directory);
        for (const each of nodes) {
            const uri = vscode.Uri.from({ scheme: mediaScheme, ...fileUri(each.address, each.file.name, how) });
            await vscode.window.showTextDocument(await vscode.workspace.openTextDocument(uri), { preview: nodes.length === 1 });
        }
    };
    register("openFile", (node?: Node, selected?: Node[]) => show(node, selected, "file"));
    register("openBytes", (node?: Node, selected?: Node[]) => show(node, selected, "bytes"));
    register("openCode", (node?: Node, selected?: Node[]) => show(node, selected, "code"));

    const copy = async (node: Node | undefined, selected: Node[] | undefined, readable: boolean, into?: string): Promise<CopyResult | undefined> => {
        const sources = copies(chosen(node, selected));
        if (sources.length === 0) return undefined;
        const folder = into ?? (await vscode.window.showOpenDialog({
            title: readable ? "Copy as Text to" : "Copy to", openLabel: "Copy Here", canSelectFiles: false, canSelectFolders: true,
            defaultUri: vscode.workspace.workspaceFolders?.[0]?.uri ?? vscode.Uri.file(os.homedir())
        }))?.[0]?.fsPath;
        if (folder === undefined) return undefined;
        // Names taken there are asked about once, for all of the copy.
        const send = (taken?: string): Promise<CopyResult> => request("retrocore/media/copy", { sources, folder, readable, taken });
        let result = await send();
        if (result.taken !== undefined) {
            const answer = await askTaken(result.taken);
            if (answer === undefined) return undefined;
            result = await send(answer);
        }
        if (result.copies?.length === 0 && result.skipped === 0 && result.problems?.length === 0) return result;
        const { text, failed } = copiedMessage(result, folder);
        if (failed) void vscode.window.showWarningMessage(plain(`Retrocore: ${text}`));
        else void vscode.window.showInformationMessage(plain(`Retrocore: ${text}`));
        return result;
    };
    register("copyTo", (node?: Node, selected?: Node[], folder?: string) => copy(node, selected, false, folder));
    register("copyText", (node?: Node, selected?: Node[], folder?: string) => copy(node, selected, true, folder));

    const imagesOf = (node?: Node, selected?: Node[]): ImageNode[] =>
        chosen(node, selected).filter((each): each is ImageNode => each.kind === "image");

    /**
     * Saves an image, with those whose changes go together with its, asking first about each file that is another than was
     * read. Tells whether they are saved.
     */
    const save = async (image: string): Promise<boolean> => {
        const replace: Record<string, string> = {};
        for (;;) {
            const result = await request<ChangeResult>("retrocore/media/save", { path: image, replace });
            if (result.conflict === undefined) {
                changed(result);
                if (result.failed !== undefined) throw new Error(result.failed);
                return true;
            }
            const { path: file, hash } = result.conflict;
            const [name, gone] = [path.basename(file), hash.length === 0];
            const answer = gone ? "Save" : "Replace";
            const question = gone ? `${name} is no longer there. Save it again?` : `${name} changed on disk since it was read here. Replace it with yours?`;
            if (await vscode.window.showWarningMessage(plain(question), { modal: true }, answer) !== answer) return false;
            replace[file] = hash;
        }
    };
    register("save", async (node?: Node, selected?: Node[]) => {
        for (const each of imagesOf(node, selected)) await save(each.path);
    });
    const step = async (node: Node | undefined, undo: boolean): Promise<void> => {
        const place = imageOf(node ?? view.selection[0]);
        if (place === undefined) return;
        // The change can be one to a hard disk's partitions.
        if ((await request<MediaImage>("retrocore/media/open", { path: place })).partitions) checkEditors(place);
        changed(await request("retrocore/media/step", { path: place, undo }));
    };
    register("undo", (node?: Node) => step(node, true));
    register("redo", (node?: Node) => step(node, false));

    /** What to say of the images that an image's changes were made together with. */
    const others = (image: MediaImage | undefined): string => {
        const names = (image?.together ?? []).map(file => path.basename(file));
        return names.length === 0 ? "" : plain(` Files moved between it and ${names.join(", ")}: changes not saved there go with these, and those saved there stay.`);
    };

    // Asks about each image with changes that are not saved, unless an answer is given, as the tests do.
    register("close", async (node?: Node, selected?: Node[], given?: string) => {
        for (const each of imagesOf(node, selected)) {
            // Its editors first, which ask about their own changes: with the image gone they would have nowhere to go.
            const tabs = tabsOf(each.path).map(([tab]) => tab);
            if (tabs.length !== 0 && !await vscode.window.tabGroups.close(tabs)) return;
            const now = await request<MediaImage>("retrocore/media/open", { path: each.path }).catch(() => undefined);
            if (now?.changed === true) {
                const answer = given ?? await vscode.window.showWarningMessage(
                    plain(`Save the changes to ${now.name}?`), { modal: true, detail: `They are lost if you do not.${others(now)}` }, "Save", "Don't Save");
                if (answer === undefined || (answer === "Save" && !await save(each.path))) return;
            }
            const gone = await request<ChangeResult>("retrocore/media/close", { path: each.path });
            await keep(paths().filter(file => file !== each.path));
            changed({ ...gone, changed: gone.changed?.filter(file => !samePath(file, each.path)) });
        }
    });
    register("discard", async (node?: Node, selected?: Node[]) => {
        for (const each of imagesOf(node, selected)) {
            // One that files moved to or from can have gone with another.
            const now = await request<MediaImage>("retrocore/media/open", { path: each.path });
            if (now.changed !== true) continue;
            if (now.partitions) checkEditors(each.path);
            const answer = await vscode.window.showWarningMessage(
                plain(`Discard the changes to ${now.name}?`), { modal: true, detail: `They cannot be brought back.${others(now)}` }, "Discard");
            if (answer !== "Discard") return;
            changed(await request("retrocore/media/close", { path: each.path, discard: true }));
        }
    });

    /** Copies or moves rows, or local files, to where a row is, asking what is needed first. */
    const add = async (to: Node | undefined, nodes: Node[], local: string[], move: boolean): Promise<ChangeResult | undefined> => {
        const place = placeOf(to);
        const sources = copies(nodes);
        if (place === undefined || sources.length + local.length === 0) return undefined;
        const send = (answers: { taken?: string; convert?: boolean }): Promise<ChangeResult> =>
            request("retrocore/media/add", { ...place, files: local, sources, move, ...answers });
        let result = await send({});
        let convert: boolean | undefined;
        if (result.converts !== undefined) {
            convert = await askConvert(result.converts);
            if (convert === undefined) return undefined;
            result = await send({ convert });
        }
        if (result.taken !== undefined) {
            const taken = await askTaken(result.taken);
            if (taken === undefined) return undefined;
            result = await send({ taken, convert: convert ?? false });
        }
        changed(result);
        const { text, failed } = addedMessage(result, path.basename(place.path), move);
        if (failed) void vscode.window.showWarningMessage(plain(`Retrocore: ${text}`));
        else vscode.window.setStatusBarMessage(text, 10000);
        return result;
    };
    register("add", async (node?: Node, _selected?: Node[], given?: string[]) => {
        const local = given ?? (await vscode.window.showOpenDialog({ title: "Add Files", openLabel: "Add", canSelectMany: true }))?.map(uri => uri.fsPath);
        return local === undefined ? undefined : add(node ?? view.selection[0], [], local, false);
    });

    // The rows that were cut or copied, for Paste.
    let clipboard: { nodes: Node[]; move: boolean } | undefined;
    const clip = async (nodes: Node[], move: boolean): Promise<void> => {
        clipboard = { nodes: nodes.filter(node => node.kind === "file" || !move), move };
        await vscode.commands.executeCommand("setContext", "retrocore.images.canPaste", clipboard.nodes.length !== 0);
    };
    register("cut", (node?: Node, selected?: Node[]) => clip(chosen(node, selected), true));
    register("copy", (node?: Node, selected?: Node[]) => clip(chosen(node, selected), false));
    register("paste", async (node?: Node) => {
        if (clipboard === undefined) return undefined;
        const result = await add(node ?? view.selection[0], clipboard.nodes, [], clipboard.move);
        // What was moved is no longer where it was cut.
        if (clipboard.move && (result?.changed?.length ?? 0) !== 0) await clip([], false);
        return result;
    });

    // Files of one volume are changed at once; those of several, a volume at a time.
    const change = async (nodes: Node[], action: string): Promise<void> => {
        for (const { path: image, volume, files: named } of copies(nodes.filter(node => node.kind === "file"))) {
            changed(await request("retrocore/media/change", { path: image, volume, action, files: named }));
        }
    };
    register("delete", (node?: Node, selected?: Node[]) => change(chosen(node, selected), "delete"));
    register("lock", (node?: Node, selected?: Node[]) => change(chosen(node, selected), "lock"));
    register("unlock", (node?: Node, selected?: Node[]) => change(chosen(node, selected), "unlock"));
    register("rename", async (node?: Node, _selected?: Node[], given?: string) => {
        const [on] = chosen(node, []);
        if (on?.kind !== "file") return;
        const name = given ?? await vscode.window.showInputBox({ title: `Rename ${on.file.name}`, value: on.file.name });
        if (name === undefined || name.length === 0 || name === on.file.name) return;
        const { image, volume, directory, file } = on.address;
        changed(await request("retrocore/media/change", { path: image, volume, action: "rename", files: [{ directory, file }], name }));
    });
    register("newDirectory", async (node?: Node, _selected?: Node[], given?: string) => {
        const place = placeOf(node ?? view.selection[0]);
        if (place === undefined) return;
        const name = given ?? await vscode.window.showInputBox({ title: "New Directory", prompt: "The directory's name" });
        if (name !== undefined && name.length !== 0) changed(await request("retrocore/media/change", { ...place, action: "makeDirectory", name }));
    });
    register("newImage", async () => {
        const title = "New Disk Image";
        const { kinds } = await request<{ kinds: ImageKind[] }>("retrocore/media/kinds", {});
        const kind = (await vscode.window.showQuickPick(
            kinds.map(each => ({ label: each.system, description: each.extensions.join(" "), made: each })), { title, placeHolder: "The kind of disk or tape" }))?.made;
        if (kind === undefined) return;
        const sizes = kind.kilobytes;
        let kilobytes: number | undefined;
        if (sizes !== undefined) {
            const size = await vscode.window.showInputBox({
                title, prompt: `What the disk holds, ${sizes.least} to ${sizes.most} K.`, value: `${sizes.usual}`,
                validateInput: text => kilobytesOf(text, sizes) === undefined ? `Enter a whole number from ${sizes.least} to ${sizes.most}.` : undefined
            });
            if (size === undefined) return;
            kilobytes = kilobytesOf(size, sizes);
        }
        const partitions = !kind.partitions ? undefined : await vscode.window.showInputBox({
            title, prompt: "The partitions' sizes with commas between them, such as 10M,5M,rest, or nothing for the usual ones",
            validateInput: text => areSizes(text) ? undefined : "Enter sizes in K, or in MB with an M after each, such as 10M,5M,rest."
        });
        if (kind.partitions && partitions === undefined) return;
        const name = kind.longestName === 0 ? "" : await vscode.window.showInputBox({
            title, prompt: `The volume's name, up to ${kind.longestName} characters, or nothing for the usual one`
        });
        if (name === undefined) return;
        let system: string | undefined;
        if (kind.boots) {
            const copy = "Copy the System From...";
            const starts = await vscode.window.showQuickPick([
                { label: "No System", detail: "The disk only holds files." },
                { label: copy, detail: "The disk starts its machine, with the system of a disk that does." }
            ], { title, placeHolder: "Whether the disk starts its machine" });
            if (starts === undefined) return;
            if (starts.label === copy) {
                system = (await vscode.window.showOpenDialog({ title: `Copy the System From a Disk of ${kind.system}`, openLabel: "Copy" }))?.[0]?.fsPath;
                if (system === undefined) return;
            }
        }
        const folder = vscode.workspace.workspaceFolders?.[0]?.uri ?? vscode.Uri.file(os.homedir());
        // A ProDOS disk larger than a floppy is of blocks, as only some sizes are a WOZ's.
        const usual = kind.id === "prodos" && kilobytes !== sizes?.usual ? ".po" : kind.extensions[0];
        const file = await vscode.window.showSaveDialog({
            title, defaultUri: vscode.Uri.joinPath(folder, `blank${usual}`),
            filters: { [kind.system]: kind.extensions.map(extension => extension.replace(/^\./, "")) }
        });
        if (file === undefined) return;
        await request("retrocore/media/create", { path: file.fsPath, kind: kind.id, name, kilobytes, partitions: partitions?.trim(), system });
        await openImages([file.fsPath]);
    });

    // The file's own bytes in the memory editor's page, which are saved as any document's.
    register("editBytes", async (node?: Node, selected?: Node[]) => {
        for (const each of chosen(node, selected)) {
            if (each.kind !== "file" || each.file.directory) continue;
            await vscode.commands.executeCommand("vscode.openWith", vscode.Uri.from({ scheme: mediaScheme, ...fileUri(each.address, each.file.name, "raw") }), mediaBytesViewType);
        }
    });

    registerMediaTools(context, { request, register, chosen, paths, changed, checkEditors, openImages, onDidChange: tree.onDidChangeTreeData, scheme: mediaScheme });

    // The rows under one, or the images', for the tests.
    register("rows", async (node?: Node) => (await tree.getChildren(node)).map(each => {
        const item = tree.getTreeItem(each);
        return { node: each, label: item.label, description: item.description, contextValue: item.contextValue };
    }));
}

/** The path of the image that a row is of. */
function imageOf(node: Node | undefined): string | undefined {
    return node?.kind === "image" ? node.path : node?.kind === "volume" ? node.image.path : node?.kind === "file" ? node.address.image : undefined;
}

/** The copies that rows ask for, one for each volume they are in: all of it, or some of its files. */
function copies(nodes: Node[]): { path: string; volume: number; files?: { directory: string; file: string }[] }[] {
    const all: { path: string; volume: number }[] = nodes.flatMap(node =>
        node.kind === "image" && node.image !== undefined && volumesOf(node.image).length === 1 ? [{ path: node.image.path, volume: 1 }]
            : node.kind === "volume" ? [{ path: node.image.path, volume: node.volume.number }] : []);
    const some = new Map<string, { path: string; volume: number; files: { directory: string; file: string }[] }>();
    const chosen = nodes.filter((node): node is FileNode => node.kind === "file");
    for (const { address } of chosen) {
        const { image, volume, directory, file } = address;
        // A file is copied with its volume, or with a directory chosen above it.
        if (all.some(whole => whole.path === image && whole.volume === volume)) continue;
        if (chosen.some(other => other.file.directory && other.address.image === image && other.address.volume === volume
            && (directory === other.file.path || directory.startsWith(`${other.file.path}/`)))) continue;
        const key = JSON.stringify([image, volume]);
        const request = some.get(key) ?? { path: image, volume, files: [] };
        request.files.push({ directory, file });
        some.set(key, request);
    }
    return [...all, ...some.values()];
}

/** Asks what to do about names that are taken, or gives nothing when the copy is called off. */
async function askTaken(taken: string[]): Promise<string | undefined> {
    const names = taken.slice(0, 5).map(file => path.basename(file)).join("\n");
    const more = taken.length > 5 ? `\nand ${taken.length - 5} more` : "";
    const answers: Record<string, string> = { "Replace": "replace", "Keep Both": "keepBoth", "Skip": "skip" };
    const answer = await vscode.window.showWarningMessage(
        taken.length === 1 ? plain(`${path.basename(taken[0])} is already there.`) : `${taken.length} files are already there.`,
        { modal: true, detail: taken.length === 1 ? undefined : plain(names + more) }, ...Object.keys(answers));
    return answer === undefined ? undefined : answers[answer];
}

/** Asks whether to convert files that a volume's system does not read as they are stored, or gives nothing to stop. */
async function askConvert(file: string): Promise<boolean | undefined> {
    const answer = await vscode.window.showInformationMessage(
        plain(`${path.basename(file)} is text or BASIC that this disk's system does not read as it is stored.`), {
            modal: true, detail: "Convert such files to its text? A program in a BASIC that it does not have becomes a listing."
        }, "Convert", "Copy as Stored");
    return answer === undefined ? undefined : answer === "Convert";
}
