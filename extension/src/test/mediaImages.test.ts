// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import assert from "node:assert/strict";
import * as fs from "node:fs";
import * as path from "node:path";
import test from "node:test";
import {
    copiedMessage, describeFile, describeImage, describeVolume, fileDetails, fileUri, fromQuery, imageExtensions, imageProblems, plain, addedMessage, type MediaFile, type MediaImage, type MediaVolume
} from "../mediaImages";

const dos: MediaVolume = { number: 1, fileSystem: "DOS 3.3", name: "254", problems: [], editable: true, makesDirectories: false, free: 489, total: 560, unit: "sectors" };
const pascal: MediaVolume = { number: 2, fileSystem: "Apple Pascal", name: "", problems: ["Its directory is damaged."], editable: false, makesDirectories: false };
const file: MediaFile = { name: "A/B", path: "A/B", type: "B", directory: false, locked: true, hidden: false, length: 1, address: 0x300 };

function image(...volumes: MediaVolume[]): MediaImage {
    return { path: "/disks/games.dsk", name: "games.dsk", readings: [{ format: "DOS order", notes: ["Sector 5 did not read."], volumes }] };
}

test("The Explorer's menu and the view open the same images", () => {
    const manifest = JSON.parse(fs.readFileSync(path.join(__dirname, "../../package.json"), "utf8")) as
        { contributes: { menus: { "explorer/context": { command: string; when: string }[] } } };
    const when = manifest.contributes.menus["explorer/context"].find(item => item.command === "retrocore.images.open")?.when ?? "";
    assert.deepEqual(/\((.*)\)\$/.exec(when)?.[1].split("|"), imageExtensions);
});

test("An image's row says its volume, or how many it has", () => {
    assert.equal(describeImage(image(dos)), 'DOS 3.3 "254" · 489 of 560 sectors free');
    assert.equal(describeImage(image(dos, pascal)), "2 volumes");
    assert.equal(describeImage({ ...image(dos, pascal), changed: true }), "not saved · 2 volumes");
    assert.equal(describeImage(image()), "no file system that Retrocore reads");
    assert.equal(describeVolume(pascal), "Apple Pascal");
    assert.equal(describeVolume({ ...dos, name: "", free: 0, total: 1 }), "DOS 3.3 · 0 of 1 sector free");
    assert.deepEqual(imageProblems(image(dos, pascal)), ["Volume 2: Its directory is damaged.", "Sector 5 did not read."]);
});

test("A file's row says its type and length", () => {
    assert.equal(describeFile(file), "B · 1 byte · locked");
    assert.equal(describeFile({ ...file, length: undefined, sectors: 1200, locked: false }), "B · 1,200 sectors");
    assert.equal(describeFile({ ...file, directory: true, locked: false }), "");
    assert.deepEqual(fileDetails({ ...file, modified: "1984-01-24T10:00:00", problem: "It is cut short." }),
        ["B · 1 byte · locked", "Address $0300", "Modified 1984-01-24 10:00:00", "It is cut short."]);
});

test("A document's address finds its file again", () => {
    const address = { image: "C:\\disks\\games.dsk", volume: 2, directory: "WORK", file: "WORK/A/B" };
    const { path: shown, query } = fileUri(address, "A/B", "bytes");
    assert.equal(shown, "/games.dsk/2/A\u2215B (bytes)");
    assert.deepEqual(fromQuery(query), { address, show: "bytes" });
    assert.match(fileUri(address, "A/B", "raw").path, /\/raw\/A\u2215B$/, "which the bytes' editor is offered for");
    assert.deepEqual(fromQuery(fileUri(address, "A/B", "file").query), { address, show: "file" });
    assert.equal(fromQuery(""), undefined);
    assert.equal(fromQuery("[1,2,3,4,5]"), undefined);
});

test("Files added to an image say what became of them", () => {
    assert.deepEqual(addedMessage({ copied: 1 }, "games.dsk", false), { text: "Copied 1 file to games.dsk.", failed: false });
    assert.deepEqual(addedMessage({
        copied: 3, converted: 1, untyped: 1, stayed: 1, renamed: [{ from: "read me.txt", to: "README" }, { from: "b", to: "B" }],
        problems: [{ path: "BIG", problem: "There is no room for it.", copied: false }]
    }, "games.dsk", true), {
        text: "Moved 3 files to games.dsk, 1 not copied. read me.txt is README there, and 1 more have other names. 1 file converted. "
            + "1 file lost a type or address, which it does not keep. 1 file stayed, skipped or not copied whole. BIG: There is no room for it.",
        failed: true
    });
});

test("A name from a disk makes no link in a notification", () => {
    assert.equal(plain("[Read](command:git.push) is damaged."), "[Read] (command:git.push) is damaged.");
});

test("A copy says what it did and what was wrong", () => {
    assert.deepEqual(copiedMessage({ copies: ["a"] }, "/out"), { text: "Copied 1 file to /out.", failed: false });
    assert.deepEqual(copiedMessage({
        copies: ["a", "b"], skipped: 1, problems: [{ path: "C", problem: "It does not read.", copied: false }, { path: "A", problem: "It is short.", copied: true }]
    }, "/out"), { text: "Copied 2 files to /out, 1 skipped, 1 not copied. C: It does not read. (and 1 more)", failed: true });
});
