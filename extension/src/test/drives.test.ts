// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import * as path from "node:path";
import { test } from "node:test";
import {
    changeWords, crashedMessage, discardKept, mediaKind, mediaNoun, discardKeptQuestion, letGoQuestion, saveAllKept, keptSummary, leaveQuestion, revertedMessage, stoppedMessage, unsavedDisks, unsavedTapes, markUnkept,
    conflictQuestion, contextWords, discardedMessage, ejectedMediaLabel, ejectedSaveTitle, form, hasGuestWriteProtection, hasTapeKeys, iconName, iconNames, iconSvg, insertedMessage, keptLabel, looksLikeText, lossless, lossyQuestion, mark, mediaLabel, newlyEjected, readOnlyQuestion, themeIcon,
    mountGeneration, recordingConflictQuestion, savedMessage, summary, tooltipLines, undoMessage, recordingRequest, type Device, type MediaRecovery, type MediaSource
} from "../drives";

// The image's path as this system writes one.
const image = path.resolve(path.sep, "disks", "work.woz");

const revision =(written: string, sha256 = "a"): { length: number; written: string; sha256: string } => ({ length: 143360, written, sha256 });

// A Disk II drive with work.woz in it, changed or not, and its image as the host found it.
function drive(changed: boolean, source: Partial<MediaSource> = {}, writeProtected = false): Device {
    return {
        id: "disk1", kind: "floppyDrive", name: "Drive 1", description: "5¼-inch floppy drive", controller: "Disk II",
        formats: ["woz", "dsk", "do", "po", "d13"], saveFormats: ["woz", "dsk", "do", "po", "d13"],
        operations: ["insert", "eject", "writeProtect", "save"], tracks: 35, sides: 1,
        media: {
            label: image, format: "WOZ", writeProtected, changed, generation: 3,
            source: { kind: "image", path: image, saves: true, readOnly: null, stale: false, ...source }
        },
        activity: "writing", head: { motor: true, selected: true, track: 17, side: 0, sector: 4 }
    };
}

test("a recording request keeps the mount generation displayed before its picker", () => {
    const shown = drive(true);
    shown.mountGeneration = 7;
    const request = recordingRequest(shown.id, "/new.woz", shown.mountGeneration);
    shown.mountGeneration = 8;
    assert.equal(request.generation, 7);
});

