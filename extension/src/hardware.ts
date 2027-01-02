// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The installed hardware the Machine view lists: each built-in part, slot or option, from retro/devices.

import { atariBasicDefault } from "./machines";

/** A row of a machine's installed hardware, as the debug host's retro/devices describes it. */
export interface HardwareRow {
    id: string;
    name: string;
    value: string;
    description: string;
    devices: string[];
    /** What retro/hardware can do to the row: addCard for a free slot, setPrinter for a card that takes a printer, removeCard for a card that can come out. */
    actions?: string[];
    /** The switches on it, such as a card's DIP switches, which retro/hardware's setSetting changes. */
    settings?: HardwareSetting[];
}

/** A switch on a piece of hardware, shown as a checkbox under its row. */
export interface HardwareSetting {
    id: string;
    label: string;
    value: boolean;
    description: string;
}

/**
 * A card Add Card offers, the retro/hardware arguments that add it, the slots it goes in, if not any but slot 0, and the
 * machines that take it, if not only the Apple II. One with a printer on it names the printer and the card alone.
 */
export interface Card {
    label: string;
    detail: string;
    args: Record<string, unknown>;
    slots?: string[];
    machines?: string[];
    printer?: { name: string; on: string };
}

/** The PET's IEEE-488 device numbers a disk unit can take, as the Machine view's rows name them. */
const ieeeDevices = ["ieee8", "ieee9", "ieee10", "ieee11", "ieee12", "ieee13", "ieee14", "ieee15"];

// The VIC-20's and the 64's serial bus takes drives as devices 8 to 11.
const serialDevices = ["serial8", "serial9", "serial10", "serial11"];

