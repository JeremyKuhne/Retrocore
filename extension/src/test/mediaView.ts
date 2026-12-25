// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import * as vscode from "vscode";
import type { CopyResult } from "../mediaImages";

interface Row { node: unknown; label: string; description?: string; contextValue: string }

const rows = (node?: unknown): Thenable<Row[]> => vscode.commands.executeCommand<Row[]>("retrocore.images.rows", node);
const run = <T>(name: string, ...parameters: unknown[]): Thenable<T> => vscode.commands.executeCommand<T>(`retrocore.images.${name}`, ...parameters);

/** Waits for what a probe gives, as the language server may still be starting. */
async function until<T>(what: string, probe: () => Promise<T | undefined>): Promise<T> {
    for (const end = Date.now() + 20000; ;) {
        const value = await probe();
        if (value !== undefined) return value;
        if (Date.now() > end) throw new Error(`Timed out waiting for ${what}.`);
        await new Promise(resolve => setTimeout(resolve, 100));
    }
}

/** A 35-track Color Computer disk with one text file, NOTES.TXT, which holds the text given. */
function colorDisk(text: string): Buffer {
    const disk = Buffer.alloc(35 * 18 * 256, 0xFF);
    const sector = (track: number, number: number): number => (track * 18 + number - 1) * 256;
    // The first granule is the file's, of one sector.
    disk[sector(17, 2)] = 0xC1;
    const entry = sector(17, 3);
    disk.write("NOTES   TXT", entry, "latin1");
    disk[entry + 11] = 1;
    disk[entry + 12] = 0xFF;
    disk[entry + 13] = 0;
    disk.writeUInt16BE(text.length, entry + 14);
    disk.fill(0, entry + 16, entry + 32);
    disk.write(text, 0, "latin1");
    return disk;
}

/** The Disk Images view: an image opened, a file of it shown as text and bytes, copied out, the image written over, and changes. */
export async function testMediaView(): Promise<void> {
    const folder = fs.mkdtempSync(path.join(os.tmpdir(), "retrocore-images-"));
    try {
        const disk = path.join(folder, "work.dsk");
        fs.writeFileSync(disk, colorDisk("HELLO\r"));
        await run("open", disk);
        const image = await until("the image", async () =>
            (await rows()).find(row => row.label === "work.dsk" && row.contextValue === "image files takes mapped disk"));
        assert.match(image.description ?? "", /67 of 68 granules free/);
        const [notes, ...others] = await rows(image.node);
        assert.deepEqual([notes.label, notes.contextValue, others.length], ["NOTES.TXT", "file files editable mapped unlocked", 0]);

        await run("openFile", notes.node);
        const text = vscode.window.activeTextEditor?.document;
        assert.equal(text?.uri.scheme, "retrocore-media");
        assert.equal(text?.getText(), "HELLO\n");
        // Kept open, as the next file would take a preview's place.
        await vscode.commands.executeCommand("workbench.action.keepEditor");
        await run("openBytes", notes.node);
        assert.match(vscode.window.activeTextEditor?.document.getText() ?? "", /^0000 {2}48 45 4C 4C 4F 0D/);

        const out = path.join(folder, "out");
        const copied = await run<CopyResult>("copyText", image.node, undefined, out);
        assert.equal(copied.copies?.length, 1);
        assert.match(fs.readFileSync(copied.copies?.[0] ?? "", "utf8"), /^HELLO\r?\n$/);

        // Copies of two images are one copy, whose files of one name are kept apart.
        const other = path.join(folder, "other.dsk");
        fs.writeFileSync(other, colorDisk("OTHER\r"));
        await run("open", other);
        const both = (await rows()).map(row => row.node);
        assert.equal(both.length, 2);
        const together = path.join(folder, "both");
        const two = await run<CopyResult>("copyText", both[0], both, together);
        assert.deepEqual(two.copies?.map(file => path.basename(file)), ["NOTES.TXT", "NOTES (2).TXT"]);
        await run("close", both[1]);

        // Written by something else: the list and the open documents follow.
        fs.writeFileSync(disk, colorDisk("GOODBYE\r"));
        await run("refresh");
        await until("the text again", async () => text?.getText() === "GOODBYE\n" ? true : undefined);

        await testChanges(folder);
        for (const row of await rows()) await run("close", row.node);
        assert.equal((await rows()).length, 0);
    } finally {
        await vscode.commands.executeCommand("workbench.action.closeAllEditors");
        fs.rmSync(folder, { recursive: true, force: true });
    }
}

