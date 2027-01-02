// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import * as path from "node:path";
import { test } from "node:test";
import { catalogMachine, drops1571, groupedMachines, holds1571Disk, launchConfiguration, machineById, machines, settingValue, withSetting, shownChoices, type MachineChoice } from "../machines";

interface OptionSchema { type?: string; enum?: unknown[]; enumDescriptions?: string[]; default?: unknown; description?: string; anyOf?: OptionSchema[] }

// The launch options package.json declares, which VS Code checks launch.json against.
const options: Record<string, OptionSchema> = JSON.parse(readFileSync(path.resolve(__dirname, "../../package.json"), "utf8"))
    .contributes.debuggers[0].configurationAttributes.launch.properties;

// Whether the schema allows a value: in its enum, of its type, or in one of its alternatives.
function allows(schema: OptionSchema, value: unknown): boolean {
    if (schema.anyOf !== undefined) return schema.anyOf.some(alternative => allows(alternative, value));
    if (schema.enum !== undefined) return schema.enum.includes(value);
    return schema.type === undefined || (schema.type === "integer" ? Number.isInteger(value) : typeof value === schema.type);
}

/** The settings of a machine's printer port, as the launch defaults them. */
const printing = [["printer", "none"], ["printerSpeed", "real"], ["printerLayout", "flowing"], ["printerFonts", "used"], ["printerPaper", "margin"], ["printerDensity", 10]];

/** The settings of a printer on Commodore's serial bus. */
const busPrinting = printing.slice(0, 5);

test("a Macintosh's former option for its ImageWriter is its printer, and leaves with it", () => {
    const former = { machine: "macplus", imageWriter: true, printerSpeed: "full" };
    const choices = machineById("macplus")?.choices ?? [];
    const printer = choices.find(choice => choice.option === "printer");
    assert.ok(printer);
    assert.equal(settingValue(printer, former), "imagewriter");
    assert.ok(shownChoices(choices, former).some(choice => choice.option === "printerSpeed"));
    assert.deepEqual(withSetting(former, printer, "imagewriter2"), { machine: "macplus", printer: "imagewriter2", printerSpeed: "full" });
    assert.deepEqual(withSetting(former, printer, "none"), { machine: "macplus" });
});

test("each machine's configuration is launch options package.json declares, with values it allows", () => {
    for (const machine of machines) {
        for (const [option, value] of Object.entries(machine.configuration)) {
            assert.ok(options[option], `${machine.label}: ${option} is a launch option`);
            assert.ok(allows(options[option], value), `${machine.label}: ${option} allows ${value}`);
        }
    }
});

test("the quick picks' groups have every machine once", () => {
    const grouped = groupedMachines();
    for (const group of grouped) assert.notEqual(group.machines.length, 0, group.label);
    assert.deepEqual(grouped.flatMap(group => group.machines.map(machine => machine.id)).sort(), machines.map(machine => machine.id).sort());
});

test("an Alto's Trident packs bring their drives, which take the packs with them", () => {
    const tridents = machineById("alto")?.choices.find(choice => choice.option === "tridentDrives");
    assert.ok(tridents !== undefined);
    const two = { machine: "alto", hardDisks: ["a.dsk80", null] };
    assert.equal(settingValue(tridents, { machine: "alto" }), 0);
    assert.equal(settingValue(tridents, two), 2);
    assert.deepEqual(withSetting(two, tridents, 1), { machine: "alto", hardDisks: ["a.dsk80"] });
    assert.deepEqual(withSetting(two, tridents, 0), { machine: "alto" });
    assert.deepEqual(withSetting({ machine: "alto", hardDisks: ["a.dsk80"] }, tridents, 2), { machine: "alto", hardDisks: ["a.dsk80"], tridentDrives: 2 });
});

test("an Apple IIgs's UniDisk images bring their drives, which take the disks with them", () => {
    const drives = machineById("apple2gs")?.choices.find(choice => choice.option === "uniDisks");
    assert.ok(drives !== undefined);
    const two = { machine: "apple2gs", uniDiskImages: ["a.po", null] };
    assert.equal(settingValue(drives, { machine: "apple2gs" }), 0);
    assert.equal(settingValue(drives, two), 2);
    assert.deepEqual(withSetting(two, drives, 1), { machine: "apple2gs", uniDiskImages: ["a.po"] });
    assert.deepEqual(withSetting(two, drives, 0), { machine: "apple2gs" });
});

test("a Tandy 1000's hard disks bring their card, which takes them with it", () => {
    const card = machineById("tandy1000sx")?.choices.find(choice => choice.option === "hardDiskCard");
    assert.ok(card !== undefined);
    const disk = { machine: "tandy1000", model: "1000sx", hardDisks: ["a.img"] };
    const without = { machine: "tandy1000", model: "1000sx" };
    assert.equal(settingValue(card, without), false);
    assert.equal(settingValue(card, disk), true);
    assert.deepEqual(withSetting(disk, card, false), without);
    assert.deepEqual(withSetting(without, card, true), { ...without, hardDiskCard: true });
});

test("each choice sets a launch option to values it allows, and its default is one of them", () => {
    for (const machine of machines) {
        for (const choice of machine.choices) {
            const schema = options[choice.option];
            assert.ok(schema, `${machine.label}: ${choice.option} is a launch option`);
            for (const value of choice.values) {
                // A value that stands for several launch options, as Level II 1.2 does, is checked as those options.
                for (const [option, launched] of Object.entries(value.launch ?? { [choice.option]: value.value })) {
                    assert.ok(options[option] && allows(options[option], launched), `${machine.label}: ${option} allows ${String(launched)}`);
                    if (option === "rom") assert.ok(["level1", "level2"].includes(String(launched)), `${machine.label}: the host knows rom ${String(launched)}`);
                }
            }
            assert.ok(choice.values.some(value => value.value === choice.default), `${machine.label}: ${choice.option}'s default is a value`);
            // The schema's defaults are the Apple II's; the TRS-80s' differ, as their own descriptions say.
            // So does the IIc's connector, which has its mouse.
            if (schema.default !== undefined && machine.configuration.machine === "apple2"
                && !(["apple2-iic", "apple2-iic-plus"].includes(machine.id) && choice.option === "controllerType")) {
                assert.equal(choice.default, schema.default, `${machine.label}: ${choice.option} defaults as the debug host does`);
            }
        }
    }
});

