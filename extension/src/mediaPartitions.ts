// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// A hard disk's partitions in the Disk Images view: a list to choose one of, or free space, and then what to do with it.
// Each change is one of the image's, to undo and save as the others. The language server does the work
// (retrocore/media/partitions, partition and partitionOut).

import * as path from "node:path";
import * as vscode from "vscode";
import {
    blocksOf, describePartition, isPartition, plain, sizeProblem, sizeText, typedSize,
    type BlankDisk, type ChangeResult, type FreeSpace, type PartitionedDisk, type PartitionOfDisk
} from "./mediaImages";
import type { MediaToolsHost } from "./mediaTools";
import type { MediaNode } from "./mediaView";

/** A change to a disk's partitions, as `retrocore/media/partition` takes it. */
export interface PartitionChange {
    action: string;
    [parameter: string]: unknown;
}

/** A row of a list, with what choosing it does. */
interface Choice extends vscode.QuickPickItem {
    /** Asks for the rest of the change and gives it, or none when a question was left, or when nothing is to change. */
    act?: () => Promise<PartitionChange | undefined>;
}

const separator = (label: string): Choice => ({ label, kind: vscode.QuickPickItemKind.Separator });

/** Registers the view's action on a hard disk's partitions. */
export function registerMediaPartitions(host: MediaToolsHost, folder: () => vscode.Uri): void {
    // Lists the partitions until the list is left, and makes the changes chosen; or makes the one given.
    host.register("partitions", async (node?: MediaNode, _selected?: MediaNode[], given?: PartitionChange) => {
        const [on] = host.chosen(node, []);
        if (on?.kind !== "image") return;
        const image = on.path;
        const name = path.basename(image);
        const change = async (made: PartitionChange): Promise<void> => {
            host.checkEditors(image);
            host.changed(await host.request<ChangeResult>("retrocore/media/partition", { path: image, ...made }));
        };
        if (given !== undefined) return change(given);
        for (;;) {
            const disk = await host.request<PartitionedDisk | BlankDisk>("retrocore/media/partitions", { path: image });
            const title = `Partitions of ${name}`;
            const picked = "machines" in disk
                ? await vscode.window.showQuickPick(machines(disk), { title, placeHolder: "The disk has no partition table. Choose the machine to make one for" })
                : await vscode.window.showQuickPick(rowsOf(disk, title, row => copyOut(host, image, row, folder())), {
                    title: `${title}: ${disk.table}, ${sizeText(disk.blocks)}`,
                    placeHolder: disk.readOnly ?? "Choose a partition or free space to change. The image's file is changed when you save it."
                });
            if (picked === undefined) return;
            // The list is there again after a change that could not be made, or a question that was left.
            try {
                const made = await picked.act?.();
                if (made !== undefined) await change(made);
            } catch (error) {
                void vscode.window.showErrorMessage(plain(`Retrocore: ${error instanceof Error ? error.message : String(error)}`));
            }
        }
    });
}

/** The machines that a blank disk can have a table for. */
function machines(disk: BlankDisk): Choice[] {
    return disk.machines.map(({ id, name, table }) => ({
        label: name, detail: table, act: () => Promise.resolve({ action: "create", machine: id })
    }));
}

/** The disk's partitions and free space where they are, what can be done to the whole disk, and what there is to know of it. */
function rowsOf(disk: PartitionedDisk, title: string, copy: (row: PartitionOfDisk) => Promise<void>): Choice[] {
    const canEdit = disk.readOnly === undefined;
    const items = disk.rows.map((row): Choice => {
        const place = `blocks ${row.start.toLocaleString("en-US")} to ${(row.start + row.blocks - 1).toLocaleString("en-US")}`;
        return isPartition(row)
            ? {
                label: `$(${row.role === "volume" ? "database" : "gear"}) ${row.name}`, description: describePartition(row), detail: `${row.type}, ${place}`,
                act: () => actOn(disk, row, title, copy)
            }
            : { label: "$(dash) Free Space", description: describePartition(row), detail: `B${place.slice(1)}`, act: canEdit ? () => add(disk, row) : undefined };
    });
    const whole: Choice[] = [];
    if (canEdit && disk.driver) {
        whole.push({
            label: "Put the Macintosh's Driver on the Disk", detail: "Apple's version 7.3.5, in place of the one it has. An Apple II needs none.",
            act: () => Promise.resolve({ action: "driver" })
        });
    }
    if (canEdit && disk.resizes) {
        whole.push({ label: "Change the Disk's Size...", detail: `It is ${sizeText(disk.blocks)} now.`, act: () => resizeDisk(disk) });
    }
    if (canEdit && disk.repaired) {
        whole.push({ label: "Repair the Table", detail: disk.problems.join(" "), act: () => Promise.resolve({ action: "repair" }) });
    }
    if (whole.length !== 0) items.push(separator("The Whole Disk"), ...whole);
    const known = [...disk.problems.map(text => `$(warning) ${text}`), ...disk.advice.map(text => `$(info) ${text}`)];
    if (known.length !== 0) items.push(separator("About the Disk"), ...known.map(label => ({ label })));
    return items;
}