test("each kind of drive has its own picture, and a disk its lock as a badge coloured by what the drive is doing", () => {
    assert.equal(form(drive(false)), "floppy525");
    assert.equal(iconName(drive(false)), "floppy525-unlocked-writing");
    assert.equal(iconName(drive(false, {}, true)), "floppy525-locked-writing");
    assert.equal(iconName({ ...drive(false), media: null }), "floppy525-empty");
    assert.equal(form({ ...drive(false), formats: ["po", "2mg", "hdv", "img", "dsk"] }), "floppy35");
    assert.equal(form({ ...drive(false), floppySize: "inch8" }), "floppy8");
    assert.equal(iconName({ ...drive(false), floppySize: "inch8" }), "floppy8-unlocked-writing");
    assert.equal(form({ ...drive(false), floppySize: "inch35" }), "floppy35", "the size comes before the formats");
    assert.equal(form({ ...drive(false), floppySize: "inch3" }), "floppy35");
    assert.equal(form({ ...drive(false), formats: ["2mg"], floppySize: "inch525" }), "floppy525");
    assert.equal(form({ ...drive(false), kind: "blockStorage" }), "hardDisk");
    assert.equal(iconName({ ...drive(false), kind: "tapeDrive", activity: "reading" }), "tape-reading", "a tape has no badge");

    for (const name of iconNames()) {
        for (const dark of [false, true]) {
            const svg = iconSvg(name, dark);
            assert.match(svg, /^<svg [^>]*viewBox="0 0 16 16">.*<\/svg>$/);
            assert.equal(svg.includes("<rect x=\"10.5\" y=\"11.5\""), !name.endsWith("-empty") && !/^(tape|printer|serial|cartridge)-/.test(name), `${name}'s badge`);
        }
    }
    assert.notEqual(iconSvg("floppy525-locked-idle", false), iconSvg("floppy525-unlocked-idle", false), "the shackle opens");
    assert.notEqual(iconSvg("floppy8-locked-idle", false), iconSvg("floppy525-locked-idle", false), "an 8-inch disk is its own shape");
    assert.match(iconSvg("floppy525-locked-reading", true), /#89D185/, "reading is green");
    assert.match(iconSvg("floppy525-locked-writing", false), /#E51400/, "writing is red");
});

test("the pictures shared with Retrocore Desktop are the ones it draws", () => {
    const root = path.resolve(__dirname, "..", "..", "..");
    const source = readFileSync(path.join(root, "src", "Retrocore.Desktop", "Codicon.cs"), "utf8");
    const desktop = (name: string): string => {
        const drawn = new RegExp(`\\["${name}"\\] = ((?:"[^"]*"[\\s+]*)+),`).exec(source);
        assert.ok(drawn, `the desktop draws ${name}`);
        return [...drawn[1].matchAll(/"([^"]*)"/g)].map(match => match[1]).join("");
    };
    const shared = {
        floppy525: "floppy-525", floppy8: "floppy-8", floppy35: "floppy-35", tape: "cassette", printer: "printer", cartridge: "cartridge"
    };
    for (const [picture, name] of Object.entries(shared)) {
        assert.ok(iconSvg(`${picture}-empty`, false).includes(`d="${desktop(name)}"`), picture);
    }
    for (const name of ["eject", "rewind"]) {
        for (const theme of ["light", "dark"]) {
            assert.ok(readFileSync(path.join(root, "extension", "media", `${name}-${theme}.svg`), "utf8").includes(`d="${desktop(name)}"`), `${name}-${theme}`);
        }
    }
});

test("cartridge rows offer only their allowed actions and say when reset or launch is needed", () => {
    const cartridge = (overrides: Partial<Device> = {}): Device => ({
        id: "cartridge", kind: "cartridge", name: "Cartridge", description: "ROM cartridge slot", controller: "cartridge port",
        formats: ["ccc", "rom"], saveFormats: [], operations: ["insert", "eject"], tracks: 0, sides: 0,
        media: { label: image, format: "ROM", writeProtected: true, changed: false, generation: 8 },
        activity: "idle", mountGeneration: 8, resetOnChange: true, board: "ROM pack", source: image, ...overrides
    });
    const hot = cartridge();
    assert.equal(form(hot), "cartridge");
    assert.equal(iconName(hot), "cartridge-idle");
    assert.equal(iconName({ ...hot, media: null }), "cartridge-empty");
    assert.equal(mountGeneration(hot), 8);
    assert.deepEqual(contextWords(hot, true), ["device", "loaded", "cartridge", "replace", "eject"]);
    assert.deepEqual(contextWords({ ...hot, resetRequired: true }, true),
        ["device", "loaded", "cartridge", "replace", "eject", "resetCartridge"]);
    assert.deepEqual(contextWords({ ...hot, resetRequired: true }, false),
        ["device", "loaded", "cartridge", "replace", "eject"], "off, the next start resets it");
    assert.deepEqual(contextWords({ ...hot, media: null }, true), ["device", "empty", "cartridge", "insert"]);
    assert.equal(summary({ ...hot, resetRequired: true }), "work.woz · reset to start");
    assert.ok(tooltipLines(hot).includes("ROM-only; not saved back"));
    assert.ok(tooltipLines({ ...hot, resetRequired: true }).includes("Reset to start the cartridge"));

    const fixed = cartridge({ launchOnly: true, operations: [], media: null, source: null });
    assert.deepEqual(contextWords(fixed, true), ["device", "empty", "cartridge", "launchOnly"]);
    assert.equal(summary(fixed), "launch-only");
    assert.ok(tooltipLines(fixed).includes("Launch-only: restart to change this slot"));
    assert.equal(mark(fixed), undefined, "ROMs have no save or journal mark");
});

test("the row's end marks a changed disk, an image changed on disk, and both; the summary says the image's state", () => {
    assert.equal(mark(drive(false)), undefined);
    assert.equal(mark(drive(true)), "changed");
    assert.equal(mark(drive(false, { stale: true })), "stale");
    assert.equal(mark(drive(true, { stale: true })), "conflict");
    assert.equal(mark({ ...drive(true), operations: ["insert", "eject"] }), undefined, "a drive that cannot save has no mark");

    assert.equal(summary(drive(true)), "work.woz · track 17 sector 4 · writing", "the change is at the end");
    assert.equal(summary(drive(true, { stale: true, current: revision("2026-11-14T10:52:00Z") })),
        "work.woz · track 17 sector 4 · image changed on disk · writing");
    assert.equal(summary(drive(true, { stale: true, current: null })), "work.woz · track 17 sector 4 · image deleted · writing");
    assert.equal(summary(drive(true, { readOnly: "file" })), "work.woz · track 17 sector 4 · read-only image · writing");
    assert.equal(summary({ ...drive(false), media: null, activity: "idle" }), "empty · track 17 sector 4 · motor on");
});

test("the tooltip names the image, whether the disk changed, when the image changed, the lock and where the head is", () => {
    const now = new Date(2026, 10, 14, 11, 0);
    const read = new Date(2026, 10, 14, 10, 2).toISOString();
    const changed = new Date(2026, 10, 14, 10, 52).toISOString();
    const lines = tooltipLines(drive(true, { stale: true, baseline: revision(read), current: revision(changed, "b") }), now);
    assert.equal(lines[0], `work.woz (WOZ), ${image}`);
    assert.equal(lines[1], "Changed: not saved to the image");
    assert.match(lines[2], /^Image changed on disk: .*10:52.* today; it was .*10:02.* today when read$/);
    assert.equal(lines[3], "Guest write protection (Unlocked: the machine can write it)");
    assert.equal(lines[4], "Track 17, sector 4, writing");
    assert.equal(tooltipLines(drive(false), now)[1], "The same as its image");
    assert.equal(tooltipLines(drive(false, { stale: true, current: revision(changed, "b") }), now)[1],
        "Not changed by the machine, but its image is not the file it was read from", "an image changed on disk is not the same");
    assert.equal(tooltipLines(drive(false, { stale: true, current: null }), now)[1], "Not changed by the machine; its image is gone");
    assert.ok(tooltipLines(drive(false, { readOnly: "file" }), now).some(line => line.includes("Read-only file: Save As saves the disk under another name")));
    assert.ok(tooltipLines(drive(false, { archive: "Games" }), now).some(line => line.includes("In the archive Games: Save makes this machine's own copy")));
    assert.ok(tooltipLines(drive(false, { archive: "Games", readOnly: "archive" }), now).some(line => line.includes("In the archive Games: Save As")));
    assert.ok(tooltipLines(drive(false, { readOnly: "library" }), now).some(line => line.includes("In a read-only library: Save As saves the disk somewhere else")));
    assert.ok(tooltipLines(drive(false, {}, true), now).some(line => line.includes("Locked: the machine cannot write it")));
});

test("guest write protection and host image read-only state are independent and both visible", () => {
    const locked = drive(false, { readOnly: "file" }, true);
    assert.equal(hasGuestWriteProtection(locked), true);
    assert.equal(summary(locked), "work.woz · track 17 sector 4 · write-protected · read-only image · writing");
    const lines = tooltipLines(locked);
    assert.ok(lines.some(line => line.startsWith("Guest write protection") && line.includes("Locked")));
    assert.ok(lines.some(line => line.startsWith("Host image") && line.includes("Read-only file")));
    assert.match(summary(drive(false, { readOnly: "file", stale: true }, true)), /write-protected · image changed on disk · read-only image/);
    assert.equal(hasGuestWriteProtection({ ...locked, kind: "tapeDrive", operations: ["insert"] }), false);
    assert.equal(hasGuestWriteProtection({ ...locked, kind: "tapeDrive", operations: ["writeProtect"] }), true);
});

test("BBC UEF shows its reported cassette protection without offering a toggle the drive lacks", () => {
    const bbc = (writeProtected: boolean): Device => ({
        id: "cassette", kind: "tapeDrive", name: "Cassette", description: "Cassette recorder", controller: "Serial ULA",
        formats: ["uef"], saveFormats: ["uef"], operations: ["insert", "eject", "record", "save", "keys"],
        tracks: 0, sides: 0, activity: "idle",
        media: { label: "program.uef", format: "UEF", writeProtected, changed: false,
            source: { kind: "image", path: "program.uef", saves: true } }
    });
    const locked = bbc(true);
    assert.equal(hasGuestWriteProtection(locked), true);
    assert.equal(summary(locked), "program.uef · write-protected");
    assert.ok(tooltipLines(locked).some(line => line === "Guest write protection (Locked: the machine cannot write it)"));
    assert.ok(!contextWords(locked, true).some(word => word === "locked" || word === "unlocked"), "there is no toggle to offer");
    const unlocked = bbc(false);
    assert.equal(hasGuestWriteProtection(unlocked), true);
    assert.equal(summary(unlocked), "program.uef");
    assert.ok(tooltipLines(unlocked).some(line => line === "Guest write protection (Unlocked: the machine can write it)"));
    assert.ok(!contextWords(unlocked, true).some(word => word === "locked" || word === "unlocked"));
    assert.equal(iconName(locked), "tape-idle", "a tape still has no lock badge");
});

test("a changed disk says when the recovery journal kept it, and warns when the journal is behind", () => {
    const now = new Date(2026, 10, 14, 11, 0);
    const kept = new Date(2026, 10, 14, 10, 52).toISOString();
    const withRecovery = (recovery: MediaRecovery, changed = true): Device => ({ ...drive(changed), media: { ...drive(changed).media!, recovery } });

    // Kept, and kept mid-write: said in the tooltip, with no warning.
    const upToDate = withRecovery({ lastCheckpoint: kept, behind: false });
    assert.equal(mark(upToDate), "changed");
    assert.match(tooltipLines(upToDate, now).find(line => line.startsWith("Kept")) ?? "", /^Kept for recovery at .*10:52.* today$/);
    assert.match(tooltipLines(withRecovery({ lastCheckpoint: kept, behind: false, midWrite: true }), now).join("\n"),
        /Kept for recovery at .*10:52.* today, caught while the drive was writing/);

    // Behind: the row warns, the summary says so, and the tooltip says why and what is kept.
    const failing = withRecovery({ lastCheckpoint: kept, behind: true, problem: "There is not enough space on the disk." });
    assert.equal(mark(failing), "behind");
    assert.equal(summary(failing), "work.woz · track 17 sector 4 · recovery behind · writing");
    assert.match(tooltipLines(failing, now).join("\n"),
        /Recovery behind: the journal could not be written: There is not enough space on the disk\. Changes up to .*10:52.* today are kept; later ones would be lost if Retrocore stopped unexpectedly/);
    assert.match(tooltipLines(withRecovery({ lastCheckpoint: null, behind: true }), now).join("\n"),
        /Recovery behind: checkpoints are late\. The changes would be lost if Retrocore stopped unexpectedly/);

    // A conflict still marks as one, and an unchanged disk says nothing of recovery.
    assert.equal(mark({ ...failing, media: { ...failing.media!, source: { ...failing.media!.source!, stale: true } } }), "conflict");
    const same = withRecovery({ lastCheckpoint: null, behind: true }, false);
    assert.equal(mark(same), undefined);
    assert.ok(!tooltipLines(same, now).some(line => line.startsWith("Recovery") || line.startsWith("Kept")));
});

test("the menus offer Save for a changed disk, a Save that will ask for a changed image, and Save As for a read-only one", () => {
    assert.deepEqual(contextWords(drive(false), true), ["device", "loaded", "insert", "replace", "eject", "unlocked", "revert", "save"]);
    assert.ok(contextWords(drive(true), true).includes("changed"));
    assert.ok(contextWords(drive(true, { stale: true }), true).includes("changedStale"));
    assert.ok(contextWords(drive(false, { stale: true }), true).includes("changedStale"), "a disk whose image changed saves over it");
    assert.ok(contextWords(drive(false, { stale: true, current: null }), true).includes("changedStale"), "or writes it again");
    assert.ok(contextWords(drive(true, { readOnly: "file" }), true).includes("changedReadOnly"));
    assert.ok(contextWords(drive(true, { kind: "built", saves: false }), true).includes("changedReadOnly"), "a built disk saves as");
    assert.ok(contextWords(drive(true, {}, true), true).includes("locked"));
    assert.deepEqual(contextWords(drive(false), false), ["device", "loaded", "insert", "replace", "eject", "unlocked"], "off, nothing to save");
    assert.deepEqual(contextWords(drive(true), false), ["device", "loaded", "insert", "replace", "eject", "unlocked", "revert", "save", "changed"],
        "off, a disk the last run kept saves and reverts");
    assert.ok(!contextWords({ ...drive(false), media: null }, true).includes("replace"), "an empty drive inserts instead");
});

test("Replace Media is registered and visible inline and in the loaded drive menu, while Insert stays on empty drives", () => {
    const manifest = JSON.parse(readFileSync(path.resolve(__dirname, "../../package.json"), "utf8")) as {
        contributes: {
            commands: { command: string; title: string }[];
            menus: { "view/item/context": { command: string; when: string; group: string }[] };
        };
    };
    assert.equal(manifest.contributes.commands.find(command => command.command === "retrocore.device.replace")?.title, "Replace Media...");
    const menus = manifest.contributes.menus["view/item/context"];
    assert.ok(menus.some(item => item.command === "retrocore.device.replace" && item.group === "inline@1" && item.when.includes("replace")));
    assert.ok(menus.some(item => item.command === "retrocore.device.replace" && item.group === "2_media@1" && item.when.includes("replace")));
    assert.ok(menus.some(item => item.command === "retrocore.device.insert" && item.group === "inline@1" && item.when.includes("empty")));
    assert.ok(menus.some(item => item.command === "retrocore.device.insert" && item.group === "2_media@1" && item.when.includes("empty")));
});

test("a drive that makes blank media offers to create a blank image while on or off", () => {
    const profile: Device = {
        id: "profile", kind: "blockStorage", name: "ProFile", description: "Lisa ProFile", controller: "parallel port",
        formats: ["image", "dc42"], saveFormats: ["image", "dc42"], operations: ["insert", "eject", "save"],
        tracks: 0, sides: 0, media: null, activity: "idle", mountGeneration: 3,
        blanks: [{ id: "5MB", label: "5 MB", description: "", formats: ["dc42", "image"], fileSystem: null, size: null }]
    };
    assert.ok(contextWords(profile, true).includes("newBlank"));
    assert.ok(contextWords({ ...profile, mountGeneration: 0 }, false).includes("newBlank"), "an empty off drive has a token");
    assert.ok(!contextWords({ ...profile, blanks: null }, false).includes("newBlank"), "a drive that makes none");
    assert.ok(!contextWords({ ...profile, mountGeneration: undefined }, true).includes("newBlank"), "nothing to check the mount by");
    const tape: Device = { ...profile, id: "cassette", kind: "tapeDrive", blanks: [{ ...profile.blanks![0], id: "tape", formats: ["cas"], creation: "record" }] };
    assert.ok(contextWords(tape, true).includes("newBlank"), "a blank tape while the machine runs");
    assert.ok(!contextWords(tape, false).includes("newBlank"), "a tape cannot record while the machine is off");
    const insertedTape: Device = { ...tape, blanks: [{ ...tape.blanks![0], creation: "insert" }] };
    assert.ok(contextWords(insertedTape, false).includes("newBlank"), "an inserted blank can be prepared while off");
});

test("a Datasette's keys show while the machine runs; a tape drive without them records to a file instead", () => {
    const deck: Device = {
        ...drive(false), id: "cassette1", kind: "tapeDrive", name: "Cassette #1", formats: ["tap", "wav"],
        saveFormats: ["tap", "wav"], operations: ["insert", "eject", "record", "save", "keys"]
    };
    assert.ok(hasTapeKeys(deck));
    const words = contextWords(deck, true);
    for (const word of ["recordKey", "play", "stop", "rewind", "save"]) assert.ok(words.includes(word), word);
    assert.ok(!words.includes("record"), "RECORD goes down on the tape in the deck, with no file to name");
    assert.ok(!contextWords({ ...deck, media: null }, true).includes("play"), "no keys to press with no tape");
    assert.deepEqual(contextWords(deck, false).filter(word => ["recordKey", "play"].includes(word)), [], "nor while the machine is off");

    const recorder: Device = { ...deck, operations: ["insert", "eject", "record", "save"] };
    assert.ok(!hasTapeKeys(recorder), "a recorder that saves has no keys unless it says so");
    assert.ok(contextWords(recorder, true).includes("record"));
    assert.ok(!contextWords(recorder, true).includes("play"));
});

test("a recording is a changed tape: marked, saved and asked about as a changed disk is, with no lock", () => {
    // A TRS-80's recorder, part way through CSAVE to program.cas.
    const cas = path.resolve(path.sep, "tapes", "program.cas");
    const recorder: Device = {
        id: "cassette", kind: "tapeDrive", name: "Cassette", description: "Cassette recorder, 500 baud", controller: "the cassette port",
        formats: ["cas"], saveFormats: ["cas"], operations: ["insert", "eject", "record", "save"], tracks: 0, sides: 0,
        media: {
            label: cas, format: "CAS", writeProtected: false, changed: true, generation: 9,
            source: { kind: "image", path: cas, saves: true, readOnly: null, stale: false },
            recovery: { lastCheckpoint: null, behind: false }
        },
        activity: "writing"
    };
    assert.equal(mark(recorder), "changed", "● as a changed disk has");
    assert.equal(iconName(recorder), "tape-writing", "a tape has no lock badge");
    const words = contextWords(recorder, true);
    for (const word of ["record", "eject", "save", "changed", "revert"]) assert.ok(words.includes(word), word);
    for (const word of ["recordKey", "play", "locked", "unlocked"]) assert.ok(!words.includes(word), word);
    assert.ok(!tooltipLines(recorder, new Date()).some(line => /lock/i.test(line)), "nor a lock in its tooltip");

    // Its file changed on disk since the recording started, as another program wrote there.
    assert.equal(mark({ ...recorder, media: { ...recorder.media!, source: { ...recorder.media!.source!, stale: true } } }), "conflict");
    assert.ok(contextWords({ ...recorder, media: { ...recorder.media!, source: { ...recorder.media!.source!, stale: true } } }, true)
        .includes("changedStale"));

    const leave = leaveQuestion("program.cas", "Cassette", "ejecting it from Cassette", undefined, "tape");
    assert.equal(leave.message, "Save the changes to program.cas before ejecting it from Cassette?");
    assert.equal(leave.detail, "The machine recorded onto the tape in Cassette, and the recording is not saved.");
    assert.deepEqual(leave.buttons, ["Save", "Save As...", "Discard"]);

    // The stop notice counts it as a tape, and the journal keeps it.
    assert.deepEqual(unsavedDisks([recorder], true), { kept: ["program.cas"], lost: [] });
    assert.equal(unsavedTapes([recorder, drive(true), drive(false)]), 1);
    assert.equal(unsavedTapes([recorder], true), 1, "the journal keeps it");
    // A changed tape the deck ejected, as when a build's tape took its place, is a tape too, and kept.
    const ejectedTape = { id: "k-old.cas", label: "old.cas", format: "CAS", why: "ejected" as const, when: "", changed: true };
    const deck = { ...recorder, media: null, ejected: [ejectedTape] };
    assert.deepEqual(unsavedDisks([deck], true), { kept: ["old.cas"], lost: [] });
    assert.equal(unsavedTapes([deck]), 1);
    assert.equal(unsavedTapes([deck], true), 1);
    assert.equal(stoppedMessage("Model I", ["program.cas"], [], 1),
        "Model I stopped with 1 tape not saved: program.cas. It is kept, still changed, for its next launch.");
    assert.equal(stoppedMessage("Model I", ["program.cas", "work.dsk"], [], 1),
        "Model I stopped with 2 disks and tapes not saved: program.cas, work.dsk. They are kept, still changed, for its next launch.");
});

test("Discard asks about the disks kept now, again when the journal changed meanwhile, and lets nothing go unasked", async () => {
    // The machine ran again while the first question was open: that answer lets nothing go, and the newer disks are asked about.
    const journals = [{ disks: ["work.woz"], revision: "a" }, { disks: ["work.woz", "game.woz"], revision: "b" }];
    const asked: string[][] = [];
    const resolved: string[] = [];
    const outcome = await discardKept(async () => journals.shift(), async disks => { asked.push(disks); return true; },
        async revision => { resolved.push(revision); return revision === "a" ? { outcome: "changed" } : {}; });
    assert.equal(outcome, "discarded");
    assert.deepEqual(asked, [["work.woz"], ["work.woz", "game.woz"]]);
    assert.deepEqual(resolved, ["a", "b"]);

    // No to the question: nothing is resolved.
    let sent = false;
    assert.equal(await discardKept(async () => ({ disks: ["work.woz"], revision: "a" }), async () => false, async () => { sent = true; return {}; }), "kept");
    assert.equal(sent, false);
    assert.equal(await discardKept(async () => undefined, async () => true, async () => ({})), "none");
});

test("Save All saves each kept disk while the machine is the one asked about, and stops at the first not saved", async () => {
    const kept = (id: string, ejected: string[] = []): Device => ({
        ...drive(true), id, media: { ...drive(true).media!, kept: true },
        ejected: ejected.map(item => ({ id: item, label: image, format: "WOZ", why: "ejected" as const, when: "", changed: true }))
    });
    const devices = [kept("disk0", ["k-1"]), { ...drive(false), id: "disk1" }, kept("disk2")];
    const saved: string[] = [];
    assert.equal(await saveAllKept(devices, () => true, async (id, ejected) => { saved.push(ejected ?? id); return true; }), true);
    assert.deepEqual(saved, ["disk0", "k-1", "disk2"], "the unchanged disk is left alone");

    // A question cancelled: the disks after it stay kept.
    saved.length = 0;
    assert.equal(await saveAllKept(devices, () => true, async (id, ejected) => { saved.push(ejected ?? id); return false; }), false);
    assert.deepEqual(saved, ["disk0"]);

    // Another machine chosen meanwhile: nothing more is saved to this one's images.
    saved.length = 0;
    let shown = true;
    assert.equal(await saveAllKept(devices, () => shown, async (id, ejected) => { saved.push(ejected ?? id); shown = false; return true; }), false);
    assert.deepEqual(saved, ["disk0"]);
});

test("a machine that is off asks before it lets a changed disk go, as Undo cannot put it back", () => {
    const revert = letGoQuestion("Drive 1", "revert", image);
    assert.equal(revert.message, "Revert the disk in Drive 1 to work.woz?");
    assert.deepEqual(revert.buttons, ["Revert"]);
    assert.match(letGoQuestion("Drive 1", "discard", image).detail, /^work\.woz\. .*Undo/);
    assert.equal(letGoQuestion("Drive 1", "discard", image).message, "Discard work.woz ejected from Drive 1?");
});

test("a drive opens for a disk the machine just ejected, and not again for one already seen", () => {
    const kept = (id: string) => ({ id, label: "work.woz", format: "WOZ", why: "ejected" as const, when: "", changed: true });
    const first = { ...drive(false), id: "disk1", ejected: [kept("k-1")] };
    const empty = { ...drive(false), id: "disk2" };
    assert.deepEqual(newlyEjected([first, empty], new Set()), [first]);
    assert.deepEqual(newlyEjected([first, empty], new Set(["k-1"])), [], "a drive closed since stays closed");
    const second = { ...first, ejected: [kept("k-1"), kept("k-2")] };
    assert.deepEqual(newlyEjected([second, empty], new Set(["k-1"])), [second], "another disk opens it again");
});

test("ejected feedback names the retained disk, not its mounted replacement, and names a separate Undo destination", () => {
    const old = path.resolve(path.sep, "disks", "old.woz");
    const replacement = path.resolve(path.sep, "disks", "replacement.woz");
    const kept = { id: "k-old", label: old, format: "WOZ", why: "ejected" as const, when: "", changed: true };
    const device = { ...drive(false), media: { ...drive(false).media!, label: replacement }, ejected: [kept] };
    assert.equal(mediaLabel(device), "replacement.woz");
    assert.equal(mediaLabel(device, kept.id), "old.woz");
    assert.equal(mediaLabel(device, "k-missing"), undefined, "an unknown ejected id never names the mounted replacement");
    assert.equal(ejectedMediaLabel(device, kept.id, "old.woz", replacement), "old.woz", "a captured ejected label wins over a later destination");
    assert.equal(ejectedSaveTitle("Drive 1", kept), "Save old.woz ejected from Drive 1 as (a file it replaces is kept as a backup)");
    assert.equal(keptLabel({ ...kept, label: "" }), "WOZ");
    assert.equal(savedMessage("old.woz", "Drive 1", false, true), "$(check) Saved old.woz ejected from Drive 1");
    assert.equal(savedMessage(image, "Drive 1", false), `$(check) Saved ${image} from Drive 1`, "mounted feedback keeps its existing input");
    assert.equal(savedMessage("old.woz", "Drive 1", true, true, "new.woz"),
        "$(check) Saved old.woz ejected from Drive 1 to new.woz; the version it replaced is kept");
    assert.equal(discardedMessage("Drive 1", "old.woz", true), "Discarded the changes to old.woz ejected from Drive 1.");
    assert.equal(undoMessage("old.woz", "the ejected disks in Drive 1"), "Restored old.woz to the ejected disks in Drive 1.");
    assert.equal(undoMessage("old.woz", "Drive 1", "replacement.woz"),
        "Restored old.woz to Drive 1. replacement.woz was discarded; Undo puts it back.");
    assert.equal(insertedMessage("old.woz", "Drive 1", "replacement.woz", "insertAgain"),
        "Put old.woz back in Drive 1. replacement.woz was discarded; Undo puts it back.");
});

test("only Insert Again says the old medium was put back; New Blank Image omits that toast", () => {
    assert.equal(insertedMessage("old.woz", "Drive 1", undefined, "createBlank"), undefined);
    assert.equal(insertedMessage("old.woz", "Drive 1", "outgoing.woz", "createBlank"), undefined);
    assert.equal(insertedMessage("old.woz", "Drive 1", undefined, "insert"), undefined);
    assert.equal(insertedMessage("old.woz", "Drive 1"), undefined, "an unspecified action is not Insert Again");
    assert.equal(insertedMessage("old.woz", "Drive 1", undefined, "insertAgain"), "Put old.woz back in Drive 1.");
});

test("the questions a save asks say what is off and offer the way out", () => {
    assert.equal(lossless(drive(false)), "woz");
    assert.equal(lossless({ ...drive(false), saveFormats: ["jv3", "dmk", "dsk", "jv1"] }), "dmk");
    const st = drive(false);
    assert.equal(lossless({ ...st, saveFormats: ["st", "stx", "dmk"] }), "dmk");
    assert.ok(st.media);
    assert.equal(lossless({ ...st, media: { ...st.media, format: "STX" }, saveFormats: ["st", "stx", "dmk"] }), "stx");
    assert.equal(lossless({ ...drive(false), saveFormats: ["po", "2mg"] }), "2mg");

    const lossy = lossyQuestion("games.dsk", "Drive 1", "DSK", ["Track 3 does not read as 16 sectors."], "woz");
    assert.equal(lossy.message, "games.dsk can't hold the disk in Drive 1 as it is");
    assert.deepEqual(lossy.buttons, ["Save as WOZ...", "Save Anyway"]);
    assert.match(lossy.detail, /• Track 3 does not read as 16 sectors\.\n\nA \.woz keeps all of it\. Saving anyway/);
    assert.deepEqual(lossyQuestion("a.dsk", "Drive 1", "DSK", [], undefined).buttons, ["Save Anyway"]);

    const now = new Date(2026, 10, 14, 11, 0);
    const conflict = conflictQuestion("work.woz", "Drive 1", revision("2026-11-14T10:02:00Z"), revision("2026-11-14T10:52:00Z", "b"), now);
    assert.equal(conflict.message, "work.woz changed on disk after Drive 1 read it");
    assert.deepEqual(conflict.buttons, ["Save As...", "Overwrite"]);
    assert.equal(conflict.proceed, "Overwrite");
    assert.match(conflict.detail, /kept as a backup/);
    assert.deepEqual(conflictQuestion("work.woz", "Drive 1", revision("x"), null).buttons, ["Save There Again", "Save As..."]);
    assert.deepEqual(conflictQuestion("copy.woz", "Drive 1", null, revision("x")).buttons, ["Save As...", "Replace"]);
    assert.equal(conflictQuestion("copy.woz", "Drive 1", null, revision("x")).proceed, "Replace");

    const occupiedRecording = recordingConflictQuestion("program.tap", "Cassette", revision("x"));
    assert.equal(occupiedRecording.message, "program.tap already exists");
    assert.match(occupiedRecording.detail, /new recording.*blank tape image.*Replace/);
    assert.deepEqual(occupiedRecording.buttons, ["Replace"]);
    assert.deepEqual(recordingConflictQuestion("program.tap", "Cassette", null).buttons, ["Record Here"]);

    const file = readOnlyQuestion("system.po", "3.5 drive 2", "PO", "file");
    assert.equal(file.message, "system.po is a read-only file");
    assert.deepEqual(file.buttons, ["Save As...", "Make Writable and Save"]);
    assert.deepEqual(readOnlyQuestion("old.imd", "Drive 0", "IMD", "format").buttons, ["Save As..."]);
    const library = readOnlyQuestion("master.dsk", "Drive 1", "DSK", "library");
    assert.equal(library.message, "master.dsk is in a read-only library");
    assert.deepEqual(library.buttons, ["Save As..."], "nothing is written into a read-only library");
    const archive = readOnlyQuestion("master.dsk", "Drive 1", "DSK", "archive");
    assert.equal(archive.message, "master.dsk is in an archive");
    assert.deepEqual(archive.buttons, ["Save As..."], "a machine with no folder has nowhere for its own copy");
    assert.equal(readOnlyQuestion(undefined, "Drive 1", undefined, "noImage").message, "The disk in Drive 1 has no image of its own");

    assert.equal(savedMessage("work.woz", "Drive 1", true), "$(check) Saved work.woz from Drive 1; the version it replaced is kept");
    assert.equal(savedMessage("new.woz", "Drive 1", false), "$(check) Saved new.woz from Drive 1");
});

test("what a disk changed reads as the image's units, in the tooltip, the eject question and the revert note", () => {
    const sectors = { unit: "sector" as const, count: 14, summary: "tracks 17-18" };
    const blocks = { unit: "block" as const, count: 3, summary: "blocks 7-8, 200" };
    assert.equal(changeWords(sectors), "14 sectors on tracks 17-18");
    assert.equal(changeWords(blocks), "3 blocks: 7-8, 200");
    assert.equal(changeWords({ unit: "block", count: 1, summary: "block 9" }), "1 block: 9");
    assert.equal(changeWords({ unit: "sector", count: 0, summary: "" }), undefined, "nothing changed says nothing");
    assert.equal(changeWords(null), undefined);
    assert.equal(tooltipLines(drive(true), new Date(), "14 sectors on tracks 17-18")[1], "Changed: 14 sectors on tracks 17-18, not saved to the image");

    const leave = leaveQuestion("work.woz", "Drive 1", "ejecting it from Drive 1", "14 sectors on tracks 17-18");
    assert.equal(leave.message, "Save the changes to work.woz before ejecting it from Drive 1?");
    assert.equal(leave.detail, "The machine changed 14 sectors on tracks 17-18.");
    assert.deepEqual(leave.buttons, ["Save", "Save As...", "Discard"]);
    assert.match(leaveQuestion("a.dsk", "Drive 1", "ejecting it", undefined).detail, /since it was read/);

    assert.equal(revertedMessage("Drive 1", "work.woz", sectors), "Reverted Drive 1 to work.woz; 14 changed sectors were dropped.");
    assert.equal(revertedMessage("Drive 1", "work.woz", { unit: "block", count: 1, summary: "block 9" }), "Reverted Drive 1 to work.woz; 1 changed block was dropped.");
    assert.equal(revertedMessage("Drive 1", "work.woz", undefined), "Reverted Drive 1 to work.woz; its changes were dropped.");
    assert.equal(stoppedMessage("Apple IIe", [], ["work.woz", "prodos.2mg"]),
        "Apple IIe stopped with 2 disks not saved: work.woz, prodos.2mg. Their changes were not kept.");
    assert.equal(stoppedMessage("Apple IIe", ["work.woz"], []),
        "Apple IIe stopped with 1 disk not saved: work.woz. It is kept, still changed, for its next launch.");
    assert.equal(crashedMessage("Apple IIe", [path.join(path.sep, "disks", "work.woz"), "prodos.2mg"], undefined),
        "Apple IIe did not stop cleanly. 2 disks had changes not saved: work.woz, prodos.2mg.");
    assert.match(crashedMessage("Apple IIe", ["work.woz"], new Date(2026, 10, 14, 10, 52).toISOString(), new Date(2026, 10, 14, 11, 0)),
        /^Apple IIe did not stop cleanly\. 1 disk had changes not saved: work\.woz, the last kept at .+ today\.$/);
    const discard = discardKeptQuestion("Apple IIe", ["work.woz"]);
    assert.equal(discard.message, "Discard the changes to the disk Apple IIe kept?");
    // A kept recording is a tape, in the crash notice and the question before it is let go.
    assert.equal(crashedMessage("TRS-80 Model I", ["game.cas"], undefined, undefined, 1),
        "TRS-80 Model I did not stop cleanly. 1 tape had changes not saved: game.cas.");
    assert.equal(crashedMessage("TRS-80 Model I", ["game.cas", "data.dmk"], undefined, undefined, 1),
        "TRS-80 Model I did not stop cleanly. 2 disks and tapes had changes not saved: game.cas, data.dmk.");
    assert.equal(discardKeptQuestion("TRS-80 Model I", ["game.cas"], 1).message, "Discard the changes to the tape TRS-80 Model I kept?");
    assert.equal(discardKeptQuestion("TRS-80 Model I", ["a.cas", "b.cas"], 2).message, "Discard the changes to 2 tapes TRS-80 Model I kept?");
    assert.deepEqual(discard.buttons, ["Discard"]);
    assert.deepEqual([mediaNoun(1), mediaNoun(1, 1), mediaNoun(2), mediaNoun(2, 1)], ["disk", "tape", "disks", "disks and tapes"]);
    // A sentence about kept media as a kind names them in the plural, one or many.
    assert.deepEqual([mediaKind(1), mediaKind(1, 1), mediaKind(3, 3), mediaKind(2, 1)], ["disks", "tapes", "tapes", "disks and tapes"]);
    assert.equal(summary({ ...drive(true), media: { ...drive(true).media!, kept: true }, activity: "idle", head: undefined }),
        "work.woz · kept from the last run");
    assert.equal(stoppedMessage("Apple IIe", ["work.woz"], ["hello.dsk"]),
        "Apple IIe stopped with 2 disks not saved: work.woz, hello.dsk. work.woz is kept, still changed, for its next "
            + "launch; the changes to hello.dsk were not kept.");

    // What a stopping machine takes with it: changed disks in drives that save, and changed disks the machine ejected.
    const ejected = (label: string, changed: boolean) => ({ id: `k-${label}`, label, format: "2MG", why: "ejected" as const, when: "", changed });
    assert.deepEqual(unsavedDisks([drive(false), drive(true)]), { kept: [], lost: ["work.woz"] });
    assert.deepEqual(unsavedDisks([drive(true)], true), { kept: ["work.woz"], lost: [] }, "the journal keeps a disk from an image");
    assert.deepEqual(unsavedDisks([drive(true, { kind: "built", saves: false })], true), { kept: [], lost: ["work.woz"] },
        "a disk the launch built is built again, not kept");
    assert.deepEqual(unsavedDisks([{ ...drive(true), operations: ["writeProtect", "save"] }], true), { kept: [], lost: ["work.woz"] },
        "a disk in a drive that takes no inserts cannot go back");
    assert.deepEqual(unsavedDisks([{ ...drive(false), ejected: [ejected(path.resolve(path.sep, "a.2mg"), true), ejected("b.2mg", false)] }]),
        { kept: [], lost: ["a.2mg"] });
    assert.deepEqual(unsavedDisks([{ ...drive(true), operations: ["insert", "eject"] }]), { kept: [], lost: [] },
        "a drive that cannot save has nothing to lose to a stop");
});

test("a running session marks the changed disks its journal does not keep, before Stop loses them", () => {
    const image = drive(true);
    const built = drive(true, { kind: "built", saves: false });
    const fixed: Device = { ...drive(true), operations: ["writeProtect", "save"] };
    const clean = drive(false);
    markUnkept([image, built, fixed, clean], true);
    assert.equal(image.media?.unkept, false, "the journal keeps a disk from an image");
    assert.equal(built.media?.unkept, true, "a disk the launch built is not kept");
    assert.equal(fixed.media?.unkept, true, "nor one in a drive that takes no inserts");
    assert.equal(clean.media?.unkept, undefined, "a disk with no changes has nothing to lose");
    assert.equal(mark(image), "changed");
    assert.equal(mark(built), "unkept");
    assert.equal(summary(built), "work.woz · track 17 sector 4 · not kept for recovery · writing");
    assert.ok(tooltipLines(built).some(line => line.startsWith("Not kept for recovery")));
    assert.ok(!tooltipLines(image).some(line => line.startsWith("Not kept for recovery")));

    // A session that keeps no journal keeps none of them.
    const none = drive(true);
    markUnkept([none], false);
    assert.equal(mark(none), "unkept");
    const both = drive(true, { stale: true });
    markUnkept([both], false);
    assert.equal(both.media?.unkept, true);
    assert.equal(mark(both), "conflict", "an image changed on disk still says so first");
});

test("a disk with an image can be reverted, and one the machine ejected says when it left", () => {
    assert.ok(contextWords(drive(false), true).includes("revert"));
    assert.ok(!contextWords(drive(false, { kind: "built", saves: false }), true).includes("revert"), "a built disk has no image");
    assert.ok(!contextWords(drive(false), false).includes("revert"), "nor while the machine is off");
    const now = new Date(2026, 10, 14, 11, 0);
    const kept = { id: "k-1", label: image, format: "2MG", why: "ejected" as const, when: new Date(2026, 10, 14, 10, 41).toISOString(), changed: true };
    assert.match(keptSummary(kept, now), /^work\.woz · .*10:41.* today · ejected by the machine$/);
});

test("a tape says what it holds, and warns when the machine's ROM cannot read it", () => {
    const tape = (contents?: string, warning?: string): Device => ({
        id: "cassette", kind: "tapeDrive", name: "Cassette", description: "Cassette recorder, 500 baud", controller: "the cassette port",
        formats: ["cas"], saveFormats: [], operations: ["insert", "eject", "record"], tracks: 0, sides: 0,
        media: { label: path.resolve(path.sep, "tapes", "elizal1r.cas"), format: "CAS", writeProtected: true, changed: false, contents, warning },
        activity: "idle", transport: { motor: false, mode: "playing", position: 0, length: 2048 }
    });
    const warning = "This tape was recorded by Level I BASIC (250 baud); Level II can't read it. Switch the ROM to Level I.";
    const wrong = tape("Level I tape (250 baud)", warning);
    assert.equal(summary(wrong), "elizal1r.cas · Level I tape (250 baud), which this ROM can't read · 0 of 2,048 bytes");
    assert.deepEqual(tooltipLines(wrong).slice(1, 3), ["Level I tape (250 baud)", `⚠ ${warning}`]);
    assert.equal(mark(wrong), "unreadable");
    const right = tape("Level II BASIC program (500 baud)");
    assert.equal(summary(right), "elizal1r.cas · Level II BASIC program (500 baud) · 0 of 2,048 bytes");
    assert.equal(mark(right), undefined);
    assert.equal(summary(tape()), "elizal1r.cas · 0 of 2,048 bytes", "a tape of unknown format says nothing of it");
    assert.equal(tooltipLines(tape()).some(line => line.startsWith("⚠")), false);
});

test("a printer says its file and what it wrote, or what it holds for one, and a file it could not write", () => {
    const listing = path.resolve(path.sep, "out", "listing.txt");
    const printer = (file: boolean, held: number, written: number, warning?: string): Device => ({
        id: "printer", kind: "printer", name: "Printer", description: "Centronics parallel printer", controller: "the PIO",
        formats: [], saveFormats: ["txt", "prn"], operations: ["record", "eject"], tracks: 0, sides: 0,
        media: file ? { label: listing, format: "TXT", writeProtected: false, changed: false, warning } : null,
        activity: "idle", output: { held, written }
    });
    const none = printer(false, 1, 0);
    assert.equal(form(none), "output", "a port whose output only goes to a file has no paper to show");
    assert.deepEqual(themeIcon(none), { id: "output", color: undefined });
    assert.equal(form({ ...none, kind: "serialPort" }), "serial");
    assert.deepEqual(themeIcon({ ...none, kind: "serialPort", activity: "writing" }), { id: "plug", color: "charts.red" });
    assert.equal(summary(none), "no file · 1 byte held");
    assert.deepEqual(tooltipLines(none), ["No file: what the machine sends is held until Record to... names one", "Held: 1 byte"]);
    assert.deepEqual(contextWords(none, true), ["device", "empty", "record"]);

    const paged: Device = { ...none, operations: ["record", "eject", "nextPage"] };
    assert.equal(iconName(paged), "printer-empty");
    assert.equal(themeIcon(paged), undefined, "a printer with paper has its own picture");
    assert.equal(iconName({ ...paged, media: printer(true, 0, 0).media }), "printer-idle", "a printer has no lock");
    assert.deepEqual(contextWords(paged, true), ["device", "empty", "record", "nextPage"], "a dot matrix printer's paper can be moved");
    assert.deepEqual(contextWords(paged, false), ["device", "empty"]);

    const writing = printer(true, 0, 4096);
    assert.equal(summary(writing), "listing.txt · 4,096 bytes written");
    assert.deepEqual(tooltipLines(writing), [`${listing} (TXT)`, "Written: 4,096 bytes"], "no lock or image lines");
    assert.equal(mark(writing), undefined);
    assert.deepEqual(contextWords(writing, true), ["device", "loaded", "record", "eject"]);

    const failed = printer(true, 2, 0, "The file could not be written (disk full).");
    assert.equal(summary(failed), "listing.txt · 0 bytes written · 2 bytes held");
    assert.equal(tooltipLines(failed)[1], "⚠ The file could not be written (disk full).");
    assert.equal(mark(failed), "unwritable");
});

test("a serial port the host sends into offers Send File... while running, and says what waits or why it cannot", () => {
    const port = (input: { pending: number; refusal: string | null }): Device => ({
        id: "rs232", kind: "serialPort", name: "RS-232 Pak", description: "Deluxe RS-232 Program Pak", controller: "6551 ACIA",
        formats: [], saveFormats: ["txt", "bin"], operations: ["record", "eject", "send"], tracks: 0, sides: 0,
        media: null, activity: "idle", output: { held: 0, written: 0 }, input
    });
    const ready = port({ pending: 0, refusal: null });
    assert.deepEqual(contextWords(ready, true), ["device", "empty", "record", "send", "terminal"]);
    assert.deepEqual(contextWords(ready, false), ["device", "empty"], "off, nothing receives it");
    assert.equal(summary(ready), "no file");

    const sending = port({ pending: 1234, refusal: null });
    assert.deepEqual(contextWords(sending, true), ["device", "empty", "record", "send", "stopSending", "terminal"]);
    assert.equal(summary(sending), "no file · sending 1,234 characters");
    assert.equal(tooltipLines(sending).at(-1), "Sending: 1,234 characters waiting");
    assert.equal(summary(port({ pending: 1, refusal: null })), "no file · sending 1 character");

    const refusing = port({ pending: 0, refusal: "The serial I/O port has a printer's cable." });
    assert.deepEqual(contextWords(refusing, true), ["device", "empty", "record", "terminal"], "its terminal still shows what it sends");
    assert.equal(tooltipLines(refusing).at(-1), "Takes nothing from the host: The serial I/O port has a printer's cable.");
});

test("Send File... offers text first for a text file's extension, and bytes first for any other", () => {
    assert.equal(looksLikeText("listing.TXT"), true);
    assert.equal(looksLikeText(path.join("progs", "hello.bas")), true);
    assert.equal(looksLikeText("game.bin"), false);
    assert.equal(looksLikeText("README"), false);
});
