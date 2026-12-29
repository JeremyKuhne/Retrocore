// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import assert from "node:assert/strict";
import * as fs from "node:fs";
import * as path from "node:path";
import test from "node:test";
import {
    copiedMessage, describeFile, describeImage, describeVolume, fileDetails, fileUri, fromQuery, imageExtensions, imageProblems, plain, addedMessage, changeOfFormat, describeDeleted, kilobytesOf, onePerDisk, reportTitle, areSizes, blocksOf, describePartition, sizeProblem, sizeText, typedSize, type MediaFile, type MediaImage, type MediaVolume
} from "../mediaImages";

const dos: MediaVolume = { number: 1, fileSystem: "DOS 3.3", name: "254", problems: [], editable: true, makesDirectories: false, mapped: true, recoverable: false, tape: false, free: 489, total: 560, unit: "sectors" };
const pascal: MediaVolume = { number: 2, fileSystem: "Apple Pascal", name: "", problems: ["Its directory is damaged."], editable: false, makesDirectories: false, mapped: true, recoverable: false, tape: false };
const file: MediaFile = { name: "A/B", path: "A/B", type: "B", directory: false, locked: true, hidden: false, length: 1, address: 0x300 };

function image(...volumes: MediaVolume[]): MediaImage {
    return { path: "/disks/games.dsk", name: "games.dsk", readings: [{ format: "DOS order", notes: ["Sector 5 did not read."], volumes }], partitions: false };
}

test("The Explorer's menu and the view open the same images", () => {
    const manifest = JSON.parse(fs.readFileSync(path.join(__dirname, "../../package.json"), "utf8")) as
        { contributes: { menus: { "explorer/context": { command: string; when: string }[] } } };
    const when = manifest.contributes.menus["explorer/context"].find(item => item.command === "retrocore.images.open")?.when ?? "";
    assert.deepEqual(/\((2mg.*?)\)\(/.exec(when)?.[1].split("|"), imageExtensions.filter(extension => extension !== "raw"));

    // Of the .raw files only a KryoFlux capture's tracks are offered, and no photograph; of the compressed, only images.
    const names = [...when.matchAll(/resourceFilename =~ \/(.*?)\/i/g)].map(found => new RegExp(found[1], "i"));
    const offered = (name: string): boolean => names.some(regex => regex.test(name));
    assert.deepEqual(["track00.0.raw", "Disk 1 41.1.RAW", "photo.raw", "photo1.raw"].map(offered), [true, true, false, false]);
    assert.deepEqual(["a.dsk", "a.WOZ.gz", "a.tar.gz", "a.gz", "adsk", "a.dsk.txt"].map(offered), [true, true, false, false, false, false]);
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
    const sector = fileUri({ ...address, directory: "", file: "17/0" }, "17/0", "sector");
    assert.equal(sector.path, "/games.dsk/2/raw/17\u22150");
    assert.equal(fromQuery(sector.query)?.show, "sector");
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

test("What the view's tools show is said in a line", () => {
    const on = { path: "C:\\disks\\games.dsk", volume: 1 };
    assert.equal(reportTitle({ report: "map", ...on }), "games.dsk map");
    assert.equal(reportTitle({ report: "map", ...on, file: "WORK/A" }), "games.dsk map of WORK\u2215A");
    assert.equal(reportTitle({ report: "sectors", ...on }), "games.dsk sectors");
    assert.equal(reportTitle({ report: "compare", ...on, other: { path: "/disks/old.dsk", volume: 1 } }), "games.dsk and old.dsk");
    const gone = { path: "A", name: "A", type: "B", sectors: 1, place: 3 };
    assert.equal(describeDeleted(gone), "B \u00B7 1 sector");
    assert.equal(describeDeleted({ ...gone, type: "", length: 300 }), "300 bytes");
    const format = { name: "WOZ", extension: ".woz", losses: [], notes: [] };
    assert.equal(changeOfFormat(format), undefined);
    assert.equal(changeOfFormat({ ...format, losses: ["the comment."], notes: ["It is larger."] }), "Lost: the comment. It is larger.");
});

test("A new disk's size is a whole number that it can have", () => {
    const sizes = { least: 140, most: 32767 };
    assert.deepEqual(["140", " 800 ", "32767"].map(text => kilobytesOf(text, sizes)), [140, 800, 32767]);
    assert.deepEqual(["", "139", "32768", "1e3", "800.5", "-800"].map(text => kilobytesOf(text, sizes)), Array(6).fill(undefined));
});

test("A KryoFlux capture's tracks are one disk", () => {
    const tracks = ["/a/track00.0.raw", "/a/track00.1.raw", "/a/track01.0.raw"];
    assert.deepEqual(onePerDisk([...tracks, "/b/track00.0.raw", "/a/photo.raw", "/a/games.dsk"]),
        [tracks[0], "/b/track00.0.raw", "/a/photo.raw", "/a/games.dsk"]);
});

test("Partitions' sizes are typed and shown in K and MB", () => {
    assert.deepEqual(["5M", " 800k", "800", "63b", "Rest", "0", "5G", "", "1048576M"].map(blocksOf), [10240, 1600, 1600, 63, "rest", undefined, undefined, undefined, undefined]);
    assert.deepEqual([20480, 63, 1600, 4096000].map(sizeText), ["10 MB", "31.5K", "800K", "2,000 MB"]);
    assert.deepEqual([20480, 63, 1600].map(typedSize), ["10M", "63B", "800K"]);
    assert.equal(sizeProblem("5M", 1, 20480), undefined);
    assert.equal(sizeProblem("rest", 1, 20480), undefined);
    assert.equal(sizeProblem("11M", 1, 20480), "There is room for 10 MB.");
    assert.equal(sizeProblem("1K", 2048, 20480), "It needs 1 MB or more.");
    assert.match(sizeProblem("rest", 1, 20480, false) ?? "", /^Enter a number/);
    assert.match(sizeProblem("ten", 1, 2) ?? "", /^Enter a number/);
    assert.deepEqual(["", "10M,5M,rest", "10M,,5M", "10M;5M"].map(areSizes), [true, true, false, false]);
});

test("A partition says what it holds and whether the machine starts from it", () => {
    const row = { number: 2, name: "Work", label: "Work", type: "Apple_HFS", role: "volume" as const, start: 64, blocks: 20480, holds: "HFS, 9 of 10 K free", starts: true, least: 1, most: 20480, places: [] };
    assert.equal(describePartition(row), "10 MB, HFS, 9 of 10 K free, starts the machine");
    assert.equal(describePartition({ start: 64, blocks: 2048, most: {} }), "1 MB");
});
