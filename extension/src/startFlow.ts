// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// What Retrocore: Start Machine builds from its quick picks: the things a machine can run, the setup chosen, and the
// launch configuration that starts it. Free of the vscode module, so the unit tests walk it. startMachine.ts shows the
// quick picks.

import { readFileSync } from "node:fs";
import { altairDiskController, bringsHardDiskController, catalogMachine, defaultValue, dropsDoubleSidedDrive, hasBuiltInAtariBasic, hasPrinter, impliedValue, isLevel1, launchConfiguration, machineById, minidiskController, namesDragonDos, northStarController, settingValue, solDiskControllerFor, solDiskRefusal, startsWithDisks, startsWithMicrodrives, startsWithNorthStarDisk, withSetting, type Machine } from "./machines";

/** The launch property Start Machine marks its launches with, so where a session came from is known; the debug host ignores it. */
export const startOrigin = "retrocoreOrigin";

/** What a machine is started with. */
export type RunKind = "machine" | "source" | "program" | "basic" | "forth" | "disk" | "tape" | "dosSource" | "executable" | "cartridge";

/** A thing a machine can run, as the second quick pick lists it. */
export interface RunChoice {
    kind: RunKind;
    label: string;
    detail: string;
    /** The file extensions the open dialog offers, without the dot; none for the bare machine. */
    extensions: string[];
}

/** A setup chosen in Start Machine, kept to start it again. */
export interface Setup {
    /** The machine file's name, which names its launch; none for a catalog machine's own, named for what it runs. */
    name?: string;
    machineId: string;
    kind: RunKind;
    /** The file run, for every kind but the bare machine. */
    path?: string;
    /** For a basic launch, the disk the machine's BASIC boots from, when it is not in ROM, as the Altair's Disk BASIC. */
    basicDisk?: string;
    /** For a basic launch, the tape the machine's BASIC loads from, when it is on one, as the Adam's SmartBASIC is. */
    basicTape?: string;
    /** For a basic launch, the cartridge the program's BASIC is in, when it is on one, as TI Extended BASIC is. */
    basicModule?: string;
    /** For a basic launch, the memory image that is the machine's BASIC, when it is a program in RAM, as the Altair's is. */
    basicImage?: string;
    /** For a source on a fresh DOS disk, DOS 3.2 (13-sector) rather than 3.3. */
    dos?: "3.2";
    /** The machine's choices changed from their defaults, by launch option. */
    options: Record<string, string | number | boolean>;
}

/** The source files Retrocore assembles: native, ca65, Merlin and MACRO-10. */
export const sourceExtensions = ["asm", "s", "mac"];