test("the machines are the ones agreed, each with its own id and name, in order", () => {
    assert.deepEqual(machines.map(machine => machine.label), [
        "Apple IIe (enhanced)", "Apple IIe", "Apple IIc", "Apple IIc Plus", "Apple II Plus", "Apple II", "Apple III", "Apple III Plus",
        "TRS-80 Model I (Level II)",
        "TRS-80 Model I (Level I)", "TRS-80 Model III", "TRS-80 Model III (Level I)", "TRS-80 Model 4", "TRS-80 Model 4P",
        "TRS-80 Model II", "TRS-80 Model 12", "TRS-80 Model 16 (Z80 side)", "TRS-80 Model 100", "Tandy 102", "Apple-1", "TRS-80 Color Computer",
        "TRS-80 Color Computer 2", "TRS-80 Color Computer 3", "CP 400", "MX-1600", "Color 64", "CD-6809", "Micro-SEP 1600", "Micro-SEP Model 3",
        "Dragon 32", "Dragon 64", "Tano Dragon 64", "Dragon 200", "Dragon 200-E",
        "Commodore PET 2001 (BASIC 2)", "Commodore PET 2001",
        "Commodore PET 4032", "Commodore PET 4032 (business keyboard)", "Commodore VIC-20", "Commodore 64", "Commodore 128", "BBC Micro Model B", "BBC Micro Model A",
        "Atari 800", "Atari 400", "Atari 1200XL", "Atari 600XL", "Atari 800XL", "Atari 65XE", "Atari 130XE", "Atari ST", "Atari Mega ST", "Atari STacy", "Atari STE", "Atari Mega STE", "MITS Altair 8800", "IMSAI 8080", "Processor Technology Sol-20", "Processor Technology Sol-10", "OSI Model 400 (6502)", "OSI Model 400 (6800)", "Kaypro II",
        "Kaypro 4", "Apple IIgs (ROM 01)", "Apple IIgs (ROM 03)", "Apple Lisa 2",
        "Macintosh 128K", "Macintosh 512K", "Macintosh 512K enhanced", "Macintosh Plus", "Macintosh SE", "Macintosh SE FDHD", "Macintosh Classic",
        "ColecoVision", "Coleco Adam",
        "Xerox Alto II", "Xerox Alto I", "TI-99/4A", "TI-99/4QI", "TI-99/4",
        "Spectravideo SVI-728 (MSX)", "Yamaha CX5M (MSX)", "Philips NMS 8250 (MSX2)", "Panasonic FS-A1WX (MSX2+)", "Panasonic FS-A1ST (MSX turbo R)", "ZX Spectrum 48K", "ZX Spectrum 16K", "ZX Spectrum 128", "ZX Spectrum +2", "ZX Spectrum +2A", "ZX Spectrum +3", "Sinclair ZX81", "Sinclair ZX80", "Timex Sinclair 1000", "Timex Sinclair 1500", "Jupiter Ace", "Amstrad CPC 464", "Amstrad CPC 664", "Amstrad CPC 6128", "IBM PC", "IBM PC XT", "IBM PC AT", "286 clone", "IBM PCjr", "Tandy 1000", "Tandy 1000 SX"
    ]);
    for (const [id, model, board] of [["apple2gs", "rom01", 256], ["apple2gs-rom03", "rom03", 1152]] as const) {
        const iigs = machineById(id);
        assert.deepEqual(iigs?.configuration, { machine: "apple2gs", model });
        assert.equal(iigs?.diskOption, "diskImage");
        const memory = iigs?.choices.find(choice => choice.option === "ramKilobytes");
        assert.deepEqual(memory?.values.map(value => value.value), [board + 4096, board + 1024, board]);
        assert.equal(memory?.default, board + 4096, "the launch's own default");
    }
    assert.equal(catalogMachine({ machine: "apple2gs" })?.id, "apple2gs", "ROM 01 is the launch's default");
    assert.deepEqual(machineById("ti99-4a")?.configuration, { machine: "ti99-4a" });
    assert.deepEqual(
        machineById("ti99-4a")?.choices.map(choice => [choice.option, choice.default]),
        [["video", "ntsc"], ["memoryExpansion", false], ["diskController", false], ["rs232Card", false], ...printing,
            ["pcodeCard", false], ["speech", false], ["tiExtendedBasic", false], ["sound", "speaker"]],
        "the expansion box's cards are off and sound on unless chosen otherwise");
    assert.deepEqual(machineById("ti99-4qi")?.choices, machineById("ti99-4a")?.choices);
    assert.deepEqual(machineById("ti99-4")?.choices, machineById("ti99-4a")?.choices.slice(1), "it has no PAL model");
    for (const [id, model] of [["ti99-4a", undefined], ["ti99-4a", "99-4a"], ["ti99-4qi", "99-4qi"], ["ti99-4", "99-4"]]) {
        assert.equal(catalogMachine({ machine: "ti99-4a", model })?.id, id);
    }
    assert.equal(machineById("ti99-4a")?.programs, undefined, "it takes a source file or a binary");
    assert.deepEqual(machineById("ti99-4a")?.basicDialects, ["tibasic", "tiextendedbasic"]);
    assert.deepEqual(machineById("ti99-4")?.basicDialects, ["tibasic", "tiextendedbasic"]);
    assert.deepEqual(machineById("altair")?.configuration, { machine: "altair" });
    assert.deepEqual(machineById("msx")?.basicDialects, ["msx"]);
    for (const model of ["spectrum", "spectrum16"]) assert.deepEqual(machineById(model)?.basicDialects, ["spectrum"], model);
    assert.deepEqual(machineById("spectrum128")?.basicDialects, [], "its own ROM runs 128 BASIC, which the debugger doesn't follow");
    for (const model of ["zx81", "ts1000", "ts1500"]) assert.deepEqual(machineById(model)?.basicDialects, ["zx81"], model);
    assert.deepEqual(machineById("zx80")?.basicDialects, [], "its 4K BASIC is another");
    assert.deepEqual(machineById("altair")?.basicDialects, ["altair4k", "altair8k", "altairextended", "altairdisk"]);
    assert.ok(machineById("altair")?.basicImage, "its BASIC is a memory image, which a basic launch asks for");
    assert.deepEqual(machineById("imsai")?.configuration, { machine: "imsai" });
    assert.deepEqual(machineById("sol20")?.configuration, { machine: "sol", model: "sol20" });
    assert.deepEqual(machineById("sol10")?.configuration, { machine: "sol", model: "sol10" });
    assert.deepEqual(machineById("sol20")?.diskFormats, ["nsi", "raw"]);
    assert.deepEqual(machineById("sol10")?.diskFormats, []);
    assert.deepEqual(machineById("sol20")?.tapeFormats, ["wav", "svt", "ent"]);
    assert.deepEqual(machineById("sol10")?.tapeFormats, ["wav", "svt", "ent"]);
    assert.equal(machineById("sol20")?.tapeOption, "cassette1");
    assert.equal(machineById("sol10")?.tapeOption, "cassette1");
    assert.ok(machineById("sol20")?.choices.some(choice => choice.option === "ramKilobytes"));
    assert.equal(machineById("sol10")?.choices.some(choice => choice.option === "ramKilobytes"), false);
    assert.ok(machineById("sol20")?.choices.some(choice => choice.option === "diskController"));
    assert.equal(machineById("sol10")?.choices.some(choice => choice.option === "diskController"), false);
    assert.equal(catalogMachine({ machine: "sol" })?.id, "sol20", "Sol-20 is the default model");
    assert.equal(catalogMachine({ machine: "sol", model: "sol10" })?.id, "sol10");
    assert.deepEqual(machineById("osi400-6800")?.configuration, { machine: "osi400", model: "6800" });
    assert.deepEqual(machineById("trs80-model100")?.configuration, { machine: "trs80-model100", model: "100" });
    assert.deepEqual(machineById("tandy102")?.configuration, { machine: "trs80-model100", model: "102" });
    assert.deepEqual(machineById("tandy102")?.diskFormats, ["pdd1", "pdd2"], "the Tandy 102 takes the Portable Disk Drive's images");
    assert.equal(machineById("tandy102")?.diskOption, "tpdd");
    assert.deepEqual(machineById("trs80-model100")?.diskFormats, ["pdd1", "pdd2"]);
    assert.equal(machineById("trs80-model100")?.diskOption, "tpdd");
    assert.deepEqual(machineById("trs80-model100")?.basicDialects, ["model100"], "a BASIC launch steps through the ROM's SDK source");
    assert.deepEqual(machineById("tandy102")?.basicDialects, ["model100"]);
    assert.deepEqual(machineById("altair")?.diskFormats, ["dsk", "nsi"], "the 88-DCDD's and the 88-MDS's SIMH images, and North Star's");
    assert.deepEqual(machineById("altair")?.tapeFormats, ["tap"], "an Altair tape loads through MBL");
    assert.deepEqual(machineById("apple3")?.configuration, { machine: "apple3" });
    assert.deepEqual(machineById("apple3")?.basicDialects, ["business"]);
    assert.equal(machineById("apple3")?.basicDisk, "The Business BASIC disk");
    assert.equal(new Set(machines.map(machine => machine.id)).size, machines.length);
    assert.equal(machineById("apple2-iiplus")?.configuration.model, "iiplus");
    assert.equal(machineById("nothing"), undefined);
});

