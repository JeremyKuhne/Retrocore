// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { test } from "node:test";
import {
    differencesWords, historyChoices, historyContext, historyDescription, rebuiltButtons, rebuiltMessage, rebuiltSavePath, sizeWords,
    totalWords, versionContext, versionDescription, versionLabel, versionTooltip, type HistoryList, type MediaVersion, type RebuiltDisk
} from "../history";

const now = new Date(2026, 11, 4, 11, 0, 0);

function version(overrides: Partial<MediaVersion> = {}): MediaVersion {
    return {
        id: "20261204T105230000-3f9c1a2b", when: new Date(2026, 11, 4, 10, 52, 30).toISOString(), why: "checkpoint",
        writeProtected: false, length: 232960, pinned: false, ...overrides
    };
}

test("the History row counts its versions, or says why it keeps none", () => {
    assert.equal(historyDescription({ enabled: true, own: null }, 14), "14 versions");
    assert.equal(historyDescription({ enabled: true, own: null }, 1), "1 version");
    assert.equal(historyDescription({ enabled: false, own: false }), "off for this disk");
    assert.equal(historyDescription({ enabled: false, own: null }), "off for all media");
    assert.equal(historyContext({ enabled: false, own: null }), "mediaHistoryOff");
    assert.equal(historyContext({ enabled: true, own: true }), "mediaHistoryOn");
});

test("a version's row says what took it, its label and what changed", () => {
    assert.equal(versionDescription(version({ differences: { unit: "block", count: 2, summary: "blocks 7-8" } })), "checkpoint · 2 blocks: 7-8");
    assert.equal(versionDescription(version({ why: "saved", image: { path: "C:\\disks\\work.woz", sha256: "a" }, label: "before FORMAT" })),
        "saved to work.woz · before FORMAT");
    assert.equal(versionDescription(version({ why: "inserted", missing: 3 })), "inserted · parts gone");
    assert.equal(differencesWords({ unit: "track", count: 1, summary: "track 17", lock: true }), "1 track: 17 and the lock");
    assert.equal(differencesWords({ unit: "byte", count: 12, summary: "bytes 0-11" }), "12 bytes");
    assert.equal(differencesWords({ unit: "track", count: 0, summary: "" }), undefined);
    assert.equal(versionLabel(version(), now), new Date(2026, 11, 4, 10, 52, 30).toLocaleTimeString(undefined, { hour: "2-digit", minute: "2-digit", second: "2-digit" }));
    assert.ok(versionLabel(version({ when: new Date(2026, 11, 3, 9, 0, 0).toISOString() }), now).startsWith(new Date(2026, 11, 3).toLocaleDateString()));
    assert.ok(versionTooltip(version({ pinned: true, missing: 1 }), now).some(line => line.includes("cannot be restored")));
});

test("a launch that rebuilt a disk the last run changed says so, as the plan draws it", () => {
    const rebuilt: RebuiltDisk = { id: "disk1", drive: "Drive 1", built: "hello.s", source: "C:\\work\\hello.s", version: "20261204T105230000-3f9c1a2b" };
    assert.equal(rebuiltMessage(rebuilt), "Drive 1 has a fresh build of hello.s. The last run's disk had changes; it is in History.");
    assert.deepEqual([...rebuiltButtons], ["Save Disk As...", "Show"]);
    assert.equal(versionDescription(version({ why: "rebuilt" })), "the last run's disk");
    assert.equal(rebuiltSavePath(rebuilt, ["woz", "dsk"]), "C:\\work\\hello-last-run.woz");
    assert.equal(rebuiltSavePath({ ...rebuilt, source: "/work/hello" }, undefined), "/work/hello-last-run.dsk");
    assert.equal(rebuiltSavePath({ ...rebuilt, source: null }, ["dsk"]), undefined);
});

test("a version's menu offers what fits it", () => {
    assert.equal(versionContext(version(), true, true), "mediaVersion versionUnpinned versionPrevious versionToImage");
    assert.equal(versionContext(version({ pinned: true }), false, false), "mediaVersion versionPinned");
});

test("sizes read as people read them", () => {
    assert.equal(sizeWords(512), "512 bytes");
    assert.equal(sizeWords(3.1 * 1024 * 1024), "3.1 MB");
    assert.equal(sizeWords(312 * 1024 * 1024), "312 MB");
    assert.equal(sizeWords(1024 * 1024 * 1024), "1 GB");
    assert.equal(totalWords({ bytes: 312 * 1024 * 1024, target: 1024 * 1024 * 1024, over: 0 }), "312 MB of 1 GB");
    assert.equal(totalWords({ bytes: 1064 * 1024 * 1024, target: 1024 * 1024 * 1024, over: 40 * 1024 * 1024 }), "1 GB of 1 GB, over its target by 40 MB");
});

test("the gear lists the disk's own choices, clearing and the settings", () => {
    const list: HistoryList = {
        enabled: true, own: true, versions: [version(), version()], size: 3.1 * 1024 * 1024,
        total: { bytes: 312 * 1024 * 1024, target: 1024 * 1024 * 1024, over: 0 }
    };
    const choices = historyChoices(list, true);
    assert.deepEqual(choices.map(choice => choice.action), ["off", "follow", "clear", "settings"]);
    assert.equal(choices[1].label, "$(history) Follow the Media Setting (on)");
    assert.equal(choices[2].description, "2 versions · 3.1 MB");
    assert.equal(choices[3].description, "312 MB of 1 GB in all");
    assert.deepEqual(historyChoices({ ...list, enabled: false, own: null }, false).map(choice => choice.action), ["on", "clear", "settings"]);
});

test("no menu's when clause has a backspace, and Pin matches an unpinned version's row", async () => {
    const { readFile } = await import("node:fs/promises");
    const path = await import("node:path");
    const manifest = JSON.parse(await readFile(path.join(__dirname, "..", "..", "package.json"), "utf8")) as {
        contributes: { menus: Record<string, { command: string; when?: string }[]> };
    };
    // A \b written once in JSON is a backspace, and a clause with one never matches.
    for (const [menu, entries] of Object.entries(manifest.contributes.menus)) {
        for (const entry of entries) assert.ok(!(entry.when ?? "").includes("\b"), `${menu}'s ${entry.command} has a backspace in its when clause`);
    }
    const when = manifest.contributes.menus["view/item/context"].find(entry => entry.command === "retrocore.version.pin")?.when ?? "";
    const pattern = new RegExp(/viewItem =~ \/(.*)\/$/.exec(when)?.[1] ?? "^$");
    assert.ok(pattern.test(versionContext(version(), false, false)));
});
