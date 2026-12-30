// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The Libraries view: the libraries on this PC, their titles, and under a title its releases, the machines started from it
// and the cheat sheets, manuals and pictures that go with it. A release starts in a new machine that the language server
// makes (retrocore/libraries/start), an image goes into a drive of the machine shown, and Search Titles finds a title in
// any library. libraryTitles.ts has what is shown, without VS Code.

import * as path from "node:path";
import * as vscode from "vscode";
import { mediumIcon, type DrawnIcons } from "./devices";
import { languageClientStarts, languageRequest, onDidStartLanguageClient } from "./languageClient";
import {
    cheatSheetPage, describeLibrary, explainLibrary, fileName, findTitles,
    type Library, type ListedTitle, type Title, type TitleExtra, type TitleImage, type TitleRelease
} from "./libraryTitles";
import type { MachineEntry } from "./machineEntry";
import { plain } from "./mediaImages";

interface LibraryNode { kind: "library"; library: Library }
interface TitleNode { kind: "title"; title: ListedTitle }
interface ReleaseNode { kind: "release"; title: ListedTitle; release: TitleRelease }
interface MachineNode { kind: "machine"; title: ListedTitle; machine: Title["machines"][number] }
interface ExtraNode { kind: "extra"; title: ListedTitle; extra: TitleExtra; under: string }
interface ImageNode { kind: "image"; image: TitleImage; under: string; index: number }
interface LooseNode { kind: "loose"; library: string; images: TitleImage[] }
interface NoteNode { kind: "note"; under: string; text: string; warns?: boolean }
type Node = LibraryNode | TitleNode | ReleaseNode | MachineNode | ExtraNode | ImageNode | LooseNode | NoteNode;

const message = (error: unknown): string => error instanceof Error ? error.message : String(error);

/** Sends a request to the language server, once a start under way is over. */
async function request<T>(method: string, params: unknown): Promise<T> {
    await languageClientStarts();
    return languageRequest<T>(`retrocore/libraries/${method}`, params);
}

/** A tooltip of plain lines, as a library's words can come from anyone. */
function tooltip(...lines: (string | null | undefined)[]): vscode.MarkdownString {
    const text = new vscode.MarkdownString();
    lines.filter(line => line !== undefined && line !== null && line.length !== 0).forEach((line, index) => {
        if (index !== 0) text.appendMarkdown("\n\n");
        text.appendText(line as string);
    });
    return text;
}

/** A PDF, a picture or a text, as Retrocore Desktop shows what goes with a title. */
const extraIcon = (file: string): string => /\.pdf$/i.test(file) ? "file-pdf" : /\.(png|jpe?g|gif)$/i.test(file) ? "file-media" : "file-text";

class LibrariesTree implements vscode.TreeDataProvider<Node> {
    constructor(private readonly icons: DrawnIcons) { }

    private readonly changed = new vscode.EventEmitter<Node | undefined>();
    readonly onDidChangeTreeData = this.changed.event;

    /** Shows what could not be read, or nothing. */
    onProblems: (problems: string[]) => void = () => undefined;

    redraw(): void {
        this.changed.fire(undefined);
    }

    async getChildren(node?: Node): Promise<Node[]> {
        try {
            return node === undefined ? await this.libraries() : await LibrariesTree.under(node);
        } catch (error) {
            return [{ kind: "note", under: node === undefined ? "" : LibrariesTree.id(node), text: message(error) }];
        }
    }

    /** The libraries as last read. */
    private read: Library[] = [];

    private async libraries(): Promise<Node[]> {
        const { libraries, problems } = await request<{ libraries: Library[]; problems: string[] }>("list", {});
        this.onProblems(problems);
        this.read = libraries;
        return libraries.map(library => ({ kind: "library", library }));
    }

    private static async under(node: Node): Promise<Node[]> {
        const under = LibrariesTree.id(node);
        if (node.kind === "library") {
            const { titles, images, problems } = await request<{ titles: ListedTitle[]; images: TitleImage[]; problems: string[] }>("titles", { library: node.library.root });
            const rows: Node[] = [
                ...problems.map((text, index): Node => ({ kind: "note", under: `${under}/${index}`, text, warns: true })),
                ...titles.map((title): Node => ({ kind: "title", title }))
            ];
            if (images.length !== 0) rows.push({ kind: "loose", library: node.library.root, images });
            return rows.length === 0 ? [{ kind: "note", under, text: "No titles or images" }] : rows;
        }
        if (node.kind === "loose") return node.images.map((image, index) => ({ kind: "image", image, under, index }));
        if (node.kind === "title") {
            const title = await readTitle(node.title);
            return [
                ...title.releases.map((release): Node => ({ kind: "release", title: node.title, release })),
                ...title.extras.map((extra): Node => ({ kind: "extra", title: node.title, extra, under })),
                ...title.machines.map((machine): Node => ({ kind: "machine", title: node.title, machine }))
            ];
        }
        if (node.kind === "release") {
            return [
                ...node.release.images.map((image, index): Node => ({ kind: "image", image, under, index })),
                ...node.release.extras.map((extra): Node => ({ kind: "extra", title: node.title, extra, under }))
            ];
        }
        return [];
    }