/** Edits a file as a document, adds, renames, moves and deletes files, undoes, and saves the image. */
async function testChanges(folder: string): Promise<void> {
    const disk = path.join(folder, "change.dsk");
    const image = async (name = "change.dsk"): Promise<Row> => {
        const row = (await rows()).find(each => each.label === name);
        assert.ok(row, name);
        return row;
    };
    const names = async (name?: string): Promise<string[]> => (await rows((await image(name)).node)).map(row => row.label);
    const file = async (label: string): Promise<unknown> => (await rows((await image()).node)).find(row => row.label === label)?.node;
    const before = colorDisk("HELLO\r");
    fs.writeFileSync(disk, before);
    await run("open", disk);

    // Saving the document changes the image, whose own file is as it was until the image is saved.
    await run("openFile", await file("NOTES.TXT"));
    const editor = vscode.window.activeTextEditor;
    assert.ok(editor);
    assert.ok(await editor.edit(edit => edit.insert(new vscode.Position(1, 0), "WORLD\n")));
    assert.ok(await editor.document.save());
    assert.ok(!editor.document.isDirty);
    assert.match((await image()).description ?? "", /^not saved/);
    assert.match((await image()).contextValue, /\bunsaved\b.*\bundo\b/);
    assert.ok(fs.readFileSync(disk).equals(before), "the file waits for Save Image");
    await run("save", (await image()).node);
    assert.ok(!fs.readFileSync(disk).equals(before));
    assert.doesNotMatch((await image()).contextValue, /\bunsaved\b/);
    await run("undo", (await image()).node);
    await until("the text as it was", async () => editor.document.getText() === "HELLO\n" ? true : undefined);

    // The file's own bytes, at their offsets: typed over, added and taken out, undone as any document's, and saved in the image.
    await run("editBytes", await file("NOTES.TXT"));
    const tab = await until("the bytes' editor", async () => {
        const input = vscode.window.tabGroups.activeTabGroup.activeTab?.input;
        return input instanceof vscode.TabInputCustom ? input : undefined;
    });
    assert.equal(tab.viewType, "retrocore.imageBytes");
    const page = (...actions: unknown[]): Thenable<{ hex: string[]; cursor: number; status: string }> => run("testBytes", tab.uri.toString(), actions);
    const shown = async (text: string): Promise<void> => {
        await until(text, async () => (await page()).hex.join("").trim() === text ? true : undefined);
    };
    const dirty = (): boolean | undefined => vscode.window.tabGroups.activeTabGroup.activeTab?.isDirty;
    await shown("48454C4C4F0D··");
    await page({ type: "4A" }, { goto: 6 }, { type: "21" }, { select: [2, 3] }, { remove: true });
    await shown("4A454F0D21··");
    assert.equal(dirty(), true);
    await page({ undo: true });
    await shown("4A454C4C4F0D21··");
    await page({ redo: true });
    await shown("4A454F0D21··");
    await page({ undo: true });
    await shown("4A454C4C4F0D21··");
    await vscode.commands.executeCommand("workbench.action.files.save");
    await until("the save", async () => dirty() === false ? true : undefined);
    await until("the text of the bytes", async () => editor.document.getText() === "JELLO\n!" ? true : undefined);
    await run("undo", (await image()).node);
    await shown("48454C4C4F0D··");
    await vscode.commands.executeCommand("workbench.action.closeActiveEditor");

    // Files go in from a folder and from another image, and are renamed and deleted.
    const local = path.join(folder, "GAME.BIN");
    fs.writeFileSync(local, Buffer.from([1, 2, 3]));
    await run("add", (await image()).node, undefined, [local]);
    assert.deepEqual(await names(), ["NOTES.TXT", "GAME.BIN"]);
    await run("rename", await file("GAME.BIN"), undefined, "PLAY.BIN");
    assert.deepEqual(await names(), ["NOTES.TXT", "PLAY.BIN"]);
    const second = path.join(folder, "second.dsk");
    fs.writeFileSync(second, Buffer.alloc(35 * 18 * 256, 0xFF));
    await run("open", second);
    await run("cut", await file("PLAY.BIN"));
    await run("paste", (await image("second.dsk")).node);
    assert.deepEqual([await names(), await names("second.dsk")], [["NOTES.TXT"], ["PLAY.BIN"]]);
    await run("delete", await file("NOTES.TXT"));
    assert.deepEqual(await names(), [""], "only the note that there are none");
    await run("close", (await image("second.dsk")).node, undefined, "Don't Save");
    await run("undo", (await image()).node);
    await testTools(folder, () => image(), names);
    await testPartitions(folder, image);
    await run("close", (await image()).node, undefined, "Don't Save");
}