test("the listing page's links to the repository name files that are there", () => {
    const readme = readFileSync(path.resolve(__dirname, "../../README.md"), "utf8");
    const files = [...readme.matchAll(/github\.com\/JeremyKuhne\/Retrocore\/blob\/main\/([^)#]+)/g)].map(match => match[1]);
    assert.ok(files.includes("docs/ColecoAdam.md") && files.includes("docs/VSCode.md"));
    for (const file of files) assert.ok(existsSync(path.resolve(__dirname, "../../..", file)), file);
});

test("the PET disk model descriptions distinguish read formats from Save As", () => {
    const descriptions = options.diskModel.enumDescriptions ?? [];
    assert.match(descriptions[0] ?? "", /D64, D67 and G64 images; D64 sectors for Save As/);
    assert.match(descriptions[1] ?? "", /D64, D67 and G64 images; D67 sectors for Save As/);
});

test("the ROM descriptions say where the Lisa's and the Coleco machines' ROMs come from", () => {
    const descriptions = options.machine.enumDescriptions ?? [];
    assert.match(descriptions.find(description => description.startsWith("The Apple Lisa 2")) ?? "", /SDK's build/);
    assert.match(descriptions.find(description => description.startsWith("The ColecoVision")) ?? "", /on the ROM library's ROMs/);
    assert.match(options.roms.description ?? "", /the Lisa, the Coleco Adam, the TI-99\/4A \(the 99\/4QI and the 99\/4 too\), the Apple IIgs, the Macintosh \(the Classic's without the startup disk in it\), the Atari ST, the MSX \(the FS-A1WX's and the FS-A1ST's without their built-in programs\), the ZX Spectrum and its ZX Interface 1, the ZX81, the ZX80 and the Timex Sinclair 1000 and 1500, the Jupiter Ace, the Amstrad CPC, the IBM PC, PC XT, PC AT and PCjr, the Tandy 1000 and 1000 SX and the TRS-80/);
    assert.match(options.sdkRoms.description ?? "", /Os7\.asm, Eos\.asm and SmartWriter\.asm/);
});

test("a machine's launch configuration boots it with the packaged debug host", () => {
    const plus = machineById("apple2-iiplus");
    assert.ok(plus);
    assert.deepEqual(launchConfiguration(plus), {
        type: "retrocore", request: "launch", name: "Apple II Plus (Retrocore)", machine: "apple2", model: "iiplus", stopOnEntry: false
    });
    assert.equal(launchConfiguration(plus, "Mine").name, "Mine");
    for (const machine of machines) assert.equal("debugHost" in launchConfiguration(machine), false);
});

test("what each machine runs: Apple disks and DOS, the Model I's disks and tapes, the Apple-1's tapes, and each BASIC", () => {
    for (const machine of machines) {
        if (machine.configuration.machine === "apple2") {
            // The IIc and IIc Plus have no slot for a hard disk's controller, and their ROMs start no 13-sector disks.
            assert.deepEqual(machine.diskFormats, machine.id === "apple2-iic"
                ? ["dsk", "do", "po", "woz", "nib", "a2r", "scp", "raw"]
                : machine.id === "apple2-iic-plus" ? ["2mg", "po", "img", "dsk", "do", "woz", "nib", "a2r", "scp", "raw"]
                : ["dsk", "do", "po", "woz", "nib", "d13", "2mg", "hdv", "a2r", "scp", "raw"]);
            assert.equal(machine.diskOption, "diskImage");
            assert.equal(machine.dos, true);
        }
    }
    assert.deepEqual(machineById("apple2-ii")?.basicDialects, ["integer"]);
    assert.deepEqual(machineById("coco2")?.basicDialects, ["colorbasic"]);
    assert.deepEqual(machineById("dragon64")?.basicDialects, ["dragonbasic"]);
    assert.deepEqual(machineById("coco3")?.basicDialects, ["colorbasic"], "Super Extended BASIC is Color BASIC's dialect");
    assert.deepEqual(machineById("trs80-model1-level2")?.tapeFormats, ["cas"]);
    assert.deepEqual(machineById("trs80-model1-level1")?.diskFormats, [], "Level I has no disks");
    assert.deepEqual(machineById("trs80-model4p")?.tapeFormats, [], "the 4P has no cassette port");
    assert.deepEqual(machineById("trs80-model4")?.configuration, { machine: "trs80-model3", model: "4" });
    assert.deepEqual(machineById("trs80-model3")?.basicDialects, ["level2"], "Model III BASIC is Level II's");
    assert.deepEqual(machineById("trs80-model3-level1")?.configuration,
        { machine: "trs80-model3", model: "3", rom: "level1" });
    assert.deepEqual(machineById("trs80-model4p")?.basicDialects, [], "the 4P boots from disk");
    assert.deepEqual(machineById("trs80-model2")?.diskFormats, ["imd", "dmk", "jv3", "dsk", "td0", "hfe", "a2r", "scp", "raw"]);
    assert.deepEqual(machineById("kaypro2")?.diskFormats, ["img", "dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"]);
    assert.deepEqual(machineById("kaypro2")?.basicDialects, ["mbasic"], "CP/M's MBASIC");
    assert.equal(machineById("kaypro2")?.basicDisk, "A CP/M system disk with MBASIC.COM", "a BASIC file needs CP/M and MBASIC");
    assert.deepEqual(machineById("lisa")?.diskFormats, ["image", "dc42", "a2r", "scp", "raw"], "DiskCopy 4.2 images, as .image or .dc42, and flux");
    assert.deepEqual(machineById("lisa")?.basicDialects, [], "the Lisa has no BASIC");
    assert.deepEqual(machineById("apple2gs")?.basicDialects, ["applesoft"], "a BASIC launch steps through the ROM's SDK source");
    assert.deepEqual(machineById("apple2gs-rom03")?.basicDialects, ["applesoft"]);
    assert.deepEqual(machineById("adam")?.basicDialects, ["smartbasic"]);
    assert.equal(machineById("adam")?.basicTape, "SmartBASIC's Data Pack", "a BASIC file needs SmartBASIC's tape");
    assert.equal(machineById("adam")?.basicDisk, undefined);
    assert.deepEqual(machineById("apple1")?.tapeFormats, ["wav"]);
    assert.deepEqual(machineById("apple1")?.diskFormats, [], "the Apple-1 has no disks");
    assert.deepEqual(machineById("apple1")?.basicDialects, ["apple1"], "Apple-1 BASIC loads into its $E000 bank");
    for (const id of ["coco1", "coco2", "coco3", "cp400", "mx1600", "color64", "cd6809", "microsep1600", "microsep3"]) {
        const coco = machineById(id);
        assert.equal(coco?.configuration.machine, "coco");
        assert.equal(coco?.configuration.model, id);
        assert.deepEqual(coco?.diskFormats, ["dsk", "jvc", "vdk", "dmk", "hfe", "a2r", "scp", "raw"]);
        assert.deepEqual(coco?.tapeFormats, ["cas", "wav"], "a CoCo plays a .wav recording as sound");
        assert.deepEqual(coco?.cartridgeFormats, ["ccc", "rom"], "every CoCo takes a ROM pack");
    }
    for (const id of ["pet2001-basic2", "pet2001"]) {
        const pet = machineById(id);
        assert.deepEqual(pet?.configuration, { machine: "pet", model: id });
        assert.deepEqual(pet?.diskFormats, [], "the 2001's disks are added in the Machine view");
        assert.deepEqual(pet?.tapeFormats, ["tap", "wav", "prg", "t64"]);
        assert.equal(pet?.tapeOption, "cassette1", "a tape starts in the built-in Datasette");
        assert.deepEqual(pet?.programFormats, ["prg", "bin"]);
        assert.deepEqual(pet?.choices.map(choice => choice.option), ["ramKilobytes", "sound", "snow"]);
        assert.equal(pet?.choices[0].default, 8);
        assert.equal(pet?.choices[2].default, id === "pet2001", "snow by default only on the 2001 with BASIC 1, as the launch has it");
    }
    assert.deepEqual(machineById("pet2001")?.basicDialects, ["cbmbasic"], "one dialect, whose version the ROMs pick");
    assert.deepEqual(machineById("pet2001-basic2")?.basicDialects, ["cbmbasic"]);
    for (const id of ["pet4032", "pet4032-business"]) {
        const pet = machineById(id);
        assert.deepEqual(pet?.configuration, { machine: "pet", model: id });
        assert.deepEqual(pet?.diskFormats, ["d64", "d67", "g64", "a2r", "scp", "raw"], "the 4032's 4040 reads D67, though it saves D64");
        assert.deepEqual(pet?.tapeFormats, ["tap", "wav", "prg", "t64"]);
        assert.deepEqual(pet?.basicDialects, ["cbmbasic"]);
        assert.deepEqual(pet?.choices.map(choice => choice.option), ["ramKilobytes", "sound"], "the 4032's board has no snow");
        assert.equal(pet?.choices[0].default, 32);
    }
    for (const id of ["apple2-iie-enhanced", "apple2-iie", "apple2-iic", "apple2-iic-plus", "apple2-iiplus", "apple2-ii", "apple2gs", "apple2gs-rom03", "coco1", "coco2", "coco3",
        "vic20", "c64", "c128", "atari800", "atari130xe"]) {
        const port = machineById(id)?.choices.find(choice => choice.option === "controllerType");
        assert.equal(port?.default, id.startsWith("apple2-iic") ? "mouse" : "joystick", id);
        assert.ok(port?.values.some(value => value.value === "koalaPad"), id);
    }
    const vic20 = machineById("vic20");
    assert.deepEqual(vic20?.configuration, { machine: "vic20" }, "no model: NTSC or PAL is the video choice");
    assert.deepEqual(vic20?.diskFormats, ["d64", "g64", "nib", "nbz", "a2r", "scp", "raw"], "a disk brings a 1541 as device 8");
    assert.deepEqual(vic20?.tapeFormats, ["tap", "wav", "prg", "t64"]);
    assert.equal(vic20?.tapeOption, undefined, "its one Datasette is cassette");
    assert.deepEqual(vic20?.programFormats, ["prg", "bin"]);
    assert.deepEqual(vic20?.basicDialects, ["cbmbasic"]);
    assert.deepEqual(vic20?.cartridgeFormats, ["a0", "b0", "20", "40", "60", "70", "prg", "crt", "bin"]);
    assert.deepEqual(vic20?.choices.map(choice => choice.option), ["video", "ramExpansion", ...busPrinting.map(([option]) => option), "userPort", "serialBaud", "controllerType", "sound"]);
    assert.deepEqual(vic20?.choices.map(choice => choice.default), ["ntsc", "none", ...busPrinting.map(([, value]) => value), "none", 1200, "joystick", "speaker"], "as the launch defaults them");
    const c64 = machineById("c64");
    assert.deepEqual(c64?.configuration, { machine: "c64" }, "no model: NTSC or PAL is the video choice");
    assert.deepEqual([c64?.diskFormats, c64?.tapeFormats, c64?.cartridgeFormats], [["d64", "g64", "d81", "nib", "nbz", "a2r", "scp", "raw"], ["tap", "wav", "prg", "t64"], ["crt", "bin"]]);
    assert.deepEqual(c64?.programFormats, ["prg", "bin"]);
    assert.deepEqual(c64?.basicDialects, ["cbmbasic"]);
    assert.deepEqual(c64?.choices.map(choice => choice.option), ["video", "sid", "ramExpansion", ...busPrinting.map(([option]) => option), "userPort", "serialBaud", "controllerType", "sound"]);
    assert.deepEqual(c64?.choices.map(choice => choice.default), ["ntsc", "6581", "none", ...busPrinting.map(([, value]) => value), "none", 1200, "joystick", "speaker"], "as the launch defaults them");
    const c128 = machineById("c128");
    assert.deepEqual(c128?.configuration, { machine: "c128" });
    assert.deepEqual([c128?.diskFormats, c128?.tapeFormats, c128?.cartridgeFormats], [["d64", "g64", "d71", "g71", "d81", "nib", "nbz", "a2r", "scp", "raw"], ["tap", "wav", "prg", "t64"], ["crt", "bin"]]);
    assert.deepEqual(c128?.basicDialects, ["basic7"]);
    assert.deepEqual(c128?.choices.map(choice => choice.option), ["video", "romYear", "display", "ramExpansion", "diskModel", ...busPrinting.map(([option]) => option), "userPort", "serialBaud", "controllerType", "sound"]);
    const romYear = c128?.choices.find(choice => choice.option === "romYear");
    assert.ok(romYear !== undefined);
    assert.deepEqual(withSetting({ machine: "c128" }, romYear, 1986), { machine: "c128", romYear: 1986 }, "the library's default set can be 1985's");
    assert.deepEqual(c128?.choices.map(choice => choice.default), ["ntsc", 1986, "40", "none", "1571", ...busPrinting.map(([, value]) => value), "none", 1200, "joystick", "speaker"], "as the launch defaults them");
    assert.deepEqual(machineById("bbcb")?.configuration, { machine: "bbc", model: "bbcb" });
    assert.deepEqual(machineById("bbcb")?.diskFormats, ["ssd", "dsd", "hfe", "a2r", "scp", "raw"]);
    assert.deepEqual(machineById("bbcb")?.basicDialects, ["bbcbasic"]);
    assert.deepEqual(machineById("bbca")?.diskFormats, [], "the Model A has no disk interface");
    assert.deepEqual(machineById("bbca")?.tapeFormats, ["uef"]);
    for (const id of ["atari800", "atari400", "atari1200xl", "atari600xl", "atari800xl", "atari65xe", "atari130xe"]) {
        const atari = machineById(id);
        assert.deepEqual(atari?.configuration, { machine: "atari800", model: id });
        assert.deepEqual(atari?.diskFormats, ["atr", "xfd", "atx", "a2r", "scp", "raw"]);
        assert.deepEqual(atari?.tapeFormats, ["cas", "wav"]);
        assert.deepEqual(atari?.basicDialects, ["atari"]);
        assert.deepEqual(atari?.executableFormats, ["xex"]);
        assert.deepEqual(atari?.cartridgeFormats, ["rom", "car"]);
        assert.deepEqual(atari?.choices.map(choice => choice.option), ["basicCartridge", "video", "diskDrive", "controllerType", "printer", "printerSpeed", "printerLayout", "printerFonts", "printerPaper", "printerDensity", "sound"]);
    }
    const basicOf = (id: string): unknown => machineById(id)?.choices.find(choice => choice.option === "basicCartridge")?.default;
    assert.deepEqual(["atari800", "atari1200xl", "atari600xl", "atari800xl", "atari65xe", "atari130xe"].map(basicOf), ["c", "c", "b", "b", "c", "c"],
        "the revision each was sold with, or the last");
    const lisa = machineById("lisa");
    assert.deepEqual(machineById("kaypro2")?.choices.map(choice => [choice.option, choice.default]),
        [...printing, ["sound", "speaker"]], "the keyboard's sounds are on as the launch defaults them");
    assert.deepEqual(lisa?.choices.map(choice => [choice.option, choice.default]), [["sound", "speaker"], ["profileSize", "none"]], "as the launch defaults them");
    for (const id of ["mac128k", "mac512k", "mac512ke", "macplus", "macse", "macsefdhd", "macclassic"]) {
        const mac = machineById(id);
        assert.deepEqual(mac?.diskFormats, ["dc42", "image", "img", "dsk", "moof", "a2r", "scp", "raw"], "DiskCopy 4.2, raw, MOOF and flux images");
        assert.deepEqual(mac?.choices.map(choice => [choice.option, choice.default]), [
            ...id === "macplus" || id.startsWith("macse") || id === "macclassic" ? [["ramKilobytes", 1024]] : [], ...id.startsWith("macse") ? [["upperDrive", false]] : [],
            ["externalDrive", false], ...printing.filter(([option]) => option !== "printerDensity"), ["localTalk", "none"], ["sound", "speaker"]
        ], "as the launch defaults them");
        const drive = mac?.choices.find(choice => choice.option === "externalDrive");
        assert.ok(drive);
        const two = { machine: id, disks: ["a.dc42", "b.dc42"] };
        assert.equal(settingValue(drive, two), true, "a second disk plugs the drive in");
        assert.deepEqual(withSetting(two, drive, false), { machine: id, disks: ["a.dc42"] }, "and leaves with it");
        assert.deepEqual(withSetting({ machine: id, disks: ["a.dc42"] }, drive, true), { machine: id, disks: ["a.dc42"], externalDrive: true });
    }
    const upper = machineById("macse")?.choices.find(choice => choice.option === "upperDrive");
    const external = machineById("macse")?.choices.find(choice => choice.option === "externalDrive");
    assert.ok(upper && external);
    const three = { machine: "macse", disks: ["a.img", "b.img", "c.img"] };
    assert.equal(settingValue(upper, three), true, "a third disk puts the upper drive in");
    assert.deepEqual(withSetting(three, upper, false), { machine: "macse", disks: ["a.img", "b.img"] }, "and leaves with it");
    assert.deepEqual(withSetting(three, external, false), { machine: "macse", disks: ["a.img", null, "c.img"], externalDrive: false });
    const st = machineById("atarist");
    assert.deepEqual(st?.diskFormats, ["st", "msa", "stx", "ipf", "dmk", "imd", "hfe", "a2r", "scp", "raw"]);
    assert.deepEqual(st?.choices.map(choice => [choice.option, choice.default]),
        [["tos", "1.04"], ["ramKilobytes", 1024], ["monitor", "color"], ...printing, ["sound", "speaker"]], "as the launch defaults them");
    const mega = machineById("megast");
    assert.deepEqual(mega?.diskFormats, st?.diskFormats);
    assert.deepEqual(mega?.choices.map(choice => [choice.option, choice.default]),
        [["tos", "1.04"], ["ramKilobytes", 2048], ["monitor", "color"], ...printing, ["sound", "speaker"]], "as the launch defaults them");
    const ste = machineById("atariste");
    assert.deepEqual(ste?.diskFormats, st?.diskFormats);
    assert.deepEqual(ste?.choices.map(choice => [choice.option, choice.default]),
        [["tos", "1.62"], ["ramKilobytes", 1024], ["monitor", "color"], ...printing, ["sound", "speaker"]], "as the launch defaults them");
    const stacy = machineById("stacy");
    assert.deepEqual(stacy?.diskFormats, st?.diskFormats);
    assert.deepEqual(stacy?.choices.map(choice => [choice.option, choice.default]),
        [["tos", "1.04"], ["ramKilobytes", 1024], ["monitor", "monochrome"], ...printing, ["sound", "speaker"]], "as the launch defaults them");
    const megaSte = machineById("megaste");
    assert.deepEqual(megaSte?.diskFormats, st?.diskFormats);
    assert.deepEqual(megaSte?.choices.map(choice => [choice.option, choice.default]),
        [["tos", "2.06"], ["ramKilobytes", 2048], ["monitor", "color"], ...printing, ["sound", "speaker"]], "as the launch defaults them");
    const coleco = machineById("colecovision");
    assert.deepEqual(coleco?.cartridgeFormats, ["col", "rom", "bin"]);
    assert.deepEqual(coleco?.diskFormats, [], "the ColecoVision's games are cartridges");
    assert.deepEqual(coleco?.choices.map(choice => [choice.option, choice.default]), [["video", "ntsc"], ["superGameModule", false], ["sound", "speaker"]], "as the launch defaults them");
    const msx = machineById("msx");
    assert.deepEqual([msx?.diskFormats, msx?.tapeFormats, msx?.cartridgeFormats], [["dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"], ["cas", "wav"], ["rom", "bin"]]);
    assert.deepEqual(msx?.choices.map(choice => [choice.option, choice.default]), [["video", "ntsc"], ["diskController", false], ...printing, ["sound", "speaker"]], "as the launch defaults them");
    assert.equal(catalogMachine({ machine: "msx", model: "svi728" })?.id, "msx", "the SVI-728, named");
    const cx5m = machineById("cx5m");
    assert.deepEqual(cx5m?.configuration, { machine: "msx", model: "cx5m" });
    assert.deepEqual(cx5m?.choices.map(choice => [choice.option, choice.default]), [["video", "pal"], ["fmUnit", true], ["diskController", false], ...printing, ["sound", "speaker"]], "as the launch defaults them");
    assert.deepEqual([cx5m?.diskFormats, cx5m?.tapeFormats, cx5m?.cartridgeFormats, cx5m?.basicDialects],
        [msx?.diskFormats, msx?.tapeFormats, msx?.cartridgeFormats, msx?.basicDialects]);
    assert.equal(catalogMachine({ machine: "msx", model: "cx5m" })?.id, "cx5m");
    const nms = machineById("nms8250");
    assert.deepEqual(nms?.configuration, { machine: "msx", model: "nms8250" });
    assert.deepEqual(nms?.choices, msx?.choices.slice(2), "it is a PAL machine, with its drives built in");
    assert.deepEqual([nms?.diskFormats, nms?.tapeFormats, nms?.cartridgeFormats, nms?.basicDialects],
        [msx?.diskFormats, msx?.tapeFormats, msx?.cartridgeFormats, msx?.basicDialects]);
    assert.equal(catalogMachine({ machine: "msx", model: "nms8250" })?.id, "nms8250");
    const wx = machineById("fsa1wx");
    assert.deepEqual(wx?.configuration, { machine: "msx", model: "fsa1wx" });
    assert.deepEqual(wx?.choices.map(choice => [choice.option, choice.default]), [["programSwitch", false], ...printing, ["sound", "speaker"]], "as the launch defaults them");
    assert.deepEqual([wx?.diskFormats, wx?.tapeFormats, wx?.cartridgeFormats, wx?.basicDialects],
        [msx?.diskFormats, msx?.tapeFormats, msx?.cartridgeFormats, msx?.basicDialects]);
    assert.equal(catalogMachine({ machine: "msx", model: "fsa1wx" })?.id, "fsa1wx");
    const turbo = machineById("fsa1st");
    assert.deepEqual(turbo?.configuration, { machine: "msx", model: "fsa1st" });
    assert.deepEqual(turbo?.choices.map(choice => [choice.option, choice.default]), [["programSwitch", false], ...printing, ["sound", "speaker"]], "as the launch defaults them");
    assert.deepEqual([turbo?.diskFormats, turbo?.tapeFormats, turbo?.cartridgeFormats, turbo?.basicDialects],
        [msx?.diskFormats, [], msx?.cartridgeFormats, msx?.basicDialects], "it has no cassette port");
    assert.equal(catalogMachine({ machine: "msx", model: "fsa1st" })?.id, "fsa1st");
    for (const [id, inside] of [["zx81", 1], ["zx80", 1], ["ts1000", 2]] as const) {
        const memory = machineById(id)?.choices[0];
        assert.deepEqual([memory?.option, memory?.default, memory?.values.map(value => value.value)], ["ramKilobytes", 16, [16, inside]], id);
        assert.equal(catalogMachine({ machine: "zx81", model: id })?.id, id);
    }
    assert.equal(catalogMachine({ machine: "zx81" })?.id, "zx81", "the default");
    for (const id of ["zx81", "ts1000", "ts1500"]) {
        assert.deepEqual([machineById(id)?.tapeFormats, machineById(id)?.executableFormats], [["tzx", "p", "p81", "wav"], ["p", "p81"]], id);
    }
    assert.deepEqual([machineById("zx80")?.tapeFormats, machineById("zx80")?.executableFormats], [["tzx", "o", "wav"], ["o"]]);
    const ace = machineById("jupiterace");
    assert.deepEqual([ace?.configuration, ace?.tapeFormats, ace?.executableFormats, ace?.basicDialects],
        [{ machine: "jupiterace" }, ["tap", "tzx", "wav"], ["ace"], []], "it has FORTH");
    assert.deepEqual(ace?.choices.map(choice => [choice.option, choice.default]), [["ramKilobytes", 19], ["sound", "speaker"]], "as the launch defaults them");
    assert.deepEqual(ace?.choices[0]?.values.map(value => value.value), [19, 3, 35, 51]);
    const spectrum = machineById("spectrum");
    assert.deepEqual([spectrum?.diskFormats, spectrum?.tapeFormats, spectrum?.cartridgeFormats, spectrum?.executableFormats],
        [["mdr"], ["tzx", "tap", "wav"], ["rom", "bin"], ["z80", "sna"]], "its disks are Microdrive cartridges");
    assert.deepEqual(spectrum?.choices.map(choice => [choice.option, choice.default]), [["joystickInterface", "kempston"], ["interface1", false], ...printing, ["sound", "speaker"]], "as the launch defaults them");
    const printers = (id: string): unknown => machineById(id)?.choices.find(choice => choice.option === "printer")?.values.map(value => value.value);
    for (const id of ["zx81", "ts1000", "ts1500"]) assert.deepEqual(printers(id), ["none", "zxprinter"], id);
    const later = printers("spectrumplus3");
    assert.ok(Array.isArray(later));
    for (const id of ["spectrum", "spectrum16", "spectrum128", "spectrumplus2"]) {
        assert.deepEqual(printers(id), ["none", "zxprinter", ...later.slice(1) as unknown[]], id);
    }
    assert.equal(printers("zx80"), undefined, "its ROM can't print");
    assert.equal(catalogMachine({ machine: "spectrum", model: "48k" })?.id, "spectrum", "the 48K, named");
    assert.equal(catalogMachine({ machine: "spectrum", model: "16k" })?.id, "spectrum16");
    assert.equal(catalogMachine({ machine: "spectrum", model: "128k" })?.id, "spectrum128");
    assert.equal(catalogMachine({ machine: "spectrum", model: "plus2" })?.id, "spectrumplus2");
    assert.equal(catalogMachine({ machine: "spectrum", model: "plus2a" })?.id, "spectrumplus2a");
    const plus3 = catalogMachine({ machine: "spectrum", model: "plus3" });
    assert.equal(plus3?.id, "spectrumplus3");
    assert.deepEqual(plus3?.diskFormats, ["dsk", "ipf", "dmk", "imd", "hfe", "a2r", "scp", "raw"]);
    assert.equal(plus3?.cartridgeFormats, undefined, "the ZX Interface 2 doesn't work on it");
    assert.equal(machineById("spectrumplus2")?.choices[0].default, "sinclair", "its joystick ports are built in");
    const cpc = machineById("cpc464");
    for (const model of ["cpc464", "cpc664", "cpc6128"]) assert.deepEqual(machineById(model)?.basicDialects, ["locomotive"], model);
    assert.deepEqual([cpc?.diskFormats, cpc?.tapeFormats], [plus3?.diskFormats, ["cdt", "tzx", "wav"]]);
    assert.deepEqual(cpc?.choices.map(choice => [choice.option, choice.default]), [["diskInterface", false], ...printing, ["sound", "speaker"]], "as the launch defaults them");
    assert.equal(settingValue(cpc!.choices[0], { machine: "cpc", model: "464", disks: ["game.dsk"] }), true, "a disk brings the drives");
    assert.equal(settingValue(cpc!.choices[0], { machine: "cpc", model: "464" }), false);
    assert.equal(catalogMachine({ machine: "cpc" })?.id, "cpc6128", "the 6128 without a model");
    assert.equal(catalogMachine({ machine: "cpc", model: "6128" })?.id, "cpc6128", "or named");
    assert.equal(catalogMachine({ machine: "cpc", model: "464" })?.id, "cpc464");
    assert.equal(catalogMachine({ machine: "cpc", model: "664" })?.id, "cpc664");
    const pc = machineById("ibmpc");
    assert.deepEqual(pc?.diskFormats, ["img", "ima", "imd", "td0", "dmk", "hfe", "a2r", "scp", "raw"]);
    assert.deepEqual(pc?.choices.map(choice => [choice.option, choice.default]), [["ramKilobytes", 640], ["displayAdapter", "cga"], ["cgaVersion", "old"], ["monitor", "enhanced"], ["egaKilobytes", 256], ["vgaMonitor", "color"], ["floppyDrives", "auto"], ...printing, ["serialPort", "file"], ["soundCard", "none"], ["midiCard", "none"], ["midiOut", "none"], ["sound", "speaker"]], "as the launch defaults them");
    assert.equal(catalogMachine({ machine: "ibmpc", model: "5150" })?.id, "ibmpc", "the 5150, named");
    const xt = machineById("ibmpcxt");
    assert.deepEqual([xt?.diskFormats, xt?.tapeFormats], [pc?.diskFormats, []], "the PC XT has no cassette port");
    assert.deepEqual(xt?.choices.map(choice => [choice.option, choice.default]), [["biosYear", 1982], ["ramKilobytes", 640], ["displayAdapter", "cga"], ["cgaVersion", "old"], ["monitor", "enhanced"], ["egaKilobytes", 256], ["vgaMonitor", "color"], ["floppyDrives", "auto"], ["hardDiskCard", false], ...printing, ["serialPort", "file"], ["soundCard", "none"], ["midiCard", "none"], ["midiOut", "none"], ["sound", "speaker"]], "as the launch defaults them");
    assert.equal(catalogMachine({ machine: "ibmpc", model: "5160" })?.id, "ibmpcxt");
    const at = machineById("ibmpcat");
    assert.deepEqual(at?.diskFormats, pc?.diskFormats);
    assert.deepEqual(at?.choices.map(choice => [choice.option, choice.default]), [["processorMegahertz", 6], ["ramKilobytes", 640], ["extendedKilobytes", 0], ["displayAdapter", "cga"], ["cgaVersion", "old"], ["monitor", "enhanced"], ["egaKilobytes", 256], ["vgaMonitor", "color"], ["floppyDrives", "auto"], ...printing, ["serialPort", "file"], ["soundCard", "none"], ["midiCard", "none"], ["midiOut", "none"], ["sound", "speaker"]], "as the launch defaults them");
    assert.equal(catalogMachine({ machine: "ibmpc", model: "5170" })?.id, "ibmpcat");
    const clone = machineById("clone286");
    assert.deepEqual(clone?.choices[0].values.map(value => value.value), [12, 16, 20, 25]);
    assert.equal(clone?.choices[0].default, 16);
    assert.deepEqual([clone?.choices[1].option, clone?.choices[1].default], ["bios", "retrocore"]);
    assert.deepEqual(clone?.choices.slice(2).filter(choice => choice.option !== "floppyDrives"), at?.choices.slice(1).filter(choice => choice.option !== "floppyDrives"), "the 286 clone has the AT's other choices");
    assert.ok(clone?.choices.find(choice => choice.option === "floppyDrives")?.values.some(value => value.value === "1200,1440"), "and 3.5-inch drives");
    assert.equal(catalogMachine({ machine: "ibmpc", model: "clone286" })?.id, "clone286");
    const pcjr = machineById("pcjr");
    assert.deepEqual(pcjr?.diskFormats, pc?.diskFormats);
    assert.deepEqual(pcjr?.cartridgeFormats, ["rom", "bin"]);
    assert.deepEqual(pcjr?.choices.map(choice => [choice.option, choice.default]), [["ramKilobytes", 128], ["floppyDrives", "auto"], ...printing, ["sound", "speaker"]], "as the launch defaults them");
    assert.equal(catalogMachine({ machine: "pcjr" })?.id, "pcjr");
    for (const [id, model] of [["tandy1000", undefined], ["tandy1000sx", "1000sx"]] as const) {
        const tandy = machineById(id);
        assert.deepEqual(tandy?.diskFormats, ["img", "ima", "imd", "td0", "dmk", "hfe", "a2r", "scp", "raw"]);
        assert.deepEqual(tandy?.choices.map(choice => [choice.option, choice.default]), [["ramKilobytes", 640], ...model ? [["displayAdapter", "tandy"], ["vgaMonitor", "color"]] : [], ["floppyDrives", "auto"], ["hardDiskCard", false], ...printing, ["serialPort", "file"], ["soundCard", "none"], ["midiCard", "none"], ["midiOut", "none"], ["sound", "speaker"]], "as the launch defaults them");
        assert.equal(catalogMachine({ machine: "tandy1000", model })?.id, id);
    }
    assert.equal(catalogMachine({ machine: "tandy1000", model: "1000" })?.id, "tandy1000", "the 1000, named");
    const adam = machineById("adam");
    assert.deepEqual(adam?.choices.map(choice => [choice.option, choice.default]), [["memoryExpander", true], ["sound", "speaker"]], "as the launch defaults them");
});

test("a launch configuration finds its catalog machine as the host reads its model", () => {
    for (const machine of machines) {
        assert.equal(catalogMachine(launchConfiguration(machine))?.id, machine.id, `${machine.label} finds itself`);
    }
    assert.equal(catalogMachine({ machine: "apple2" })?.id, "apple2-iie-enhanced", "the IIe enhanced is the Apple II default");
    assert.equal(catalogMachine({ machine: "apple2", model: "enhanced" })?.id, "apple2-iie-enhanced");
    assert.equal(catalogMachine({ machine: "apple2", model: "original" })?.id, "apple2-iie");
    assert.equal(catalogMachine({ machine: "coco" })?.id, "coco2", "the CoCo 2 is the Color Computer default");
    assert.equal(catalogMachine({ machine: "dragon" })?.id, "dragon64", "the 64 is the Dragon default");
    assert.equal(catalogMachine({ machine: "dragon", model: "dragon32" })?.id, "dragon32");
    assert.equal(catalogMachine({ machine: "bbc" })?.id, "bbcb", "the Model B is the BBC Micro default");
    assert.equal(catalogMachine({ machine: "atari800" })?.id, "atari800", "the 800 is the Atari default");
    assert.equal(catalogMachine({ machine: "atari800", model: "atari400" })?.id, "atari400");
    assert.equal(catalogMachine({ machine: "trs80-model1" })?.id, "trs80-model1-level2");
    assert.equal(catalogMachine({ machine: "trs80-model1", rom: "level1" })?.id, "trs80-model1-level1");
    assert.equal(catalogMachine({ machine: "trs80-model3" })?.id, "trs80-model3", "the Model III is its machine's default");
    assert.equal(catalogMachine({ machine: "trs80-model3", model: "III" })?.id, "trs80-model3");
    assert.equal(catalogMachine({ machine: "trs80-model3", rom: "level1" })?.id, "trs80-model3-level1");
    assert.equal(catalogMachine({ machine: "trs80-model3", rom: "level2" })?.id, "trs80-model3");
    assert.equal(catalogMachine({ machine: "trs80-model4" })?.id, "trs80-model4", "the Model 4's own machine name is a 4");
    assert.equal(catalogMachine({ machine: "trs80-model4", model: "4p" })?.id, "trs80-model4p");
    assert.equal(catalogMachine({ machine: "trs80-model2" })?.id, "trs80-model2");
    assert.equal(catalogMachine({ machine: "trs80-model2", model: "16b" })?.id, "trs80-model16");
    assert.equal(catalogMachine({ machine: "altair" })?.id, "altair");
    assert.equal(catalogMachine({ machine: "osi400" })?.id, "osi400-6502", "a 6502 unless it says");
    assert.equal(catalogMachine({ machine: "osi400", model: "6800" })?.id, "osi400-6800");
    assert.equal(catalogMachine({ machine: "trs80-model100" })?.id, "trs80-model100", "a Model 100 unless it says");
    assert.equal(catalogMachine({ machine: "trs80-model100", model: "t102" })?.id, "tandy102");
    assert.equal(catalogMachine({ machine: "pet" })?.id, "pet2001-basic2", "BASIC 2 is the PET's default");
    assert.equal(catalogMachine({ machine: "pet", model: "pet2001" })?.id, "pet2001");
    assert.equal(catalogMachine({ machine: "pet", model: "pet4032-business" })?.id, "pet4032-business");
    assert.equal(catalogMachine({ machine: "kaypro2" })?.id, "kaypro2");
    assert.equal(catalogMachine({ machine: "kaypro2", model: "2" })?.id, "kaypro2", "a Kaypro II, named");
    assert.equal(catalogMachine({ machine: "kaypro2", model: "4" })?.id, "kaypro4");
    assert.equal(catalogMachine({ machine: "apple3" })?.id, "apple3");
    assert.equal(catalogMachine({ machine: "apple3", model: "iii" })?.id, "apple3", "an Apple III, named");
    assert.equal(catalogMachine({ machine: "apple3", model: "iiiplus" })?.id, "apple3-plus");
    assert.equal(catalogMachine({ machine: "lisa" })?.id, "lisa");
    assert.equal(catalogMachine({ machine: "mac512k" })?.id, "mac512k");
    assert.equal(catalogMachine({ machine: "mac512k", model: "512k" })?.id, "mac512k");
    assert.equal(catalogMachine({ machine: "mac512k", model: "512ke" })?.id, "mac512ke");
    assert.equal(catalogMachine({ machine: "atarist" })?.id, "atarist");
    assert.equal(catalogMachine({ machine: "atarist", model: "st" })?.id, "atarist");
    assert.equal(catalogMachine({ machine: "atarist", model: "megast" })?.id, "megast");
    assert.equal(catalogMachine({ machine: "atarist", model: "ste" })?.id, "atariste");
    assert.equal(catalogMachine({ machine: "atarist", model: "stacy" })?.id, "stacy");
    assert.equal(catalogMachine({ machine: "atarist", model: "megaste" })?.id, "megaste");
    assert.equal(catalogMachine({ machine: "macplus", ramKilobytes: 4096 })?.id, "macplus");
    assert.equal(catalogMachine({ machine: "macse", upperDrive: true })?.id, "macse");
    assert.equal(catalogMachine({ machine: "macse", model: "fdhd" })?.id, "macsefdhd");
    assert.equal(catalogMachine({ machine: "macse", model: "classic" })?.id, "macclassic");
    assert.equal(catalogMachine({ machine: "adam" })?.id, "adam");
    assert.equal(catalogMachine({ machine: "alto" })?.id, "alto");
    assert.equal(catalogMachine({ machine: "alto", model: "alto2" })?.id, "alto");
    assert.equal(catalogMachine({ machine: "alto", model: "alto1" })?.id, "alto1");
    assert.equal(catalogMachine({ machine: "colecovision", video: "pal" })?.id, "colecovision", "PAL is an option, not a model");
    assert.equal(catalogMachine({ machine: "vic20", video: "pal" })?.id, "vic20", "PAL is an option, not a model");
    assert.equal(catalogMachine({ machine: "pdp10" }), undefined);
});

test("a setting reads its default when the configuration leaves it out, and is left out when set back to it", () => {
    const plus = machineById("apple2-iiplus");
    const memory = plus?.choices.find(choice => choice.option === "ramKilobytes");
    assert.ok(plus && memory);
    const configuration = launchConfiguration(plus);
    assert.equal(settingValue(memory, configuration), 48);
    const smaller = withSetting(configuration, memory, 32);
    assert.equal(settingValue(memory, smaller), 32);
    assert.equal(configuration.ramKilobytes, undefined, "the original is unchanged");
    assert.equal("ramKilobytes" in withSetting(smaller, memory, 48), false, "the default is left out");
});

test("a Color Computer given disks shows the disk controller they bring", () => {
    const coco = machineById("coco2");
    const controller = coco?.choices.find(choice => choice.option === "diskController");
    assert.ok(coco && controller);
    const withDisks = { ...launchConfiguration(coco), disks: ["a.dsk"] };
    assert.equal(settingValue(controller, launchConfiguration(coco)), false, "none without disks");
    assert.equal(settingValue(controller, withDisks), true, "the controller its disks bring");
    assert.equal("diskController" in withSetting(withDisks, controller, true), false, "left out, as the disks imply it");
    assert.equal(withSetting(withDisks, controller, false).diskController, false, "turned off explicitly, not by leaving it out");
});

test("a Color Computer's Multi-Pak holds its disk controller in a slot, which the setting reads and changes", () => {
    const coco = machineById("coco2");
    const controller = coco?.choices.find(choice => choice.option === "diskController");
    assert.ok(coco && controller);
    const packs = { ...launchConfiguration(coco), multiPak: { slots: ["rs232Pak", null, "game.ccc"], switch: 3 } };
    assert.equal(settingValue(controller, packs), false, "no slot holds it");
    const added = withSetting(packs, controller, true);
    assert.deepEqual(added.multiPak, { slots: ["rs232Pak", null, "game.ccc", "diskController"], switch: 3 }, "in slot 4");
    assert.equal("diskController" in added, false, "the host takes it only as a slot");
    assert.equal(settingValue(controller, { ...added, disks: [] }), true);
    assert.deepEqual(withSetting(added, controller, false).multiPak, { slots: ["rs232Pak", null, "game.ccc", null], switch: 3 });

    const slot4Taken = { ...packs, multiPak: { slots: [null, null, null, "b.ccc"] } };
    assert.deepEqual(withSetting(slot4Taken, controller, true).multiPak, { slots: ["diskController", null, null, "b.ccc"] }, "the first free slot");
});

test("an Atari given a cartridge shows BASIC out of the left slot", () => {
    const atari = machineById("atari800");
    const basic = atari?.choices.find(choice => choice.option === "basicCartridge");
    assert.ok(atari && basic);
    const withCartridge = { ...launchConfiguration(atari), cartridge: "star.rom" };
    assert.equal(settingValue(basic, launchConfiguration(atari)), "c", "rev. C without a cartridge");
    assert.equal(settingValue(basic, withCartridge), "none", "the cartridge takes BASIC's place");
    assert.equal("basicCartridge" in withSetting(withCartridge, basic, "none"), false, "left out, as the cartridge implies it");
});

test("an IMSAI's software turns caps lock on, and off is kept", () => {
    const { machine, choice } = choiceOf("imsai", "upperCase");
    const bare = launchConfiguration(machine);
    const basic = { ...bare, software: "basic8k" };
    assert.equal(settingValue(choice, bare), false);
    assert.equal(settingValue(choice, { ...bare, software: "none" }), false);
    assert.equal(settingValue(choice, basic), true);
    assert.equal("upperCase" in withSetting(basic, choice, true), false, "left out, as the software implies it");
    assert.equal(withSetting(basic, choice, false).upperCase, false, "off reaches the debug host");
});

// A catalog machine and one of its choices, as the tests need them.
function choiceOf(id: string, option: string): { machine: NonNullable<ReturnType<typeof machineById>>; choice: MachineChoice } {
    const machine = machineById(id);
    const choice = machine?.choices.find(candidate => candidate.option === option);
    assert.ok(machine && choice, `${id} has ${option}`);
    return { machine, choice };
}

test("the Model I and the Model III choose their ROM, each Level's entry the same choice", () => {
    for (const id of ["trs80-model1-level2", "trs80-model1-level1"]) {
        const { choice } = choiceOf(id, "rom");
        assert.deepEqual(choice.values.map(value => value.label), ["Level II BASIC 1.3", "Level II BASIC 1.2", "Level I BASIC"]);
    }
    for (const id of ["trs80-model3", "trs80-model3-level1"]) {
        const { choice } = choiceOf(id, "rom");
        assert.deepEqual(choice.values.map(value => value.label), ["Model III ROM", "Level I BASIC"]);
        assert.deepEqual(machineById(id)?.choices.map(candidate => candidate.option), ["rom", "ramKilobytes", "printer", "printerSpeed", "printerLayout", "printerFonts", "printerPaper", "printerDensity"],
            "the Model III's memory is 16, 32 or 48 KB under either ROM");
    }
    assert.equal(machineById("trs80-model4")?.choices.some(candidate => candidate.option === "rom"), false, "only the Model III has Level I");

    const { machine, choice } = choiceOf("trs80-model1-level2", "rom");
    const level2 = launchConfiguration(machine);
    assert.equal(settingValue(choice, level2), "level2");
    assert.equal(settingValue(choice, { ...level2, revision: "1.2" }), "level2-1.2", "1.2 is the revision option");
    assert.equal(settingValue(choice, { ...level2, revision: "1.3" }), "level2");
    assert.deepEqual(withSetting(level2, choice, "level2-1.2"), { ...level2, revision: "1.2" });
    assert.deepEqual(withSetting({ ...level2, revision: "1.2" }, choice, "level2"), level2, "1.3 leaves the revision out");
    const level1 = withSetting({ ...level2, revision: "1.2" }, choice, "level1");
    assert.equal(level1.rom, "level1");
    assert.equal("revision" in level1, false, "Level I has no revision");
    assert.equal(catalogMachine(level1)?.id, "trs80-model1-level1", "the setting moves it to Level I's entry");
    assert.equal(catalogMachine(withSetting(level1, choice, "level2"))?.id, "trs80-model1-level2");
});

test("a change of ROM keeps the tape, takes out what Level I lacks, and memory follows the ROM unless chosen", () => {
    const { machine, choice } = choiceOf("trs80-model1-level2", "rom");
    const memory = choiceOf("trs80-model1-level2", "ramKilobytes").choice;
    const expansion = choiceOf("trs80-model1-level2", "expansionInterface").choice;
    const withMedia = { ...launchConfiguration(machine), cassette: "eliza.cas", disks: ["ldos.dsk"], diskController: true, doubler: "percom" };
    const level1 = withSetting(withMedia, choice, "level1");
    assert.equal(level1.cassette, "eliza.cas", "the tape stays in");
    for (const option of ["disks", "diskController", "doubler"]) assert.equal(option in level1, false, `Level I has no ${option}`);
    assert.equal(settingValue(memory, level1), 4, "Level I's own memory");
    assert.equal(settingValue(expansion, level1), false, "and no Expansion Interface");
    assert.equal(settingValue(memory, withSetting(level1, choice, "level2")), 48, "Level II's, with its Expansion Interface");

    const chosen = withSetting(launchConfiguration(machine), memory, 16);
    assert.equal(chosen.ramKilobytes, 16);
    assert.equal(settingValue(memory, withSetting(chosen, choice, "level1")), 16, "a size chosen stays");
    const big = withSetting(launchConfiguration(machine), memory, 32);
    const bigLevel1 = withSetting(big, choice, "level1");
    assert.deepEqual([bigLevel1.ramKilobytes, bigLevel1.expansionInterface], [32, true], "32 KB on Level I brings the interface");

    const model3 = choiceOf("trs80-model3", "rom");
    const disks = { ...launchConfiguration(model3.machine), cassette: "a.cas", disks: ["trsdos.dsk"], ramKilobytes: 32 };
    const model3Level1 = withSetting(disks, model3.choice, "level1");
    assert.deepEqual([model3Level1.rom, model3Level1.cassette, model3Level1.ramKilobytes, model3Level1.disks], ["level1", "a.cas", 32, undefined]);
    assert.equal(catalogMachine(model3Level1)?.id, "trs80-model3-level1");
});

test("the Model I's memory is its own setting, kept to what the Expansion Interface allows", () => {
    const { machine, choice: memory } = choiceOf("trs80-model1-level2", "ramKilobytes");
    const expansion = choiceOf("trs80-model1-level2", "expansionInterface").choice;
    assert.deepEqual(memory.values.map(value => value.value), [48, 32, 16, 4]);
    const level2 = launchConfiguration(machine);
    assert.equal(settingValue(memory, level2), 48, "48 KB with the Expansion Interface by default");
    assert.equal(settingValue(memory, withSetting(level2, expansion, false)), 16, "16 KB without it");
    assert.deepEqual(withSetting(level2, expansion, false), { ...level2, expansionInterface: false });
    assert.equal(settingValue(memory, { ...level2, rom: "level1" }), 4, "4 KB for Level I");

    const small = withSetting(level2, memory, 16);
    assert.equal(small.ramKilobytes, 16, "16 KB with the interface is a choice");
    const noInterface = withSetting(withSetting(level2, memory, 32), expansion, false);
    assert.deepEqual([settingValue(memory, noInterface), noInterface.expansionInterface], [16, false],
        "taking out the interface brings memory down to 16 KB");
    assert.equal("ramKilobytes" in noInterface, false, "which is what no interface gives");
    const grown = withSetting(noInterface, memory, 48);
    assert.equal("ramKilobytes" in grown, false, "48 KB with the interface is the default again");
    assert.equal("expansionInterface" in grown, false, "and 48 KB brings the interface back");

    const level1 = launchConfiguration(choiceOf("trs80-model1-level1", "ramKilobytes").machine);
    assert.deepEqual(withSetting(level1, memory, 16), { ...level1, ramKilobytes: 16 }, "Level I with 16 KB, as Level I machines were sold");
    assert.deepEqual(withSetting(level1, memory, 48), { ...level1, expansionInterface: true },
        "48 KB on Level I brings the interface, with which 48 KB is the default");
    assert.equal("ramKilobytes" in withSetting(level1, memory, 4), false, "4 KB is Level I's default");
});

test("the Model I's printer is on the Expansion Interface, and comes and goes with it", () => {
    const { machine, choice: printer } = choiceOf("trs80-model1-level2", "printer");
    const expansion = choiceOf("trs80-model1-level2", "expansionInterface").choice;
    const rom = choiceOf("trs80-model1-level2", "rom").choice;
    const level2 = launchConfiguration(machine);
    const printing = withSetting(level2, printer, "mx80");
    assert.deepEqual(printing, { ...level2, printer: "mx80" });
    assert.deepEqual(withSetting(printing, expansion, false), { ...level2, expansionInterface: false });
    const lineCable = { machine: "coco2", serialCable: "line" };
    assert.deepEqual(withSetting(lineCable, choiceOf("coco2", "printer").choice, "mx80"), { machine: "coco2", printer: "mx80" });
    assert.deepEqual(withSetting(withSetting(level2, expansion, false), printer, "mx80"), printing);
    const level1 = rom.values.find(value => value.launch?.rom === "level1")?.value ?? "level1";
    assert.equal("printer" in withSetting(printing, rom, level1), false, "Level I has no interface by default");
    assert.deepEqual(withSetting(printing, printer, "none"), level2);
});

test("a printer's speed and documents show and stay only with a printer", () => {
    const { machine, choice: printer } = choiceOf("coco2", "printer");
    const speed = choiceOf("coco2", "printerSpeed").choice;
    const plain = launchConfiguration(machine);
    const options = (configuration: Record<string, unknown>): string[] => shownChoices(machine.choices, configuration).map(choice => choice.option);
    assert.deepEqual(options(plain).filter(option => option.startsWith("printer")), ["printer"]);
    const fast = withSetting(withSetting(plain, printer, "fx80"), speed, "full");
    assert.deepEqual(fast, { ...plain, printer: "fx80", printerSpeed: "full" });
    assert.deepEqual(options(fast).filter(option => option.startsWith("printer")), ["printer", "printerSpeed", "printerLayout", "printerFonts", "printerPaper"]);
    assert.deepEqual(withSetting(fast, printer, "none"), plain);

    // A Grappler+'s own printer keeps them; one that only sets the card's switches doesn't.
    const { machine: gs, choice: port } = choiceOf("apple2gs", "printer");
    const card = { ...launchConfiguration(gs), grapplerCards: [{ slot: 1, printer: "mx80" }], printerSpeed: "full" };
    assert.deepEqual(withSetting({ ...card, printer: "fx80" }, port, "none"), card);
    const centronics = { ...launchConfiguration(gs), grapplerCards: [{ slot: 1, printer: "centronics779" }], printerDensity: 12 };
    assert.deepEqual(withSetting({ ...centronics, printer: "fx80" }, port, "none"), centronics);
    assert.deepEqual(withSetting({ ...card, printerDensity: 12 }, port, "none"), card);
    const kind = { ...launchConfiguration(gs), grapplerCards: [{ slot: 1, printer: "epson" }] };
    assert.deepEqual(withSetting({ ...kind, printer: "fx80", printerSpeed: "full" }, port, "none"), kind);
});

test("a setting that one printer has shows and stays only with that printer", () => {
    const { machine, choice: printer } = choiceOf("coco2", "printer");
    const density = choiceOf("coco2", "printerDensity").choice;
    const plain = launchConfiguration(machine);
    const printing = withSetting(plain, printer, "centronics779");
    assert.equal(shownChoices(machine.choices, printing).includes(density), true);
    const narrow = withSetting(printing, density, 16.5);
    assert.deepEqual(narrow, { ...plain, printer: "centronics779", printerDensity: 16.5 });
    assert.deepEqual(withSetting(narrow, density, 10), printing);
    const epson = withSetting(narrow, printer, "mx80");
    assert.deepEqual(epson, { ...plain, printer: "mx80" });
    assert.equal(shownChoices(machine.choices, epson).includes(density), false);
});

test("a ZX Spectrum's printer but Sinclair's brings the ZX Interface 1, and leaves with it", () => {
    const { machine, choice: printer } = choiceOf("spectrum", "printer");
    const interface1 = choiceOf("spectrum", "interface1").choice;
    const plain = launchConfiguration(machine);
    const epson = withSetting({ ...plain, interface1: false }, printer, "fx80");
    assert.deepEqual(epson, { ...plain, printer: "fx80" });
    assert.equal(settingValue(interface1, epson), true);
    assert.deepEqual(withSetting(epson, interface1, false), plain);
    const own = { ...plain, interface1: true };
    assert.deepEqual(withSetting(withSetting(own, printer, "fx80"), printer, "none"), own, "it was there before the printer");
    const sinclair = withSetting({ ...epson, printerLayout: "printed", printerSpeed: "full" }, printer, "zxprinter");
    assert.deepEqual(sinclair, { ...plain, printer: "zxprinter", printerSpeed: "full" });
    assert.equal(settingValue(interface1, sinclair), false);
    assert.deepEqual(shownChoices(machine.choices, sinclair).map(choice => choice.option).filter(option => option.startsWith("printer")), ["printer", "printerSpeed", "printerPaper"]);
    const edge = { machine: "zx81", printer: "zxprinter", printerPaper: "perforation" };
    assert.deepEqual(withSetting(edge, choiceOf("zx81", "ramKilobytes").choice, 1), { ...edge, ramKilobytes: 1 }, "it keeps where its pages start");
    const plus3 = withSetting({ machine: "spectrum", model: "plus3" }, choiceOf("spectrumplus3", "printer").choice, "fx80");
    assert.equal(settingValue(interface1, plus3), false, "it has a port of its own");
});

test("a TI-99/4A's printer brings the RS232 card, and leaves with it", () => {
    const { machine, choice: printer } = choiceOf("ti99-4a", "printer");
    const card = choiceOf("ti99-4a", "rs232Card").choice;
    const plain = launchConfiguration(machine);
    const printing = withSetting({ ...plain, rs232Card: false }, printer, "mx80");
    assert.deepEqual(printing, { ...plain, printer: "mx80" });
    assert.equal(settingValue(card, printing), true);
    assert.deepEqual(withSetting(printing, card, true), printing, "left out, as the printer implies it");
    assert.deepEqual(withSetting(printing, card, false), plain);
});

test("a 128 that starts with a disk a 1541 cannot read keeps the 1571, which a launch's disks show as Start Machine's do", () => {
    assert.equal(drops1571({ machine: "c128", disks: ["C:\\cpm.D71"] }, "diskModel", "1541"), true);
    assert.equal(drops1571({ machine: "c128", disks: ["cpm.d71.gz"] }, "diskModel", "1541"), true);
    assert.equal(drops1571({ machine: "c128", disks: ["a.d64", "b.g71"] }, "diskModel", "1541"), true);
    assert.equal(drops1571({ machine: "c128", disks: ["a.d64", "kaypro.imd"] }, "diskModel", "1541"), true);
    assert.equal(drops1571({ machine: "c128", disks: ["a.d71"] }, "diskModel", "1571"), false);
    assert.equal(drops1571({ machine: "c128", disks: ["a.d64"] }, "diskModel", "1541"), false);
    assert.equal(drops1571({ machine: "c128" }, "diskModel", "1541"), false);
});

test("a 128 whose saved drives hold a disk a 1541 cannot read, as one put in while it ran, keeps the 1571", () => {
    assert.equal(holds1571Disk({ media: { disk8: { path: "/disks/cpm.D71" } } }, "diskModel", "1541"), true);
    assert.equal(holds1571Disk({ cards: {}, media: { disk8: null, disk9: { path: "b.g71" } } }, "diskModel", "1541"), true);
    assert.equal(holds1571Disk({ media: { disk8: null, disk9: { path: "kaypro.IMG" } } }, "diskModel", "1541"), true);
    assert.equal(holds1571Disk({ cards: { 9: "1581" }, media: { disk9: { path: "files.imd" } } }, "diskModel", "1541"), false);
    assert.equal(holds1571Disk({ media: { disk8: { path: "a.d71" } } }, "diskModel", "1571"), false);
    assert.equal(holds1571Disk({ media: { disk8: { path: "a.d64" } } }, "diskModel", "1541"), false);
    assert.equal(holds1571Disk(undefined, "diskModel", "1541"), false);
});