    // Only a title is revealed, from Search Titles, and it is in its library.
    getParent(node: Node): Node | undefined {
        const library = node.kind === "title" ? this.read.find(each => each.root === node.title.library) : undefined;
        return library === undefined ? undefined : { kind: "library", library };
    }

    /** What tells a row from every other, also when the view is read again. */
    private static id(node: Node): string {
        switch (node.kind) {
            case "library": return `library/${node.library.root}`;
            case "title": return `title/${JSON.stringify([node.title.library, node.title.id])}`;
            case "release": return `release/${JSON.stringify([node.title.library, node.title.id, node.release.id])}`;
            case "machine": return `machine/${JSON.stringify([node.title.library, node.title.id, node.machine.path])}`;
            case "extra": return `extra/${node.under}/${node.extra.id}`;
            case "image": return `image/${node.under}/${node.index}/${node.image.path}`;
            case "loose": return `loose/${node.library}`;
            case "note": return `note/${node.under}`;
        }
    }

    getTreeItem(node: Node): vscode.TreeItem {
        const { Collapsed, None } = vscode.TreeItemCollapsibleState;
        const row = (label: string, icon: string | vscode.TreeItem["iconPath"], contextValue: string, description?: string, opens = false): vscode.TreeItem => {
            const item = new vscode.TreeItem(label, opens ? Collapsed : None);
            item.id = LibrariesTree.id(node);
            item.description = description;
            item.iconPath = typeof icon === "string" ? new vscode.ThemeIcon(icon) : icon;
            item.contextValue = contextValue;
            return item;
        };
        switch (node.kind) {
            case "library": {
                const { library } = node;
                const item = row(library.name, library.archive ? "archive" : "library", "library", describeLibrary(library), true);
                item.tooltip = tooltip(library.name, explainLibrary(library), library.zip ?? library.root);
                return item;
            }
            case "title": {
                const { title } = node;
                const item = row(title.name, title.releases === 0 ? "circle-slash" : "file-media", title.releases === 0 ? "title" : "title startable", title.by, true);
                item.tooltip = tooltip(title.name, title.by, title.platforms.join(", "));
                return item;
            }
            case "release": {
                const { release } = node;
                const starts = release.machine !== undefined;
                const item = row(release.name, starts ? "vm" : "warning",
                    `release${starts ? " startable" : ""}${release.starts.length > 1 ? " choosable" : ""}`,
                    starts ? `on ${release.machine}` : "can't start", true);
                item.tooltip = tooltip(release.name, starts ? `Starts on ${release.machine}` : release.problem);
                return item;
            }
            case "machine": {
                const item = row(`Continue ${node.machine.name}`, "debug-continue", "titleMachine");
                item.tooltip = tooltip(`Go back to ${node.machine.name}, with its own disks and saves.`, node.machine.path);
                item.command = { title: "Continue", command: "retrocore.libraries.continue", arguments: [node] };
                return item;
            }
            case "extra": {
                const item = row(node.extra.name, extraIcon(node.extra.path), "titleExtra");
                item.tooltip = tooltip(node.extra.path);
                item.command = { title: "Open", command: "retrocore.libraries.openExtra", arguments: [node] };
                return item;
            }
            case "image": {
                const { image } = node;
                const missing = typeof image.file !== "string";
                const place = image.place ?? undefined;
                const item = row(place ?? fileName(image.path), missing ? new vscode.ThemeIcon("warning") : mediumIcon(image.medium, this.icons), missing ? "libraryImage missing" : "libraryImage",
                    missing ? "missing" : place === undefined ? undefined : fileName(image.path));
                item.tooltip = tooltip(image.path, missing ? "The library says what it is, but does not have it, or has a link in its place, which is not followed." : undefined);
                return item;
            }
            case "loose":
                return row(`In no title (${node.images.length})`, this.icons("untitled-idle"), "looseImages", undefined, true);
            case "note": {
                const item = row("", node.warns === true ? "warning" : undefined, "note", node.text);
                item.tooltip = tooltip(node.text);
                return item;
            }
        }
    }
}

