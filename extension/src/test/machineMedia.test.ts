// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import * as path from "node:path";
import { existsSync } from "node:fs";
import { mkdtemp, rm, writeFile, mkdir } from "node:fs/promises";
import { tmpdir } from "node:os";
import { test } from "node:test";
import { fallbackMediaFolder, inMediaFolder, machineFileOf, mediaFolder, mirrorAfterStop, saveTarget } from "../machineMedia";

const machine = path.resolve(path.sep, "Machines", "Work", "Work.machine.retrocore");

test("a launch's machine file is a full path, against its folder when it is relative", () => {
    const work = path.resolve(path.sep, "Work");
    assert.equal(machineFileOf({ machineFile: machine }), machine);
    assert.equal(machineFileOf({ machineFile: "Work.machine.retrocore" }, work), path.join(work, "Work.machine.retrocore"));
    assert.equal(machineFileOf({ machineFile: "Work.machine.retrocore", workspaceFolder: machine }, work),
        path.join(machine, "Work.machine.retrocore"), "the configuration's own folder first");
    assert.equal(machineFileOf({ machineFile: "Work.machine.retrocore" }), undefined);
    assert.equal(machineFileOf({}), undefined);
});

test("a machine file's disks and tapes go in its Disks and Tapes folders", () => {
    assert.equal(mediaFolder(machine, "disk"), path.resolve(path.sep, "Machines", "Work", "Disks"));
    assert.equal(mediaFolder(machine, "tape"), path.resolve(path.sep, "Machines", "Work", "Tapes"));
});

test("a blank medium defaults to the workspace, its existing Disks or Tapes folder, or quick-start data", async () => {
    const root = await mkdtemp(path.join(tmpdir(), "retrocore-profile-"));
    try {
        const workspace = path.join(root, "Workspace");
        const data = path.join(root, "Data");
        await mkdir(workspace);
        assert.equal(await fallbackMediaFolder(workspace, data, false), workspace);

        const workspaceDisks = path.join(workspace, "Disks");
        await mkdir(workspaceDisks);
        assert.equal(await fallbackMediaFolder(workspace, data, false), workspaceDisks);
        assert.equal(await fallbackMediaFolder(workspace, data, false, "tape"), workspace, "a tape's folder is Tapes");
        assert.equal(await fallbackMediaFolder(workspace, data, true), path.join(data, "Disks"));
        assert.equal(await fallbackMediaFolder(workspace, data, true, "tape"), path.join(data, "Tapes"));
        assert.equal(await fallbackMediaFolder(undefined, data, true), path.join(data, "Disks"));
        assert.equal(await fallbackMediaFolder(undefined, undefined, false), undefined);
    } finally {
        await rm(root, { recursive: true, force: true });
    }
});

test("Save As offers the medium's own name, in the folder given or beside its image", () => {
    const own = path.resolve(path.sep, "Software", "game.dsk");
    const disks = mediaFolder(machine, "disk");
    assert.equal(saveTarget(own, undefined, disks), path.join(disks, "game.dsk"));
    assert.equal(saveTarget(own, "woz", disks), path.join(disks, "game.woz"));
    assert.equal(saveTarget(own, "woz", undefined), path.resolve(path.sep, "Software", "game.woz"));
    assert.equal(saveTarget(own, undefined, undefined), own);
});

test("a media folder made for a dialog is removed after unless the file chosen is in it", async () => {
    const root = await mkdtemp(path.join(tmpdir(), "retrocore-media-"));
    try {
        const disks = path.join(root, "Disks");
        assert.equal(await inMediaFolder(disks, async () => existsSync(disks) ? "elsewhere" : "missing", () => path.join(root, "x.dsk")), "elsewhere");
        assert.equal(existsSync(disks), false, "made, left empty and not chosen, so removed");

        await inMediaFolder(disks, async () => path.join(disks, "x.dsk"), answer => answer);
        assert.equal(existsSync(disks), true, "the file chosen is in it, and the save that follows writes it");

        await rm(disks, { recursive: true });
        await inMediaFolder(disks, async () => undefined, () => undefined);
        assert.equal(existsSync(disks), false, "cancelled");

        await mkdir(disks);
        await writeFile(path.join(disks, "kept.dsk"), "");
        await inMediaFolder(disks, async () => undefined, () => undefined);
        assert.equal(existsSync(path.join(disks, "kept.dsk")), true, "a folder that was there is left");

        assert.equal(await inMediaFolder(undefined, async () => 7, () => undefined), 7);
    } finally {
        await rm(root, { recursive: true, force: true });
    }
});

test("a stop's mirror request says why the machine's unsaved media were not copied", async () => {
    let asked: unknown;
    assert.equal(await mirrorAfterStop(machine, async (method, args) => { asked = { method, args }; return { outcome: "mirrored" }; }), undefined);
    assert.deepEqual(asked, { method: "retrocore/machines/mirror", args: { machineFile: machine } });
    assert.equal(await mirrorAfterStop(machine, async () => ({ outcome: "foreign", error: "left" })), "left");
    assert.match(await mirrorAfterStop(machine, async () => { throw new Error("no server"); }) ?? "", /not copied.*no server/);
});