/** The cards Add Card offers. */
export const cards: Card[] = [
    {
        label: "Disk II controller", detail: "16-sector: DOS 3.3 and ProDOS disks",
        args: { action: "addDiskII", sectors: 16 }, machines: ["apple2", "apple2gs"]
    },
    {
        label: "Disk II controller, 13-sector", detail: "DOS 3.2 and earlier disks",
        args: { action: "addDiskII", sectors: 13 }, machines: ["apple2", "apple2gs"]
    },
    {
        label: "Mockingboard", detail: "Two AY-3-8910 sound chips; Sound: speaker + Mockingboard plays them",
        args: { action: "addMockingboard" }, slots: ["slot4"]
    },
    {
        label: "Mockingboard", detail: "Two AY-3-8910 sound chips, heard with the machine's own sound",
        args: { action: "addMockingboard" }, machines: ["apple2gs"]
    },
    {
        label: "Mouse card", detail: "An AppleMouse II-compatible mouse; click the display to move it, Escape to let go",
        args: { action: "addMouse" }
    },
    {
        label: "ProFile interface card", detail: "Apple's ProFile hard disk; insert a .po or .hdv image",
        args: { action: "addProFile" }, machines: ["apple2", "apple2gs", "apple3"]
    },
    {
        label: "Apple II SCSI Card",
        detail: "Apple's card for SCSI hard disks; insert .hda, .img, .hdv, .po or .chd images",
        args: { action: "addScsi" }, machines: ["apple2", "apple2gs"]
    },
    {
        label: "3.5 disk controller", detail: "Two SuperDrives: 400K and 800K Apple disks, 720K and 1.44 MB MFM disks",
        args: { action: "addDisk35" }
    },
    {
        label: "3.5 disk controller, Apple's firmware",
        detail: "Apple's card in full: its firmware on its own 65C02, driving two SuperDrives",
        args: { action: "addSuperDrive" }, machines: ["apple2", "apple2gs"]
    },
    {
        label: "Super Serial Card",
        detail: "Apple's serial card: a printer port in slot 1, a modem or terminal port in the others",
        args: { action: "addSuperSerial" }, machines: ["apple2", "apple2gs"]
    },
    {
        label: "Super Serial Card and ImageWriter",
        detail: "Apple's dot matrix printer; PR# prints, and its pages can be saved: PDF, Word or text",
        args: { action: "addSuperSerialImageWriter" }, machines: ["apple2", "apple2gs"],
        printer: { name: "ImageWriter", on: "Super Serial Card" }
    },
    {
        label: "Super Serial Card and ImageWriter II",
        detail: "Also with near letter quality, MouseText and a four-color ribbon",
        args: { action: "addSuperSerialImageWriter2" }, machines: ["apple2", "apple2gs"],
        printer: { name: "ImageWriter II", on: "Super Serial Card" }
    },
    {
        label: "Grappler+",
        detail: "Orange Micro's parallel printer card; PR# prints, and its commands print the screen",
        args: { action: "addGrappler" }, machines: ["apple2", "apple2gs"]
    },
    {
        label: "Grappler+ and Epson MX-80", detail: "PR# prints, and its pages can be saved: PDF, Word or text",
        args: { action: "addGrappler", printer: "mx80" }, machines: ["apple2", "apple2gs"],
        printer: { name: "Epson MX-80", on: "Grappler+" }
    },
    {
        label: "Grappler+ and Epson FX-80", detail: "Also with proportional letters and finer pictures",
        args: { action: "addGrappler", printer: "fx80" }, machines: ["apple2", "apple2gs"],
        printer: { name: "Epson FX-80", on: "Grappler+" }
    },
    {
        label: "Grappler+ and Epson JX-80", detail: "An FX-80 with a color ribbon",
        args: { action: "addGrappler", printer: "jx80" }, machines: ["apple2", "apple2gs"],
        printer: { name: "Epson JX-80", on: "Grappler+" }
    },
    {
        label: "Grappler+ and Epson FX-850", detail: "Also with near letter quality, Roman and Sans Serif",
        args: { action: "addGrappler", printer: "fx850" }, machines: ["apple2", "apple2gs"],
        printer: { name: "Epson FX-850", on: "Grappler+" }
    },
    {
        label: "Grappler+ and Star Gemini-10X", detail: "Like the MX-80, with more pitches, and symbols and blocks",
        args: { action: "addGrappler", printer: "gemini10x" }, machines: ["apple2", "apple2gs"],
        printer: { name: "Star Gemini-10X", on: "Grappler+" }
    },
    {
        label: "Grappler+ and Okidata Microline 80", detail: "For text: it prints no pictures of the screen",
        args: { action: "addGrappler", printer: "ml80" }, machines: ["apple2", "apple2gs"],
        printer: { name: "Okidata Microline 80", on: "Grappler+" }
    },
    {
        label: "Grappler+ and Okidata Microline 82A", detail: "Also text alone, with nine pins and form lengths",
        args: { action: "addGrappler", printer: "ml82a" }, machines: ["apple2", "apple2gs"],
        printer: { name: "Okidata Microline 82A", on: "Grappler+" }
    },
    {
        label: "Grappler+ and Okidata Microline 83A", detail: "The 82A for wide paper, 136 characters to the line",
        args: { action: "addGrappler", printer: "ml83a" }, machines: ["apple2", "apple2gs"],
        printer: { name: "Okidata Microline 83A", on: "Grappler+" }
    },
    {
        label: "Grappler+ and Centronics 779", detail: "Capitals only, and no pictures",
        args: { action: "addGrappler", printer: "centronics779" }, machines: ["apple2", "apple2gs"],
        printer: { name: "Centronics 779", on: "Grappler+" }
    },
    {
        label: "Grappler+ and Radio Shack DMP-100", detail: "Text alone, on every other line until Control-I K",
        args: { action: "addGrappler", printer: "dmp100" }, machines: ["apple2", "apple2gs"],
        printer: { name: "Radio Shack DMP-100", on: "Grappler+" }
    },
    {
        label: "Videx Videoterm",
        detail: "80 columns with lowercase, for slot 3 of a II or II Plus; PR#3 turns it on",
        args: { action: "addVideoterm" }, slots: ["slot3"]
    },
    {
        label: "Z80 SoftCard", detail: "Microsoft's Z80 card, for CP/M; one at a time",
        args: { action: "addSoftCard" }
    },
    {
        label: "SoftCard ///", detail: "Microsoft's Z80 card for the Apple III, for its own CP/M disk; one at a time",
        args: { action: "addSoftCard3" }, slots: ["slot1", "slot2", "slot3", "slot4"], machines: ["apple3"]
    },
    {
        label: "Language card", detail: "16 KB of RAM at $D000-$FFFF, for slot 0 of a II or II Plus",
        args: { action: "addLanguageCard" }, slots: ["slot0"]
    },
    {
        label: "Firmware card", detail: "The other BASIC in ROM: Applesoft on a II, Integer BASIC on a II Plus",
        args: { action: "addFirmwareCard" }, slots: ["slot0"]
    },
    {
        label: "4040 dual disk drive", detail: "Commodore's DOS 2.0 drive on the IEEE-488 bus; insert .d64, .d67 or .g64 disks",
        args: { action: "add4040" }, slots: ieeeDevices, machines: ["pet"]
    },
    {
        label: "2040 dual disk drive", detail: "Commodore's DOS 1.2 drive on the IEEE-488 bus; insert .d67, .d64 or .g64 disks",
        args: { action: "add2040" }, slots: ieeeDevices, machines: ["pet"]
    },
    {
        label: "1571 disk drive", detail: "The 128's double-sided drive on the serial bus, with its fast serial mode; insert .d64, .g64, .d71 or .g71 disks, .nib, .nbz and flux captures, or another machine's MFM disks, such as a Kaypro's, as .imd, .dmk, .td0, .img or .hfe",
        args: { action: "add1571" }, slots: serialDevices, machines: ["c128"]
    },
    {
        label: "1541 disk drive", detail: "Commodore's single drive on the serial bus; insert .d64 or .g64 disks",
        args: { action: "add1541" }, slots: serialDevices, machines: ["vic20", "c64", "c128"]
    },
    {
        label: "1581 disk drive", detail: "Commodore's 3.5-inch drive on the serial bus, which needs its ROM, MAME's c1581 set; insert .d81, .imd, .dmk or .hfe disks",
        args: { action: "add1581" }, slots: serialDevices, machines: ["c64", "c128"]
    },
    {
        label: "1540 disk drive", detail: "The 1541's forerunner, timed for the VIC-20's serial bus alone; insert .d64 or .g64 disks",
        args: { action: "add1540" }, slots: serialDevices, machines: ["vic20"]
    }
];