/** Asks what to do with a partition. */
async function actOn(disk: PartitionedDisk, row: PartitionOfDisk, title: string, copy: (row: PartitionOfDisk) => Promise<void>): Promise<PartitionChange | undefined> {
    const at = { number: row.number, start: row.start };
    const now = (action: string) => () => Promise.resolve({ action, ...at });
    const items: Choice[] = [];
    if (disk.readOnly === undefined && row.role === "volume") {
        if (row.least !== row.most) {
            items.push({ label: "Resize...", detail: `From ${sizeText(row.least)} to ${sizeText(row.most)}, with its files.`, act: () => resize(row, at) });
        }
        if (row.places.length !== 0) items.push({ label: "Move...", detail: "To where there is room for it, with all that it has.", act: () => move(row, at) });
        items.push({ label: "Format...", detail: "Gives it an empty volume.", act: () => format(disk, at) });
        items.push({ label: "Delete", detail: "Its space is free then, and what it has is gone.", act: now("delete") });
        items.push({ label: "Start From It", detail: "The machine starts from this partition.", act: now("startFrom") });
        if (disk.names) items.push({ label: "Rename...", detail: "Its name in the partition map. The volume in it keeps its own.", act: () => rename(row, at) });
        items.push({ label: "Change the Type...", detail: `It is ${row.type} now. What is in it stays.`, act: () => setType(row, at) });
        items.push({ label: "Copy In...", detail: "Puts the volume of an image in it, in place of what it has.", act: () => copyIn(at) });
    }
    items.push({
        label: "Copy Out...", detail: "Writes its blocks to an image of its own.",
        act: async () => {
            await copy(row);
            return undefined;
        }
    });
    const picked = await vscode.window.showQuickPick(items, { title, placeHolder: `What to do with ${row.name}, ${sizeText(row.blocks)}` });
    return picked?.act?.();
}

/** Asks for the kind of a new volume, when there are several, and its name, when it has one. */
async function volume(disk: PartitionedDisk, title: string, unnamed: string, kinds = disk.kinds): Promise<{ kind: string; name?: string } | undefined> {
    const kind = kinds.length === 1 ? kinds[0] : (await vscode.window.showQuickPick(
        kinds.map(each => ({ label: each.system, made: each })), { title, placeHolder: "The kind of volume" }))?.made;
    if (kind === undefined) return undefined;
    if (kind.longestName === 0) return { kind: kind.id };
    const name = await vscode.window.showInputBox({ title, prompt: `The volume's name, up to ${kind.longestName} characters, or nothing for ${unnamed}` });
    return name === undefined ? undefined : { kind: kind.id, name };
}

async function add(disk: PartitionedDisk, free: FreeSpace): Promise<PartitionChange | undefined> {
    const title = "Add a Partition";
    const kinds = disk.kinds.filter(kind => (free.most[kind.id] ?? 0) > 0);
    if (kinds.length === 0) throw new Error("There is no room for a partition there, or none in the table.");
    const made = await volume(disk, title, "the usual one", kinds);
    if (made === undefined) return undefined;
    const most = free.most[made.kind];
    const size = await askSize(title, `Its size in K, or in MB with an M after it, such as 5M; rest takes the most, ${sizeText(most)}.`, "rest", 1, most);
    if (size === undefined) return undefined;
    return { action: "add", start: free.start, ...made, ...size === "rest" ? {} : { blocks: size } };
}