const readTitle = (title: ListedTitle): Promise<Title> => request<Title>("title", { library: title.library, title: title.id });

/** A title's pick in Search Titles. */
interface TitlePick extends vscode.QuickPickItem { title: ListedTitle }

/** Registers the Libraries view and its actions. */
export function registerLibraryView(context: vscode.ExtensionContext, icons: DrawnIcons): void {
    const tree = new LibrariesTree(icons);
    const view = vscode.window.createTreeView("retrocore.libraries", { treeDataProvider: tree, showCollapseAll: true });
    tree.onProblems = problems => { view.message = problems.length === 0 ? undefined : plain(problems.join("\n")); };
    context.subscriptions.push(
        view,
        onDidStartLanguageClient(() => tree.redraw()),
        // A library or a title can have been added by Retrocore Desktop, the command or an agent meanwhile.
        view.onDidChangeVisibility(event => { if (event.visible) tree.redraw(); }));

    const register = (name: string, action: (...parameters: never[]) => unknown): void => {
        context.subscriptions.push(vscode.commands.registerCommand(`retrocore.libraries.${name}`, async (...parameters: never[]) => {
            try {
                return await action(...parameters);
            } catch (error) {
                void vscode.window.showErrorMessage(plain(`Retrocore: ${message(error)}`));
                return undefined;
            }
        }));
    };

    register("refresh", () => tree.redraw());

    // Starts a release in a new machine, with one of its starts by name, or its first.
    const start = async (title: ListedTitle, release: TitleRelease, name?: string): Promise<boolean> => {
        const machine = await request<MachineEntry>("start", { library: title.library, title: title.id, release: release.id, ...name === undefined ? {} : { start: name } });
        void vscode.commands.executeCommand("retrocore.machines.refresh");
        tree.redraw();
        return await vscode.commands.executeCommand<boolean>("retrocore.machines.start", machine.path);
    };
    // The release a title starts with: its only one that can start, or the one chosen.
    const chosenRelease = async (title: ListedTitle): Promise<TitleRelease | undefined> => {
        const { releases } = await readTitle(title);
        const startable = releases.filter(release => release.machine !== undefined);
        if (startable.length === 0) throw new Error(`${title.name} can't start. ${releases[0]?.problem ?? "It has no releases."}`);
        if (startable.length === 1) return startable[0];
        return (await vscode.window.showQuickPick(
            startable.map(release => ({ label: release.name, description: `on ${release.machine}`, release })),
            { title: `Start ${title.name}`, placeHolder: "Select a release" }))?.release;
    };
    register("start", async (node?: Node) => {
        if (node?.kind === "release") return await start(node.title, node.release);
        if (node?.kind !== "title") return false;
        const release = await chosenRelease(node.title);
        return release !== undefined && await start(node.title, release);
    });
    register("startWith", async (node?: Node) => {
        if (node?.kind !== "release") return false;
        const name = await vscode.window.showQuickPick(node.release.starts, { title: `Start ${node.title.name}`, placeHolder: "Select how it starts" });
        return name !== undefined && await start(node.title, node.release, name);
    });
    register("continue", async (node?: Node) =>
        node?.kind === "machine" && await vscode.commands.executeCommand<boolean>("retrocore.machines.start", node.machine.path));

    register("insert", async (node?: Node) =>
        node?.kind === "image" && typeof node.image.file === "string"
            && await vscode.commands.executeCommand<boolean>("retrocore.device.insertImage", node.image.file));
    register("openImage", async (node?: Node) => {
        if (node?.kind === "image" && typeof node.image.file === "string") await vscode.commands.executeCommand("retrocore.images.open", node.image.file);
    });
    register("reveal", async (node?: Node) => {
        const file = node?.kind === "library" ? node.library.zip ?? node.library.root : node?.kind === "image" ? node.image.file : undefined;
        if (typeof file === "string") await vscode.commands.executeCommand("revealFileInOS", vscode.Uri.file(file));
    });

    // The cheat sheets shown, by their files, so that each has one page.
    const sheets = new Map<string, vscode.WebviewPanel>();
    register("openExtra", async (node?: Node) => {
        if (node?.kind !== "extra") return undefined;
        const { file, name, type } = await request<{ file: string; name: string; type: string }>("extra",
            { library: node.title.library, title: node.title.id, extra: node.extra.id });
        const uri = vscode.Uri.file(file);
        if (type === "pdf") {
            await vscode.env.openExternal(uri);
        } else if (type === "picture") {
            await vscode.commands.executeCommand("vscode.open", uri, { preview: true });
        } else {
            const text = new TextDecoder().decode(await vscode.workspace.fs.readFile(uri));
            const page = cheatSheetPage(await vscode.commands.executeCommand<string>("markdown.api.render", text));
            let panel = sheets.get(file);
            if (panel === undefined) {
                // Beside what is there, such as the machine's screen, which keeps the keyboard.
                panel = vscode.window.createWebviewPanel("retrocore.cheatSheet", `${node.title.name}: ${name}`,
                    { viewColumn: vscode.ViewColumn.Beside, preserveFocus: true }, { enableScripts: false, enableForms: false, localResourceRoots: [] });
                panel.onDidDispose(() => sheets.delete(file));
                sheets.set(file, panel);
            } else {
                panel.reveal(undefined, true);
            }
            panel.webview.html = page;
        }
        return { file, type };
    });

    register("search", async () => {
        const pick = vscode.window.createQuickPick<TitlePick>();
        const chosen = new Promise<ListedTitle | undefined>(resolve => {
            pick.onDidAccept(() => {
                // Enter with nothing found, or before the titles are read, leaves what was typed.
                if (pick.selectedItems.length === 0) return;
                resolve(pick.selectedItems[0].title);
                pick.hide();
            });
            pick.onDidHide(() => { resolve(undefined); pick.dispose(); });
        });
        pick.title = "Search Titles";
        pick.placeholder = "Name, publisher, platform, kind, tag or image";
        pick.busy = true;
        pick.show();
        let titles: ListedTitle[] = [];
        // VS Code matches what a pick shows, so the words that the library says besides are matched here.
        const show = (): void => {
            pick.items = findTitles(titles, pick.value).map(title => ({
                label: title.name, description: [title.by, title.platforms.join(", ")].filter(part => part.length !== 0).join(" · "), detail: title.libraryName, alwaysShow: true, title
            }));
        };
        pick.onDidChangeValue(show);
        try {
            const read = await request<{ titles: ListedTitle[]; problems: string[] }>("titles", {});
            titles = read.titles;
            if (read.problems.length !== 0) void vscode.window.showWarningMessage(plain(`Retrocore: ${read.problems.join(" ")}`));
        } catch (error) {
            pick.hide();
            throw error;
        }
        show();
        pick.busy = false;
        const title = await chosen;
        if (title === undefined) return;
        // The view may not have been seen yet, and the title's library is found among those read.
        await tree.getChildren();
        await view.reveal({ kind: "title", title }, { select: true, focus: true, expand: true });
    });

    // Lists a folder or a pack as a library; the tests give it and what a new one is to be.
    register("add", async (given?: unknown, archive?: boolean) => {
        const picked = typeof given === "string" ? given : await askWhat();
        if (picked === undefined) return undefined;
        let added = await request<{ ask?: boolean; name?: string; root?: string }>("add", { path: picked, ...archive === undefined ? {} : { archive } });
        if (added.ask === true) {
            const kind = await vscode.window.showQuickPick([
                { label: "Archive", detail: "Machines never change its images. What they save goes into copies of their own.", archive: true },
                { label: "Shared", detail: "Machines save to its images.", archive: false }
            ], { title: `Add ${path.basename(picked)}`, placeHolder: "Select what kind of library the folder becomes" });
            if (kind === undefined) return undefined;
            added = await request("add", { path: picked, archive: kind.archive });
        }
        tree.redraw();
        return added.root;
    });

    // The rows under one, or the libraries, for the tests.
    register("rows", async (node?: Node) => (await tree.getChildren(node)).map(each => {
        const item = tree.getTreeItem(each);
        return { node: each, label: item.label, description: item.description, contextValue: item.contextValue };
    }));
}

/** Asks for a folder or a pack; one dialog cannot take both everywhere. */
async function askWhat(): Promise<string | undefined> {
    const what = await vscode.window.showQuickPick([
        { label: "$(folder) Folder...", detail: "A folder of disk and tape images, or a library", folder: true },
        { label: "$(file-zip) Pack...", detail: "A library in a .zip file, used where it is", folder: false }
    ], { title: "Add Library" });
    if (what === undefined) return undefined;
    const uris = await vscode.window.showOpenDialog(what.folder
        ? { title: "Add Library", openLabel: "Add", canSelectFolders: true, canSelectFiles: false }
        : { title: "Add Library", openLabel: "Add", filters: { Packs: ["zip"] } });
    return uris?.[0]?.fsPath;
}