/** The cards a machine's slot takes: on the Apple II, slot 0 the language or firmware card, slots 1 to 7 the others. */
export function cardsFor(slot: string, machine = "apple2"): Card[] {
    return cards.filter(card => (card.machines ?? ["apple2"]).includes(machine)
        && (card.slots === undefined ? slot !== "slot0" : card.slots.includes(slot)));
}

/**
 * What Add Card lists first for a slot: the cards, with those that have a printer on them as one entry, Printer, which
 * opens a list of its own.
 */
export function firstCards(offered: Card[]): (Card | PrinterEntry)[] {
    const printers = offered.filter(card => card.printer !== undefined);
    const alone = offered.filter(card => card.printer === undefined);
    return printers.length === 0
        ? alone
        : [{ label: "Printer", detail: `${printers.length} to choose from; its card comes with it`, printers }, ...alone];
}

/** The entry for a slot's printers. */
export interface PrinterEntry { label: string; detail: string; printers: Card[] }

/** The printers by the card each comes on, in the order the first of each card came. */
export function printersByCard(printers: Card[]): { on: string; cards: Card[] }[] {
    const groups = new Map<string, Card[]>();
    for (const card of printers) {
        const on = card.printer?.on ?? card.label;
        groups.set(on, [...groups.get(on) ?? [], card]);
    }
    return [...groups].map(([on, cards]) => ({ on, cards }));
}

/** The view's top level: the hardware rows, each with the devices on it, then any devices no row claims. */
export function group<T extends { id: string }>(hardware: HardwareRow[] | undefined, devices: T[]):
    { rows: { row: HardwareRow; devices: T[] }[]; loose: T[] } {
    const byId = new Map(devices.map(device => [device.id, device]));
    const claimed = new Set<string>();
    const rows = (hardware ?? []).map(row => ({
        row,
        devices: row.devices.flatMap(id => {
            const device = byId.get(id);
            if (device === undefined) return [];
            claimed.add(id);
            return [device];
        })
    }));
    return { rows, loose: devices.filter(device => !claimed.has(device.id)) };
}

/**
 * The hardware options a saved machine's fingerprint lists one by one, in this order. Saved machines keep these
 * fingerprints, so options added later go in {@link addedHardwareOptions} instead, never here.
 */
const fingerprintedOptions = [
    "machine", "model", "romDirectory", "rom", "revision", "ramKilobytes", "expansionInterface", "diskController",
    "lowercase", "characterGenerator", "doubler", "cassette", "disks", "diskImage", "dos", "dosYear", "diskSectors",
    "diskBootRom", "diskSequencerRom", "sequencerLayout", "mockingboard", "mouse", "proFiles", "disk35", "disk35Images",
    "sound", "slot0", "monitor", "boardRevision", "firmwareCardRoms", "programmersAid", "softCard", "softCard3",
    "cassetteInterface", "console", "basicRevision", "cassette1", "cassette2", "diskUnits", "diskModel", "driveRomDirectory",
    "proms", "project", "target", "retrocoreTarget"
] as const;

