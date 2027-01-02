// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import * as path from "node:path";
import { test } from "node:test";
import { deflateRawSync, gzipSync } from "node:zlib";
import { machineById, machines, settingValue, solDiskControllerFor, withSetting } from "../machines";
import {
    atariBasicRefusal, basicRomRefusal, describeSetup, isUsable, optionDefault, optionValue, refusal, removesDrives, runChoices, setupConfiguration, setupFromConfiguration, withOption,
    type Setup
} from "../startFlow";

interface OptionSchema { type?: string; enum?: unknown[]; anyOf?: OptionSchema[] }

const options: Record<string, OptionSchema> = JSON.parse(readFileSync(path.resolve(__dirname, "../../package.json"), "utf8"))
    .contributes.debuggers[0].configurationAttributes.launch.properties;

function allows(schema: OptionSchema, value: unknown): boolean {
    if (schema.anyOf !== undefined) return schema.anyOf.some(alternative => allows(alternative, value));
    if (schema.enum !== undefined) return schema.enum.includes(value);
    if (schema.type === "array") return Array.isArray(value);
    return schema.type === undefined || typeof value === schema.type;
}

const machine = (id: string) => {
    const found = machineById(id);
    assert.ok(found, id);
    return found;
};

test("each machine offers what it can run: itself, sources and binaries, and its BASIC, drives, tapes and DOS", () => {
    const kinds = (id: string) => runChoices(machine(id)).map(choice => choice.kind);
    assert.deepEqual(kinds("apple2-iie-enhanced"), ["machine", "source", "program", "basic", "disk", "dosSource"]);
    assert.deepEqual(kinds("trs80-model1-level2"), ["machine", "source", "program", "basic", "disk", "tape"]);
    assert.deepEqual(kinds("trs80-model1-level1"), ["machine", "source", "program", "basic", "tape"], "Level I runs BASIC files, and has no disks");
    assert.deepEqual(kinds("trs80-model3-level1"), ["machine", "source", "program", "basic", "tape"]);
    assert.match(runChoices(machine("trs80-model1-level1")).find(choice => choice.kind === "basic")?.detail ?? "", /Level I BASIC/);
    assert.deepEqual(kinds("apple1"), ["machine", "source", "program", "basic", "tape"], "the Apple-1 loads BASIC, and has no disks");
    assert.deepEqual(kinds("coco1"), ["machine", "source", "program", "basic", "cartridge", "disk", "tape"]);
    assert.deepEqual(kinds("coco2"), ["machine", "source", "program", "basic", "cartridge", "disk", "tape"]);
    assert.deepEqual(kinds("coco3"), ["machine", "source", "program", "basic", "cartridge", "disk", "tape"], "the CoCo 3 runs Color BASIC files on Super Extended BASIC");
    for (const id of ["cp400", "mx1600", "color64", "cd6809", "microsep3"]) { assert.deepEqual(kinds(id), kinds("coco3"), id); }
    assert.deepEqual(kinds("microsep1600"), ["machine", "source", "program", "cartridge", "disk", "tape"], "its BASIC's words are Spanish");
    assert.equal(runChoices(machine("coco2")).find(choice => choice.kind === "cartridge")?.detail,
        "Plugs it into the cartridge port at launch; a ROM pack can start itself");
    for (const id of ["dragon32", "dragon64", "tano64", "dragon200", "dragon200e"]) {
        assert.deepEqual(kinds(id), ["machine", "source", "program", "basic", "cartridge", "disk", "tape"], id);
    }
    assert.deepEqual(kinds("atarist"), ["machine", "source", "program", "executable", "cartridge", "disk"]);
    assert.deepEqual(kinds("altair"), ["machine", "source", "program", "basic", "disk", "tape"], "an Altair disk boots through DBL, and a tape loads through MBL");
    assert.deepEqual(kinds("sol20"), ["machine", "source", "program", "disk", "tape"], "the Sol-20 runs programs, North Star .nsi and Helios II .raw disks, and CUTS .wav, .svt and .ent tapes");
    assert.deepEqual(kinds("sol10"), ["machine", "source", "program", "tape"], "the Sol-10 runs programs and CUTS .wav, .svt and .ent tapes");
    assert.deepEqual(runChoices(machine("sol20")).find(choice => choice.kind === "disk")?.extensions, ["nsi", "raw"]);
    assert.equal(runChoices(machine("sol20")).find(choice => choice.kind === "disk")?.detail,
        "Puts it in drive 1 of the North Star MDS-A (EXEC E900), MDS-A-D (EXEC E800) for a double-density disk, or Helios II (.raw)");
    assert.equal(setupFromConfiguration({ machine: "sol", model: "sol20", disks: ["cpm.nsi"] })?.options.diskController, "northStar");
    assert.equal(setupFromConfiguration({ machine: "sol", model: "sol20", disks: ["ptdos.raw"] })?.options.diskController, undefined);
    assert.equal(setupFromConfiguration({ machine: "sol", model: "sol20", disks: ["bundle.zip"] })?.options.diskController, undefined);
    const solDiskChoice = machine("sol20").choices.find(choice => choice.option === "diskController");
    assert.ok(solDiskChoice);
    assert.deepEqual(solDiskChoice.values.map(value => value.value), [false, "northStar", "northStarDoubleDensity", "helios"]);
    assert.equal(optionValue(machine("sol20"), { machineId: "sol20", kind: "machine", options: { diskController: true } }, "diskController"), "northStar");
    assert.equal(optionValue(machine("sol20"), { machineId: "sol20", kind: "machine", options: { diskController: "northStarDoubleDensity" } }, "diskController"), "northStarDoubleDensity");
    assert.equal(optionValue(machine("sol20"), { machineId: "sol20", kind: "machine", options: { diskController: "none" } }, "diskController"), false);
    const solTemp = mkdtempSync(path.join(tmpdir(), "retrocore-sol-dd-"));
    try {
        const ddFile = path.join(solTemp, "cpm-dd.nsi");
        const sdFile = path.join(solTemp, "cpm-sd.nsi");
        const zipFile = path.join(solTemp, "bundle.zip");
        const heliosFile = path.join(solTemp, "ptdos.raw");
        const otherRaw = path.join(solTemp, "capture.raw");
        writeFileSync(ddFile, Buffer.alloc(179_200));
        writeFileSync(sdFile, Buffer.alloc(89_600));
        writeFileSync(zipFile, Buffer.alloc(100));
        writeFileSync(heliosFile, "HELIOS raw\n");
        writeFileSync(otherRaw, "NOT HELIOS\n");
        assert.equal(solDiskControllerFor({ machine: "sol", model: "sol20", disks: [heliosFile] }), "helios");
        assert.equal(setupFromConfiguration({ machine: "sol", model: "sol20", disks: [heliosFile] })?.options.diskController, "helios");
        assert.equal(solDiskControllerFor({ machine: "sol", model: "sol20", disks: [otherRaw] }), undefined);
        assert.equal(setupFromConfiguration({ machine: "sol", model: "sol20", disks: [otherRaw] })?.options.diskController, undefined);
        assert.equal(solDiskControllerFor({ machine: "sol", model: "sol20", disks: [ddFile] }), "northStarDoubleDensity");
        assert.equal(solDiskControllerFor({ machine: "sol", model: "sol20", disks: [zipFile, ddFile] }), "northStarDoubleDensity");
        assert.equal(solDiskControllerFor({ machine: "sol", model: "sol20", disks: [sdFile, ddFile] }), "northStarDoubleDensity");
        assert.equal(solDiskControllerFor({ machine: "sol", model: "sol20", disks: [sdFile, sdFile, sdFile, sdFile] }), "northStarDoubleDensity");
        assert.equal(solDiskControllerFor({ machine: "sol", model: "sol20", disks: [sdFile] }), "northStar");
        assert.equal(setupFromConfiguration({ machine: "sol", model: "sol20", disks: [ddFile] })?.options.diskController, "northStarDoubleDensity");
        assert.equal(optionValue(machine("sol20"), { machineId: "sol20", kind: "disk", path: ddFile, options: {} }, "diskController"), "northStarDoubleDensity");
    } finally {
        rmSync(solTemp, { recursive: true, force: true });
    }
    assert.equal(refusal(machine("sol20"), { machineId: "sol20", kind: "disk", path: "bundle.zip", options: {} }, "diskController", "northStar"), undefined);
    assert.deepEqual(runChoices(machine("sol20")).find(choice => choice.kind === "tape")?.extensions, ["wav", "svt", "ent"]);
    assert.equal(setupConfiguration({ machineId: "sol20", kind: "tape", path: "trek80.wav", options: {} }).cassette1, "trek80.wav");
    assert.equal(setupConfiguration({ machineId: "sol10", kind: "tape", path: "trek80.wav", options: {} }).cassette1, "trek80.wav");
    assert.deepEqual(kinds("osi400-6800"), ["machine", "source", "program"], "the Model 400 has only its serial terminal");
    assert.deepEqual(kinds("trs80-model100"), ["machine", "source", "program", "basic", "disk", "tape"], "the Model 100 runs its BASIC files, takes TPDD disks and plays WAV tapes and its .BA, .DO and .CO files as tapes");
    assert.deepEqual(kinds("tandy102"), kinds("trs80-model100"), "the Tandy 102 has the same Portable Disk Drive");
    assert.deepEqual(runChoices(machine("trs80-model100")).find(choice => choice.kind === "disk")?.extensions, ["pdd1", "pdd2"]);
    assert.equal(runChoices(machine("tandy102")).find(choice => choice.kind === "disk")?.detail, "Puts it in the Portable Disk Drive on the RS-232 port");
    assert.deepEqual(kinds("pet2001-basic2"), ["machine", "source", "program", "basic", "tape"], "the PET has tapes and no disks");
    assert.deepEqual(kinds("pet2001"), ["machine", "source", "program", "basic", "tape"]);
    assert.deepEqual(kinds("pet4032"), ["machine", "source", "program", "basic", "disk", "tape"], "the 4032 comes with a 4040");
    const pet4032 = runChoices(machine("pet4032"));
    assert.match(pet4032.find(choice => choice.kind === "basic")?.detail ?? "", /Commodore BASIC 4 \(PET\)/);
    assert.match(pet4032.find(choice => choice.kind === "disk")?.detail ?? "", /4040/);
    assert.deepEqual(pet4032.find(choice => choice.kind === "disk")?.extensions, ["d64", "d67", "g64", "a2r", "scp", "raw"]);
    assert.deepEqual(runChoices(machine("pet4032-business")).find(choice => choice.kind === "disk")?.extensions, ["d64", "d67", "g64", "a2r", "scp", "raw"]);
    const pet = runChoices(machine("pet2001-basic2"));
    assert.deepEqual(pet.find(choice => choice.kind === "program")?.extensions, ["prg", "bin"], "a .prg, or a plain binary");
    assert.deepEqual(pet.find(choice => choice.kind === "tape")?.extensions, ["tap", "wav", "prg", "t64"]);
    assert.match(pet.find(choice => choice.kind === "tape")?.detail ?? "", /Datasette/);
    assert.match(pet.find(choice => choice.kind === "basic")?.detail ?? "", /Commodore BASIC 2 \(PET\)/);
    assert.match(runChoices(machine("pet2001")).find(choice => choice.kind === "basic")?.detail ?? "", /Commodore BASIC 1 \(PET\)/);
    assert.deepEqual(kinds("vic20"), ["machine", "source", "program", "basic", "cartridge", "disk", "tape"]);
    const vic20 = runChoices(machine("vic20"));
    assert.match(vic20.find(choice => choice.kind === "basic")?.detail ?? "", /Commodore BASIC 2 \(VIC-20\)/);
    assert.match(vic20.find(choice => choice.kind === "cartridge")?.detail ?? "", /expansion port/);
    assert.ok(vic20.find(choice => choice.kind === "cartridge")?.extensions.includes("b0"), "the $B000 chip is offered");
    assert.match(vic20.find(choice => choice.kind === "disk")?.detail ?? "", /1541/);
    assert.deepEqual(vic20.find(choice => choice.kind === "disk")?.extensions, ["d64", "g64", "nib", "nbz", "a2r", "scp", "raw"], "the serial 1541 does not take D67");
    assert.match(vic20.find(choice => choice.kind === "tape")?.detail ?? "", /Datasette/);
    assert.deepEqual(kinds("c64"), ["machine", "source", "program", "basic", "cartridge", "disk", "tape"]);
    assert.equal(runChoices(machine("c64")).find(choice => choice.kind === "tape")?.detail, "Puts it in the Datasette, with PLAY down");
    assert.match(runChoices(machine("c64")).find(choice => choice.kind === "cartridge")?.detail ?? "", /expansion port/);
    assert.match(runChoices(machine("c64")).find(choice => choice.kind === "cartridge")?.detail ?? "", /RAM or freezer state are launch-only/);
    const cartridge = setupConfiguration({ machineId: "c64", kind: "cartridge", path: "game.crt", options: {} });
    assert.equal(cartridge.cartridge, "game.crt");
    assert.equal(cartridge.basicCartridge, undefined, "the 64's BASIC stays in its own ROM beside a cartridge");
    assert.equal(setupConfiguration({ machineId: "c64", kind: "tape", path: "game.tap", options: {} }).cassette, "game.tap");
    assert.equal(runChoices(machine("c64")).find(choice => choice.kind === "disk")?.detail, "Puts it in a 1541, or a .d81 in a 1581, on the serial bus as device 8");
    assert.deepEqual(runChoices(machine("c64")).find(choice => choice.kind === "disk")?.extensions, ["d64", "g64", "d81", "nib", "nbz", "a2r", "scp", "raw"]);
    assert.match(runChoices(machine("c64")).find(choice => choice.kind === "basic")?.detail ?? "", /Commodore BASIC 2 \(64\)/);
    assert.deepEqual(kinds("c128"), ["machine", "source", "program", "basic", "cartridge", "disk", "tape"]);
    assert.match(runChoices(machine("c128")).find(choice => choice.kind === "cartridge")?.detail ?? "", /expansion port/);
    assert.equal(runChoices(machine("c128")).find(choice => choice.kind === "disk")?.detail, "Puts it in the drive, or a .d81 in a 1581, on the serial bus as device 8");
    assert.equal(runChoices(machine("c128")).find(choice => choice.kind === "tape")?.detail, "Puts it in the Datasette, with PLAY down");
    assert.match(runChoices(machine("c128")).find(choice => choice.kind === "basic")?.detail ?? "", /Commodore BASIC 7\.0 \(128\)/);
    assert.deepEqual(runChoices(machine("coco2")).find(choice => choice.kind === "program")?.extensions, ["bin"], "other machines load binaries");
    assert.deepEqual(kinds("kaypro2"), ["machine", "source", "program", "basic", "disk"], "the Kaypro II boots CP/M disks and runs MBASIC");
    assert.deepEqual(kinds("mac128k"), ["machine", "source", "program", "disk"], "the Macintosh starts from floppies");
    assert.deepEqual(kinds("lisa"), ["machine", "source", "program", "disk"], "the Lisa boots floppies and has no BASIC");
    assert.deepEqual(kinds("colecovision"), ["machine", "source", "program", "cartridge"], "the ColecoVision's games are cartridges");
    assert.match(runChoices(machine("colecovision")).find(choice => choice.kind === "cartridge")?.detail ?? "", /cartridge slot/);
    assert.doesNotMatch(runChoices(machine("colecovision")).find(choice => choice.kind === "cartridge")?.detail ?? "", /BASIC/);
    assert.deepEqual(kinds("msx"), ["machine", "source", "program", "basic", "cartridge", "disk", "tape"], "the MSX takes BASIC files, cartridges, disks and tapes");
    assert.match(runChoices(machine("msx")).find(choice => choice.kind === "cartridge")?.detail ?? "", /banked as its program expects/);
    assert.equal(setupConfiguration({ machineId: "msx", kind: "tape", path: "a.cas", options: {} }).cassette, "a.cas");
    assert.deepEqual(kinds("zx81"), ["machine", "source", "program", "basic", "executable", "tape"], "the ZX81 takes BASIC files, programs' files and tapes");
    assert.equal(runChoices(machine("zx81")).find(choice => choice.kind === "executable")?.label, "A program's file");
    assert.deepEqual(kinds("jupiterace"), ["machine", "source", "program", "forth", "executable", "tape"], "the Jupiter Ace takes FORTH files, snapshots and tapes");
    assert.equal(setupConfiguration({ machineId: "jupiterace", kind: "forth", path: "a.fth", options: {} }).forth, "a.fth");
    assert.equal(runChoices(machine("jupiterace")).find(choice => choice.kind === "executable")?.label, "A snapshot");
    assert.deepEqual(kinds("spectrum"), ["machine", "source", "program", "basic", "executable", "cartridge", "disk", "tape"], "the Spectrum takes BASIC files, snapshots, cartridges, Microdrive cartridges and tapes");
    const microdrive: Setup = { machineId: "spectrum", kind: "disk", path: "a.mdr", options: {} };
    assert.equal(runChoices(machine("spectrum")).find(choice => choice.kind === "disk")?.label, "A Microdrive cartridge");
    assert.deepEqual(setupConfiguration(microdrive).microdrives, ["a.mdr"]);
    assert.equal(setupConfiguration(microdrive).disks, undefined);
    assert.equal(optionValue(machine("spectrum"), microdrive, "interface1"), true, "a Microdrive cartridge brings the interface");
    assert.match(refusal(machine("spectrum"), microdrive, "interface1", false) ?? "", /keeps its ZX Interface 1/);
    assert.equal(runChoices(machine("spectrum")).find(choice => choice.kind === "executable")?.label, "A snapshot");
    assert.match(runChoices(machine("spectrum")).find(choice => choice.kind === "cartridge")?.detail ?? "", /ZX Interface 2/);
    assert.deepEqual(kinds("cpc464"), ["machine", "source", "program", "basic", "disk", "tape"], "the CPC takes BASIC files, disks and tapes");
    assert.match(runChoices(machine("cpc6128")).find(choice => choice.kind === "disk")?.detail ?? "", /CAT lists its programs/);
    assert.equal(setupConfiguration({ machineId: "cpc464", kind: "tape", path: "a.cdt", options: {} }).cassette, "a.cdt");
    assert.deepEqual(kinds("ibmpc"), ["machine", "source", "program", "disk", "tape"], "the IBM PC starts from floppies, and has a cassette port");
    assert.match(runChoices(machine("ibmpc")).find(choice => choice.kind === "tape")?.detail ?? "", /Cassette BASIC/);
    assert.equal(setupConfiguration({ machineId: "ibmpc", kind: "tape", path: "a.wav", options: {} }).cassette, "a.wav");
    assert.deepEqual(kinds("ibmpcxt"), ["machine", "source", "program", "disk"], "the PC XT has no cassette port");
    assert.deepEqual(kinds("ibmpcat"), ["machine", "source", "program", "disk"], "the PC AT starts from floppies");
    assert.deepEqual(kinds("clone286"), kinds("ibmpcat"), "and its clone too");
    assert.deepEqual(kinds("pcjr"), ["machine", "source", "program", "cartridge", "disk", "tape"], "the PCjr has cartridge slots too");
    assert.equal(setupConfiguration({ machineId: "pcjr", kind: "cartridge", path: "a.rom", options: {} }).cartridge, "a.rom");
    assert.deepEqual(kinds("tandy1000"), ["machine", "source", "program", "disk"], "the Tandy 1000 starts from floppies");
    assert.deepEqual(kinds("ti99-4a"), ["machine", "source", "program", "basic", "cartridge", "disk", "tape"],
        "the TI-99/4A takes programs, BASIC files, cartridges, disks and tapes");
    const ti99 = runChoices(machine("ti99-4a"));
    assert.deepEqual(ti99.find(choice => choice.kind === "cartridge")?.extensions, ["rpk", "bin"]);
    assert.equal(ti99.find(choice => choice.kind === "cartridge")?.detail, "Plugs it in the cartridge port: a .rpk package, or a ROM image, banked when over 8 KB");
    assert.equal(setupConfiguration({ machineId: "ti99-4a", kind: "cartridge", path: "game.rpk", options: {} }).cartridge, "game.rpk");
    assert.deepEqual(ti99.find(choice => choice.kind === "tape")?.extensions, ["wav"]);
    assert.equal(ti99.find(choice => choice.kind === "tape")?.detail, "Puts it in CS1, played once the console reads it with the motor on");
    assert.equal(setupConfiguration({ machineId: "ti99-4a", kind: "tape", path: "prog.wav", options: {} }).cassette1, "prog.wav");
    assert.deepEqual(ti99.find(choice => choice.kind === "disk")?.extensions, ["dsk", "dmk", "hfe", "a2r", "scp", "raw"]);
    assert.equal(ti99.find(choice => choice.kind === "disk")?.detail, "Puts it in DSK1 of the disk controller in the expansion box");
    const tiDisk: Setup = { machineId: "ti99-4a", kind: "disk", path: "volume.dsk", options: {} };
    assert.deepEqual(setupConfiguration(tiDisk).disks, ["volume.dsk"]);
    assert.equal(optionValue(machine("ti99-4a"), tiDisk, "diskController"), true, "a disk brings the disk controller");
    assert.match(refusal(machine("ti99-4a"), tiDisk, "diskController", false) ?? "", /keeps its disk controller/);
    for (const [id, refused] of [["tandy1000", true], ["tandy1000sx", false]] as const) {
        const small: Setup = { machineId: id, kind: "machine", options: { ramKilobytes: 128 } };
        const carded: Setup = { machineId: id, kind: "machine", options: { hardDiskCard: true } };
        assert.equal(refusal(machine(id), small, "hardDiskCard", true) !== undefined, refused, `${id}'s hard disk card needs DMA`);
        assert.equal(refusal(machine(id), carded, "ramKilobytes", 128) !== undefined, refused);
        assert.equal(refusal(machine(id), carded, "ramKilobytes", 256), undefined);
    }
    assert.equal(setupFromConfiguration({ machine: "ti99-4a", disks: ["volume.dsk"] })?.options.diskController, true);
    assert.equal(setupFromConfiguration({ machine: "cpc", model: "464", disks: ["game.dsk"] })?.options.diskInterface, true);
    assert.equal(setupFromConfiguration({ machine: "cpc", model: "464" })?.options.diskInterface, undefined);
    assert.equal(setupFromConfiguration({ machine: "cpc", disks: ["game.dsk"] })?.options.diskInterface, undefined, "a 6128 always has its own");
    const corComp = setupConfiguration({ ...tiDisk, options: { diskController: "corcomp" } });
    assert.equal(corComp.diskController, "corcomp", "another maker's card takes the disk");
    assert.equal(setupFromConfiguration(corComp)?.options.diskController, "corcomp");
    const folder = mkdtempSync(path.join(tmpdir(), "retrocore-altair-"));
    try {
        const mini = path.join(folder, "mini.dsk");
        const large = path.join(folder, "large.dsk");
        writeFileSync(mini, new Uint8Array(76_720));
        writeFileSync(large, new Uint8Array(337_568));
        const minidisk: Setup = { machineId: "altair", kind: "disk", path: mini, options: {} };
        assert.equal(optionValue(machine("altair"), minidisk, "diskController"), "minidisk", "a Minidisk brings its controller");
        assert.equal(setupFromConfiguration({ machine: "altair", disks: [mini] })?.options.diskController, "minidisk");
        assert.equal(setupFromConfiguration({ machine: "altair", disks: [large] })?.options.diskController, true);
        assert.equal(setupFromConfiguration({ machine: "altair", disks: ["${gone}"] })?.options.diskController, undefined, "the host chooses");
        assert.equal(setupFromConfiguration({ machine: "altair", disks: [`${mini}.gone`, mini] })?.options.diskController, "minidisk");
        writeFileSync(`${mini}.gz`, gzipSync(readFileSync(mini)));
        assert.equal(setupFromConfiguration({ machine: "altair", disks: [`${mini}.gz`] })?.options.diskController, "minidisk", "so does a compressed one");
        assert.equal(refusal(machine("altair"), minidisk, "diskController", "minidisk"), undefined);
        assert.match(refusal(machine("altair"), minidisk, "diskController", true) ?? "", /keeps the 88-MDS/);
        assert.match(refusal(machine("altair"), { ...minidisk, path: large }, "diskController", "minidisk") ?? "", /keeps the 88-DCDD/);
    } finally {
        rmSync(folder, { recursive: true });
    }

    const northStar: Setup = { machineId: "altair", kind: "disk", path: "dos.nsi", options: {} };
    assert.equal(optionValue(machine("altair"), northStar, "diskController"), "northStar", "a North Star disk brings its controller");
    assert.equal(setupFromConfiguration({ machine: "altair", disks: ["dos.NSI"] })?.options.diskController, "northStar");
    assert.equal(setupFromConfiguration({ machine: "altair", disks: ["cpm.dsk"] })?.options.diskController, undefined, "a disk that isn't there leaves the host to choose");
    assert.equal(refusal(machine("altair"), northStar, "diskController", "northStar"), undefined);
    assert.match(refusal(machine("altair"), northStar, "diskController", true) ?? "", /keeps the North Star MDS-A/);
    assert.match(refusal(machine("altair"), { ...northStar, path: "cpm.dsk" }, "diskController", "northStar") ?? "", /a disk of MITS's/);
    const hard = { machine: "ti99-4a", hardDisks: ["a.img"], disks: ["b.dsk"] };
    assert.equal(setupFromConfiguration(hard)?.options.diskController, "myarc-hfdc", "hard disks bring their controller");
    assert.equal(setupFromConfiguration({ ...hard, diskController: "corcomp" })?.options.diskController, "corcomp", "a launch's own is kept, for the host to refuse");
    assert.deepEqual(setupFromConfiguration({ machine: "mac128k", disks: ["a.dc42", "b.dc42"] }),
        { machineId: "mac128k", kind: "disk", path: "a.dc42", options: { externalDrive: true } }, "a second disk's drive stays");
    assert.deepEqual(setupFromConfiguration({ machine: "mac128k", disks: ["a.dc42"] })?.options, {});
    assert.deepEqual(setupFromConfiguration({ machine: "mac128k", disks: ["a.dc42", "b.dc42"], externalDrive: false })?.options, {});
    assert.deepEqual(setupFromConfiguration({ machine: "macse", disks: ["a.img", null, "c.img"], externalDrive: false })?.options, { upperDrive: true });
    assert.deepEqual(setupFromConfiguration({ machine: "alto", hardDisks: ["a.dsk80", "b.dsk300"] })?.options, { tridentDrives: 2 }, "an Alto's Trident drives stay");
    assert.deepEqual(setupFromConfiguration({ machine: "tandy1000", hardDisks: ["a.img"] })?.options, { hardDiskCard: true }, "a Tandy 1000's hard disk card stays");
    assert.deepEqual(setupFromConfiguration({ machine: "tandy1000" })?.options, {});
    assert.deepEqual(setupFromConfiguration({ machine: "macse", disks: [null, null, "c.img"] }),
        { machineId: "macse", kind: "machine", options: { externalDrive: true, upperDrive: true } }, "a disk in the upper drive doesn't move to the lower");
    const game = setupConfiguration({ machineId: "colecovision", kind: "cartridge", path: "game.col", options: {} });
    assert.equal(game.cartridge, "game.col");
    assert.equal(Object.hasOwn(game, "basicCartridge"), false, "the ColecoVision has no BASIC to take out");
    assert.deepEqual(kinds("adam"), ["machine", "source", "program", "basic", "cartridge", "disk", "tape"],
        "the Adam runs SmartWriter, SmartBASIC, cartridges, disks and Data Packs");
    assert.match(runChoices(machine("adam")).find(choice => choice.kind === "basic")?.detail ?? "", /SmartBASIC/);
    const adamBasic = setupConfiguration({ machineId: "adam", kind: "basic", path: "a.smartbasic.bas", basicTape: "smartbas.ddp", options: {} });
    assert.deepEqual([adamBasic.basic, adamBasic.dataPack1, adamBasic.disks], ["a.smartbasic.bas", "smartbas.ddp", undefined],
        "SmartBASIC loads from the first Data Pack drive");
    assert.deepEqual(setupConfiguration({ machineId: "adam", kind: "disk", path: "cpm.dsk", options: {} }).disks, ["cpm.dsk"]);
    assert.equal(setupConfiguration({ machineId: "adam", kind: "tape", path: "smartbas.ddp", options: {} }).dataPack1, "smartbas.ddp");
    assert.equal(runChoices(machine("adam")).find(choice => choice.kind === "tape")?.label, "A Data Pack");
    const adamGame = setupConfiguration({ machineId: "adam", kind: "cartridge", path: "game.col", options: {} });
    assert.deepEqual([adamGame.cartridge, adamGame.basicCartridge], ["game.col", undefined]);
    assert.deepEqual(kinds("alto"), ["machine", "disk"], "the Alto boots packs; its programs aren't Retrocore's to build");
    assert.deepEqual(setupConfiguration({ machineId: "alto", kind: "disk", path: "diags.dsk", options: {} }).disks, ["diags.dsk"]);
    assert.equal(setupConfiguration({ machineId: "alto", kind: "machine", options: { diabloModel: "44" } }).diabloModel, "44");
    assert.equal(setupConfiguration({ machineId: "alto", kind: "machine", options: { controlStore: "1kRom" } }).controlStore, "1kRom");
    assert.equal(setupConfiguration({ machineId: "alto", kind: "machine", options: { ethernet: "network" } }).ethernet, "network");
    assert.equal(runChoices(machine("alto")).find(choice => choice.kind === "disk")?.detail, "Boots it from the first drive");
    for (const id of ["atari800", "atari400", "atari1200xl", "atari600xl", "atari800xl", "atari65xe", "atari130xe"]) {
        assert.deepEqual(kinds(id), ["machine", "source", "program", "basic", "executable", "cartridge", "disk", "tape"]);
    }
    const cartridgeOf = (id: string): string => runChoices(machine(id)).find(choice => choice.kind === "cartridge")?.detail ?? "";
    assert.equal(cartridgeOf("atari1200xl"), cartridgeOf("atari800"), "the 1200XL's BASIC is a cartridge");
    assert.notEqual(cartridgeOf("atari1200xl"), cartridgeOf("atari800xl"));
    assert.match(runChoices(machine("atari800")).find(choice => choice.kind === "basic")?.detail ?? "", /Atari BASIC/);
    assert.deepEqual(runChoices(machine("atari800")).find(choice => choice.kind === "executable")?.extensions, ["xex"]);
    assert.deepEqual(runChoices(machine("atari800")).find(choice => choice.kind === "cartridge")?.extensions, ["rom", "car"]);
    assert.match(runChoices(machine("coco1")).find(choice => choice.kind === "basic")?.detail ?? "", /Color BASIC/);
    assert.match(runChoices(machine("apple2-ii")).find(choice => choice.kind === "basic")?.detail ?? "", /Integer BASIC/);
    assert.match(runChoices(machine("apple1")).find(choice => choice.kind === "basic")?.detail ?? "", /Apple-1 BASIC/);
});

test("each kind of setup becomes the launch options that run it, which package.json allows", () => {
    const cases: [Setup, Record<string, unknown>][] = [
        [{ machineId: "apple2-iiplus", kind: "machine", options: {} }, { name: "Apple II Plus (Retrocore)", stopOnEntry: false }],
        [{ machineId: "apple2-iie", kind: "source", path: "C:\\src\\main.s", options: {} }, { name: "Apple IIe: main.s", source: "C:\\src\\main.s", stopOnEntry: true }],
        [{ machineId: "apple2-iie", kind: "program", path: "/p/game.bin", options: {} }, { program: "/p/game.bin", stopOnEntry: true }],
        [{ machineId: "apple2-ii", kind: "basic", path: "a.integer.bas", options: {} }, { basic: "a.integer.bas", model: "ii" }],
        [{ machineId: "apple3", kind: "basic", path: "a.business.bas", basicDisk: "bb.dsk", options: {} }, { basic: "a.business.bas", disks: ["bb.dsk"] }],
        [{ machineId: "apple2-iiplus", kind: "disk", path: "dos.dsk", options: {} }, { diskImage: "dos.dsk" }],
        [{ machineId: "trs80-model1-level2", kind: "disk", path: "newdos.jv3", options: {} }, { disks: ["newdos.jv3"] }],
        [{ machineId: "trs80-model1-level2", kind: "tape", path: "game.cas", options: {} }, { cassette: "game.cas" }],
        [{ machineId: "trs80-model100", kind: "disk", path: "work.pdd1", options: {} }, { tpdd: "work.pdd1", disks: undefined }],
        [{ machineId: "tandy102", kind: "disk", path: "work.pdd2", options: {} }, { tpdd: "work.pdd2", disks: undefined }],
        [{ machineId: "apple1", kind: "tape", path: "basic.wav", options: {} }, { machine: "apple1", cassette: "basic.wav" }],
        [{ machineId: "apple1", kind: "basic", path: "a.apple1.bas", options: {} }, { machine: "apple1", basic: "a.apple1.bas" }],
        [{ machineId: "coco3", kind: "disk", path: "games.dsk", options: {} }, { machine: "coco", model: "coco3", disks: ["games.dsk"] }],
        [{ machineId: "coco1", kind: "cartridge", path: "game.ccc", options: {} }, { cartridge: "game.ccc", basicCartridge: undefined }],
        [{ machineId: "coco2", kind: "cartridge", path: "game.rom", options: {} }, { cartridge: "game.rom", basicCartridge: undefined }],
        [{ machineId: "coco3", kind: "cartridge", path: "game.ccc", options: {} }, { cartridge: "game.ccc", basicCartridge: undefined }],
        [{ machineId: "pet2001-basic2", kind: "tape", path: "game.tap", options: {} }, { machine: "pet", model: "pet2001-basic2", cassette1: "game.tap", cassette: undefined }],
        [{ machineId: "pet2001", kind: "program", path: "hello.prg", options: { ramKilobytes: 32, snow: false } },
            { machine: "pet", model: "pet2001", program: "hello.prg", ramKilobytes: 32, snow: false }],
        [{ machineId: "pet2001", kind: "basic", path: "a.petbasic.bas", options: { sound: "off" } }, { basic: "a.petbasic.bas", sound: "off" }],
        [{ machineId: "pet4032", kind: "disk", path: "demo.d64", options: { ramKilobytes: 16 } }, { machine: "pet", model: "pet4032", disks: ["demo.d64"], ramKilobytes: 16 }],
        [{ machineId: "pet4032", kind: "disk", path: "demo.d67", options: {} }, { machine: "pet", model: "pet4032", disks: ["demo.d67"] }],
        [{ machineId: "pet4032-business", kind: "disk", path: "demo.d67", options: {} }, { machine: "pet", model: "pet4032-business", disks: ["demo.d67"] }],
        [{ machineId: "vic20", kind: "tape", path: "game.tap", options: { video: "pal" } }, { machine: "vic20", cassette: "game.tap", video: "pal" }],
        [{ machineId: "vic20", kind: "cartridge", path: "game.a0", options: { ramExpansion: "8k" } },
            { machine: "vic20", cartridge: "game.a0", basicCartridge: undefined, ramExpansion: "8k" }],
        [{ machineId: "vic20", kind: "cartridge", path: "game.b0", options: {} }, { cartridge: "game.b0", basicCartridge: undefined }],
        [{ machineId: "vic20", kind: "disk", path: "demo.d64", options: {} }, { machine: "vic20", disks: ["demo.d64"] }],
        [{ machineId: "kaypro2", kind: "disk", path: "cpm.img", options: {} }, { machine: "kaypro2", disks: ["cpm.img"] }],
        [{ machineId: "kaypro2", kind: "basic", path: "a.mbasic.bas", basicDisk: "cpm.img", options: {} }, { machine: "kaypro2", basic: "a.mbasic.bas", disks: ["cpm.img"] }],
        [{ machineId: "lisa", kind: "disk", path: "LisaOS.image", options: {} }, { machine: "lisa", disks: ["LisaOS.image"] }],
        [{ machineId: "apple2-iie-enhanced", kind: "dosSource", path: "hi.s", options: {} }, { source: "hi.s", dos: "3.3", stopOnEntry: false }],
        [{ machineId: "atari800", kind: "machine", options: {} }, { machine: "atari800", model: "atari800", stopOnEntry: false }],
        [{ machineId: "atari800", kind: "source", path: "hello.asm", options: {} }, { machine: "atari800", source: "hello.asm", stopOnEntry: true }],
        [{ machineId: "atari800", kind: "basic", path: "a.atari.bas", options: {} }, { machine: "atari800", basic: "a.atari.bas" }],
        [{ machineId: "adam", kind: "basic", path: "a.smartbasic.bas", basicTape: "smartbas.ddp", options: {} },
            { machine: "adam", basic: "a.smartbasic.bas", dataPack1: "smartbas.ddp", disks: undefined }],
        [{ machineId: "ti99-4a", kind: "basic", path: "a.tixb.bas", basicModule: "xb.rpk", options: {} },
            { machine: "ti99-4a", basic: "a.tixb.bas", cartridge: "xb.rpk", stopOnEntry: true }],
        [{ machineId: "atari800", kind: "executable", path: "game.xex", options: {} }, { machine: "atari800", executable: "game.xex", stopOnEntry: false }],
        [{ machineId: "atari800", kind: "cartridge", path: "star.rom", options: { basicCartridge: "b" } }, { cartridge: "star.rom", basicCartridge: "none" }],
        [{ machineId: "atari800xl", kind: "executable", path: "a.xex", options: {} },
            { model: "atari800xl", executable: "a.xex", basicCartridge: undefined }],
        [{ machineId: "atari130xe", kind: "cartridge", path: "a.car", options: {} },
            { model: "atari130xe", cartridge: "a.car", basicCartridge: "none" }],
        [{ machineId: "atari400", kind: "disk", path: "dos.atr", options: { video: "pal", diskDrive: "sio" } },
            { machine: "atari800", model: "atari400", disks: ["dos.atr"], video: "pal", diskDrive: "sio" }],
        [{ machineId: "atari800", kind: "tape", path: "game.cas", options: { sound: "off" } }, { cassette: "game.cas", sound: "off" }]
    ];

    for (const [setup, expected] of cases) {
        const configuration = setupConfiguration(setup);
        for (const [key, value] of Object.entries(expected)) assert.deepEqual(configuration[key], value, `${setup.kind}: ${key}`);
        for (const [key, value] of Object.entries(configuration)) {
            if (key === "type" || key === "request" || key === "name") continue;
            assert.ok(options[key] && allows(options[key], value), `${setup.kind}: ${key} = ${JSON.stringify(value)}`);
        }
    }
});

test("a Macintosh's former option for its ImageWriter stays its printer in a setup", () => {
    const plus = machineById("macplus");
    assert.ok(plus);
    const kept = setupFromConfiguration({ machine: "macplus", imageWriter: true, printerSpeed: "full" });
    assert.deepEqual(kept?.options, { printer: "imagewriter", printerSpeed: "full" });
    const saved: Setup = { kind: "machine", machineId: "macplus", options: { imageWriter: true } };
    assert.match(describeSetup(saved), /Printer: ImageWriter$/);
    assert.deepEqual(withOption(plus, saved, "ramKilobytes", 4096).options, { printer: "imagewriter", ramKilobytes: 4096 });
    assert.deepEqual(withOption(plus, saved, "printer", "none").options, {});
});

test("cartridge setups round trip without adding a BASIC cartridge to CoCo or Coleco", () => {
    for (const [id, path] of [["coco1", "game.ccc"], ["coco2", "game.rom"], ["coco3", "game.ccc"], ["dragon32", "game.dgn"], ["vic20", "game.b0"], ["colecovision", "game.col"]]) {
        const setup: Setup = { machineId: id, kind: "cartridge", path, options: {} };
        const configuration = setupConfiguration(setup);
        assert.equal(configuration.cartridge, path);
        assert.equal(Object.hasOwn(configuration, "basicCartridge"), false);
        assert.deepEqual(setupFromConfiguration(configuration), setup);
    }
});

test("the Adam's BASIC setup round trips with SmartBASIC's Data Pack", () => {
    const setup: Setup = { machineId: "adam", kind: "basic", path: "a.smartbasic.bas", basicTape: "smartbas.ddp", options: {} };
    const configuration = setupConfiguration(setup);
    assert.equal(configuration.dataPack1, "smartbas.ddp");
    assert.deepEqual(setupFromConfiguration(configuration), setup);
});

test("the Altair's BASIC setup round trips with BASIC's memory image", () => {
    const altair = machine("altair");
    assert.match(runChoices(altair).find(choice => choice.kind === "basic")?.detail ?? "", /Altair 4K BASIC or Altair 8K BASIC or Altair Extended BASIC or Altair Disk Extended BASIC/);
    const setup: Setup = { machineId: "altair", kind: "basic", path: "a.altair4k.bas", basicImage: "4kbas40.bin", options: {} };
    const configuration = setupConfiguration(setup);
    assert.equal(configuration.basic, "a.altair4k.bas");
    assert.equal(configuration.program, "4kbas40.bin");
    assert.deepEqual(setupFromConfiguration(configuration), setup);
    const disk: Setup = { machineId: "altair", kind: "basic", path: "a.altairdisk.bas", basicDisk: "basic.dsk", options: {} };
    assert.deepEqual(setupConfiguration(disk).disks, ["basic.dsk"], "Disk BASIC boots from its disk");
    assert.equal(setupConfiguration(disk).program, undefined);
    assert.deepEqual(setupFromConfiguration(setupConfiguration(disk)), disk, "its disk, which isn't there, leaves the controller to the host");
    const program: Setup = { machineId: "altair", kind: "program", path: "8kbas.bin", options: {} };
    assert.deepEqual(setupFromConfiguration(setupConfiguration(program)), program, "the image alone is a program");
    assert.equal(setupFromConfiguration({ machine: "apple2", basic: "a.bas", program: "a.bin" })?.kind, "program", "elsewhere a program is itself");
});

test("a program for TI Extended BASIC needs no cartridge, and its setup round trips with one", () => {
    const ti = machine("ti99-4a");
    assert.match(runChoices(ti).find(choice => choice.kind === "basic")?.detail ?? "", /TI BASIC or TI Extended BASIC/);

    const setup: Setup = { machineId: "ti99-4a", kind: "basic", path: "a.tixb.bas", basicModule: "xb.rpk", options: {} };
    assert.deepEqual(setupFromConfiguration(setupConfiguration(setup)), setup);
    const bare: Setup = { machineId: "ti99-4a", kind: "basic", path: "a.tixb.bas", options: {} };
    assert.deepEqual(setupFromConfiguration(setupConfiguration(bare)), bare);

    // Its ROM and GROMs in files of their own, as a launch can name them, stay together, a setting changed too.
    const split = { machine: "ti99-4a", basic: "a.tixb.bas", cartridge: "xb.bin", cartridgeGroms: "xbg.bin" };
    const kept = setupFromConfiguration(split);
    assert.equal(kept && setupConfiguration(kept).cartridgeGroms, "xbg.bin");
    assert.equal(setupFromConfiguration({ ...split, basic: undefined, source: "a.asm" })?.options.cartridgeGroms, undefined,
        "a source's setup has no cartridge for them");
    assert.equal(kept && setupConfiguration(withOption(ti, kept, "memoryExpansion", true)).cartridgeGroms, "xbg.bin");
});

test("the Model 100's disk setup round trips through its scalar TPDD option without becoming a tape", () => {
    for (const [id, extension] of [["trs80-model100", "pdd1"], ["tandy102", "pdd2"]]) {
        const setup: Setup = { machineId: id, kind: "disk", path: `work.${extension}`, options: {} };
        const configuration = setupConfiguration(setup);
        assert.equal(configuration.tpdd, setup.path);
        assert.equal(configuration.disks, undefined);
        assert.deepEqual(setupFromConfiguration(configuration), setup);
        const tape = { ...configuration, cassette: "other.wav" };
        assert.deepEqual(setupFromConfiguration(tape), setup, "the disk remains the start choice");
    }
});

test("options keep only what differs from the machine's defaults, and the configuration carries them", () => {
    const ii = machine("apple2-ii");
    let setup: Setup = { machineId: ii.id, kind: "machine", options: {} };
    setup = withOption(ii, setup, "monitor", "autostart");
    setup = withOption(ii, setup, "ramKilobytes", 32);
    assert.deepEqual(setup.options, { monitor: "autostart", ramKilobytes: 32 });
    assert.equal(optionValue(ii, setup, "slot0"), "empty", "an option not changed has its default");
    setup = withOption(ii, setup, "monitor", "original");
    assert.deepEqual(setup.options, { ramKilobytes: 32 }, "back at the default, an option is dropped");
    assert.equal(setupConfiguration(setup).ramKilobytes, 32);
    assert.throws(() => withOption(ii, setup, "lowercase", true), /no lowercase/);
});

test("a setup reads as the machine, what it runs and the options changed", () => {
    const setup: Setup = { machineId: "apple2-ii", kind: "basic", path: "C:\\x\\hello.integer.bas", options: { monitor: "autostart" } };
    assert.equal(describeSetup(setup), "Apple II · hello.integer.bas · Monitor: Autostart");
});

test("a kept setup is used only while it still names a machine and something it runs", () => {
    assert.ok(isUsable({ machineId: "apple2-iiplus", kind: "machine", options: {} }));
    assert.ok(!isUsable(undefined));
    assert.ok(!isUsable({ machineId: "apple4", kind: "machine", options: {} }), "an unknown machine");
    assert.ok(!isUsable({ machineId: "trs80-model1-level1", kind: "disk", path: "x.dsk", options: {} }), "Level I has no disks");
    assert.ok(!isUsable({ machineId: "apple2-iie", kind: "source", options: {} }), "a source needs its file");
    assert.equal(machines.length, 106);
});

test("a BBC Micro's disk boots from drive 0 with SHIFT held as it starts, as SHIFT-BREAK does", () => {
    const disk = (id: string) => runChoices(machineById(id)!).find(choice => choice.kind === "disk")?.detail;
    assert.equal(disk("bbcb"), "Boots it from drive 0, as SHIFT-BREAK does");
    assert.equal(disk("apple2-iie-enhanced"), "Boots it from the first drive");
    const configuration = setupConfiguration({ machineId: "bbcb", kind: "disk", path: "welcome.ssd", options: {} });
    assert.deepEqual([configuration.disks, configuration.boot], [["welcome.ssd"], true]);
    assert.equal(setupConfiguration({ machineId: "bbcb", kind: "machine", options: {} }).boot, undefined, "only a disk boots");
});

test("a setup that starts from a disk keeps the drives it needs", () => {
    const disk: Setup = { machineId: "bbcb", kind: "disk", path: "welcome.ssd", options: {} };
    assert.ok(removesDrives(disk, "diskInterface", false));
    assert.ok(!removesDrives(disk, "diskInterface", true));
    assert.ok(!removesDrives({ ...disk, kind: "machine" }, "diskInterface", false));
});

test("a cartridge keeps BASIC out of its slot", () => {
    const atari = machine("atari800");
    const cartridge: Setup = { machineId: "atari800", kind: "cartridge", path: "star.rom", options: {} };
    assert.equal(optionValue(atari, cartridge, "basicCartridge"), "none");
    assert.match(atariBasicRefusal("It", setupConfiguration(cartridge), "basicCartridge", "c") ?? "", /BASIC's slot/);
    assert.equal(atariBasicRefusal("It", setupConfiguration(cartridge), "basicCartridge", "none"), undefined);
    assert.equal(atariBasicRefusal("It", setupConfiguration({ ...cartridge, kind: "machine" }), "basicCartridge", "c"), undefined);
    assert.equal(atariBasicRefusal("It", { ...setupConfiguration({ ...cartridge, path: "sdx.car" }), basicCartridge: "b" }, "basicCartridge", "c"), undefined,
        "BASIC on top of a SpartaDOS X cartridge");
    const built = { ...cartridge, machineId: "atari800xl" };
    assert.match(atariBasicRefusal("It", setupConfiguration(built), "basicCartridge", "b") ?? "", /covers the built-in BASIC/);

    // A Dragon's cartridge has its one port; its DOS brings the disk controller, which can still be taken out.
    const dragon = machine("dragon64");
    const pack: Setup = { machineId: "dragon64", kind: "cartridge", path: "game.dgn", options: {} };
    assert.match(refusal(dragon, pack, "diskController", true) ?? "", /cartridge in its one port/);
    assert.equal(refusal(dragon, { ...pack, kind: "machine" }, "diskController", true), undefined);
    const controller = dragon.choices.find(choice => choice.option === "diskController")!;
    const named = { machine: "dragon", dragonDos: "superdos" };
    assert.equal(settingValue(controller, named), true);
    assert.equal(withSetting(named, controller, false).diskController, false);
    assert.deepEqual(setupFromConfiguration(named)?.options, { diskController: true }, "its drives stay in a saved setup");
    assert.deepEqual(setupFromConfiguration({ ...named, diskController: false })?.options, {});

    // An XL's executable leaves its built-in BASIC off unless the launch turns it on, which its setup keeps.
    const xl = machineById("atari800xl")!;
    const program: Setup = { machineId: "atari800xl", kind: "executable", path: "a.xex", options: {} };
    assert.equal(optionValue(xl, program, "basicCartridge"), "none");
    assert.equal(optionDefault(xl, program, "basicCartridge"), "none");
    const on = withOption(xl, program, "basicCartridge", "b");
    assert.deepEqual(on.options, { basicCartridge: "b" });
    assert.deepEqual(setupFromConfiguration(setupConfiguration(on))?.options, { basicCartridge: "b" });
    assert.deepEqual(withOption(xl, on, "basicCartridge", "none").options, {});
    assert.deepEqual(withOption(xl, program, "video", "pal").options, { video: "pal" });
});

test("a setup's ROM moves it between the Levels' machines, keeping what still fits", () => {
    const level2 = machine("trs80-model1-level2");
    const tape: Setup = { machineId: level2.id, kind: "tape", path: "C:\\eliza.cas", options: {} };
    const level1 = withOption(level2, tape, "rom", "level1");
    assert.deepEqual(level1, { machineId: "trs80-model1-level1", kind: "tape", path: "C:\\eliza.cas", options: {} });
    assert.equal(setupConfiguration(level1).cassette, "C:\\eliza.cas", "the tape stays in");
    assert.equal(optionValue(machine("trs80-model1-level1"), level1, "ramKilobytes"), 4);
    assert.equal(optionValue(machine("trs80-model1-level1"), level1, "rom"), "level1");

    const old = withOption(level2, tape, "rom", "level2-1.2");
    assert.deepEqual(old.options, { revision: "1.2" });
    assert.equal(setupConfiguration(old).revision, "1.2");
    assert.equal(describeSetup(old), "TRS-80 Model I (Level II) · eliza.cas · ROM: Level II BASIC 1.2");
    assert.equal(optionDefault(level2, old, "ramKilobytes"), 48);

    const sixteen = withOption(machine("trs80-model1-level1"), level1, "ramKilobytes", 16);
    assert.deepEqual(sixteen.options, { ramKilobytes: 16 }, "16 KB is chosen on Level I");
    assert.deepEqual(withOption(machine("trs80-model1-level1"), sixteen, "rom", "level2").options, { ramKilobytes: 16 },
        "and stays when it moves to Level II");
    const big = withOption(machine("trs80-model1-level1"), level1, "ramKilobytes", 32);
    assert.deepEqual(big.options, { ramKilobytes: 32, expansionInterface: true }, "32 KB brings the Expansion Interface");
    assert.deepEqual(withOption(machine("trs80-model1-level1"), big, "expansionInterface", false).options, { ramKilobytes: 16 });

    const model3 = withOption(machine("trs80-model3"), { machineId: "trs80-model3", kind: "machine", options: { ramKilobytes: 32 } }, "rom", "level1");
    assert.deepEqual(model3, { machineId: "trs80-model3-level1", kind: "machine", options: { ramKilobytes: 32 } });
});

test("Level I refuses a disk, and a BASIC file that names its dialect keeps the ROM whose BASIC that is", () => {
    const level2 = machine("trs80-model1-level2");
    const level1 = machine("trs80-model1-level1");
    const basic = (on: typeof level2, file: string): Setup => ({ machineId: on.id, kind: "basic", path: file, options: {} });
    assert.match(refusal(level2, { machineId: level2.id, kind: "disk", path: "C:\\ldos.dsk", options: {} }, "rom", "level1") ?? "", /Level I cannot read/);
    // A file that names no dialect is the machine's BASIC, so either ROM runs it.
    assert.equal(refusal(level2, basic(level2, "C:\\a.bas"), "rom", "level1"), undefined);
    assert.equal(refusal(level1, basic(level1, "C:\\a.bas"), "rom", "level2"), undefined);
    assert.equal(refusal(level2, basic(level2, "C:\\a.level2.bas"), "rom", "level2-1.2"), undefined);
    assert.equal(refusal(level2, basic(level2, "C:\\a.level2.bas"), "rom", "level1"),
        "TRS-80 Model I (Level II) runs a.level2.bas, which is Level II BASIC, and Level I BASIC cannot load it.");
    assert.match(refusal(level1, basic(level1, "C:\\a.level1.bas"), "rom", "level2") ?? "", /a\.level1\.bas, which is Level I BASIC, and Level II BASIC cannot load it/);
    assert.equal(refusal(level1, basic(level1, "C:\\a.level1.bas"), "ramKilobytes", 16), undefined);

    // A 1541 cannot read a .d71, a .g71 or an MFM disk, so a 128 started from one keeps its 1571; a .d64 goes in either.
    const c128 = machine("c128");
    const disk = (file: string): Setup => ({ machineId: c128.id, kind: "disk", path: file, options: {} });
    assert.equal(refusal(c128, disk("C:\\cpm.D71"), "diskModel", "1541"), "Commodore 128 starts with a disk that a 1541 cannot read.");
    assert.equal(refusal(c128, disk("C:\\b.g71"), "diskModel", "1541"), "Commodore 128 starts with a disk that a 1541 cannot read.");
    assert.equal(refusal(c128, disk("C:\\game.d64"), "diskModel", "1541"), undefined);
    const model3 = machine("trs80-model3-level1");
    assert.match(refusal(model3, basic(model3, "C:\\a.level1.bas"), "rom", "level2") ?? "", /Level II BASIC cannot load it/);
    assert.equal(refusal(level2, { machineId: level2.id, kind: "tape", path: "C:\\a.cas", options: {} }, "rom", "level1"), undefined);
    assert.match(refusal(level2, { machineId: level2.id, kind: "disk", path: "C:\\ldos.dsk", options: {} }, "expansionInterface", false) ?? "",
        /keeps its expansion interface/);
});

test("a BASIC file's pragma names its dialect before its name does, as the debug host reads it", () => {
    const directory = mkdtempSync(path.join(tmpdir(), "retrocore-startflow-"));
    try {
        const file = path.join(directory, "game.level2.bas");
        writeFileSync(file, "\r\n10 REM retrocore level1\r\n20 P. 1\r\n");
        const level2 = { machine: "trs80-model1" };
        assert.equal(basicRomRefusal("M", file, level2), "M runs game.level2.bas, which is Level I BASIC, and Level II BASIC cannot load it.");
        assert.equal(basicRomRefusal("M", file, { machine: "trs80-model1", rom: "level1" }), undefined);
        writeFileSync(file, "' RETROCORE Level2\n");
        assert.equal(basicRomRefusal("M", file, level2), undefined, "the pragma is read in any case");
        writeFileSync(file, "10 PRINT\n");
        assert.equal(basicRomRefusal("M", file, level2), undefined, "with no pragma, the name says");
        assert.match(basicRomRefusal("M", file, { machine: "trs80-model1", rom: "level1" }) ?? "", /which is Level II BASIC/,
            "so Level I refuses it");
    } finally {
        rmSync(directory, { recursive: true, force: true });
    }
});

test("the PET and VIC-20 let a launch change the ROM for a file that names petbasic, cbmbasic's old name", () => {
    const directory = mkdtempSync(path.join(tmpdir(), "retrocore-startflow-"));
    try {
        const named = path.join(directory, "game.petbasic.bas");
        writeFileSync(named, "10 PRINT\n");
        assert.equal(basicRomRefusal("M", named, { machine: "pet2001" }), undefined, "by its name");
        assert.equal(basicRomRefusal("M", named, { machine: "vic20" }), undefined, "on the VIC-20 too");
        const pragma = path.join(directory, "game.bas");
        writeFileSync(pragma, "10 REM retrocore petbasic\n");
        assert.equal(basicRomRefusal("M", pragma, { machine: "pet2001" }), undefined, "by its pragma");
        writeFileSync(pragma, "10 REM retrocore PETBASIC\n");
        assert.equal(basicRomRefusal("M", pragma, { machine: "pet2001" }), undefined, "in any case");
        assert.match(basicRomRefusal("M", pragma, { machine: "trs80-model1" }) ?? "", /Level II BASIC cannot load it/,
            "and still not on a machine whose BASIC is another");
    } finally {
        rmSync(directory, { recursive: true, force: true });
    }
});

test("a Model I launch configuration's memory and ROM become its setup's options", () => {
    assert.deepEqual(setupFromConfiguration({ machine: "trs80-model1", rom: "level1", ramKilobytes: 16, cassette: "C:\\a.cas" }),
        { machineId: "trs80-model1-level1", kind: "tape", path: "C:\\a.cas", options: { ramKilobytes: 16 } });
    assert.deepEqual(setupFromConfiguration({ machine: "trs80-model1", revision: "1.2", expansionInterface: false })?.options,
        { revision: "1.2", expansionInterface: false }, "16 KB is what no interface gives, so it is left out");
    assert.deepEqual(setupFromConfiguration({ machine: "trs80-model1", ramKilobytes: 48, expansionInterface: true })?.options, {},
        "Level II's defaults are left out");
});

test("the TI-99/4A's P-Code card brings its memory expansion and keeps it", () => {
    const ti = machine("ti99-4a");
    const bare: Setup = { machineId: "ti99-4a", kind: "machine", options: {} };
    const pcode = withOption(ti, bare, "pcodeCard", true);
    assert.deepEqual(setupConfiguration(pcode).pcodeCard, true);
    assert.equal(optionValue(ti, bare, "memoryExpansion"), false);
    assert.equal(optionValue(ti, pcode, "memoryExpansion"), true);
    assert.equal(refusal(ti, bare, "memoryExpansion", false), undefined);
    assert.equal(refusal(ti, pcode, "memoryExpansion", false), "TI-99/4A has the P-Code card, so it keeps its memory expansion.");
    assert.equal(refusal(ti, pcode, "pcodeCard", false), undefined);

    // The console's own 32K serves the card too.
    assert.equal(refusal(ti, pcode, "memoryExpansion", "16-bit"), undefined);
    const modified = withOption(ti, withOption(ti, bare, "memoryExpansion", "16-bit"), "pcodeCard", true);
    assert.equal(setupConfiguration(modified).memoryExpansion, "16-bit");

    // A launch that rules the memory expansion out takes the card with it.
    const card = ti.choices.find(choice => choice.option === "pcodeCard")!;
    assert.deepEqual(withSetting({ machine: "ti99-4a", memoryExpansion: false }, card, true), { machine: "ti99-4a", pcodeCard: true });
});

test("a Sol-20 launch with an empty disk slot preserves the North Star disk controller", () => {
    assert.deepEqual(setupFromConfiguration({ machine: "sol", disks: [null] })?.options, { diskController: "northStar" });
    assert.deepEqual(setupFromConfiguration({ machine: "sol", disks: [] })?.options, {});
});

test("a Sol-20 launch leaves zipped disk density to the host and refuses MDS-A for double-density disks", () => {
    const sol20 = machine("sol20");
    const directory = mkdtempSync(path.join(tmpdir(), "retrocore-sol-dd-"));
    try {
        const sd = path.join(directory, "sd.nsi");
        const dd = path.join(directory, "dd.nsi");
        const zipped = path.join(directory, "dd.zip");
        writeFileSync(sd, Buffer.alloc(89_600));
        writeFileSync(dd, Buffer.alloc(179_200));
        writeFileSync(zipped, Buffer.alloc(64));

        assert.deepEqual(setupFromConfiguration({ machine: "sol", disks: [zipped] })?.options, {});
        const diskChoice = sol20.choices.find(choice => choice.option === "diskController")!;
        assert.equal(withSetting({ machine: "sol", disks: [zipped] }, diskChoice, "northStar").diskController, "northStar");
        assert.equal(withSetting({ machine: "sol", disks: [zipped] }, diskChoice, "northStarDoubleDensity").diskController, "northStarDoubleDensity");
        assert.deepEqual(setupFromConfiguration({ machine: "sol", disks: [dd] })?.options, { diskController: "northStarDoubleDensity" });

        const ddSetup: Setup = { machineId: "sol20", kind: "disk", path: dd, options: {} };
        assert.match(refusal(sol20, ddSetup, "diskController", "northStar") ?? "", /MDS-A-D/);
        assert.equal(refusal(sol20, ddSetup, "diskController", "northStarDoubleDensity"), undefined);

        const sdSetup: Setup = { machineId: "sol20", kind: "disk", path: sd, options: {} };
        assert.equal(refusal(sol20, sdSetup, "diskController", "northStarDoubleDensity"), undefined);
    } finally {
        rmSync(directory, { recursive: true, force: true });
    }
});

function buildZip(entryName: string, content: Buffer, deflate: boolean): Buffer {
    const nameBytes = Buffer.from(entryName, "utf8");
    const payload = deflate ? deflateRawSync(content) : content;
    const method = deflate ? 8 : 0;
    const localHeader = Buffer.alloc(30 + nameBytes.length);
    localHeader.writeUInt32LE(0x04034B50, 0);
    localHeader.writeUInt16LE(20, 4);
    localHeader.writeUInt16LE(method, 8);
    localHeader.writeUInt32LE(payload.length, 18);
    localHeader.writeUInt32LE(content.length, 22);
    localHeader.writeUInt16LE(nameBytes.length, 26);
    nameBytes.copy(localHeader, 30);

    const centralOffset = localHeader.length + payload.length;
    const centralHeader = Buffer.alloc(46 + nameBytes.length);
    centralHeader.writeUInt32LE(0x02014B50, 0);
    centralHeader.writeUInt16LE(20, 4);
    centralHeader.writeUInt16LE(20, 6);
    centralHeader.writeUInt16LE(method, 10);
    centralHeader.writeUInt32LE(payload.length, 20);
    centralHeader.writeUInt32LE(content.length, 24);
    centralHeader.writeUInt16LE(nameBytes.length, 28);
    centralHeader.writeUInt32LE(0, 42);
    nameBytes.copy(centralHeader, 46);

    const eocd = Buffer.alloc(22);
    eocd.writeUInt32LE(0x06054B50, 0);
    eocd.writeUInt16LE(1, 8);
    eocd.writeUInt16LE(1, 10);
    eocd.writeUInt32LE(centralHeader.length, 12);
    eocd.writeUInt32LE(centralOffset, 16);

    return Buffer.concat([localHeader, payload, centralHeader, eocd]);
}

test("a Sol-20 launch detects zipped Helios II .raw images", () => {
    const directory = mkdtempSync(path.join(tmpdir(), "retrocore-sol-helios-"));
    try {
        const storedZip = path.join(directory, "stored.zip");
        const deflatedZip = path.join(directory, "b1d1.zip");
        const nsiZip = path.join(directory, "disk.zip");
        const rawBody = Buffer.from(`HELIOS raw\nTRACK 0 0 1000\n${"120 ".repeat(1000)}\n`, "ascii");
        writeFileSync(storedZip, buildZip("ptdos.raw", rawBody, false));
        writeFileSync(deflatedZip, buildZip("ptdos.raw", rawBody, true));
        writeFileSync(nsiZip, buildZip("disk.nsi", Buffer.alloc(64), false));

        assert.equal(solDiskControllerFor({ machine: "sol", disks: [storedZip] }), "helios");
        assert.equal(solDiskControllerFor({ machine: "sol", disks: [deflatedZip] }), "helios");
        assert.deepEqual(setupFromConfiguration({ machine: "sol", disks: [deflatedZip] })?.options, { diskController: "helios" });
        assert.equal(solDiskControllerFor({ machine: "sol", disks: [nsiZip] }), undefined);
    } finally {
        rmSync(directory, { recursive: true, force: true });
    }
});