/** What a machine can run: itself, a source or binary, and what its BASIC, drives and DOS take. */
export function runChoices(machine: Machine): RunChoice[] {
    const choices: RunChoice[] = [
        { kind: "machine", label: "Just the machine", detail: "Boots it as it is", extensions: [] }
    ];
    if (machine.programs !== false) choices.push(
        { kind: "source", label: "A source file", detail: "Assembles it, loads it and stops at its start", extensions: sourceExtensions },
        machine.programFormats?.includes("prg") === true
            ? {
                kind: "program", label: "A program", extensions: machine.programFormats,
                detail: "Loads a .prg where its first two bytes say, running a BASIC one, or a binary at the machine's usual address"
            }
            : { kind: "program", label: "A binary program", detail: "Loads it at the machine's usual address and stops at its start", extensions: machine.programFormats ?? ["bin"] }
    );

    if (machine.basicDialects.length !== 0) {
        choices.push({
            kind: "basic",
            label: "A BASIC file",
            detail: `Loads it into ${machine.basicDialects.map(dialect => dialectName(dialect, machine)).join(" or ")} and runs it`,
            extensions: ["bas"]
        });
    }

    if (machine.configuration.machine === "jupiterace") {
        choices.push({ kind: "forth", label: "A FORTH file", detail: "Compiles it with the ROM and runs it", extensions: ["fth", "4th", "forth"] });
    }

    if (machine.executableFormats !== undefined && machine.executableFormats.length !== 0) {
        choices.push({
            kind: "executable",
            ...machine.configuration.machine === "spectrum" || machine.configuration.machine === "jupiterace"
                ? { label: "A snapshot", detail: "Goes on from the moment it was saved" }
                : machine.configuration.machine === "zx81"
                ? { label: "A program's file", detail: "Puts it in memory at once, as LOAD does from a tape" }
                : { label: "An executable", detail: "Boots it from the first drive, on a disk built for it" },
            extensions: machine.executableFormats
        });
    }

    if (machine.cartridgeFormats !== undefined && machine.cartridgeFormats.length !== 0) {
        // Only Atari's left slot shares BASIC; the other machines have a separate cartridge port or expansion slot.
        let detail = "Plugs it into the cartridge slot";
        switch (machine.configuration.machine) {
            case "vic20":
                detail = "Plugs it into the expansion port; one that starts itself runs at power-on";
                break;
            case "c64":
                detail = "Plugs it into the expansion port; one that starts itself runs at power-on. Cartridges with RAM or freezer state are launch-only";
                break;
            case "c128":
                detail = "Plugs it into the expansion port: the 128's own, or a 64's, which starts C64 mode. Cartridges with RAM or freezer state are launch-only";
                break;
            case "coco":
            case "dragon":
                detail = "Plugs it into the cartridge port at launch; a ROM pack can start itself";
                break;
            case "colecovision":
                detail = "Plugs it into the cartridge slot; OS7 starts it after its title screen, or at once";
                break;
            case "adam":
                detail = "Plugs it into the cartridge slot and starts it, as the cartridge reset switch does";
                break;
            case "atari800":
                detail = hasBuiltInAtariBasic(machine.configuration)
                    ? "Plugs it into the cartridge slot, over the built-in BASIC"
                    : "Plugs it into the left slot in place of BASIC";
                break;
            case "atarist":
                detail = "Plugs it into the cartridge port, where TOS looks for one as it starts";
                break;
            case "msx":
                detail = "Plugs it into the cartridge slot, where the BIOS starts it; one over 64 KB is banked as its program expects";
                break;
            case "spectrum":
                detail = "Plugs it into the ZX Interface 2, in place of the Spectrum's own ROM";
                break;
            case "pcjr":
                detail = "Plugs it into the left cartridge slot, where the BIOS or Cassette BASIC starts it";
                break;
            case "ti99-4a":
                detail = "Plugs it in the cartridge port: a .rpk package, or a ROM image, banked when over 8 KB";
                break;
        }
        choices.push({ kind: "cartridge", label: "A cartridge", detail, extensions: machine.cartridgeFormats });
    }

    if (machine.diskFormats.length !== 0) {
        // The BBC Micro boots a disk with SHIFT held as it starts, as SHIFT-BREAK does.
        const detail = machine.configuration.machine === "pet" ? "Puts it in drive 0 of the 4040 at device 8"
            : machine.configuration.machine === "vic20" ? "Puts it in a 1541 on the serial bus as device 8"
            : machine.configuration.machine === "c64" ? "Puts it in a 1541, or a .d81 in a 1581, on the serial bus as device 8"
            : machine.configuration.machine === "c128" ? "Puts it in the drive, or a .d81 in a 1581, on the serial bus as device 8"
            : machine.configuration.machine === "bbc" ? "Boots it from drive 0, as SHIFT-BREAK does"
            : machine.configuration.machine === "ti99-4a" ? "Puts it in DSK1 of the disk controller in the expansion box"
            : machine.configuration.machine === "sol" ? "Puts it in drive 1 of the North Star MDS-A (EXEC E900), MDS-A-D (EXEC E800) for a double-density disk, or Helios II (.raw)"
            : machine.diskOption === "microdrives" ? "Puts it in Microdrive 1 of the ZX Interface 1, where RUN starts one with a program named run"
            : machine.configuration.machine === "spectrum" ? "Puts it in drive A, where the menu's Loader starts it"
            : machine.configuration.machine === "cpc" ? "Puts it in drive A, where CAT lists its programs and RUN\" with a name starts one"
            : machine.configuration.machine === "apple2gs"
                ? "Boots it from the first drive of its size, or a hard disk from a controller in slot 7"
            : machine.id === "apple2-iic-plus" ? "Boots it from the first drive of its size"
            : machine.diskOption === "tpdd" ? "Puts it in the Portable Disk Drive on the RS-232 port" : "Boots it from the first drive";
        const label = machine.diskOption === "microdrives" ? "A Microdrive cartridge" : "A disk image";
        choices.push({ kind: "disk", label, detail, extensions: machine.diskFormats });
    }

    if (machine.tapeFormats.length !== 0) {
        const commodore = ["pet", "vic20", "c64", "c128"].includes(machine.configuration.machine);
        const player = commodore ? "the Datasette, with PLAY down"
            : machine.configuration.machine === "ti99-4a" ? "CS1, played once the console reads it with the motor on"
            : machine.configuration.machine === "ibmpc" || machine.configuration.machine === "pcjr" ? "the cassette recorder; LOAD\"CAS1:\",R starts it from Cassette BASIC"
            : "the cassette player";
        choices.push(machine.configuration.machine === "adam"
            ? {
                kind: "tape",
                label: "A Data Pack",
                detail: "Puts it in the first Data Pack drive, which EOS boots",
                extensions: machine.tapeFormats
            }
            : {
                kind: "tape",
                label: "A tape",
                detail: machine.configuration.machine === "altair" ? "Loads it with MBL, MITS's tape loader" : `Puts it in ${player}`,
                extensions: machine.tapeFormats
            });
    }

    if (machine.dos) {
        choices.push({
            kind: "dosSource",
            label: "A source file on a DOS 3.3 disk",
            detail: "Assembles it onto a fresh DOS disk, which boots and runs it",
            extensions: sourceExtensions
        });
    }

    return choices;
}

