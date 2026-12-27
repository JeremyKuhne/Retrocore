// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { test } from "node:test";
import { hasOddVariable, keepResolved, portable, resolveVariables } from "../launchVariables";
import { setupConfiguration, setupFromConfiguration } from "../startFlow";

test("a launch configuration becomes the setup Start Machine would make", () => {
    assert.deepEqual(setupFromConfiguration({ machine: "apple2", model: "iiplus", ramKilobytes: 32, slot0: "languageCard", debugFile: "x.dbg" }),
        { machineId: "apple2-iiplus", kind: "machine", options: { ramKilobytes: 32 } }, "the default slot 0 and the debug file are left out");
    assert.deepEqual(setupFromConfiguration({ machine: "trs80-model1", source: "C:\\a.asm" }),
        { machineId: "trs80-model1-level2", kind: "source", path: "C:\\a.asm", options: {} });
    assert.deepEqual(setupFromConfiguration({ machine: "apple2", source: "C:\\a.s", dos: "3.3" })?.kind, "dosSource");
    assert.equal(setupFromConfiguration({ machine: "pdp10" }), undefined);

    // Disks and tapes it starts with are what it runs, and a Color Computer's disks bring their controller.
    assert.deepEqual(setupFromConfiguration({ machine: "apple2", diskImage: "C:\\dos.dsk" }),
        { machineId: "apple2-iie-enhanced", kind: "disk", path: "C:\\dos.dsk", options: {} });
    assert.deepEqual(setupFromConfiguration({ machine: "pet", cassette1: "C:\\game.tap", snow: true }),
        { machineId: "pet2001-basic2", kind: "tape", path: "C:\\game.tap", options: { snow: true } }, "a PET's tape is in its first Datasette");
    assert.deepEqual(setupFromConfiguration({ machine: "pet", model: "pet2001", program: "C:\\hello.prg" }),
        { machineId: "pet2001", kind: "program", path: "C:\\hello.prg", options: {} });
    assert.deepEqual(setupFromConfiguration({ machine: "coco", disks: ["C:\\a.dsk", "C:\\b.dsk"] }),
        { machineId: "coco2", kind: "disk", path: "C:\\a.dsk", options: { diskController: true } });
    assert.deepEqual(setupFromConfiguration({ machine: "coco", source: "C:\\a.asm", disks: ["C:\\a.dsk"] }),
        { machineId: "coco2", kind: "source", path: "C:\\a.asm", options: { diskController: true } }, "the controller stays when it runs a source");
    assert.deepEqual(setupFromConfiguration({ machine: "coco", disks: ["C:\\a.dsk"], diskController: false })?.options, {},
        "a controller turned off stays off");
    assert.deepEqual(setupFromConfiguration({ machine: "trs80-model1", source: "C:\\a.asm", disks: ["C:\\d.dsk"] })?.options, { diskController: true },
        "the Model I keeps its implied controller as the launch option");
    assert.deepEqual(setupFromConfiguration({ machine: "trs80-model3", model: "4", source: "C:\\a.asm", disks: ["C:\\d.dsk"] })?.options, { diskController: true },
        "the Model 4 keeps its implied controller");
    assert.deepEqual(setupFromConfiguration({ machine: "trs80-model1", diskController: true })?.options, { diskController: true },
        "and an explicit one is kept where the catalog has no such choice");
    const dos32 = setupFromConfiguration({ machine: "apple2", model: "iiplus", source: "C:\\a.s", dos: "3.2" });
    assert.equal(dos32?.dos, "3.2", "a DOS 3.2 source stays one");
    assert.equal(dos32 === undefined ? undefined : setupConfiguration(dos32).dos, "3.2");
    assert.equal(setupFromConfiguration({ machine: "apple2", source: "C:\\a.s", dos: "3.3" })?.dos, undefined);
    assert.deepEqual(setupFromConfiguration({ machine: "trs80-model1", cassette: "C:\\a.cas" }),
        { machineId: "trs80-model1-level2", kind: "tape", path: "C:\\a.cas", options: {} });

    // An Atari's executable and cartridge are what it runs; the cartridge takes BASIC out itself.
    assert.deepEqual(setupFromConfiguration({ machine: "atari800", model: "atari400", executable: "C:\\a.xex", video: "pal" }),
        { machineId: "atari400", kind: "executable", path: "C:\\a.xex", options: { video: "pal" } });
    assert.deepEqual(setupFromConfiguration({ machine: "atari800", cartridge: "C:\\star.rom", basicCartridge: "none" }),
        { machineId: "atari800", kind: "cartridge", path: "C:\\star.rom", options: {} });
    assert.deepEqual(setupFromConfiguration({ machine: "atari800", disks: ["C:\\dos.atr"], basicCartridge: "none" }),
        { machineId: "atari800", kind: "disk", path: "C:\\dos.atr", options: { basicCartridge: "none" } });
    assert.deepEqual(setupFromConfiguration({ machine: "coco", cartridge: "C:\\pack.ccc" }),
        { machineId: "coco2", kind: "cartridge", path: "C:\\pack.ccc", options: {} }, "a ROM pack is a cartridge launch");
});