async function resize(row: PartitionOfDisk, at: object): Promise<PartitionChange | undefined> {
    const prompt = `Its size in K, or in MB with an M after it, from ${sizeText(row.least)} to ${sizeText(row.most)}; rest is the most.`;
    const size = await askSize("Resize the Partition", prompt, typedSize(row.blocks), row.least, row.most);
    return size === undefined ? undefined : { action: "resize", ...at, blocks: size === "rest" ? row.most : size };
}

async function resizeDisk(disk: PartitionedDisk): Promise<PartitionChange | undefined> {
    // The largest image that opens is of 288 MB.
    const prompt = "Its size in K, or in MB with an M after it. What is added is free space at its end, and only free space there goes.";
    const size = await askSize("Change the Disk's Size", prompt, typedSize(disk.blocks), 2048, 288 * 2048, false);
    return typeof size !== "number" ? undefined : { action: "resizeDisk", blocks: size };
}

async function askSize(title: string, prompt: string, value: string, least: number, most: number, rest = true): Promise<number | "rest" | undefined> {
    const size = await vscode.window.showInputBox({ title, prompt, value, validateInput: text => sizeProblem(text, least, most, rest) });
    return size === undefined ? undefined : blocksOf(size);
}

async function move(row: PartitionOfDisk, at: object): Promise<PartitionChange | undefined> {
    const where = row.places.map(place => `${place.first} to ${place.last}`).join(" or ");
    const [place] = row.places;
    const block = await vscode.window.showInputBox({
        title: "Move the Partition", prompt: `Its first block, which is ${row.start} now: ${where}.`,
        value: `${place.first === row.start ? place.last : place.first}`,
        validateInput: text => row.places.some(({ first, last }) => /^\d{1,10}$/.test(text.trim()) && Number(text) >= first && Number(text) <= last)
            ? undefined : `Enter a block from ${where}.`
    });
    return block === undefined ? undefined : { action: "move", ...at, block: Number(block) };
}

async function format(disk: PartitionedDisk, at: object): Promise<PartitionChange | undefined> {
    const made = await volume(disk, "Format the Partition", "the one it has when the kind stays, or else the usual one");
    return made === undefined ? undefined : { action: "format", ...at, ...made };
}

async function rename(row: PartitionOfDisk, at: object): Promise<PartitionChange | undefined> {
    const name = await vscode.window.showInputBox({ title: "Rename the Partition", prompt: "Its name in the partition map. The volume in it keeps its own.", value: row.label });
    return name === undefined ? undefined : { action: "rename", ...at, name };
}

async function setType(row: PartitionOfDisk, at: object): Promise<PartitionChange | undefined> {
    const type = await vscode.window.showInputBox({ title: "Change the Partition's Type", prompt: "Its type in the partition table. What is in it stays.", value: row.type });
    return type === undefined ? undefined : { action: "setType", ...at, type };
}

async function copyIn(at: object): Promise<PartitionChange | undefined> {
    const file = (await vscode.window.showOpenDialog({ title: "Copy an Image Into the Partition", openLabel: "Copy In" }))?.[0]?.fsPath;
    return file === undefined ? undefined : { action: "copyIn", ...at, file };
}

async function copyOut(host: MediaToolsHost, image: string, row: PartitionOfDisk, folder: vscode.Uri): Promise<void> {
    const extension = row.holds.startsWith("ProDOS") ? ".po" : ".img";
    const label = row.name.replace(/[\\/:*?"<>|]/g, "").trim();
    const target = (await vscode.window.showSaveDialog({
        title: "Copy Out the Partition", defaultUri: vscode.Uri.joinPath(folder, `${label.length === 0 ? "partition" : label}${extension}`),
        filters: { "Disk image": [extension.slice(1)] }
    }))?.fsPath;
    if (target === undefined) return;
    await host.request("retrocore/media/partitionOut", { path: image, number: row.number, start: row.start, target });
    void vscode.window.showInformationMessage(plain(`Copied the partition to ${path.basename(target)}.`));
}