function dialectName(dialect: string, machine: Machine): string {
    switch (dialect) {
        case "applesoft": return "Applesoft";
        case "integer": return "Integer BASIC";
        case "apple1": return "Apple-1 BASIC";
        case "level2": return "Level II BASIC";
        case "level1": return "Level I BASIC";
        case "business": return "Business BASIC";
        case "colorbasic": return "Color BASIC";
        case "dragonbasic": return "the Dragon's BASIC";
        case "mbasic": return "MBASIC";
        case "model100": return "Model 100 BASIC";
        // The PET's one dialect is the version its ROMs have: BASIC 1 on the 2001, BASIC 4 on the 4032, else BASIC 2;
        // the VIC-20's and the 64's are BASIC 2.
        case "cbmbasic":
        case "petbasic": {
            if (machine.configuration.machine === "vic20") return "Commodore BASIC 2 (VIC-20)";
            if (machine.configuration.machine === "c64") return "Commodore BASIC 2 (64)";
            const model = String(machine.configuration.model ?? "");
            const version = model === "pet2001" ? 1 : model.startsWith("pet4032") ? 4 : 2;
            return `Commodore BASIC ${version} (PET)`;
        }
        case "basic7": return "Commodore BASIC 7.0 (128)";
        case "bbcbasic": return "BBC BASIC";
        case "atari": return "Atari BASIC";
        case "smartbasic": return "SmartBASIC";
        case "tibasic": return "TI BASIC";
        case "tiextendedbasic": return "TI Extended BASIC";
        case "altair4k": return "Altair 4K BASIC";
        case "altair8k": return "Altair 8K BASIC";
        case "altairextended": return "Altair Extended BASIC";
        case "altairdisk": return "Altair Disk Extended BASIC";
        case "msx": return "MSX BASIC";
        case "spectrum": return "Spectrum BASIC";
        case "zx81": return "ZX81 BASIC";
        case "locomotive": return "Locomotive BASIC";
        default: return dialect;
    }
}

/**
 * The dialect a BASIC file names, as the debug host reads it: its first line's pragma, such as REM retrocore level1,
 * else its name's, as in game.level1.bas. A file that cannot be read is judged by its name alone, and one that names
 * none gives no dialect, so it goes into whichever BASIC the machine has.
 */