test("paths inside the workspace are kept as ${workspaceFolder} and come back as they were", () => {
    const workspace = "C:\\Work\\Project";
    const machine = {
        run: { path: "c:\\work\\project\\src\\main.s" },
        machineState: { media: { disk1: { path: "C:\\Work\\Project\\disks\\games.dsk" }, disk2: { path: "C:\\Work\\ProjectOther\\x.dsk" } } },
        name: "C:\\Work\\Project"
    };
    const kept = portable(machine, workspace);
    assert.equal(kept.run.path, "${workspaceFolder}/src/main.s", "case does not matter on Windows");
    assert.equal(kept.machineState.media.disk1.path, "${workspaceFolder}/disks/games.dsk");
    assert.equal(kept.machineState.media.disk2.path, "C:\\Work\\ProjectOther\\x.dsk", "a folder that only starts the same is not inside");
    assert.equal(kept.name, "${workspaceFolder}");
    assert.equal(resolveVariables(kept.machineState.media.disk1.path, "D:\\Elsewhere"), "D:\\Elsewhere/disks/games.dsk");
    assert.equal(portable(machine, undefined), machine, "with no workspace nothing changes");
    assert.equal(portable({ path: "/home/me/project/a.dsk" }, "/home/me/project").path, "${workspaceFolder}/a.dsk");
    assert.equal(portable({ path: "/home/me/Project/a.dsk" }, "/home/me/project").path, "/home/me/Project/a.dsk", "elsewhere, case matters");
});

test("a launch entry read again keeps what only a launch resolves, and takes everything else as it is now", () => {
    const previous = { name: "Run", machine: "apple2", source: "C:\\work\\main.s", ramKilobytes: 48, disks: ["C:\\work\\a.dsk"] };
    const fresh = { name: "Run", machine: "apple2", source: "${file}", ramKilobytes: 32, disks: ["${fileDirname}\\a.dsk"], model: "iiplus" };
    assert.deepEqual(keepResolved(fresh, previous), {
        name: "Run", machine: "apple2", source: "C:\\work\\main.s", ramKilobytes: 32, disks: ["C:\\work\\a.dsk"], model: "iiplus"
    });
    assert.equal(keepResolved({ source: "${file}" }, {}).source, "${file}", "with nothing resolved before, it stays as written");
    assert.equal(keepResolved({ source: "${file}" }, { source: "${file}" }).source, "${file}");
});

test("a launch is saved or started only with variables that a path is written with", () => {
    assert.equal(hasOddVariable({ disks: ["${workspaceFolder}/a.dsk", "${userHome}/b.dsk", "${env:DISKS}/c.dsk"], ramKilobytes: 48 }), false);
    assert.equal(hasOddVariable({ disks: ["/library/a ${command:workbench.action.quit}.dsk"] }), true);
    assert.equal(hasOddVariable("/library/${env:X${command:workbench.action.quit}}.dsk"), true);
    assert.equal(hasOddVariable("/library/Cash $5 {1}.dsk"), false);
});