/** Shows a disk's map, edits a sector of it, checks, compares, formats and converts it. */
async function testTools(folder: string, image: () => Promise<Row>, names: (name?: string) => Promise<string[]>): Promise<void> {
    const active = (): vscode.TextDocument | undefined => vscode.window.activeTextEditor?.document;
    await run("map", (await image()).node);
    const map = active();
    assert.equal(map?.uri.scheme, "retrocore-image-report");
    const before = map?.getText();
    await vscode.commands.executeCommand("workbench.action.keepEditor");

    // The map follows the image.
    await run("delete", (await rows((await image()).node)).find(row => row.label === "NOTES.TXT")?.node);
    await until("the map again", async () => map?.getText() === before ? undefined : true);
    await run("undo", (await image()).node);
    await until("the map as it was", async () => map?.getText() === before ? true : undefined);

    // Track 0, sector 1 is the file's text.
    await run("openSector", (await image()).node, undefined, "0/1");
    const input = await until("the sector's editor", async () => {
        const each = vscode.window.tabGroups.activeTabGroup.activeTab?.input;
        return each instanceof vscode.TabInputCustom ? each : undefined;
    });
    const page = (...actions: unknown[]): Thenable<{ hex: string[] }> => run("testBytes", input.uri.toString(), actions);
    await until("the sector", async () => (await page()).hex.join("").startsWith("48454C4C4F0D") ? true : undefined);
    await page({ type: "4A" });
    await vscode.commands.executeCommand("workbench.action.files.save");
    await until("the sector's save", async () => vscode.window.tabGroups.activeTabGroup.activeTab?.isDirty === false ? true : undefined);
    assert.match((await image()).contextValue, /\bunsaved\b/);
    await run("openFile", (await rows((await image()).node))[0].node);
    assert.match(active()?.getText() ?? "", /^JELLO\n/);

    const other = path.join(folder, "compared.dsk");
    fs.writeFileSync(other, colorDisk("OTHER\r"));
    await run("compare", (await image()).node, undefined, other);
    assert.match(active()?.getText() ?? "", /NOTES\.TXT/);

    // Of a disk with nothing wrong, it only says so.
    await run("check", (await image()).node);

    const converted = path.join(folder, "converted.dmk");
    await run("convert", (await image()).node, undefined, { format: ".dmk", target: converted });
    assert.deepEqual(await names("converted.dmk"), ["NOTES.TXT"]);
    await vscode.commands.executeCommand("workbench.action.closeAllEditors");
    await run("format", (await image()).node, undefined, { kind: "rsdos", name: "" });
    assert.deepEqual(await names(), [""]);
    await run("undo", (await image()).node);
    assert.deepEqual(await names(), ["NOTES.TXT"]);
}

/** Gives a blank hard disk a table and partitions, whose volumes are rows, and does not change one while a file of it has changes. */
async function testPartitions(folder: string, image: (name?: string) => Promise<Row>): Promise<void> {
    const name = "hard.hda";
    fs.writeFileSync(path.join(folder, name), Buffer.alloc(8 * 1024 * 1024));
    await run("open", path.join(folder, name));
    assert.match((await image(name)).contextValue, /\bpartitioned\b/);
    const change = async (given: object): Promise<unknown> => run("partitions", (await image(name)).node, undefined, given);
    await change({ action: "create", machine: "AppleII" });
    await change({ action: "add", start: 64, blocks: 4096, kind: "prodos", name: "ONE" });
    await change({ action: "add", start: 64 + 4096, kind: "prodos", name: "TWO" });
    const volumes = async (): Promise<string[]> => (await rows((await image(name)).node)).map(row => row.label);
    assert.equal((await volumes()).length, 2);
    await change({ action: "delete", number: 2, start: 64 });
    assert.match((await image(name)).description ?? "", /ProDOS/);
    await run("undo", (await image(name)).node);
    assert.equal((await volumes()).length, 2);

    // Its text would be saved to another volume if a partition before it went.
    const [first] = await rows((await image(name)).node);
    fs.writeFileSync(path.join(folder, "note.txt"), "HELLO\n");
    await run("add", first.node, undefined, [path.join(folder, "note.txt")]);
    await run("openFile", (await rows((await rows((await image(name)).node))[0].node))[0].node);
    const editor = vscode.window.activeTextEditor;
    assert.ok(editor);
    assert.ok(await editor.edit(edit => edit.insert(new vscode.Position(0, 0), "J")));
    await change({ action: "delete", number: 2, start: 64 });
    assert.equal((await volumes()).length, 2, "nothing is deleted while the text is not saved");
    await run("undo", (await image(name)).node);
    assert.equal((await rows((await rows((await image(name)).node))[0].node)).length, 1, "nor is a change undone");
    assert.ok(await editor.document.save());
    await vscode.commands.executeCommand("workbench.action.closeAllEditors");
    await change({ action: "delete", number: 3, start: 64 + 4096 });
    assert.match((await image(name)).description ?? "", /ProDOS/);
    await run("close", (await image(name)).node, undefined, "Don't Save");
}