export function namedDialect(path: string): string | undefined {
    let text = "";
    try {
        text = readFileSync(path, "utf8");
    } catch {
        // A file that cannot be read now is refused by the launch, which reads it again.
    }

    const first = text.split(/\r?\n/).find(line => line.trim().length !== 0);
    const pragma = first === undefined ? undefined : /^\s*\d*\s*(?:REM|')\s*retrocore\s+(\S+)/i.exec(first)?.[1];
    const named = pragma ?? /\.([^.]+)\.bas$/i.exec(fileName(path))?.[1];
    return named === undefined ? undefined : currentDialectName(named.toLowerCase());
}

/**
 * A dialect's name for another the debug host takes for it: cbmbasic for petbasic, as it was once called, and
 * tiextendedbasic for tixb.
 */
function currentDialectName(name: string): string {
    return name === "petbasic" ? "cbmbasic" : name === "tixb" ? "tiextendedbasic" : name;
}

/**
 * Why a launch that runs a BASIC file cannot change its ROM to a value, if it cannot: a Model I or Model III file that
 * names its dialect keeps the ROM whose BASIC that is, as Level I cannot load Level II's file, nor Level II Level I's.
 */
export function basicRomRefusal(label: string, path: string, changed: Record<string, unknown>): string | undefined {
    const named = namedDialect(path);
    const machine = catalogMachine(changed);
    if (named === undefined || machine === undefined || machine.basicDialects.includes(named)) return undefined;
    const runs = machine.basicDialects.map(dialect => dialectName(dialect, machine)).join(" or ") || "its BASIC";
    return `${label} runs ${fileName(path)}, which is ${dialectName(named, machine)}, and ${runs} cannot load it.`;
}

function fileName(path: string): string {
    return path.split(/[\\/]/).pop() ?? path;
}

/** How a setup is named: in the dropdown, the saved machine and the last-setup item. */
export function setupName(machine: Machine, setup: Setup): string {
    if (setup.name !== undefined) return setup.name;
    return setup.path === undefined ? `${machine.label} (Retrocore)` : `${machine.label}: ${fileName(setup.path)}`;
}

/** The launch configuration that starts a setup. */
export function setupConfiguration(setup: Setup): Record<string, unknown> {
    const machine = machineById(setup.machineId);
    if (machine === undefined) throw new Error(`There is no machine '${setup.machineId}'.`);
    const configuration: Record<string, unknown> = { ...launchConfiguration(machine, setupName(machine, setup)), ...setup.options };
    const path = setup.path;
    switch (setup.kind) {
        case "source":
            Object.assign(configuration, { source: path, stopOnEntry: true });
            break;
        case "program":
            Object.assign(configuration, { program: path, stopOnEntry: true });
            break;
        case "basic":
            Object.assign(configuration, { basic: path, stopOnEntry: true });
            if (setup.basicDisk !== undefined) configuration.disks = [setup.basicDisk];
            if (setup.basicTape !== undefined) configuration[machine.tapeOption ?? "cassette"] = setup.basicTape;
            if (setup.basicModule !== undefined) configuration.cartridge = setup.basicModule;
            if (setup.basicImage !== undefined) configuration.program = setup.basicImage;
            break;
        case "forth":
            configuration.forth = path;
            break;
        case "disk": {
            const diskOption = machine.diskOption ?? "disks";
            configuration[diskOption] = diskOption === "disks" || diskOption === "microdrives" ? [path] : path;
            if (machine.configuration.machine === "bbc") configuration.boot = true;
            break;
        }
        case "tape":
            configuration[machine.tapeOption ?? "cassette"] = path;
            break;
        case "executable":
            Object.assign(configuration, { executable: path });
            break;
        case "cartridge":
            // Only Atari's left slot shares BASIC, so only it needs BASIC taken out.
            Object.assign(configuration, machine.configuration.machine === "atari800"
                ? { cartridge: path, basicCartridge: "none" }
                : { cartridge: path });
            break;
        case "dosSource":
            Object.assign(configuration, { source: path, dos: setup.dos ?? "3.3", stopOnEntry: false });
            break;
        default:
            break;
    }

    return configuration;
}

/** The options that remove a machine's drives when set to false: its disk controller or interface, and the Model I's
 * Expansion Interface, which its controller needs. */
export const driveOptions: ReadonlySet<string> = new Set(["diskController", "expansionInterface", "diskInterface"]);

/** Whether a change would leave a setup that starts from a disk without drives to put it in. */
export function removesDrives(setup: Setup, option: string, value: string | number | boolean): boolean {
    return setup.kind === "disk" && driveOptions.has(option) && value === false;
}

/**
 * Why a configuration keeps Atari BASIC out, if a change would put it in: its cartridge holds the left slot, or covers an
 * XL's or XE's built-in BASIC. A launch that already gives both has BASIC on top of a SpartaDOS X cartridge, so its
 * revision can change.
 */
export function atariBasicRefusal(
    name: string,
    configuration: Record<string, unknown>,
    option: string,
    value: string | number | boolean
): string | undefined {
    if (option !== "basicCartridge" || value === "none" || typeof configuration.cartridge !== "string") return undefined;
    const builtIn = hasBuiltInAtariBasic(configuration);
    if (!builtIn && typeof configuration.basicCartridge === "string" && configuration.basicCartridge !== "none") return undefined;
    return builtIn
        ? `${name} starts with a cartridge, which covers the built-in BASIC.`
        : `${name} starts with a cartridge in BASIC's slot, so BASIC stays out.`;
}

/** Why a Dragon takes no disk controller, if a change would fit one: a cartridge has its one port. */
export function dragonDiskRefusal(
    name: string,
    configuration: Record<string, unknown>,
    option: string,
    value: string | number | boolean
): string | undefined {
    return configuration.machine === "dragon" && option === "diskController" && value === true && typeof configuration.cartridge === "string"
        ? `${name} starts with a cartridge in its one port, so it takes no disk controller.`
        : undefined;
}

/** Why an Altair keeps the disk controller it has, if a change would fit another: it starts with that one's disk. */
export function altairDiskRefusal(
    name: string,
    configuration: Record<string, unknown>,
    option: string,
    value: string | number | boolean
): string | undefined {
    if (configuration.machine !== "altair" || option !== "diskController") return undefined;
    const controller = altairDiskController(configuration);
    if (controller === undefined) {
        // A disk that isn't there doesn't say which of MITS's controllers it is for, but it isn't North Star's.
        const named = Array.isArray(configuration.disks) && configuration.disks.some(disk => typeof disk === "string");
        return named && value === northStarController ? `${name} starts with a disk of MITS's, which the North Star MDS-A doesn't take.` : undefined;
    }
    if (value === controller) return undefined;
    if (controller === northStarController) return `${name} starts with a North Star disk, so it keeps the North Star MDS-A.`;
    return controller === minidiskController
        ? `${name} starts with a Minidisk, so it keeps the 88-MDS.`
        : `${name} starts with an 8-inch disk, so it keeps the 88-DCDD.`;
}

/** Why a TI-99/4A keeps its memory expansion, if a change would take it out: its P-Code card works only with it. */
export function pcodeMemoryRefusal(
    name: string,
    configuration: Record<string, unknown>,
    option: string,
    value: string | number | boolean
): string | undefined {
    return option === "memoryExpansion" && value === false && configuration.pcodeCard === true
        ? `${name} has the P-Code card, so it keeps its memory expansion.`
        : undefined;
}

/** Why a first Tandy 1000 can't have both the hard disk card and 128 KB, if a change would do that: the card needs DMA. */
export function tandyCardRefusal(
    name: string,
    configuration: Record<string, unknown>,
    option: string,
    value: string | number | boolean
): string | undefined {
    if (configuration.machine !== "tandy1000" || configuration.model === "1000sx") return undefined;
    const hasDisks = Array.isArray(configuration.hardDisks) && configuration.hardDisks.length !== 0;
    if (option === "ramKilobytes" && value === 128 && (hasDisks || configuration.hardDiskCard === true)) {
        return `${name} has the hard disk card, which needs more than 128 KB.`;
    }
    return option === "hardDiskCard" && value === true && configuration.ramKilobytes === 128
        ? `${name} has 128 KB, and the hard disk card needs more.`
        : undefined;
}

/** Why a ZX Spectrum keeps its ZX Interface 1, if a change would take it out: it starts with a Microdrive cartridge. */
export function interface1Refusal(
    name: string,
    configuration: Record<string, unknown>,
    option: string,
    value: string | number | boolean
): string | undefined {
    return option === "interface1" && value === false && startsWithMicrodrives(configuration)
        ? `${name} starts with a Microdrive cartridge, so it keeps its ZX Interface 1.`
        : undefined;
}

/**
 * Why a setup cannot take a change, if it cannot: an Atari cartridge keeps BASIC out of its slot, a Dragon's keeps the
 * disk controller out of its port, an Altair's disk keeps the controller it is for, a TI-99/4A's P-Code card keeps its memory expansion, a Microdrive cartridge the ZX Interface 1, a first Tandy 1000 has no hard disk card with 128 KB, one that starts from a
 * disk keeps its drives, a 128 that starts from a .d71 or .g71 keeps the 1571 that reads it, Level I, which has no
 * disks, cannot run a disk, and a BASIC file that names its dialect keeps the ROM whose BASIC that is.
 */
export function refusal(machine: Machine, setup: Setup, option: string, value: string | number | boolean): string | undefined {
    const choice = machine.choices.find(candidate => candidate.option === option);
    const basicOut = atariBasicRefusal(machine.label, setupConfiguration(setup), option, value);
    if (basicOut !== undefined) return basicOut;
    const diskOut = dragonDiskRefusal(machine.label, setupConfiguration(setup), option, value)
        ?? altairDiskRefusal(machine.label, setupConfiguration(setup), option, value)
        ?? solDiskRefusal(machine.label, setupConfiguration(setup), option, value);
    if (diskOut !== undefined) return diskOut;
    const memoryOut = pcodeMemoryRefusal(machine.label, setupConfiguration(setup), option, value)
        ?? tandyCardRefusal(machine.label, setupConfiguration(setup), option, value)
        ?? interface1Refusal(machine.label, setupConfiguration(setup), option, value);
    if (memoryOut !== undefined) return memoryOut;
    if (removesDrives(setup, option, value)) return `${machine.label} starts from a disk, so it keeps its ${choice?.label.toLowerCase() ?? option}.`;
    if (dropsDoubleSidedDrive(setupConfiguration(setup), option, value)) return `${machine.label} starts with a double-sided disk, so it keeps its 1571.`;
    if (choice === undefined || option !== "rom" || (setup.kind !== "disk" && setup.kind !== "basic")) return undefined;
    const changed = withSetting(setupConfiguration(setup), choice, value);
    if (setup.kind === "basic") return setup.path === undefined ? undefined : basicRomRefusal(machine.label, setup.path, changed);
    return isLevel1(changed) ? `${machine.label} starts from a disk, which Level I cannot read.` : undefined;
}

/**
 * The launch options a configuration sets for its machine's choices that differ from what the debug host would make
 * them: for the ROM, its revision, as the catalog machine is its Level. A TRS-80's disk controller, which the catalog
 * has no choice for, is kept as the launch gives it, and so are a TI-99/4A cartridge's GROMs.
 */
function chosenOptions(machine: Machine, configuration: Record<string, unknown>): Setup["options"] {
    const options: Setup["options"] = {};
    for (const choice of machine.choices) {
        const option = choice.option === "rom" ? "revision" : choice.option;
        // A Macintosh's printer can be in its former option, imageWriter.
        const value = option === "printer" && hasPrinter(configuration) ? settingValue(choice, configuration) : configuration[option];
        if (typeof value !== "string" && typeof value !== "number" && typeof value !== "boolean") continue;
        // A setup's default is the choice's, except the Model I's memory and Expansion Interface, which follow its ROM,
        // an Atari's BASIC, which an XL's or XE's executable leaves off, and an IMSAI's caps lock, which its software
        // turns on.
        const follows = machine.configuration.machine === "trs80-model1"
            || choice.option === "upperCase"
            || (choice.option === "basicCartridge" && typeof configuration.executable === "string");
        const standard = follows ? impliedValue(choice, configuration) : choice.default;
        if (choice.option === "rom" || value !== standard) options[option] = value;
    }
    const trs80 = ["trs80-model1", "trs80-model3"].includes(machine.configuration.machine);
    if (trs80 && !machine.choices.some(choice => choice.option === "diskController") && configuration.diskController === true) {
        options.diskController = true;
    }

    // A TI-99/4A cartridge's GROMs, when they are in a file of their own, go with its ROM, which a setup that runs a
    // source or a program leaves out.
    const { source, program, cartridge, cartridgeGroms } = configuration;
    const keeps = source === undefined && program === undefined && typeof cartridge === "string";
    if (machine.configuration.machine === "ti99-4a" && keeps && typeof cartridgeGroms === "string") {
        options.cartridgeGroms = cartridgeGroms;
    }
    return options;
}

/**
 * The setup with one of its machine's choices changed, its options keeping what still fits as a launch configuration's
 * would (withSetting); a change of ROM moves it to the catalog's machine for the other Level.
 */
export function withOption(machine: Machine, setup: Setup, option: string, value: string | number | boolean): Setup {
    const choice = machine.choices.find(candidate => candidate.option === option);
    if (choice === undefined) throw new Error(`${machine.label} has no ${option}.`);
    const configuration = withSetting(setupConfiguration(setup), choice, value);
    const next = catalogMachine(configuration) ?? machine;
    const options = chosenOptions(next, configuration);
    // Atari's cartridge launch takes BASIC out itself, so the setup does not keep that as a choice.
    if (setup.kind === "cartridge") delete options.basicCartridge;
    return { ...setup, machineId: next.id, options };
}

/** The value a setup gives one of the machine's choices: its own, or what the debug host would make it. */
export function optionValue(machine: Machine, setup: Setup, option: string): string | number | boolean | undefined {
    // Atari's cartridge launch takes BASIC out, whatever the options say.
    if (setup.kind === "cartridge" && option === "basicCartridge") return "none";
    const choice = machine.choices.find(candidate => candidate.option === option);
    return choice === undefined ? undefined : settingValue(choice, setupConfiguration(setup));
}

/** What a setup's choice is when it leaves it out, as Start Machine's options mark it. */
export function optionDefault(machine: Machine, setup: Setup, option: string): string | number | boolean | undefined {
    const choice = machine.choices.find(candidate => candidate.option === option);
    return choice === undefined ? undefined : defaultValue(choice, setupConfiguration(setup));
}

/** A one-line description of a setup, for the last-setup item: the machine, what it runs, and changed options. */
export function describeSetup(setup: Setup): string {
    const machine = machineById(setup.machineId);
    if (machine === undefined) return setup.machineId;
    const parts = setup.name === undefined ? [machine.label] : [setup.name, machine.label];
    if (setup.path !== undefined) parts.push(fileName(setup.path));
    if (setup.dos !== undefined) parts.push(`DOS ${setup.dos}`);
    for (const [option, value] of Object.entries(setup.options)) {
        // The ROM's revision is the ROM choice's, and a Macintosh's former imageWriter the printer's.
        const name = option === "revision" ? "rom" : option === "imageWriter" ? "printer" : option;
        const choice = machine.choices.find(candidate => candidate.option === name);
        const shown = choice === undefined ? value : settingValue(choice, setupConfiguration(setup));
        const label = choice?.values.find(candidate => candidate.value === shown)?.label ?? String(value);
        parts.push(`${choice?.label ?? option}: ${label}`);
    }

    return parts.join(" · ");
}

/** Whether a kept setup still names a machine and a kind it can run, as one saved by an older version might not. */
export function isUsable(setup: Setup | undefined): setup is Setup {
    const machine = setup === undefined ? undefined : machineById(setup.machineId);
    return machine !== undefined && runChoices(machine).some(choice => choice.kind === setup?.kind)
        && (setup?.kind === "machine" || typeof setup?.path === "string");
}

/**
 * The setup a launch configuration amounts to: its catalog machine, the choices it sets that differ from their
 * defaults, and the source, program or BASIC file it runs. Options Start Machine cannot set, such as a debug file,
 * are not kept; none for a machine the catalog lacks.
 */
export function setupFromConfiguration(configuration: Record<string, unknown>): Setup | undefined {
    const machine = catalogMachine(configuration);
    if (machine === undefined) return undefined;
    const options = chosenOptions(machine, configuration);

    const text = (key: string): string | undefined => typeof configuration[key] === "string" ? configuration[key] as string : undefined;
    const disks = Array.isArray(configuration.disks) ? configuration.disks.filter((disk): disk is string => typeof disk === "string") : [];
    const hasDiskSlots = Array.isArray(configuration.disks) && configuration.disks.length > 0;
    const first = (list: unknown): string | undefined => Array.isArray(list) && typeof list[0] === "string" ? list[0] : undefined;
    const firstDisk = first(configuration.disks);

    // A Color Computer, TI-99/4A, Model I or Model III family given disks, or a Dragon given its DOS, has its disk controller without saying so; kept, it is
    // the setting it amounts to, so the drives its saved media go in are there whatever it runs. The TRS-80s have no
    // such choice in the catalog, so theirs is kept as the launch option, an explicit one too.
    const controller = machine.choices.find(choice => choice.option === "diskController");
    const trs80 = ["trs80-model1", "trs80-model3"].includes(machine.configuration.machine);
    const implied = controller !== undefined ? controller.default === false : trs80;
    if (implied && (disks.length !== 0 || (configuration.machine === "sol" && hasDiskSlots) || namesDragonDos(configuration)) && configuration.diskController === undefined) {
        // An Altair or Sol-20 disk whose density can't be read here (such as a .zip) leaves the host to choose.
        const altair = altairDiskController(configuration);
        const sol = solDiskControllerFor(configuration);
        if ((configuration.machine !== "altair" || altair !== undefined)
            && (configuration.machine !== "sol" || sol !== undefined)) {
            options.diskController = altair ?? sol ?? true;
        }
    }
    if (controller !== undefined && bringsHardDiskController(controller, configuration) && configuration.diskController === undefined) options.diskController = impliedValue(controller, configuration);

    // An Amstrad CPC 464's disks bring its disk interface likewise.
    const diskInterface = machine.choices.find(choice => choice.option === "diskInterface");
    if (diskInterface?.default === false && startsWithDisks(configuration) && configuration.diskInterface === undefined) options.diskInterface = true;

    // A Macintosh's second disk brings its external drive likewise, and the SE's third its upper one; the setup's run is
    // the first disk alone.
    for (const drive of ["externalDrive", "upperDrive"]) {
        const choice = machine.choices.find(candidate => candidate.option === drive);
        if (choice !== undefined && settingValue(choice, configuration) === true) options[drive] = true;
    }

    // An Alto's Trident packs bring their drives, and the disks for UniDisks theirs, which stay without them.
    for (const drives of ["tridentDrives", "uniDisks"]) {
        const choice = machine.choices.find(candidate => candidate.option === drives);
        if (choice !== undefined && settingValue(choice, configuration) !== choice.default) options[drives] = settingValue(choice, configuration);
    }

    // So does a Tandy 1000's or a PC XT's hard disk its card.
    const card = machine.choices.find(candidate => candidate.option === "hardDiskCard");
    if (card !== undefined && settingValue(card, configuration) === true) options.hardDiskCard = true;
    // And a ZX Spectrum's cartridges the ZX Interface 1.
    if (machine.diskOption === "microdrives" && startsWithMicrodrives(configuration)) options.interface1 = true;

    const source = text("source");
    if (source !== undefined) {
        // A DOS 3.2 disk is kept as one, as the 13-sector controller its saved machine records needs it.
        if (text("dos") === undefined) return { machineId: machine.id, kind: "source", path: source, options };
        return { machineId: machine.id, kind: "dosSource", path: source, options, ...text("dos") === "3.2" ? { dos: "3.2" as const } : {} };
    }
    // On the Altair, a program with a BASIC file is the BASIC the file runs in, and without one the first disk has it.
    const program = text("program");
    const image = machine.basicImage !== undefined && text("basic") !== undefined;
    if (program !== undefined && !image) return { machineId: machine.id, kind: "program", path: program, options };
    const basic = text("basic");
    if (basic !== undefined) {
        // SmartBASIC's Data Pack, which the Adam loads BASIC from, goes with the file it runs.
        const tape = machine.basicTape !== undefined ? text(machine.tapeOption ?? "cassette") : undefined;
        // So does the cartridge TI Extended BASIC is in.
        const module = machine.basicDialects.includes("tiextendedbasic") ? text("cartridge") : undefined;
        return {
            machineId: machine.id, kind: "basic", path: basic, options,
            ...tape !== undefined ? { basicTape: tape } : {},
            ...module !== undefined ? { basicModule: module } : {},
            ...image && program !== undefined ? { basicImage: program } : {},
            ...image && program === undefined && firstDisk !== undefined ? { basicDisk: firstDisk } : {}
        };
    }
    const forth = text("forth");
    if (forth !== undefined && machine.configuration.machine === "jupiterace") return { machineId: machine.id, kind: "forth", path: forth, options };
    const executable = text("executable");
    if (executable !== undefined && machine.executableFormats !== undefined) return { machineId: machine.id, kind: "executable", path: executable, options };
    // Atari's cartridge launch takes BASIC out itself, so the setup does not keep that as a choice, nor, as it can't tell
    // a SpartaDOS X cartridge from another, BASIC on top of one.
    const cartridge = text("cartridge");
    if (cartridge !== undefined && machine.cartridgeFormats !== undefined) {
        delete options.basicCartridge;
        return { machineId: machine.id, kind: "cartridge", path: cartridge, options };
    }

    // A disk or tape it starts with is what it runs, so the launch installs what takes it. A disk in a later drive, the
    // first left empty, isn't: the run would put it in the first.
    const diskOption = machine.diskOption ?? "disks";
    const disk = diskOption === "disks" ? firstDisk : diskOption === "microdrives" ? first(configuration.microdrives) : text(diskOption) ?? (diskOption === "diskImage" ? firstDisk : undefined);
    if (disk !== undefined && machine.diskFormats.length !== 0) return { machineId: machine.id, kind: "disk", path: disk, options };
    const tape = text(machine.tapeOption ?? "cassette");
    if (tape !== undefined && machine.tapeFormats.length !== 0) return { machineId: machine.id, kind: "tape", path: tape, options };
    return { machineId: machine.id, kind: "machine", options };
}
