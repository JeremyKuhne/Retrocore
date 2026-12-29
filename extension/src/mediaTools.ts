// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// What the Disk Images view does with a whole disk or tape, beyond its files: its map, its sectors, what is wrong with it
// and the repairs, deleted files, comparing, formatting and converting. The language server does the work (retrocore/media/*).

import * as os from "node:os";
import * as path from "node:path";
import * as vscode from "vscode";
import { mediaBytesViewType } from "./mediaBytes";
import {
    changeOfFormat, describeDeleted, fileUri, plain, reportTitle, volumesOf,
    type ChangeResult, type DeletedFile, type ImageFormat, type ImageKind, type MediaFault, type ReportQuery
} from "./mediaImages";
import { registerMediaPartitions } from "./mediaPartitions";
import type { MediaNode } from "./mediaView";

const reportScheme = "retrocore-image-report";

/** What the tools need of the view they are part of. */
export interface MediaToolsHost {
    request<T>(method: string, params: unknown): Promise<T>;
    /** Registers an action, whose failure is shown. */
    register(name: string, action: (...parameters: never[]) => unknown): void;
    /** The rows an action is on. */
    chosen(node?: MediaNode, selected?: MediaNode[]): MediaNode[];
    /** Every open image's path. */
    paths(): string[];
    /** Shows what a change did. */
    changed(result: ChangeResult): void;
    /** Refuses a change that can give an image's volumes other numbers while an editor of something on it has changes. */
    checkEditors(image: string): void;
    openImages(images: string[]): Promise<void>;
    /** Tells that images may have changed. */
    readonly onDidChange: vscode.Event<unknown>;
    /** The scheme of the documents of what is in the images. */
    readonly scheme: string;
}

/** An image and the number of a volume in it, which the first is when none is chosen. */
interface Place {
    path: string;
    volume: number;
}

/** The volume that a row is of. */
function volumeOf(node: MediaNode | undefined): Place | undefined {
    if (node?.kind === "image" && node.image !== undefined) return { path: node.path, volume: 1 };
    if (node?.kind === "volume") return { path: node.image.path, volume: node.volume.number };
    return node?.kind === "file" ? { path: node.address.image, volume: node.address.volume } : undefined;
}

/** Texts about disks as documents that are only read, which follow their images' changes. */
class Reports implements vscode.TextDocumentContentProvider {
    private readonly changes = new vscode.EventEmitter<vscode.Uri>();
    readonly onDidChange = this.changes.event;

    constructor(private readonly host: MediaToolsHost) {}

    async provideTextDocumentContent(uri: vscode.Uri): Promise<string> {
        try {
            return (await this.host.request<{ text: string }>("retrocore/media/report", JSON.parse(uri.query))).text;
        } catch (error) {
            return `${error instanceof Error ? error.message : String(error)}\n`;
        }
    }

    again(): void {
        for (const { uri } of vscode.workspace.textDocuments) {
            if (uri.scheme === reportScheme) this.changes.fire(uri);
        }
    }

    async show(query: ReportQuery): Promise<void> {
        const uri = vscode.Uri.from({ scheme: reportScheme, path: `/${reportTitle(query)}`, query: JSON.stringify(query) });
        await vscode.window.showTextDocument(await vscode.workspace.openTextDocument(uri), { preview: true });
    }
}