/** The hardware options added since, which a fingerprint names only when a launch gives them. */
const addedHardwareOptions = [
    "roms", "cartridge", "cartridgeUltimax", "functionRom", "cartridgeGroms", "gime", "serialCable", "serialBaud", "rs232Pak", "multiPak",
    "rightCartridge", "basicCartridge", "superGameModule", "rollerController", "dataPack1", "dataPack2",
    "memoryExpander", "tpdd", "profileSize", "profile", "floppyDrive", "memoryExpansion",
    "rs232Card", "speech", "tiExtendedBasic", "cpu", "disk35Mode", "controllerType", "externalDrive", "hardDisks", "upperDrive", "dragonDos",
    "dosRom", "pluggedCartridge", "diabloModel", "floppyFirmware", "controlStore", "ethernet",
    "hostAddress", "pcodeCard", "memoryProtection", "priorityInterrupts", "interruptLevels", "clockIntervals", "mio",
    "cassetteBitRate", "linePrinter", "scsiCards", "videoterm", "grapplerCards", "vio", "vioFirmware", "vioCharacters", "terminalPort", "tridentDrives",
    "doverPrinter", "bootKeys", "musicHardware", "software", "imageWriter", "hd20Disks", "localTalk",
    "printer", "printerSpeed", "printerLayout", "printerFonts", "printerPaper", "printerDensity", "superSerialCards", "printerUnit", "startProm", "terminal",
    "printerLineFeeds", "cartridgeBoard", "floppyDrives", "displayAdapter", "cgaVersion", "egaKilobytes", "vgaMonitor", "cartridge2",
    "cartridge2Board", "processorMegahertz", "bios", "biosYear", "biosImage", "extendedKilobytes", "serialPort", "romVersion", "memoryCard",
    "uniDisks", "uniDiskImages", "hardDiskCard", "accelerator", "soundCard", "midiCard", "midiOut", "interface1", "interface1Rom", "microdrives",
    "personality", "characterSet", "blankControlCharacters", "reverseVideo", "cursor", "upperCase", "senseSwitches",
    "switches", "serialBaudRate", "baudRate", "serialDataBits", "serialParity", "serialStopBits", "serialHalfDuplex", "userPort"
] as const;

/**
 * The launch options that decide a machine's hardware and media. A change to any of them starts it afresh. A project
 * launch's are its project, its target and what the extension read of the target (retrocoreTarget, project.ts).
 */
export const hardwareOptions = [...fingerprintedOptions, ...addedHardwareOptions] as const;

/** A saved machine: the configuration from the debug host, and the hardware options it was saved under. */
export interface SavedMachine {
    fingerprint: string;
    configuration: unknown;
}

/** The hardware options a launch configuration gives, as one string to compare. */
export function fingerprint(configuration: Record<string, unknown>): string {
    // A project launch's target the extension read names its file and target one way, however the launch gives them.
    const resolved = configuration.retrocoreTarget !== undefined;
    const listed = fingerprintedOptions.map(option =>
        resolved && (option === "project" || option === "target") ? null : configuration[option] ?? null);

    // An added option a launch gives follows, by name, so a launch without one keeps the fingerprint it always had.
    // basicCartridge counts only where it differs from what the debug host gives without it
    // (atariBasicDefault), such as none beside a cartridge, as Start Machine's cartridge launch gives it.
    const basicDefault = atariBasicDefault(configuration);
    const added = addedHardwareOptions.filter(option =>
        configuration[option] !== undefined && configuration[option] !== null
        && !(option === "basicCartridge" && configuration[option] === basicDefault));
    return JSON.stringify(added.length === 0 ? listed : [...listed, Object.fromEntries(added.map(option => [option, configuration[option]]))]);
}

/**
 * The configuration to restore at a launch: the saved one when the launch's hardware options are the ones it was saved
 * under, otherwise none.
 */
export function restorable(saved: SavedMachine | undefined, configuration: Record<string, unknown>): unknown {
    return saved !== undefined && saved.fingerprint === fingerprint(configuration) ? saved.configuration : undefined;
}

/**
 * What of a saved machine differs from the machine its launch gives by itself (base, as retrocore/machine/describe
 * answers with no saved machine): the cards and media someone changed. Saved alone, they go on top of whatever a
 * change of setting makes the launch give, where the whole saved machine would put back what the setting replaced.
 */
export function changesFrom(saved: unknown, base: unknown): Record<string, Record<string, unknown>> {
    const changes: Record<string, Record<string, unknown>> = {};
    for (const section of ["cards", "media"]) {
        const ours = (saved as Record<string, unknown> | undefined)?.[section];
        if (typeof ours !== "object" || ours === null) continue;
        const theirs = ((base as Record<string, unknown> | undefined)?.[section] ?? {}) as Record<string, unknown>;
        changes[section] = Object.fromEntries(Object.entries(ours as Record<string, unknown>)
            .filter(([key, value]) => JSON.stringify(value) !== JSON.stringify(theirs[key])));
    }
    return changes;
}

/** Saved changes with the media of drives a machine lacks left out, given that machine's own configuration. */
export function fitting(changes: Record<string, Record<string, unknown>>, machine: unknown): Record<string, Record<string, unknown>> {
    const drives = (machine as { media?: Record<string, unknown> } | undefined)?.media;
    if (changes.media === undefined || drives === undefined) return changes;
    return { ...changes, media: Object.fromEntries(Object.entries(changes.media).filter(([id]) => id in drives)) };
}