/** Registers the view's actions on whole disks and tapes. */
export function registerMediaTools(context: vscode.ExtensionContext, host: MediaToolsHost): void {
    const { request, register, chosen, changed } = host;
    const reports = new Reports(host);
    context.subscriptions.push(
        vscode.workspace.registerTextDocumentContentProvider(reportScheme, reports),
        host.onDidChange(() => reports.again()));

    const folder = (): vscode.Uri => vscode.workspace.workspaceFolders?.[0]?.uri ?? vscode.Uri.file(os.homedir());
    const placed = (node?: MediaNode, selected?: MediaNode[]): Place | undefined => volumeOf(chosen(node, selected)[0]);

    // Of a file, its volume's map with the file's sectors marked. A tape's map has each file's part of it already.
    register("map", async (node?: MediaNode) => {
        const [on] = chosen(node, []);
        const place = volumeOf(on);
        if (place === undefined) return;
        const marked = on.kind === "file" && !on.file.directory && !on.on.tape;
        await reports.show({ report: "map", ...place, ...marked ? { file: on.address.file } : {} });
    });
    register("sectors", async (node?: MediaNode) => {
        const place = placed(node, []);
        if (place !== undefined) await reports.show({ report: "sectors", ...place });
    });

    // A sector's bytes in the memory editor's page, whose document writes it as a file's does.
    register("openSector", async (node?: MediaNode, _selected?: MediaNode[], given?: string) => {
        const place = placed(node, []);
        if (place === undefined) return;
        const address = (given ?? await vscode.window.showInputBox({
            title: `Open a Sector of ${path.basename(place.path)}`, placeHolder: "17/0",
            prompt: "Its track and number, its track, side and number, or a block's number. List Sectors shows them."
        }))?.trim();
        if (address === undefined || address.length === 0) return;
        // Asked first, as what is wrong with an address is told better here than in an editor that cannot open.
        // The format it is in goes with it, as an edit can leave a disk that would be taken for one of another.
        const { problem, format } = await request<{ problem?: string; format: string }>("retrocore/media/view", { ...place, file: address, show: "sector" });
        const uri = vscode.Uri.from({ scheme: host.scheme, ...fileUri({ image: place.path, volume: place.volume, directory: format, file: address }, address, "sector") });
        await vscode.commands.executeCommand("vscode.openWith", uri, mediaBytesViewType);
        if (problem !== undefined) void vscode.window.showWarningMessage(plain(`Retrocore: Sector ${address}: ${problem}`));
    });

    // Lists what is wrong, and mends what is chosen until nothing is, or nothing more is chosen; or makes one repair given.
    register("check", async (node?: MediaNode, _selected?: MediaNode[], given?: string) => {
        const place = placed(node, []);
        if (place === undefined) return;
        const name = path.basename(place.path);
        for (;;) {
            const { faults } = await request<{ faults: MediaFault[] }>("retrocore/media/faults", place);
            if (faults.length === 0) {
                void vscode.window.showInformationMessage(plain(`Nothing wrong was found on ${name}.`));
                return;
            }
            const repairable = faults.some(fault => fault.repair !== undefined);
            const chosenFault = given !== undefined ? faults.find(fault => fault.repair === given) : (await vscode.window.showQuickPick(
                faults.map(fault => ({ label: fault.text, detail: fault.repair === undefined ? undefined : `$(wrench) ${fault.repair}`, fault })), {
                    title: `${name}: ${faults.length === 1 ? "1 problem" : `${faults.length} problems`}`,
                    placeHolder: repairable ? "Choose one to repair it. The image's file is changed when you save it." : "None of these can be repaired here."
                }))?.fault;
            if (chosenFault === undefined) return;
            if (chosenFault.repair === undefined) continue;
            changed(await request("retrocore/media/tool", { ...place, action: "repair", fault: chosenFault.text, repair: chosenFault.repair }));
            if (given !== undefined) return;
        }
    });

    register("recover", async (node?: MediaNode, _selected?: MediaNode[], given?: string[]) => {
        const place = placed(node, []);
        if (place === undefined) return;
        const name = path.basename(place.path);
        const { files } = await request<{ files: DeletedFile[] }>("retrocore/media/deleted", place);
        if (files.length === 0) {
            void vscode.window.showInformationMessage(plain(`${name} has no deleted files that can be recovered.`));
            return;
        }
        const picked = given !== undefined ? files.filter(file => given.includes(file.path)) : (await vscode.window.showQuickPick(
            files.map(file => ({ label: file.path, description: describeDeleted(file), detail: file.doubt, file })),
            { title: `Recover Deleted Files on ${name}`, placeHolder: "The files to recover", canPickMany: true }))?.map(item => item.file) ?? [];
        if (picked.length !== 0) changed(await request("retrocore/media/tool", { ...place, action: "recover", files: picked.map(file => ({ place: file.place, file: file.path })) }));
    });

    // The two that are selected, or the one and another that is asked for.
    register("compare", async (node?: MediaNode, selected?: MediaNode[], given?: string) => {
        const [first, second] = chosen(node, selected).map(volumeOf).filter(place => place !== undefined);
        if (first === undefined) return;
        const other = second ?? (given === undefined ? await another(first) : { path: given, volume: 1 });
        if (other !== undefined) await reports.show({ report: "compare", ...first, other });
    });
    const another = async (first: Place): Promise<Place | undefined> => {
        const items: (vscode.QuickPickItem & { place?: Place })[] = [];
        for (const image of host.paths()) {
            const read = await request<Parameters<typeof volumesOf>[0]>("retrocore/media/open", { path: image }).catch(() => undefined);
            const volumes = read === undefined ? [] : volumesOf(read);
            for (const volume of volumes) {
                if (image === first.path && volume.number === first.volume) continue;
                items.push({
                    label: path.basename(image), description: `${volumes.length > 1 ? `volume ${volume.number}, ` : ""}${volume.fileSystem}`,
                    place: { path: image, volume: volume.number }
                });
            }
        }
        const title = `Compare ${path.basename(first.path)} with`;
        const browse: (typeof items)[number] = { label: "$(folder-opened) Another Image..." };
        const picked = items.length === 0 ? browse : await vscode.window.showQuickPick([...items, browse], { title });
        if (picked === undefined || picked.place !== undefined) return picked?.place;
        const file = (await vscode.window.showOpenDialog({ title, openLabel: "Compare" }))?.[0]?.fsPath;
        return file === undefined ? undefined : { path: file, volume: 1 };
    };

    register("format", async (node?: MediaNode, _selected?: MediaNode[], given?: { kind: string; name: string }) => {
        const place = placed(node, []);
        if (place === undefined) return;
        const name = path.basename(place.path);
        const title = `Format ${name}`;
        let choice = given;
        if (choice === undefined) {
            const { kinds } = await request<{ kinds: ImageKind[] }>("retrocore/media/formatKinds", { path: place.path });
            if (kinds.length === 0) throw new Error(`No kind of disk that Retrocore formats has the size and format of ${name}.`);
            const kind = (await vscode.window.showQuickPick(kinds.map(each => ({ label: each.system, made: each })), { title, placeHolder: "The system it is for" }))?.made;
            if (kind === undefined) return;
            const label = kind.longestName === 0 ? "" : await vscode.window.showInputBox({
                title, prompt: `The volume's name, up to ${kind.longestName} characters, or nothing for the usual one`
            });
            if (label === undefined) return;
            const answer = await vscode.window.showWarningMessage(plain(`Format ${name} for ${kind.system}?`), {
                modal: true, detail: "Every file on it is lost once you save the image. Until then, Undo Last Change brings them back."
            }, "Format");
            if (answer !== "Format") return;
            choice = { kind: kind.id, name: label };
        }
        changed(await request("retrocore/media/tool", { path: place.path, action: "format", ...choice }));
    });

    register("convert", async (node?: MediaNode, _selected?: MediaNode[], given?: { format: string; target: string }) => {
        const place = placed(node, []);
        if (place === undefined) return;
        const name = path.basename(place.path);
        let choice = given;
        if (choice === undefined) {
            const { formats } = await request<{ formats: ImageFormat[] }>("retrocore/media/formats", place);
            if (formats.length === 0) throw new Error(`There is no other format that Retrocore converts ${name} to.`);
            // What a format does not hold of the disk shows beside it, and choosing it agrees to that.
            const format = (await vscode.window.showQuickPick(
                formats.map(each => ({ label: each.name, description: each.extension, detail: changeOfFormat(each), format: each })),
                { title: `Convert ${name}`, placeHolder: "The format of the new image" }))?.format;
            if (format === undefined) return;
            const target = (await vscode.window.showSaveDialog({
                title: `Convert ${name}`, defaultUri: vscode.Uri.joinPath(folder(), `${path.parse(path.basename(place.path).replace(/\.gz$/i, "")).name}${format.extension}`),
                filters: { [format.name]: [format.extension.replace(/^\./, "")] }
            }))?.fsPath;
            if (target === undefined) return;
            choice = { format: format.name, target };
        }
        await request("retrocore/media/convert", { ...place, ...choice });
        await host.openImages([choice.target]);
    });

    const along = async (node: MediaNode | undefined, action: "earlier" | "later"): Promise<void> => {
        const [on] = chosen(node, []);
        if (on?.kind !== "file") return;
        const { image, volume, directory, file } = on.address;
        changed(await request("retrocore/media/tool", { path: image, volume, action, directory, file }));
    };
    register("moveEarlier", (node?: MediaNode) => along(node, "earlier"));
    register("moveLater", (node?: MediaNode) => along(node, "later"));
    registerMediaPartitions(host, folder);
}
