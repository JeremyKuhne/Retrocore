// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The machines Retrocore can start, described once for the Run and Debug dropdown and Retrocore: Start Machine:
// each one's launch configuration, the files it runs, and the choices that set it up. Free of the vscode module, so
// the unit tests load it.

import { closeSync, fstatSync, openSync, readFileSync, readSync, statSync } from "node:fs";
import { constants as zlibConstants, inflateRawSync } from "node:zlib";

/** A value a choice can take: what it is called, a note, and the launch option's value. */
export interface ChoiceValue {
    label: string;
    detail?: string;
    value: string | number | boolean;
    /**
     * The launch options the value stands for, when it is more than its option set to it, as the Model I's Level II
     * 1.2 is rom level2 and revision 1.2.
     */
    launch?: Record<string, string>;
}

/** A setting of a machine the Start Machine command can ask about: a launch option and its values. */
export interface MachineChoice {
    /** The launch option it sets, such as monitor or slot0. */
    option: string;
    label: string;
    values: ChoiceValue[];
    /** The value used when nothing is chosen, as the debug host defaults it. */
    default: string | number | boolean;
    /** What the machine has to have for this one to matter: the printer, or the user port's RS-232, whose speed it is. */
    needs?: "printer" | "rs232";
    /** The printer that has it, as its value of the printer option; any unless it says. */
    onlyPrinter?: string;
    /** The display adapter that has it, as its value of the displayAdapter option; any unless it says. */
    onlyAdapter?: string;
}

/** A machine Retrocore can start. */
export interface Machine {
    /** A stable key for remembering what was started, such as apple2-iiplus. */
    id: string;
    /** The machine's name, as the dropdown and quick picks show it. */
    label: string;
    detail: string;
    /** The launch options that make it this machine. */
    configuration: Record<string, string>;
    /** The disk images it boots or mounts, as file extensions without the dot. */
    diskFormats: string[];
    /** The launch option a disk goes in; disks unless it says, as a one-file list only for disks. */
    diskOption?: string;
    /** The tapes it plays. */
    tapeFormats: string[];
    /** The launch option a tape it starts with goes in; cassette unless it says. */
    tapeOption?: string;
    /** The programs a program launch loads, as file extensions without the dot; bin unless it says. */
    programFormats?: string[];
    /** The BASIC dialects a basic launch runs on it. */
    basicDialects: string[];
    /** The disk a basic launch boots for its BASIC, as the open dialog asks for it; none when BASIC is in ROM. */
    basicDisk?: string;
    /** The tape a basic launch loads its BASIC from, in its tapeOption, as the open dialog asks for it; none by default. */
    basicTape?: string;
    /** The memory image that is its BASIC, for a machine whose BASIC is a program in RAM, as the open dialog asks for it. */
    basicImage?: string;
    /** The files that image can be, as extensions without the dot; bin unless it says. One of its disk formats is booted instead. */
    basicImageFormats?: string[];
    /** The executables it boots from a disk built for them (executable), such as the Atari's .xex, or a Spectrum's snapshots; none by default. */
    executableFormats?: string[];
    /** The cartridge images it plugs in at launch (cartridge); none by default and no save-back is implied. */
    cartridgeFormats?: string[];
    /** Whether a launch can put a program on a fresh DOS disk (dos). */
    dos: boolean;
    /**
     * Whether Start Machine offers a source file and a binary program for it; true unless it says. The Alto's programs
     * are its emulator's instructions and microcode, which a project doesn't build, so it boots its packs.
     */
    programs?: boolean;
    /** What the Start Machine command can set up, with its defaults. */
    choices: MachineChoice[];
}

// The .2mg and .hdv images, and a .po larger than a floppy, go in the Retrocore Block Controller.
const appleDisks = ["dsk", "do", "po", "woz", "nib", "d13", "2mg", "hdv", "a2r", "scp", "raw"];
// The Apple IIc's drives take 5.25-inch disks alone, and its ROM starts those of 16 sectors.
const iicDisks = ["dsk", "do", "po", "woz", "nib", "a2r", "scp", "raw"];
// The Apple IIc Plus's 3.5-inch disks, and its 5.25-inch disks.
const iicPlusDisks = ["2mg", "po", "img", "dsk", "do", "woz", "nib", "a2r", "scp", "raw"];
// The Apple IIgs's 3.5-inch disks and hard disks, and its 5.25-inch disks.
const iigsDisks = ["2mg", "po", "hdv", "img", "dsk", "do", "woz", "nib", "a2r", "scp", "raw"];

// The KoalaPad, for the machines Koala and Radio Shack sold one for, in place of a joystick.
const controllerType = (label: string, joysticks: string, pad: string, detail: string): MachineChoice => ({
    option: "controllerType",
    label,
    values: [
        { label: "Joysticks", detail: joysticks, value: "joystick" },
        { label: pad, detail, value: "koalaPad" }
    ],
    default: "joystick"
});

const gamePort = controllerType("Game port", "Game controllers", "KoalaPad",
    "The pointer over the picture is the pad's stylus, and the left and right mouse buttons its own");

// The Apple IIc has one connector for the mouse and a joystick.
const iicPort: MachineChoice = {
    option: "controllerType",
    label: "Mouse and joystick port",
    values: [
        { label: "Mouse", detail: "The pointer moves it once a click captures it", value: "mouse" },
        { label: "Joystick", detail: "Game controllers", value: "joystick" },
        gamePort.values[1]
    ],
    default: "mouse"
};

const iicRom: MachineChoice = {
    option: "romVersion",
    label: "ROM",
    values: [
        { label: "Newest there is", value: "auto" },
        { label: "Version 255", detail: "The first Apple IIc's, 16 KB", value: "255" },
        { label: "Version 0", detail: "For the UniDisk 3.5", value: "0" },
        { label: "Version 3", detail: "For the memory expansion card", value: "3" },
        { label: "Version 4", detail: "The revised one for the memory expansion card", value: "4" }
    ],
    default: "auto"
};

const uniDisks = (most: number): MachineChoice => ({
    option: "uniDisks",
    label: "UniDisk 3.5 drives",
    values: [
        { label: "None", value: 0 },
        ...Array.from({ length: most }, (_, i) => ({ label: `${i + 1}`, detail: "800K drives on the disk port", value: i + 1 }))
    ],
    default: 0
});

const iicMemoryCard: MachineChoice = {
    option: "memoryCard",
    label: "Memory expansion card",
    values: [
        { label: "None", value: 0 },
        ...[256, 512, 768].map(kilobytes => ({ label: `${kilobytes} KB`, detail: "A RAM disk in port 4", value: kilobytes })),
        { label: "1 MB", detail: "A RAM disk in port 4", value: 1024 }
    ],
    default: 0
};

const iicAccelerator: MachineChoice = {
    option: "accelerator",
    label: "Accelerator",
    values: [
        { label: "4 MHz", detail: "Slower for its ports and the speaker, as the ROM sets it", value: true },
        { label: "Off, 1 MHz", detail: "As with Escape held at the start, until the next reset", value: false }
    ],
    default: true
};

const iicSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [{ label: "Speaker", value: "speaker" }, { label: "Off", value: "off" }],
    default: "speaker"
};

const controlPort = (joysticks: string, port: string): MachineChoice => controllerType("Controllers", joysticks, "KoalaPad",
    `In ${port}: the pointer over the picture is the pad's stylus, and the left and right mouse buttons its own`);

// The 64's and the 128's, which Commodore's mouse plugs into too.
const mousePort = (joysticks: string): MachineChoice => {
    const choice = controlPort(joysticks, "port 1");
    return {
        ...choice,
        values: [
            ...choice.values,
            { label: "1351 mouse", detail: "Commodore's mouse, in port 1, for GEOS and other programs that know it", value: "mouse1351" },
            { label: "1351 mouse as a joystick", detail: "Its joystick mode, for programs that know no mouse", value: "mouse1351Joystick" }
        ]
    };
};

const touchPad = controllerType("Controllers", "A joystick in each port", "TRS-80 Touch Pad",
    "Koala's KoalaPad, as the right joystick: the pointer over the picture is its stylus, and the mouse buttons press the joystick's");

const sound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", value: "speaker" },
        { label: "Speaker and Mockingboard", detail: "Puts the Mockingboard in slot 4", value: "mockingboard" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

const ram: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [{ label: "48 KB", value: 48 }, { label: "32 KB", value: 32 }, { label: "16 KB", value: 16 }],
    default: 48
};

const slot0 = (initial: string): MachineChoice => ({
    option: "slot0",
    label: "Slot 0",
    values: [
        { label: "Language card", detail: "16 KB of RAM at $D000-$FFFF, which DOS 3.3 loads the other BASIC into", value: "languageCard" },
        { label: "Firmware card", detail: "The other BASIC in ROM", value: "firmwareCard" },
        { label: "Empty", value: "empty" }
    ],
    default: initial
});

const lowercase: MachineChoice = {
    option: "lowercase",
    label: "Lowercase",
    values: [{ label: "Without the lowercase modification", value: false }, { label: "With the lowercase modification", value: true }],
    default: false
};

// The Model I's and the Model III's ROM, Level I or Level II BASIC, which their rom launch option picks: Level I
// reads only 250 baud tapes and has no disks, and Level II only 500 baud ones. The Model I's Level II also has its
// revision, 1.3 unless the revision option says 1.2.
const model1Rom: MachineChoice = {
    option: "rom",
    label: "ROM",
    values: [
        { label: "Level II BASIC 1.3", detail: "500 baud tapes, and disks with the Expansion Interface", value: "level2" },
        { label: "Level II BASIC 1.2", detail: "The earlier Level II ROM", value: "level2-1.2", launch: { rom: "level2", revision: "1.2" } },
        { label: "Level I BASIC", detail: "4K of Tiny BASIC: 250 baud tapes and no disks", value: "level1" }
    ],
    default: "level2"
};

const model3Rom: MachineChoice = {
    option: "rom",
    label: "ROM",
    values: [
        { label: "Model III ROM", detail: "Level II BASIC: 500 and 1500 baud tapes, and disks", value: "level2" },
        { label: "Level I BASIC", detail: "The Model III's Level I: 250 baud tapes and no disks", value: "level1" }
    ],
    default: "level2"
};

// The Model I's RAM: 4 or 16 KB in the keyboard unit, and up to 48 KB with the Expansion Interface, which choosing
// more than 16 KB brings. Left out, it is 48 KB with the interface, else 16 KB, or 4 KB for Level I.
const model1Ram = (initial: number): MachineChoice => ({
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "48 KB", detail: "With the Expansion Interface", value: 48 },
        { label: "32 KB", detail: "With the Expansion Interface", value: 32 },
        { label: "16 KB", detail: "The most the keyboard unit holds", value: 16 },
        { label: "4 KB", detail: "As the first Level I machines came", value: 4 }
    ],
    default: initial
});

const model1Expansion = (initial: boolean): MachineChoice => ({
    option: "expansionInterface",
    label: "Expansion Interface",
    values: [
        { label: "With the Expansion Interface", detail: "Memory over 16 KB, the clock interrupt and disks", value: true },
        { label: "Without it", detail: "16 KB at most, and tapes only", value: false }
    ],
    default: initial
});

const model3Ram: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [{ label: "48 KB", value: 48 }, { label: "32 KB", value: 32 }, { label: "16 KB", value: 16 }],
    default: 48
};

const model4Ram: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [{ label: "128 KB", value: 128 }, { label: "64 KB", value: 64 }],
    default: 128
};

const model100Sound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The piezo buzzer, from port B or the 81C55's timer", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

const model100Ram: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "32 KB", value: 32 },
        { label: "24 KB", value: 24 },
        { label: "16 KB", value: 16 },
        { label: "8 KB", detail: "The smallest RAM size", value: 8 }
    ],
    default: 32
};

const model2Ram: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "64 KB", value: 64 },
        { label: "128 KB", value: 128 },
        { label: "256 KB", value: 256 },
        { label: "512 KB", value: 512 },
        { label: "32 KB", value: 32 }
    ],
    default: 64
};

/** The Altair's disk controller that takes North Star's disks. */
export const northStarController = "northStar";

/** The Sol-20's disk controller value that fits North Star's double-density MDS-A-D controller. */
export const northStarDoubleDensityController = "northStarDoubleDensity";

const model2Disks = ["imd", "dmk", "jv3", "dsk", "td0", "hfe", "a2r", "scp", "raw"];

const cocoSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "On", detail: "The DAC, cassette and single-bit sound through the TV", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

const cocoCpu: MachineChoice = {
    option: "cpu",
    label: "Processor",
    values: [
        { label: "6809", detail: "The Motorola MC6809E it was sold with", value: "6809" },
        { label: "6309", detail: "A Hitachi HD6309E in its place", value: "6309" }
    ],
    default: "6809"
};

const cocoDisk: MachineChoice = {
    option: "diskController",
    label: "Disk controller",
    values: [
        { label: "None", detail: "Tapes and ROM packs", value: false },
        { label: "Disk controller", detail: "Disk Extended Color BASIC and four drives", value: true }
    ],
    default: false
};

const coco3Memory: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "128 KB", value: 128 },
        { label: "512 KB", value: 512 }
    ],
    default: 128
};

const coco3Monitor: MachineChoice = {
    option: "monitor",
    label: "Monitor",
    values: [
        { label: "Composite", detail: "A TV or composite monitor", value: "composite" },
        { label: "RGB", detail: "The CM-8 RGB monitor", value: "rgb" }
    ],
    default: "composite"
};

const coco3Gime: MachineChoice = {
    option: "gime",
    label: "GIME",
    values: [
        { label: "1986", detail: "Early CoCo 3 GIME (timer period = value + 2)", value: "1986" },
        { label: "1987", detail: "Late CoCo 3 GIME (timer period = value + 1)", value: "1987" }
    ],
    default: "1986"
};

const cocoCloneMemory: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "64 KB", value: 64 },
        { label: "16 KB", value: 16 }
    ],
    default: 64
};

const dragonDisk = dragonDiskController("DragonDOS");
const tanoDisk = dragonDiskController("SuperDOS");

function dragonDiskController(dos: string): MachineChoice {
    return {
        option: "diskController",
        label: "Disk controller",
        values: [
            { label: "None", detail: "Tapes and cartridges", value: false },
            { label: "Disk controller", detail: `${dos} and four drives`, value: true }
        ],
        default: false
    };
}

const bbcSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "On", detail: "The SN76489 through the internal speaker", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

const petRam: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "8 KB", value: 8 },
        { label: "4 KB", value: 4 },
        { label: "16 KB", value: 16 },
        { label: "32 KB", value: 32 }
    ],
    default: 8
};

// The printers. The first one's detail also says where it is.
const printerModels = [
    { label: "Epson MX-80", detail: "", value: "mx80" },
    { label: "Epson FX-80", detail: "Also with proportional letters and finer pictures", value: "fx80" },
    { label: "Epson JX-80", detail: "An FX-80 with a color ribbon", value: "jx80" },
    { label: "Epson FX-850", detail: "Also with near letter quality, Roman and Sans Serif", value: "fx850" },
    { label: "Star Gemini-10X", detail: "Like the MX-80, with more pitches, and symbols and blocks", value: "gemini10x" },
    { label: "Okidata Microline 80", detail: "Seven pins, with block graphics", value: "ml80" },
    { label: "Okidata Microline 82A", detail: "Nine pins, with block graphics and form lengths", value: "ml82a" },
    { label: "Okidata Microline 83A", detail: "The 82A for wide paper, 136 characters to the line", value: "ml83a" },
    { label: "Centronics 779", detail: "The first TRS-80 Line Printer: capitals only, and no other modes", value: "centronics779" },
    { label: "Radio Shack DMP-100", detail: "The TRS-80s' and Color Computers' own, for their programs that print pictures", value: "dmp100" }
];

// The printers that a machine's port can have at the end of its cable.
const printerOn = (none: string, port: string): MachineChoice => ({
    option: "printer",
    label: "Printer",
    values: [
        { label: "None", detail: none, value: "none" },
        { ...printerModels[0], detail: `${port}; its pages go into a PDF, Word or text file` },
        ...printerModels.slice(1)
    ],
    default: "none"
});

const printerSettings: MachineChoice[] = [
    {
        option: "printerSpeed",
        label: "Printer speed",
        values: [
            { label: "Its own", detail: "The computer waits while it prints", value: "real" },
            { label: "Full", detail: "It takes characters as fast as they come", value: "full" }
        ],
        default: "real",
        needs: "printer"
    },
    {
        option: "printerLayout",
        label: "Printed documents",
        values: [
            { label: "Flowing", detail: "Lines that a program wrapped are paragraphs again in a Word document", value: "flowing" },
            { label: "As printed", detail: "Every line of a Word document stays where it was printed", value: "printed" }
        ],
        default: "flowing",
        needs: "printer"
    },
    {
        option: "printerFonts",
        label: "Fonts in documents",
        values: [
            { label: "What is used", detail: "A Word document has only what its text uses of the printer's fonts, and is small", value: "used" },
            { label: "Complete", detail: "It has every style and mode, to edit it with where the fonts aren't installed", value: "complete" }
        ],
        default: "used",
        needs: "printer"
    },
    {
        option: "printerPaper",
        label: "Pages start",
        values: [
            { label: "Below the perforation", detail: "With a margin above the first line, as the printer's paper is usually loaded", value: "margin" },
            { label: "At the perforation", detail: "For programs that leave the margin themselves, such as The Print Shop", value: "perforation" }
        ],
        default: "margin",
        needs: "printer"
    },
    {
        option: "printerDensity",
        label: "Print density",
        values: [
            { label: "10 to the inch", detail: "80 characters on a line", value: 10 },
            { label: "12 to the inch", detail: "96 characters on a line", value: 12 },
            { label: "15 to the inch", detail: "120 characters on a line", value: 15 },
            { label: "16.5 to the inch", detail: "132 characters on a line, all that the printer holds", value: 16.5 }
        ],
        default: 10,
        needs: "printer",
        onlyPrinter: "centronics779"
    }
];

// Only an Altair has this one, whose software doesn't agree on it.
const printerLineFeeds: MachineChoice = {
    option: "printerLineFeeds",
    label: "Line feeds",
    values: [
        { label: "From the printer", detail: "The printer feeds the paper after each return, as Altair BASIC needs", value: "printer" },
        { label: "From the computer", detail: "As CP/M needs, which sends a line feed after each return", value: "computer" }
    ],
    default: "printer",
    needs: "printer"
};

const printing = [printerOn("What is printed goes to a file as it is", "On the parallel port"), ...printerSettings];
const serialPrinting = [printerOn("Nothing on the serial port but its file or terminal", "On the serial port, through a serial interface"), ...printerSettings];

// Apple's printers, for the serial ports of its computers.
const imageWriters: MachineChoice["values"] = [
    { label: "ImageWriter", detail: "Apple's own; its pages go into a PDF, Word or text file", value: "imagewriter" },
    { label: "ImageWriter II", detail: "Also with near letter quality, MouseText and a four-color ribbon", value: "imagewriter2" }
];

const iigsPrinting: MachineChoice[] = [
    { ...serialPrinting[0], values: [...serialPrinting[0].values, ...imageWriters] },
    ...printerSettings
];

const macPrinting: MachineChoice[] = [
    {
        option: "printer",
        label: "Printer",
        values: [{ label: "None", detail: "Nothing on the printer port but its file or terminal", value: "none" }, ...imageWriters],
        default: "none"
    },
    ...printerSettings.filter(setting => setting.onlyPrinter === undefined)
];

const cardPrinting = [printerOn("Nothing on the card's serial ports but their files", "On the RS232 card's first port, through a serial interface, with the card"), ...printerSettings];
const lifPrinting = [printerOn("No printer on the LIF", "On the LIF's cable"), ...printerSettings];
const c700Printing = [
    printerOn("No 88-C700 printer interface", "On the 88-C700's cable, with the board; Altair BASIC's printer C"),
    ...printerSettings,
    printerLineFeeds
];
const serialBusPrinting: MachineChoice[] = [
    {
        option: "printer",
        label: "Printer",
        values: [
            { label: "None", detail: "Nothing on the serial bus as device 4", value: "none" },
            { label: "MPS-801", detail: "On the serial bus as device 4; its pages go into a PDF, Word or text file", value: "mps801" },
            { label: "MPS-802", detail: "Also with formatted columns and a character of a program's own, but no pictures", value: "mps802" },
            { label: "MPS-803", detail: "As the MPS-801, printing both ways", value: "mps803" }
        ],
        default: "none"
    },
    ...printerSettings.filter(setting => setting.onlyPrinter === undefined)
];

/** A ZX Printer, on the expansion port of a ZX81 or a ZX Spectrum before the +2A. */
const zxPrinting: MachineChoice[] = [
    {
        option: "printer",
        label: "Printer",
        values: [
            { label: "None", detail: "Nothing on the expansion port", value: "none" },
            { label: "ZX Printer", detail: "Sinclair's own, for LPRINT, LLIST and COPY in the ZX81's BASIC or 48 BASIC; its paper goes into a PDF", value: "zxprinter" }
        ],
        default: "none"
    },
    ...printerSettings.filter(setting => setting.option === "printerSpeed")
];

/** A ZX Spectrum before the +2A also takes the others, on the ZX Interface 1. */
const spectrumPrinter = printerOn("Nothing on the expansion port or the ZX Interface 1", "On the ZX Interface 1's serial port, with the interface");
const spectrumPrinting: MachineChoice[] = [
    { ...spectrumPrinter, values: [spectrumPrinter.values[0], zxPrinting[0].values[1], ...spectrumPrinter.values.slice(1)] },
    ...printerSettings
];

const kayproSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "On", detail: "The keyboard's bell and key clicks", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

const lisaSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The keyboard VIA's CB2 tone, at its PB1-PB3 volume", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

// The Apple IIgs's RAM: its logic board's, 256 KB with ROM 01 and 1,152 KB with ROM 03, and a memory expansion card's.
const iigsRam = (board: number): MachineChoice => ({
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: board === 256 ? "4.25 MB" : "5.125 MB", detail: "With a 4 MB memory expansion card", value: board + 4096 },
        { label: board === 256 ? "1.25 MB" : "2.125 MB", detail: "With a 1 MB memory expansion card", value: board + 1024 },
        { label: board === 256 ? "256 KB" : "1.125 MB", detail: "The logic board's alone", value: board }
    ],
    default: board + 4096
});

const iigsSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The speaker's clicks and the Ensoniq 5503's 32 oscillators", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

// A blank ProFile of a size, each the most some Lisa software uses, which Save As keeps.
const lisaProFile: MachineChoice = {
    option: "profileSize",
    label: "Hard disk",
    values: [
        { label: "None", value: "none" },
        { label: "5 MB ProFile", detail: "Blank (9,728 blocks; max for Lisa OS 1.0)", value: "5MB" },
        { label: "10 MB ProFile", detail: "Blank (19,456 blocks, Lisa 2/10; max for Office System)", value: "10MB" },
        { label: "16 MB", detail: "Blank (max for MacWorks XL)", value: "16MB" },
        { label: "32 MB", detail: "Blank (max for MacWorks Plus 1.0.18)", value: "32MB" }
    ],
    default: "none"
};

const macDrive: MachineChoice = {
    option: "externalDrive",
    label: "External drive",
    values: [
        { label: "None", value: false },
        { label: "400K", detail: "The Macintosh External Disk Drive", value: true }
    ],
    default: false
};

const macPlusDrive: MachineChoice = {
    option: "externalDrive",
    label: "External drive",
    values: [
        { label: "None", value: false },
        { label: "800K", detail: "The Macintosh 800K External Drive", value: true }
    ],
    default: false
};

const macSEDrive: MachineChoice = {
    option: "upperDrive",
    label: "Second internal drive",
    values: [
        { label: "None", value: false },
        { label: "800K", detail: "Above the first, where a hard disk could be fitted", value: true }
    ],
    default: false
};

const macFdhdDrive: MachineChoice = {
    option: "externalDrive",
    label: "External drive",
    values: [
        { label: "None", value: false },
        { label: "1.4 MB", detail: "The Apple FDHD External Drive", value: true }
    ],
    default: false
};

const macFdhdUpperDrive: MachineChoice = {
    option: "upperDrive",
    label: "Second internal drive",
    values: [
        { label: "None", value: false },
        { label: "1.4 MB", detail: "Above the first, where a hard disk could be fitted", value: true }
    ],
    default: false
};

const macLocalTalk: MachineChoice = {
    option: "localTalk",
    label: "LocalTalk",
    values: [
        { label: "None", detail: "Leaves the printer port to a printer, a file or a terminal", value: "none" },
        { label: "This computer", detail: "Reaches the other Macintoshes running on this computer", value: "computer" },
        { label: "Local network", detail: "Reaches the network's Macintoshes set to this, and others over LToUDP", value: "network" }
    ],
    default: "none"
};

const altoDrives: MachineChoice = {
    option: "diabloModel",
    label: "Disk drives",
    values: [
        { label: "As the packs", detail: "A Model 44 for a Model 44 pack, otherwise two Model 31s", value: "auto" },
        { label: "Two Model 31", detail: "A removable pack each, 2.5 MB", value: "31" },
        { label: "One Model 44", detail: "A removable and a fixed pack, 5 MB each", value: "44" }
    ],
    default: "auto"
};

const altoTridents: MachineChoice = {
    option: "tridentDrives",
    label: "Trident disks",
    values: [
        { label: "None", detail: "No Trident controller", value: 0 },
        { label: "One drive", detail: "For a T-80 or T-300 pack, 76 or 289 MB", value: 1 },
        { label: "Two drives", detail: "Each for a T-80 or T-300 pack", value: 2 }
    ],
    default: 0
};

const altoControlStore: MachineChoice = {
    option: "controlStore",
    label: "Microcode",
    values: [
        { label: "2K ROM", detail: "ROM0, ROM1 with the Mesa emulator, and 1K of RAM", value: "2kRom" },
        { label: "1K ROM", detail: "ROM0 and 1K of RAM, which a few programs, such as Othello, need", value: "1kRom" },
        { label: "3K RAM", detail: "ROM0 and 3K of RAM", value: "3kRam" }
    ],
    default: "2kRom"
};

const altoPrinter: MachineChoice = {
    option: "doverPrinter",
    label: "Printer",
    values: [
        { label: "None", detail: "No Orbit and no printer", value: false },
        { label: "Dover", detail: "The Orbit and a Dover laser printer, whose pages go into a PDF file", value: true }
    ],
    default: false
};

const altoMusic: MachineChoice = {
    option: "musicHardware",
    label: "Music hardware",
    values: [
        { label: "None", detail: "No sound", value: false },
        { label: "Converter and organ keyboard", detail: "For the Smalltalk-72 music system, which wants the Ethernet too", value: true }
    ],
    default: false
};

const altoBoot: MachineChoice = {
    option: "bootKeys",
    label: "Boot from",
    values: [
        { label: "The disk pack", detail: "Drive 0's", value: "" },
        { label: "The network", detail: "A boot server's first file, as with BS held; wants the Ethernet", value: "BS" },
        { label: "The network's Executive", detail: "The Executive that starts a boot server's programs, as with BS and ' held; wants the Ethernet", value: "BS '" }
    ],
    default: ""
};

const altoEthernet: MachineChoice = {
    option: "ethernet",
    label: "Ethernet",
    values: [
        { label: "None", detail: "No Ethernet board", value: "none" },
        { label: "This computer", detail: "Reaches the other Altos running on this computer", value: "computer" },
        { label: "Local network", detail: "Reaches the network's Altos set to this, and ContrAlto's", value: "network" }
    ],
    default: "none"
};

const macPlusRam: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "1 MB", value: 1024 },
        { label: "2 MB", value: 2048 },
        { label: "2.5 MB", value: 2560 },
        { label: "4 MB", value: 4096 }
    ],
    default: 1024
};

const macSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The sound buffer's 370 samples a frame", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

// The Atari ST's TOS, memory, monitor, which the machine can't change as it runs, and sound.
const stTos: MachineChoice = {
    option: "tos",
    label: "TOS",
    values: [
        { label: "1.04", detail: "April 1989", value: "1.04" },
        { label: "1.02", detail: "April 1987", value: "1.02" },
        { label: "1.00", detail: "November 1985", value: "1.00" },
        { label: "On a disk", detail: "The first 520STs' boot ROM, which starts a disk", value: "boot" }
    ],
    default: "1.04"
};

const stRam: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "1 MB", detail: "The 1040ST", value: 1024 },
        { label: "512 KB", detail: "The 520ST", value: 512 },
        { label: "2 MB", value: 2048 },
        { label: "4 MB", value: 4096 }
    ],
    default: 1024
};

// The Mega ST came with TOS 1.02.
const megaStTos: MachineChoice = {
    option: "tos",
    label: "TOS",
    values: [
        { label: "1.04", detail: "April 1989", value: "1.04" },
        { label: "1.02", detail: "April 1987", value: "1.02" }
    ],
    default: "1.04"
};

const megaStRam: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "2 MB", detail: "The Mega ST 2", value: 2048 },
        { label: "4 MB", detail: "The Mega ST 4", value: 4096 }
    ],
    default: 2048
};

const steTos: MachineChoice = {
    option: "tos",
    label: "TOS",
    values: [
        { label: "1.62", detail: "January 1990", value: "1.62" },
        { label: "1.06", detail: "July 1989", value: "1.06" }
    ],
    default: "1.62"
};

const steRam: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "1 MB", detail: "The 1040STE", value: 1024 },
        { label: "512 KB", detail: "The 520STE", value: 512 },
        { label: "2 MB", value: 2048 },
        { label: "4 MB", value: 4096 }
    ],
    default: 1024
};

const stacyTos: MachineChoice = {
    option: "tos",
    label: "TOS",
    values: [{ label: "1.04", detail: "April 1989", value: "1.04" }],
    default: "1.04"
};

const stacyRam: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "1 MB", value: 1024 },
        { label: "2 MB", value: 2048 },
        { label: "4 MB", value: 4096 }
    ],
    default: 1024
};

const stacyMonitor: MachineChoice = {
    option: "monitor",
    label: "Monitor",
    values: [
        { label: "Its own panel", detail: "640 by 400", value: "monochrome" },
        { label: "Color, on its port", detail: "320 by 200 and 640 by 200", value: "color" }
    ],
    default: "monochrome"
};

const megaSteTos: MachineChoice = {
    option: "tos",
    label: "TOS",
    values: [
        { label: "2.06", detail: "November 1991", value: "2.06" },
        { label: "2.05", detail: "December 1990", value: "2.05" }
    ],
    default: "2.06"
};

const megaSteRam: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "2 MB", value: 2048 },
        { label: "1 MB", value: 1024 },
        { label: "4 MB", value: 4096 }
    ],
    default: 2048
};

const steSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "On", detail: "The YM2149 and the sampled sound, in stereo", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

const stMonitor: MachineChoice = {
    option: "monitor",
    label: "Monitor",
    values: [
        { label: "Color", detail: "The SC1224: 320x200 in 16 colors and 640x200 in 4", value: "color" },
        { label: "Monochrome", detail: "The SM124: 640x400 in black and white", value: "monochrome" }
    ],
    default: "color"
};

const stSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "On", detail: "The YM2149 through the monitor's speaker", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

const petSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "User port CB2 audio", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

// The 4000 series came with 32K, or 16K as the 4016.
const pet4032Ram: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "32 KB", detail: "PET 4032", value: 32 },
        { label: "16 KB", detail: "PET 4016", value: 16 },
        { label: "8 KB", value: 8 }
    ],
    default: 32
};

const petSnow: MachineChoice = {
    option: "snow",
    label: "Snow",
    values: [
        { label: "Snow", detail: "Video RAM contention artifacts (2001 hardware)", value: true },
        { label: "No snow", value: false }
    ],
    default: true
};

// The 2001 with BASIC 2 launches without snow unless snow is asked for, so its choice starts off.
const petSnowOff: MachineChoice = { ...petSnow, default: false };

// The VIC-20's choices: the video standard, which picks the VIC and the kernal, the RAM in the expansion port, which
// moves BASIC and the screen, and its sound.
const vic20Video: MachineChoice = {
    option: "video",
    label: "Video",
    values: [
        { label: "NTSC", detail: "The 6560: 60 Hz, a 1.02 MHz 6502 and kernal 901486-06", value: "ntsc" },
        { label: "PAL", detail: "The 6561: 50 Hz, a 1.11 MHz 6502 and kernal 901486-07", value: "pal" }
    ],
    default: "ntsc"
};

const vic20Ram: MachineChoice = {
    option: "ramExpansion",
    label: "Memory",
    values: [
        { label: "Unexpanded", detail: "5 KB, 3583 bytes free for BASIC", value: "none" },
        { label: "3K expansion", detail: "At $0400, as the VIC-1210 adds; BASIC starts at $0401", value: "3k" },
        { label: "8K expansion", detail: "Block 1, as the VIC-1110 adds; BASIC starts at $1201 and the screen moves to $1000", value: "8k" },
        { label: "16K expansion", detail: "Blocks 1 and 2, as the VIC-1111 adds", value: "16k" },
        { label: "24K expansion", detail: "Blocks 1 to 3, the most BASIC can use", value: "24k" },
        { label: "32K expansion", detail: "The 3K and blocks 1 to 3", value: "32k" }
    ],
    default: "none"
};

const vic20Sound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The VIC's three tones and noise, as the TV plays them", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};
// The 64's choices: the video standard, which picks the VIC-II and the clock, the SID, and its sound.
const c64Video: MachineChoice = {
    option: "video",
    label: "Video",
    values: [
        { label: "NTSC", detail: "The 6567R8: 60 Hz and a 1.02 MHz 6510", value: "ntsc" },
        { label: "PAL", detail: "The 6569: 50 Hz and a 0.99 MHz 6510", value: "pal" }
    ],
    default: "ntsc"
};

/** What a VIC-20, 64 or 128 has on its user port. */
const userPort: MachineChoice[] = [
    {
        option: "userPort",
        label: "User port",
        values: [
            { label: "None", detail: "Nothing on the user port", value: "none" },
            { label: "RS-232", detail: "An RS-232 interface, device 2; what programs send goes to a file or a terminal", value: "rs232" }
        ],
        default: "none"
    },
    {
        option: "serialBaud",
        label: "RS-232 speed",
        values: [
            { label: "300 baud", detail: "As OPEN 2,2,0,CHR$(6) has it", value: 300 },
            { label: "600 baud", detail: "As OPEN 2,2,0,CHR$(7) has it", value: 600 },
            { label: "1200 baud", detail: "As OPEN 2,2,0,CHR$(8) has it", value: 1200 },
            { label: "2400 baud", detail: "As OPEN 2,2,0,CHR$(10) has it", value: 2400 }
        ],
        default: 1200,
        needs: "rs232"
    }
];

const c64Sid: MachineChoice = {
    option: "sid",
    label: "SID",
    values: [
        { label: "6581", detail: "The 64's first SID, with its filter and the volume register's samples", value: "6581" },
        { label: "8580", detail: "The 64C's SID", value: "8580" }
    ],
    default: "6581"
};

// The 64's and the 128's RAM expansion units, in the expansion port.
const ramExpansionUnit: MachineChoice = {
    option: "ramExpansion",
    label: "RAM expansion",
    values: [
        { label: "None", detail: "No memory expansion in the expansion port", value: "none" },
        { label: "1700, 128 KB", detail: "Commodore's smaller unit for the 128", value: "1700" },
        { label: "1764, 256 KB", detail: "Commodore's unit for the 64", value: "1764" },
        { label: "1750, 512 KB", detail: "Commodore's larger unit for the 128", value: "1750" }
    ],
    default: "none"
};

const c64Sound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The SID's three voices, as the TV plays them", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

// The 128's choices: its video standard, its ROMs' year, the screen the editor starts on (the 40/80 DISPLAY key), the drives' model and its
// sound.
const c128Video: MachineChoice = {
    option: "video",
    label: "Video",
    values: [
        { label: "NTSC", detail: "The VIC-IIe 8564: 60 Hz and an 8502 at 1.02 or 2.04 MHz", value: "ntsc" },
        { label: "PAL", detail: "The VIC-IIe 8566: 50 Hz and an 8502 at 0.99 or 1.97 MHz", value: "pal" }
    ],
    default: "ntsc"
};

const c128RomYear: MachineChoice = {
    option: "romYear",
    label: "ROMs",
    values: [
        { label: "1986", detail: "BASIC 318018-04 and 318019-04, kernal 318020-05", value: 1986 },
        { label: "1985", detail: "BASIC 318018-02 and 318019-02, kernal 318020-03", value: 1985 }
    ],
    default: 1986
};

const c128Display: MachineChoice = {
    option: "display",
    label: "Display",
    values: [
        { label: "40 columns", detail: "The VIC-IIe's screen", value: "40" },
        { label: "80 columns", detail: "The editor starts on the VDC's screen, as with 40/80 DISPLAY down; that screen is shown first", value: "80" }
    ],
    default: "40"
};

const c128DiskModel: MachineChoice = {
    option: "diskModel",
    label: "Disk drives",
    values: [
        { label: "1571", detail: "Double-sided, with the fast serial bus", value: "1571" },
        { label: "1541", detail: "The 64's drive", value: "1541" }
    ],
    default: "1571"
};

const c128Sound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The SID's three voices", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

// The ColecoVision's choices: the video standard, which picks the video chip and OS7, the expansion port's Super Game
// Module, and its sound.
const colecoVideo: MachineChoice = {
    option: "video",
    label: "Video",
    values: [
        { label: "NTSC", detail: "The TMS9928A at 60 Hz, with OS7 from MAME's coleco set or the SDK's source", value: "ntsc" },
        { label: "PAL", detail: "The TMS9929A at 50 Hz, with OS7 from MAME's colecop set or the SDK's source", value: "pal" }
    ],
    default: "ntsc"
};

const colecoExpansion: MachineChoice = {
    option: "superGameModule",
    label: "Expansion",
    values: [
        { label: "None", value: false },
        { label: "Super Game Module", detail: "32K more RAM and an AY-3-8910, for the games written for it", value: true }
    ],
    default: false
};

// The Adam's choices: the memory expander in the right expansion slot, and its sound.
const adamExpander: MachineChoice = {
    option: "memoryExpander",
    label: "Memory expander",
    values: [
        { label: "64K memory expander", detail: "128 KB in all, as MAME's Adam has", value: true },
        { label: "None", detail: "The Adam's own 64 KB", value: false }
    ],
    default: true
};

const adamSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The SN76489A's three tones and noise, as the TV plays them", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

const colecoSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The SN76489A's three tones and noise, as the TV plays them", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

const msxDisk: MachineChoice = {
    option: "diskController",
    label: "Disk drives",
    values: [
        { label: "None", detail: "Tapes and cartridges", value: false },
        { label: "Two 3.5-inch drives", detail: "A disk interface with Disk BASIC, which starts MSX-DOS", value: true }
    ],
    default: false
};

const cx5mVideo: MachineChoice = {
    option: "video",
    label: "Video",
    values: [
        { label: "PAL", detail: "The CX5M, a TMS9929A at 50 Hz", value: "pal" },
        { label: "NTSC", detail: "The CX5MU, a TMS9918A at 60 Hz", value: "ntsc" }
    ],
    default: "pal"
};

const cx5mFmUnit: MachineChoice = {
    option: "fmUnit",
    label: "FM unit",
    values: [
        { label: "Fitted", detail: "The FM synthesizer, which CALL MUSIC starts, with a music keyboard and MIDI", value: true },
        { label: "None", detail: "As the YIS503F was sold", value: false }
    ],
    default: true
};

const cx5mSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The YM2149's three tones and noise, the YM2151's FM music and the key click", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

const msxSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The AY-3-8910's three tones and noise, and the key click", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

// The Panasonics' front switch and sound.
const msxProgramSwitch: MachineChoice = {
    option: "programSwitch",
    label: "Program switch",
    values: [
        { label: "Off", detail: "Starts MSX BASIC, or the disk or cartridge in it", value: false },
        { label: "On", detail: "Starts Panasonic's own programs, a menu with a word processor, in Japanese", value: true }
    ],
    default: false
};

const msxPlusSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The AY-3-8910's three tones and noise, the YM2413's FM music and the key click", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

const msxTurboSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The AY-3-8910's three tones and noise, the YM2413's FM music, PCM and the key click", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

// The Spectrum's joystick interface and sound.
const spectrumJoystick: MachineChoice = {
    option: "joystickInterface",
    label: "Joystick",
    values: [
        { label: "Kempston", detail: "One joystick, which most games take", value: "kempston" },
        { label: "Sinclair", detail: "Two, on the ZX Interface 2, as the keys 6 to 0 and 1 to 5", value: "sinclair" },
        { label: "Cursor", detail: "One, as the cursor keys and 0", value: "cursor" },
        { label: "None", value: "none" }
    ],
    default: "kempston"
};

const interface1: MachineChoice = {
    option: "interface1",
    label: "ZX Interface 1",
    values: [
        { label: "None", detail: "Tapes only", value: false },
        { label: "ZX Interface 1", detail: "Two Microdrives, whose cartridges BASIC saves on and loads from, and a serial port", value: true }
    ],
    default: false
};

// The ZX80's and ZX81's RAM: the 16K RAM pack, or what is inside.
const zx81Ram: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "16 KB", detail: "With the RAM pack, which most programs need", value: 16 },
        { label: "1 KB", detail: "What is inside", value: 1 }
    ],
    default: 16
};

const ts1000Ram: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "16 KB", detail: "With the RAM pack, which most programs need", value: 16 },
        { label: "2 KB", detail: "What is inside", value: 2 }
    ],
    default: 16
};

// The Jupiter Ace's RAM: what is inside, 1K of it for programs, or a RAM pack too.
const aceRam: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "19 KB", detail: "With a 16 KB RAM pack, which most programs need", value: 19 },
        { label: "3 KB", detail: "What is inside, 1 KB of it for programs", value: 3 },
        { label: "35 KB", detail: "With a 32 KB RAM pack", value: 35 },
        { label: "51 KB", detail: "With a 48 KB RAM pack", value: 51 }
    ],
    default: 19
};

const aceSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The loudspeaker", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

// The +2's joystick ports are Sinclair's interface, built in.
const plus2Joystick: MachineChoice = {
    option: "joystickInterface",
    label: "Joystick",
    values: [
        { label: "Built in", detail: "Two, as the keys 6 to 0 and 1 to 5", value: "sinclair" },
        { label: "Kempston", detail: "One, on an interface that most games take", value: "kempston" },
        { label: "Cursor", detail: "One, as the cursor keys and 0", value: "cursor" },
        { label: "None", value: "none" }
    ],
    default: "sinclair"
};

const spectrumSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The loudspeaker, as the ULA drives it", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

const spectrum128Sound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The loudspeaker and the AY-3-8912's three tones and noise", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

// The CPC 464's disk drives, and every CPC's sound.
const cpcDisks: MachineChoice = {
    option: "diskInterface",
    label: "Disk drives",
    values: [
        { label: "None", detail: "Tapes, in the computer's own recorder", value: false },
        { label: "Two 3-inch drives", detail: "The DDI-1 disk interface, with AMSDOS and CP/M 2.2", value: true }
    ],
    default: false
};

const cpcSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The AY-3-8912's three tones and noise, in stereo", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

// The IBM PC's memory, display adapter, diskette drives and sound.
const pcRam: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "640 KB", detail: "The most it takes", value: 640 },
        { label: "256 KB", detail: "The most that later system boards hold", value: 256 },
        { label: "64 KB", detail: "Enough for Cassette BASIC and the first PC DOS", value: 64 },
        { label: "128 KB", value: 128 },
        { label: "512 KB", value: 512 }
    ],
    default: 640
};

const pcAdapter: MachineChoice = {
    option: "displayAdapter",
    label: "Display adapter",
    values: [
        { label: "CGA", detail: "Color/Graphics Monitor Adapter: 4 colors at 320x200, and composite output", value: "cga" },
        { label: "EGA", detail: "Enhanced Graphics Adapter: 16 colors at 640x350", value: "ega" },
        { label: "VGA", detail: "PS/2 Display Adapter: 256 colors at 320x200 and 16 at 640x480", value: "vga" },
        { label: "MDA", detail: "Monochrome Display and Printer Adapter: sharp green text", value: "mda" }
    ],
    default: "cga"
};

const pcCgaVersion: MachineChoice = {
    option: "cgaVersion",
    label: "CGA's version",
    values: [
        { label: "Old", detail: "Its six composite hues are equally bright", value: "old" },
        { label: "New", detail: "A composite monitor shows each color with a brightness of its own", value: "new" }
    ],
    default: "old",
    onlyAdapter: "cga"
};

const pcEgaMonitor: MachineChoice = {
    option: "monitor",
    label: "EGA's monitor",
    values: [
        { label: "Enhanced color", detail: "IBM's 5154, with 350 lines and 64 colors", value: "enhanced" },
        { label: "Color", detail: "IBM's 5153, with 200 lines and 16 colors", value: "color" },
        { label: "Monochrome", detail: "IBM's 5151, green", value: "monochrome" }
    ],
    default: "enhanced",
    onlyAdapter: "ega"
};

const pcEgaMemory: MachineChoice = {
    option: "egaKilobytes",
    label: "EGA's memory",
    values: [
        { label: "256 KB", value: 256 },
        { label: "128 KB", value: 128 },
        { label: "64 KB", detail: "As it shipped: 4 colors at 640x350", value: 64 }
    ],
    default: 256,
    onlyAdapter: "ega"
};

const pcVgaMonitor: MachineChoice = {
    option: "vgaMonitor",
    label: "VGA's monitor",
    values: [
        { label: "Color", detail: "IBM's 8513", value: "color" },
        { label: "Monochrome", detail: "IBM's 8503, with 64 grays", value: "monochrome" }
    ],
    default: "color",
    onlyAdapter: "vga"
};

const tandyAdapter: MachineChoice = {
    option: "displayAdapter",
    label: "Display adapter",
    values: [
        { label: "Tandy's own", detail: "The CGA's modes, and 16 colors at 320x200", value: "tandy" },
        { label: "VGA", detail: "PS/2 Display Adapter in a slot: 256 colors at 320x200 and 16 at 640x480", value: "vga" }
    ],
    default: "tandy"
};

// The PC XT's own: the BIOS, the memory from 128 KB, always a diskette drive, as its switches have no place for none, and IBM's
// adapter for hard disks.
const xtBios: MachineChoice = {
    option: "biosYear",
    label: "BIOS",
    values: [
        { label: "1982", detail: "IBM's of November 8, 1982, with the keyboard of 83 keys", value: 1982 },
        { label: "1986", detail: "IBM's of May 9, 1986, with the keyboard of 101 keys and 720K diskettes", value: 1986 }
    ],
    default: 1982
};

const xtRam: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "640 KB", detail: "The most it takes", value: 640 },
        { label: "256 KB", detail: "The most that the system board holds", value: 256 },
        { label: "128 KB", detail: "As it shipped", value: 128 },
        { label: "512 KB", value: 512 }
    ],
    default: 640
};

const xtDrives: MachineChoice = {
    option: "floppyDrives",
    label: "Diskette drives",
    values: [
        { label: "Two", detail: "360K each", value: "auto" },
        { label: "One", detail: "360K, as it shipped", value: "360" },
        { label: "5.25-inch and 3.5-inch", detail: "A is a 360K drive and B a 720K one, which the BIOS of 1986 knows", value: "360,720" },
        { label: "Four", detail: "360K each, two of them outside the machine", value: "360,360,360,360" }
    ],
    default: "auto"
};

const xtHardDisk: MachineChoice = {
    option: "hardDiskCard",
    label: "Hard disk card",
    values: [
        { label: "None", value: false },
        { label: "IBM Fixed Disk Adapter", detail: "Two hard disks of 5 to 26 MB, or with the BIOS of 1986 10 and 20 MB. Without a first one it starts with error 1701, and F1 goes on", value: true }
    ],
    default: false
};

const pcDrives: MachineChoice = {
    option: "floppyDrives",
    label: "Diskette drives",
    values: [
        { label: "Two", detail: "360K each", value: "auto" },
        { label: "One", detail: "360K", value: "360" },
        { label: "None", detail: "It starts Cassette BASIC", value: "none" },
        { label: "Four", detail: "360K each, two of them outside the machine", value: "360,360,360,360" }
    ],
    default: "auto"
};

const pcSerialPort: MachineChoice = {
    option: "serialPort",
    label: "Serial port",
    values: [
        { label: "Ready device", detail: "What the machine sends goes to a file, and it takes what the host sends", value: "file" },
        { label: "Mouse", detail: "A mouse of two buttons like Microsoft's, which DOS needs a driver for", value: "mouse" }
    ],
    default: "file"
};

const pcSoundCard: MachineChoice = {
    option: "soundCard",
    label: "Sound card",
    values: [
        { label: "None", value: "none" },
        { label: "Ad Lib", detail: "The Music Synthesizer Card of 1987: nine voices of FM sound, or six and five drums", value: "adlib" }
    ],
    default: "none"
};

const pcMidiCard: MachineChoice = {
    option: "midiCard",
    label: "MIDI card",
    values: [
        { label: "None", value: "none" },
        { label: "Roland MPU-401", detail: "Roland's MIDI interface, for a sound module such as the MT-32", value: "mpu401" },
        { label: "Roland LAPC-I", detail: "The MPU-401 and a CM-32L sound module on one card. It needs Roland's ROMs", value: "lapci" }
    ],
    default: "none"
};

const pcMidiOut: MachineChoice = {
    option: "midiOut",
    label: "MIDI out",
    values: [
        { label: "File only", detail: "What the MIDI card sends goes to the file that its device names", value: "none" },
        { label: "Roland MT-32", detail: "A sound module of 1987. It needs Roland's ROMs", value: "mt32" },
        { label: "Roland CM-32L", detail: "The MT-32's successor of 1989, with more sounds. It needs Roland's ROMs", value: "cm32l" },
        { label: "MIDI device", detail: "Plays on a MIDI device of this computer: one named MT-32, or the first. Windows only", value: "auto" }
    ],
    default: "none"
};

const pcSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The speaker, from the timer or a program", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

// The PC AT's clock, with its BIOS, memory and diskette drives.
const atClock: MachineChoice = {
    option: "processorMegahertz",
    label: "Processor",
    values: [
        { label: "6 MHz", detail: "The AT of 1984", value: 6 },
        { label: "8 MHz", detail: "The AT of 1986, with the BIOS of November 15, 1985", value: 8 }
    ],
    default: 6
};

// The 286 clone's.
const cloneClock: MachineChoice = {
    option: "processorMegahertz",
    label: "Processor",
    values: [
        { label: "12 MHz", detail: "As many clones of about 1988 ran", value: 12 },
        { label: "16 MHz", detail: "Twice the last AT's", value: 16 },
        { label: "20 MHz", detail: "What the fastest of the chipset's boards ran at", value: 20 },
        { label: "25 MHz", detail: "The fastest 80286 that was made", value: 25 }
    ],
    default: 16
};

const cloneBios: MachineChoice = {
    option: "bios",
    label: "BIOS",
    values: [
        { label: "Retrocore's", detail: "Our own, which starts in a second or two", value: "retrocore" },
        { label: "IBM's", detail: "The AT's of November 15, 1985, with its tests, changed to take any speed", value: "ibm" }
    ],
    default: "retrocore"
};

const atRam: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "640 KB", detail: "The most below the first megabyte", value: 640 },
        { label: "512 KB", detail: "What the system board holds", value: 512 },
        { label: "256 KB", detail: "As the first model shipped", value: 256 }
    ],
    default: 640
};

const atExtended: MachineChoice = {
    option: "extendedKilobytes",
    label: "Extended memory",
    values: [
        { label: "None", value: 0 },
        { label: "512 KB", detail: "Above the first megabyte, for protected mode and VDISK", value: 512 },
        { label: "1 MB", value: 1024 },
        { label: "2 MB", value: 2048 },
        { label: "4 MB", value: 4096 },
        { label: "14.5 MB", detail: "The most that it takes", value: 14848 }
    ],
    default: 0
};

const atDrives: MachineChoice = {
    option: "floppyDrives",
    label: "Diskette drives",
    values: [
        { label: "1.2 MB and 360K", detail: "A High Capacity Diskette Drive, and a PC's", value: "auto" },
        { label: "One 1.2 MB", value: "1200" },
        { label: "Two 1.2 MB", value: "1200,1200" },
        { label: "One 360K", value: "360" },
        { label: "Two 360K", value: "360,360" }
    ],
    default: "auto"
};

const cloneDrives: MachineChoice = {
    option: "floppyDrives",
    label: "Diskette drives",
    values: [
        { label: "1.2 MB and 360K", detail: "A High Capacity Diskette Drive, and a PC's; or a 3.5-inch 1.44 MB one for a disk that needs it", value: "auto" },
        { label: "1.2 MB and 1.44 MB", detail: "A is 5.25-inch and B 3.5-inch, which needs Retrocore's BIOS", value: "1200,1440" },
        { label: "1.44 MB and 1.2 MB", detail: "A is 3.5-inch and B 5.25-inch", value: "1440,1200" },
        { label: "One 1.44 MB", detail: "3.5-inch, for 720K disks too", value: "1440" },
        { label: "Two 1.44 MB", value: "1440,1440" },
        { label: "One 720K", detail: "3.5-inch", value: "720" },
        { label: "Two 720K", value: "720,720" },
        { label: "One 1.2 MB", value: "1200" },
        { label: "Two 1.2 MB", value: "1200,1200" },
        { label: "One 360K", value: "360" },
        { label: "Two 360K", value: "360,360" }
    ],
    default: "auto"
};

// The PCjr's memory, diskette drive and sound.
const pcjrRam: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "128 KB", detail: "With IBM's memory expansion, which 80 columns and 16 colors at 320x200 need", value: 128 },
        { label: "64 KB", detail: "The less expensive model's", value: 64 }
    ],
    default: 128
};

const pcjrDrive: MachineChoice = {
    option: "floppyDrives",
    label: "Diskette drive",
    values: [
        { label: "One", detail: "360K, the most it takes", value: "auto" },
        { label: "None", detail: "It starts a cartridge or Cassette BASIC", value: "none" }
    ],
    default: "auto"
};

const pcjrSound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "On", detail: "The SN76496's three tones and noise, the timer's and the cassette", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

// The Tandy 1000's memory, disk drives and sound.
const tandyRam: MachineChoice = {
    option: "ramKilobytes",
    label: "Memory",
    values: [
        { label: "640 KB", detail: "The most either model takes", value: 640 },
        { label: "384 KB", detail: "As the SX shipped", value: 384 },
        { label: "256 KB", value: 256 },
        { label: "128 KB", detail: "As the 1000 shipped; a 1000 then has no DMA chip", value: 128 },
        { label: "512 KB", value: 512 }
    ],
    default: 640
};

const tandyDrives: MachineChoice = {
    option: "floppyDrives",
    label: "Disk drives",
    values: [
        { label: "Two, for the disks", detail: "5.25-inch 360K drives, or a 3.5-inch 720K one for a disk of 80 tracks", value: "auto" },
        { label: "5.25-inch and 3.5-inch", detail: "A is a 360K drive and B a 720K one", value: "360,720" },
        { label: "Two 3.5-inch", detail: "720K each", value: "720,720" },
        { label: "One 5.25-inch", detail: "360K, as the 1000 shipped", value: "360" }
    ],
    default: "auto"
};

const tandyHardDisk: MachineChoice = {
    option: "hardDiskCard",
    label: "Hard disk card",
    values: [
        { label: "None", value: false },
        { label: "Western Digital WD1002S-WX2", detail: "Two hard disks of 20 to 42 MB, from the card's own BIOS", value: true }
    ],
    default: false
};

const tandySound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The sound chip's three tones and noise, and the timer's", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

// The TI-99/4A's and 99/4QI's video standard, which the MSX has too, and theirs and the 99/4's choices: the expansion box with its 32K memory
// expansion, its disk controller, its RS232 card and its P-Code card, the Speech Synthesizer, and sound.
const ti99Video: MachineChoice = {
    option: "video",
    label: "Video",
    values: [
        { label: "NTSC", detail: "The TMS9918A at 60 Hz", value: "ntsc" },
        { label: "PAL", detail: "The TMS9929A at 50 Hz", value: "pal" }
    ],
    default: "ntsc"
};

const ti99Expansion: MachineChoice = {
    option: "memoryExpansion",
    label: "Memory expansion",
    values: [
        { label: "None", detail: "The console's own 256-byte scratchpad", value: false },
        {
            label: "32K memory expansion",
            detail: "The expansion box's card, at >2000->3FFF and >A000->FFFF",
            value: true
        },
        {
            label: "32K on the 16-bit bus",
            detail: "The console modified to hold the 32K itself, without wait states",
            value: "16-bit"
        },
        {
            label: "Super AMS card, 128K",
            detail: "128K in 4K pages, which a program maps at >2000->3FFF and >A000->FFFF",
            value: "ams-128k"
        },
        {
            label: "Super AMS card, 256K",
            detail: "256K in 4K pages",
            value: "ams-256k"
        },
        {
            label: "Super AMS card, 512K",
            detail: "512K in 4K pages",
            value: "ams-512k"
        },
        {
            label: "Super AMS card, 1 MB",
            detail: "1 MB in 4K pages",
            value: "ams-1m"
        },
        {
            label: "Foundation 128K card",
            detail: "Four 32K banks, switched at CRU >1E00, without its RAM disk",
            value: "foundation-128k"
        },
        {
            label: "Myarc 128K card",
            detail: "Four 32K banks, switched at CRU >1000, without its RAM disk",
            value: "myarc-128k"
        },
        {
            label: "Myarc 512K card",
            detail: "Sixteen 32K banks, switched at CRU >1000, without its RAM disk",
            value: "myarc-512k"
        }
    ],
    default: false
};

const ti99DiskController: MachineChoice = {
    option: "diskController",
    label: "Disk controller",
    values: [
        { label: "None", detail: "Tapes and cartridges", value: false },
        {
            label: "Disk controller",
            detail: "The expansion box's card with drives DSK1-DSK3",
            value: true
        },
        {
            label: "CorComp disk controller",
            detail: "Four drives, DSK1-DSK4, in single or double density",
            value: "corcomp"
        },
        {
            label: "Myarc disk controller",
            detail: "Four drives, DSK1-DSK4, in single or double density",
            value: "myarc"
        },
        {
            label: "Myarc hard disk controller",
            detail: "Hard disks WDS1-WDS3 and drives DSK1-DSK4",
            value: "myarc-hfdc"
        }
    ],
    default: false
};

const ti99Rs232: MachineChoice = {
    option: "rs232Card",
    label: "RS232 card",
    values: [
        { label: "None", detail: "No serial ports", value: false },
        {
            label: "RS232 card",
            detail: "The expansion box's card with serial ports RS232/1 and RS232/2",
            value: true
        }
    ],
    default: false
};

const ti99Pcode: MachineChoice = {
    option: "pcodeCard",
    label: "P-Code card",
    values: [
        { label: "None", detail: "The console's own title screen and TI BASIC", value: false },
        {
            label: "P-Code card",
            detail: "The UCSD p-System, with the 32K memory expansion",
            value: true
        }
    ],
    default: false
};

const ti99Speech: MachineChoice = {
    option: "speech",
    label: "Speech Synthesizer",
    values: [
        { label: "None", detail: "No speech", value: false },
        {
            label: "Speech Synthesizer",
            detail: "The TMS 5220 module on the side port",
            value: true
        }
    ],
    default: false
};

const ti99ExtendedBasic: MachineChoice = {
    option: "tiExtendedBasic",
    label: "TI Extended BASIC",
    values: [
        { label: "None", detail: "No cartridge but one that is started, or a program for TI Extended BASIC brings", value: false },
        {
            label: "TI Extended BASIC",
            detail: "The cartridge, from the SDK's source, unless another is started",
            value: true
        }
    ],
    default: false
};

const ti99Sound: MachineChoice = {
    option: "sound",
    label: "Sound",
    values: [
        { label: "Speaker", detail: "The SN76489's three tones and noise, as the TV plays them", value: "speaker" },
        { label: "Off", value: "off" }
    ],
    default: "speaker"
};

// The Atari 400's and 800's choices: Atari BASIC's revision in the left slot, the video standard (PAL brings the
// PAL OS), how the disk drives are emulated, and sound.
const atariChoices: MachineChoice[] = [
    {
        option: "basicCartridge",
        label: "BASIC",
        values: [
            { label: "Atari BASIC rev. C", value: "c" },
            { label: "Atari BASIC rev. B", value: "b" },
            { label: "Atari BASIC rev. A", detail: "The first, as the 400 and 800 shipped with", value: "a" },
            { label: "None", detail: "The left slot is empty, and the OS starts in the memo pad or boots a disk", value: "none" }
        ],
        default: "c"
    },
    {
        option: "video",
        label: "Video",
        values: [
            { label: "NTSC", detail: "60 Hz, with OS rev. B", value: "ntsc" },
            { label: "PAL", detail: "50 Hz, with the PAL OS", value: "pal" }
        ],
        default: "ntsc"
    },
    {
        option: "diskDrive",
        label: "Disk drives",
        values: [
            { label: "Atari 810", detail: "The 810's own 6507 and firmware, at the hardware level", value: "atari810" },
            { label: "Atari 1050", detail: "The 1050's own 6507 and firmware, with enhanced density (130 KB) too", value: "atari1050" },
            { label: "SIO", detail: "Drives that answer the serial bus's commands, without the 810's firmware", value: "sio" }
        ],
        default: "atari810"
    },
    {
        option: "controllerType",
        label: "Controllers",
        values: [
            { label: "Joysticks", detail: "Game controllers, or the numeric keypad, are the joysticks", value: "joystick" },
            { label: "Paddles", detail: "Each game controller's two sticks are a port's pair of paddles", value: "paddles" },
            { label: "Light pen", detail: "The pointer over the picture is the pen, in port 1", value: "lightPen" },
            { label: "KoalaPad", detail: "In port 1: the pointer over the picture is its stylus, and the left and right mouse buttons its own", value: "koalaPad" }
        ],
        default: "joystick"
    },
    ...printing,
    {
        option: "sound",
        label: "Sound",
        values: [
            { label: "On", detail: "POKEY's four channels through the TV", value: "speaker" },
            { label: "Off", value: "off" }
        ],
        default: "speaker"
    }
];

// The XL and XE's choices are the 400 and 800's, but that BASIC is built in, of the revision each was sold with, and
// one OS serves both video standards.
const xlVideo = (choice: MachineChoice): MachineChoice => choice.option === "video"
    ? { ...choice, values: [{ label: "NTSC", detail: "60 Hz", value: "ntsc" }, { label: "PAL", detail: "50 Hz", value: "pal" }] }
    : choice;
const builtInBasicChoices = (sold: string): MachineChoice[] => atariChoices.map(choice => choice.option === "basicCartridge"
    ? {
        ...choice,
        values: [
            { label: "Atari BASIC rev. C", detail: "The last revision, the XE's", value: "c" },
            { label: "Atari BASIC rev. B", detail: "The 600XL's and 800XL's", value: "b" },
            { label: "Atari BASIC rev. A", detail: "The first, the cartridge's", value: "a" },
            { label: "Off", detail: "As holding OPTION at power-on leaves it, or under a cartridge; with nothing to run, the self-test", value: "none" }
        ],
        default: sold
    }
    : xlVideo(choice));
const atariXlChoices = builtInBasicChoices("b");
const atariXeChoices = builtInBasicChoices("c");

// The 1200XL has the XL's OS but no BASIC of its own: a cartridge, as on the 400 and 800.
const atari1200XlChoices = atariChoices.map(choice => choice.option === "basicCartridge"
    ? {
        ...choice,
        values: choice.values.map(each => each.value === "none"
            ? { ...each, detail: "The cartridge slot is empty, and the OS starts its rainbow logo or boots a disk" }
            : each)
    }
    : xlVideo(choice));

/** Whether a launch configuration's machine is an Atari XL or XE with BASIC built in: all but the 1200XL. */
export const hasBuiltInAtariBasic = (configuration: Record<string, unknown>): boolean =>
    configuration.machine === "atari800" && typeof configuration.model === "string" && /(?<!1200)x[le]$/.test(configuration.model);

/**
 * The basicCartridge an Atari's launch has without giving one, as the debug host decides (AtariDebugTarget.Launch.cs):
 * none with a cartridge, or an executable on an XL or XE with BASIC built in; otherwise the BASIC the machine was sold with, or the last.
 */
export function atariBasicDefault(configuration: Record<string, unknown>): string {
    const builtIn = hasBuiltInAtariBasic(configuration);
    if (typeof configuration.cartridge === "string" || (builtIn && typeof configuration.executable === "string")) return "none";
    return builtIn && String(configuration.model).endsWith("xl") ? "b" : "c";
}

const solPersonality: MachineChoice = {
    option: "personality",
    label: "Personality module",
    values: [
        { label: "SOLOS", detail: "2 KB monitor with tape and terminal commands", value: "solos" },
        { label: "CONSOL", detail: "1 KB basic console personality module", value: "consol" },
        { label: "BOOTLOAD", detail: "Disk boot loader personality module", value: "bootload" },
        { label: "DPMON", detail: "DPMON personality module", value: "dpmon" }
    ],
    default: "solos"
};

const solRam: MachineChoice = {
    option: "ramKilobytes",
    label: "S-100 memory",
    values: [
        { label: "48 KB", value: 48 },
        { label: "32 KB", value: 32 },
        { label: "16 KB", value: 16 },
        { label: "8 KB", value: 8 },
        { label: "None", detail: "Onboard 1 KB system RAM only", value: 0 }
    ],
    default: 48
};

/** The Sol-20's disk controller for Helios II 8-inch PerSci 270 drives. */
export const heliosController = "helios";

const solDiskController: MachineChoice = {
    option: "diskController",
    label: "Disk controller",
    values: [
        { label: "None", value: false },
        {
            label: "North Star MDS-A",
            detail: "5.25-inch single-density S-100 disk controller at $E800 (boot with EXEC E900)",
            value: northStarController
        },
        {
            label: "North Star MDS-A-D",
            detail: "5.25-inch double-density S-100 disk controller at $E800, 4 drives (boot with EXEC E800)",
            value: northStarDoubleDensityController
        },
        {
            label: "Helios II",
            detail: "8-inch PerSci 270 dual-drive disk controller at ports $F0-$F7 (boot with BOOTLOAD)",
            value: heliosController
        }
    ],
    default: false
};

const solCharacterSet: MachineChoice = {
    option: "characterSet",
    label: "Character ROM",
    values: [
        { label: "MCM6574", detail: "Geometric control symbols", value: "6574" },
        { label: "MCM6575", detail: "ASCII control mnemonics", value: "6575" }
    ],
    default: "6574"
};

const solCursor: MachineChoice = {
    option: "cursor",
    label: "Cursor",
    values: [
        { label: "Solid", value: "solid" },
        { label: "Blinking", value: "blinking" },
        { label: "None", value: "none" }
    ],
    default: "solid"
};

const solBlankControls: MachineChoice = {
    option: "blankControlCharacters",
    label: "Control characters",
    values: [
        { label: "Shown", value: false },
        { label: "Blanked", detail: "S1-3: blank $00-$1F", value: true }
    ],
    default: false
};

const solReverseVideo: MachineChoice = {
    option: "reverseVideo",
    label: "Video polarity",
    values: [
        { label: "Normal", value: false },
        { label: "Reverse", detail: "Dark characters on a light background", value: true }
    ],
    default: false
};

const solUpperCase: MachineChoice = {
    option: "upperCase",
    label: "UPPER CASE",
    values: [
        { label: "Off", value: false },
        { label: "On", detail: "Letters type as capitals", value: true }
    ],
    default: false
};

const solSerialDataBits: MachineChoice = {
    option: "serialDataBits",
    label: "Serial data bits",
    values: [
        { label: "8", value: 8 },
        { label: "7", value: 7 },
        { label: "6", value: 6 },
        { label: "5", value: 5 }
    ],
    default: 8
};

const solSerialParity: MachineChoice = {
    option: "serialParity",
    label: "Serial parity",
    values: [
        { label: "None", value: "none" },
        { label: "Even", value: "even" },
        { label: "Odd", value: "odd" }
    ],
    default: "none"
};

const solSerialStopBits: MachineChoice = {
    option: "serialStopBits",
    label: "Serial stop bits",
    values: [
        { label: "2", value: 2 },
        { label: "1", value: 1 }
    ],
    default: 2
};

const solSerialHalfDuplex: MachineChoice = {
    option: "serialHalfDuplex",
    label: "Serial duplex",
    values: [
        { label: "Full duplex", value: false },
        { label: "Half duplex", detail: "S4-6: echo transmitted characters locally", value: true }
    ],
    default: false
};

const solCommonChoices: MachineChoice[] = [
    solCharacterSet, solCursor, solBlankControls, solReverseVideo, solUpperCase,
    solSerialDataBits, solSerialParity, solSerialStopBits, solSerialHalfDuplex, ...printing
];

/** The machines, in the order the dropdown lists them; the quick picks put them in groups ({@link groupedMachines}). */
export const machines: readonly Machine[] = [
    {
        id: "apple2-iie-enhanced",
        label: "Apple IIe (enhanced)",
        detail: "65C02, 128 KB, 80 columns and MouseText",
        configuration: { machine: "apple2", model: "iie-enhanced" },
        diskFormats: appleDisks,
        diskOption: "diskImage",
        tapeFormats: [],
        basicDialects: ["applesoft"],
        dos: true,
        choices: [gamePort, sound]
    },
    {
        id: "apple2-iie",
        label: "Apple IIe",
        detail: "6502, 128 KB and 80 columns",
        configuration: { machine: "apple2", model: "iie" },
        diskFormats: appleDisks,
        diskOption: "diskImage",
        tapeFormats: [],
        basicDialects: ["applesoft"],
        dos: true,
        choices: [gamePort, sound]
    },
    {
        id: "apple2-iic",
        label: "Apple IIc",
        detail: "65C02, 128 KB, two serial ports, a mouse and the built-in drive",
        configuration: { machine: "apple2", model: "iic" },
        diskFormats: iicDisks,
        diskOption: "diskImage",
        tapeFormats: [],
        basicDialects: ["applesoft"],
        dos: true,
        choices: [iicRom, iicMemoryCard, uniDisks(3), iicPort, ...iigsPrinting, iicSound]
    },
    {
        id: "apple2-iic-plus",
        label: "Apple IIc Plus",
        detail: "65C02 at 4 MHz, 128 KB, two serial ports, a mouse and a built-in 3.5-inch drive",
        configuration: { machine: "apple2", model: "iic-plus" },
        diskFormats: iicPlusDisks,
        diskOption: "diskImage",
        tapeFormats: [],
        basicDialects: ["applesoft"],
        dos: true,
        choices: [iicAccelerator, iicMemoryCard, uniDisks(3), iicPort, ...iigsPrinting, iicSound]
    },
    {
        id: "apple2-iiplus",
        label: "Apple II Plus",
        detail: "6502, Applesoft and the Autostart Monitor, 48 KB and a language card",
        configuration: { machine: "apple2", model: "iiplus" },
        diskFormats: appleDisks,
        diskOption: "diskImage",
        tapeFormats: [],
        basicDialects: ["applesoft"],
        dos: true,
        choices: [slot0("languageCard"), ram, gamePort, sound]
    },
    {
        id: "apple2-ii",
        label: "Apple II",
        detail: "6502, Integer BASIC and the original Monitor, 48 KB",
        configuration: { machine: "apple2", model: "ii" },
        diskFormats: appleDisks,
        diskOption: "diskImage",
        tapeFormats: [],
        basicDialects: ["integer"],
        dos: true,
        choices: [
            {
                option: "monitor",
                label: "Monitor",
                values: [
                    { label: "Original", detail: "Reset stops at the Monitor's * prompt", value: "original" },
                    { label: "Autostart", detail: "Boots a disk or starts BASIC", value: "autostart" }
                ],
                default: "original"
            },
            slot0("empty"),
            ram,
            {
                option: "boardRevision",
                label: "Board",
                values: [
                    { label: "Revision 1 and later", value: 1 },
                    { label: "Revision 0", detail: "Four hi-res colors", value: 0 }
                ],
                default: 1
            },
            {
                option: "programmersAid",
                label: "D0 socket",
                values: [
                    { label: "Empty", value: false },
                    { label: "Programmer's Aid #1", detail: "Hi-res graphics, renumber, tape verify and more", value: true }
                ],
                default: false
            },
            gamePort,
            sound
        ]
    },
    {
        id: "apple3",
        label: "Apple III",
        detail: "6502A at 1 or 2 MHz, 256 KB and the built-in drive",
        configuration: { machine: "apple3" },
        diskFormats: ["dsk", "do", "po", "woz", "nib", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: ["business"],
        basicDisk: "The Business BASIC disk",
        dos: false,
        choices: [
            {
                option: "ramKilobytes",
                label: "Memory",
                values: [
                    { label: "256 KB", value: 256 },
                    { label: "128 KB", detail: "The first Apple III", value: 128 },
                    { label: "512 KB", detail: "With a third-party upgrade", value: 512 }
                ],
                default: 256
            }
        ]
    },
    {
        id: "apple3-plus",
        label: "Apple III Plus",
        detail: "The Apple III of 1983: 256 KB and video that can be interlaced",
        configuration: { machine: "apple3", model: "iiiplus" },
        diskFormats: ["dsk", "do", "po", "woz", "nib", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: ["business"],
        basicDisk: "The Business BASIC disk",
        dos: false,
        choices: [
            {
                option: "ramKilobytes",
                label: "Memory",
                values: [
                    { label: "256 KB", value: 256 },
                    { label: "512 KB", detail: "With a third-party upgrade", value: 512 }
                ],
                default: 256
            }
        ]
    },
    // The Model I and the Model III each have an entry for each Level, which Start Machine lists; their ROM setting
    // moves a machine between the two.
    {
        id: "trs80-model1-level2",
        label: "TRS-80 Model I (Level II)",
        detail: "Z80, Level II BASIC, 48 KB and the Expansion Interface",
        configuration: { machine: "trs80-model1" },
        diskFormats: ["dsk", "jv1", "jv3", "dmk", "imd", "td0", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas"],
        basicDialects: ["level2"],
        dos: false,
        choices: [model1Rom, model1Ram(48), model1Expansion(true), ...printing, lowercase]
    },
    {
        id: "trs80-model1-level1",
        label: "TRS-80 Model I (Level I)",
        detail: "Z80, Level I BASIC and 4 KB",
        configuration: { machine: "trs80-model1", rom: "level1" },
        diskFormats: [],
        tapeFormats: ["cas"],
        basicDialects: ["level1"],
        dos: false,
        choices: [model1Rom, model1Ram(4), model1Expansion(false), lowercase]
    },
    // The Model III family and the Model II run MAME's dumps or the SDK's builds of their ROMs, as the launch's roms
    // chooses (romDirectory, RETROCORE_TRS80_ROMS, then the cache's trs80-roms/extract). The Model III's and Model 4's
    // BASIC is Level II's.
    {
        id: "trs80-model3",
        label: "TRS-80 Model III",
        detail: "Z80 at 2 MHz, the Model III ROM, 48 KB and the FD1793",
        configuration: { machine: "trs80-model3", model: "3" },
        diskFormats: ["dsk", "jv1", "jv3", "dmk", "imd", "td0", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas"],
        basicDialects: ["level2"],
        dos: false,
        choices: [model3Rom, model3Ram, ...printing]
    },
    {
        id: "trs80-model3-level1",
        label: "TRS-80 Model III (Level I)",
        detail: "Z80 at 2 MHz, the Model III's Level I BASIC and 250 baud tapes",
        configuration: { machine: "trs80-model3", model: "3", rom: "level1" },
        diskFormats: [],
        tapeFormats: ["cas"],
        basicDialects: ["level1"],
        dos: false,
        choices: [model3Rom, model3Ram, ...printing]
    },
    {
        id: "trs80-model4",
        label: "TRS-80 Model 4",
        detail: "Z80 at 4 MHz, the Model III ROM, 128 KB, 80x24 and the FD1793",
        configuration: { machine: "trs80-model3", model: "4" },
        diskFormats: ["dsk", "jv1", "jv3", "dmk", "imd", "td0", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas"],
        basicDialects: ["level2"],
        dos: false,
        choices: [model4Ram, ...printing]
    },
    {
        id: "trs80-model4p",
        label: "TRS-80 Model 4P",
        detail: "Z80 at 4 MHz, the 4P's boot ROM, 128 KB, 80x24 and the FD1793",
        configuration: { machine: "trs80-model3", model: "4p" },
        diskFormats: ["dsk", "jv1", "jv3", "dmk", "imd", "td0", "hfe", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [model4Ram, ...printing]
    },
    {
        id: "trs80-model2",
        label: "TRS-80 Model II",
        detail: "Z80 at 4 MHz, 64 KB, 80x24 and 8-inch disks",
        configuration: { machine: "trs80-model2", model: "2" },
        diskFormats: model2Disks,
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [model2Ram, ...printing]
    },
    {
        id: "trs80-model12",
        label: "TRS-80 Model 12",
        detail: "The Model II's successor: Z80 at 4 MHz, 80x24 and 8-inch disks",
        configuration: { machine: "trs80-model2", model: "12" },
        diskFormats: model2Disks,
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [model2Ram, ...printing]
    },
    {
        id: "trs80-model16",
        label: "TRS-80 Model 16 (Z80 side)",
        detail: "The Model 16, 16B or Tandy 6000 running Model II software; the 68000 board is not emulated",
        configuration: { machine: "trs80-model2", model: "16" },
        diskFormats: model2Disks,
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [model2Ram, ...printing]
    },
    // The Model 100 and Tandy 102 run your ROM, from romDirectory (or RETROCORE_TRS80M100_ROMS, or the cache's
    // trs80m100-roms), or the SDK's build of it when there is none. A launch's ramImage keeps the RAM between sessions, as the battery does.
    {
        id: "trs80-model100",
        label: "TRS-80 Model 100",
        detail: "80C85 at 2.4 MHz, a 240x64 LCD and 32 KB",
        configuration: { machine: "trs80-model100", model: "100" },
        diskFormats: ["pdd1", "pdd2"],
        diskOption: "tpdd",
        tapeFormats: ["wav", "ba", "do", "co"],
        basicDialects: ["model100"],
        dos: false,
        choices: [model100Ram, ...printing, model100Sound]
    },
    {
        id: "tandy102",
        label: "Tandy 102",
        detail: "The Model 100 with its revised ROM: 80C85, a 240x64 LCD and 32 KB",
        configuration: { machine: "trs80-model100", model: "102" },
        diskFormats: ["pdd1", "pdd2"],
        diskOption: "tpdd",
        tapeFormats: ["wav", "ba", "do", "co"],
        basicDialects: ["model100"],
        dos: false,
        choices: [model100Ram, ...printing, model100Sound]
    },
    {
        id: "apple1",
        label: "Apple-1",
        detail: "6502, the Woz Monitor, 4 KB plus 4 KB at $E000, and the cassette interface",
        configuration: { machine: "apple1" },
        diskFormats: [],
        tapeFormats: ["wav"],
        basicDialects: ["apple1"],
        dos: false,
        choices: [
            {
                option: "ramKilobytes",
                label: "Memory",
                values: [{ label: "4 KB", value: 4 }, { label: "8 KB", value: 8 }],
                default: 4
            },
            {
                option: "highRam",
                label: "$E000 bank",
                values: [
                    { label: "4 KB at $E000", detail: "Where BASIC loads and runs", value: true },
                    { label: "Empty", value: false }
                ],
                default: true
            },
            {
                option: "cassetteInterface",
                label: "Cassette interface",
                values: [
                    { label: "The Apple Cassette Interface", detail: "Started from the Monitor with C100R", value: true },
                    { label: "Empty slot", value: false }
                ],
                default: true
            }
        ]
    },
    // Without dumps, every Color Computer builds its ROMs from the SDK's sources: Color, Extended and Disk BASIC, and
    // the CoCo 3's ROM.
    {
        id: "coco1",
        label: "TRS-80 Color Computer",
        detail: "6809, Extended Color BASIC 1.1 and 16 KB",
        configuration: { machine: "coco", model: "coco1" },
        diskFormats: ["dsk", "jvc", "vdk", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["colorbasic"],
        cartridgeFormats: ["ccc", "rom"],
        dos: false,
        choices: [
            {
                option: "ramKilobytes",
                label: "Memory",
                values: [
                    { label: "16 KB", value: 16 },
                    { label: "32 KB", value: 32 },
                    { label: "64 KB", value: 64 },
                    { label: "4 KB", detail: "Color BASIC alone", value: 4 }
                ],
                default: 16
            },
            cocoCpu,
            cocoDisk,
            ...serialPrinting, touchPad, cocoSound
        ]
    },
    {
        id: "coco2",
        label: "TRS-80 Color Computer 2",
        detail: "6809, Extended Color BASIC 1.1 and 64 KB",
        configuration: { machine: "coco", model: "coco2" },
        diskFormats: ["dsk", "jvc", "vdk", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["colorbasic"],
        cartridgeFormats: ["ccc", "rom"],
        dos: false,
        choices: [
            {
                option: "lowercase",
                label: "Video chip",
                values: [
                    { label: "MC6847", detail: "Uppercase, lowercase shown inverse", value: false },
                    { label: "MC6847T1", detail: "True lowercase, as on the CoCo 2B", value: true }
                ],
                default: false
            },
            cocoCpu,
            cocoDisk,
            ...serialPrinting, touchPad, cocoSound
        ]
    },
    {
        id: "coco3",
        label: "TRS-80 Color Computer 3",
        detail: "6809, Extended Color BASIC 2.0, the GIME and 128 KB",
        configuration: { machine: "coco", model: "coco3" },
        diskFormats: ["dsk", "jvc", "vdk", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["colorbasic"],
        cartridgeFormats: ["ccc", "rom"],
        dos: false,
        choices: [
            coco3Memory,
            coco3Monitor,
            coco3Gime,
            cocoCpu,
            cocoDisk,
            ...serialPrinting, touchPad, cocoSound
        ]
    },
    // The Micro-SEP 1600's BASIC has Spanish words, which the editor's Color BASIC does not know.
    {
        id: "cp400",
        label: "CP 400",
        detail: "Prológica's Color Computer, from Brazil: 6809, Extended Color BASIC and 64 KB, on PAL-M",
        configuration: { machine: "coco", model: "cp400" },
        diskFormats: ["dsk", "jvc", "vdk", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["colorbasic"],
        cartridgeFormats: ["ccc", "rom"],
        dos: false,
        choices: [cocoCloneMemory, cocoCpu, cocoDisk, ...serialPrinting, cocoSound]
    },
    {
        id: "mx1600",
        label: "MX-1600",
        detail: "Dynacom's Color Computer, from Brazil: 6809, Extended Color BASIC and 64 KB, on PAL-M",
        configuration: { machine: "coco", model: "mx1600" },
        diskFormats: ["dsk", "jvc", "vdk", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["colorbasic"],
        cartridgeFormats: ["ccc", "rom"],
        dos: false,
        choices: [cocoCpu, cocoDisk, ...serialPrinting, cocoSound]
    },
    {
        id: "color64",
        label: "Color 64",
        detail: "LZ's Color Computer, from Brazil: 6809, Extended Color BASIC and 64 KB",
        configuration: { machine: "coco", model: "color64" },
        diskFormats: ["dsk", "jvc", "vdk", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["colorbasic"],
        cartridgeFormats: ["ccc", "rom"],
        dos: false,
        choices: [cocoCpu, cocoDisk, ...serialPrinting, cocoSound]
    },
    {
        id: "cd6809",
        label: "CD-6809",
        detail: "Codimex's Color Computer, from Brazil: 6809, Extended Color BASIC and 64 KB, on PAL-M",
        configuration: { machine: "coco", model: "cd6809" },
        diskFormats: ["dsk", "jvc", "vdk", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["colorbasic"],
        cartridgeFormats: ["ccc", "rom"],
        dos: false,
        choices: [cocoCloneMemory, cocoCpu, cocoDisk, ...serialPrinting, cocoSound]
    },
    {
        id: "microsep1600",
        label: "Micro-SEP 1600",
        detail: "A Color Computer for Mexico's schools: 6809, a BASIC with Spanish words and 64 KB",
        configuration: { machine: "coco", model: "microsep1600" },
        diskFormats: ["dsk", "jvc", "vdk", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: [],
        cartridgeFormats: ["ccc", "rom"],
        dos: false,
        choices: [cocoCpu, cocoDisk, ...serialPrinting, cocoSound]
    },
    {
        id: "microsep3",
        label: "Micro-SEP Model 3",
        detail: "A Color Computer 3 for Mexico's schools: 6809, Extended Color BASIC, the GIME and 128 KB",
        configuration: { machine: "coco", model: "microsep3" },
        diskFormats: ["dsk", "jvc", "vdk", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["colorbasic"],
        cartridgeFormats: ["ccc", "rom"],
        dos: false,
        choices: [coco3Memory, coco3Monitor, coco3Gime, cocoCpu, cocoDisk, ...serialPrinting, cocoSound]
    },
    {
        id: "dragon32",
        label: "Dragon 32",
        detail: "6809, Extended Color BASIC, a parallel printer port and 32 KB, on PAL",
        configuration: { machine: "dragon", model: "dragon32" },
        diskFormats: ["vdk", "dsk", "jvc", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["dragonbasic"],
        cartridgeFormats: ["dgn", "rom"],
        dos: false,
        choices: [
            {
                option: "ramKilobytes",
                label: "Memory",
                values: [{ label: "32 KB", value: 32 }, { label: "64 KB", detail: "A later board's", value: 64 }],
                default: 32
            },
            cocoCpu,
            dragonDisk,
            ...printing, cocoSound
        ]
    },
    {
        id: "dragon64",
        label: "Dragon 64",
        detail: "6809, Extended Color BASIC with a 64K mode, serial and printer ports and 64 KB, on PAL",
        configuration: { machine: "dragon", model: "dragon64" },
        diskFormats: ["vdk", "dsk", "jvc", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["dragonbasic"],
        cartridgeFormats: ["dgn", "rom"],
        dos: false,
        choices: [cocoCpu, dragonDisk, ...printing, cocoSound]
    },
    {
        id: "tano64",
        label: "Tano Dragon 64",
        detail: "The Dragon 64 made for the United States, on NTSC",
        configuration: { machine: "dragon", model: "tano64" },
        diskFormats: ["vdk", "dsk", "jvc", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["dragonbasic"],
        cartridgeFormats: ["dgn", "rom"],
        dos: false,
        choices: [cocoCpu, tanoDisk, ...printing, cocoSound]
    },
    {
        id: "dragon200",
        label: "Dragon 200",
        detail: "Eurohard's Dragon 64, on PAL",
        configuration: { machine: "dragon", model: "dragon200" },
        diskFormats: ["vdk", "dsk", "jvc", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["dragonbasic"],
        cartridgeFormats: ["dgn", "rom"],
        dos: false,
        choices: [cocoCpu, dragonDisk, ...printing, cocoSound]
    },
    {
        id: "dragon200e",
        label: "Dragon 200-E",
        detail: "A Dragon 200 with a Spanish keyboard, lowercase and accented letters",
        configuration: { machine: "dragon", model: "dragon200e" },
        diskFormats: ["vdk", "dsk", "jvc", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["dragonbasic"],
        cartridgeFormats: ["dgn", "rom"],
        dos: false,
        choices: [cocoCpu, dragonDisk, ...printing, cocoSound]
    },
    // Without dumps, the PETs build BASIC, the screen editor and the kernal from the SDK's sources. A tape starts in
    // the built-in Datasette, cassette #1, with PLAY down; a .prg goes in as the tape SAVE writes.
    {
        id: "pet2001-basic2",
        label: "Commodore PET 2001 (BASIC 2)",
        detail: "6502, BASIC 2 (the 2001-N's ROMs), 8 KB and the built-in Datasette",
        configuration: { machine: "pet", model: "pet2001-basic2" },
        diskFormats: [],
        tapeFormats: ["tap", "wav", "prg", "t64"],
        tapeOption: "cassette1",
        programFormats: ["prg", "bin"],
        basicDialects: ["cbmbasic"],
        dos: false,
        choices: [petRam, petSound, petSnowOff]
    },
    {
        id: "pet2001",
        label: "Commodore PET 2001",
        detail: "6502, BASIC 1, 8 KB, the chiclet keyboard and the built-in Datasette",
        configuration: { machine: "pet", model: "pet2001" },
        diskFormats: [],
        tapeFormats: ["tap", "wav", "prg", "t64"],
        tapeOption: "cassette1",
        programFormats: ["prg", "bin"],
        basicDialects: ["cbmbasic"],
        dos: false,
        choices: [petRam, petSound, petSnow]
    },
    // BASIC 4's PETs come with a 4040 dual drive as device 8, when its ROMs are found; a disk goes in its drive 0.
    {
        id: "pet4032",
        label: "Commodore PET 4032",
        detail: "6502, BASIC 4 with its disk commands, 32 KB, the graphics keyboard and a 4040 disk drive",
        configuration: { machine: "pet", model: "pet4032" },
        diskFormats: ["d64", "d67", "g64", "a2r", "scp", "raw"],
        tapeFormats: ["tap", "wav", "prg", "t64"],
        tapeOption: "cassette1",
        programFormats: ["prg", "bin"],
        basicDialects: ["cbmbasic"],
        dos: false,
        choices: [pet4032Ram, petSound]
    },
    {
        id: "pet4032-business",
        label: "Commodore PET 4032 (business keyboard)",
        detail: "6502, BASIC 4 with its disk commands, 32 KB, the business keyboard and a 4040 disk drive",
        configuration: { machine: "pet", model: "pet4032-business" },
        diskFormats: ["d64", "d67", "g64", "a2r", "scp", "raw"],
        tapeFormats: ["tap", "wav", "prg", "t64"],
        tapeOption: "cassette1",
        programFormats: ["prg", "bin"],
        basicDialects: ["cbmbasic"],
        dos: false,
        choices: [pet4032Ram, petSound]
    },
    // The VIC-20's ROMs come from the ROM library, which has the SDK's build. A tape starts in
    // the Datasette with PLAY down, a cartridge goes in the expansion port, and a disk brings a 1541 as device 8.
    {
        id: "vic20",
        label: "Commodore VIC-20",
        detail: "6502, BASIC 2, 5 KB, the VIC's 22x23 colour screen and the Datasette",
        configuration: { machine: "vic20" },
        diskFormats: ["d64", "g64", "nib", "nbz", "a2r", "scp", "raw"],
        tapeFormats: ["tap", "wav", "prg", "t64"],
        programFormats: ["prg", "bin"],
        basicDialects: ["cbmbasic"],
        cartridgeFormats: ["a0", "b0", "20", "40", "60", "70", "prg", "crt", "bin"],
        dos: false,
        choices: [vic20Video, vic20Ram, ...serialBusPrinting, ...userPort, controlPort("A joystick", "the control port"), vic20Sound]
    },
    // The 64's ROMs come from the ROM library, which has the SDK's build. A disk goes in a 1541 (a .d81 in a 1581) as device 8, a tape in the Datasette and a cartridge in the expansion port.
    {
        id: "c64",
        label: "Commodore 64",
        detail: "6510, BASIC 2, 64 KB, the VIC-II's 40x25 colour screen and sprites, and the SID",
        configuration: { machine: "c64" },
        diskFormats: ["d64", "g64", "d81", "nib", "nbz", "a2r", "scp", "raw"],
        tapeFormats: ["tap", "wav", "prg", "t64"],
        programFormats: ["prg", "bin"],
        cartridgeFormats: ["crt", "bin"],
        basicDialects: ["cbmbasic"],
        dos: false,
        choices: [c64Video, c64Sid, ramExpansionUnit, ...serialBusPrinting, ...userPort, mousePort("Game controllers, or the numeric keypad"), c64Sound]
    },
    // The 128's ROMs come from the ROM library, which has the SDK's build. A disk goes in a
    // 1571 (or 1541; a .d81 in a 1581) as device 8 and a tape in the Datasette.
    {
        id: "c128",
        label: "Commodore 128",
        detail: "8502 and Z80, BASIC 7.0, 128 KB, the VIC-IIe's 40-column and the VDC's 80-column screens, and the SID",
        configuration: { machine: "c128" },
        diskFormats: ["d64", "g64", "d71", "g71", "d81", "nib", "nbz", "a2r", "scp", "raw"],
        tapeFormats: ["tap", "wav", "prg", "t64"],
        cartridgeFormats: ["crt", "bin"],
        programFormats: ["prg", "bin"],
        basicDialects: ["basic7"],
        dos: false,
        choices: [c128Video, c128RomYear, c128Display, ramExpansionUnit, c128DiskModel, ...serialBusPrinting, ...userPort, mousePort("A joystick in each port"), c128Sound]
    },
    // Without dumps, the BBC Micro builds its ROMs from the SDK's sources: MOS 1.20, BASIC II, DNFS 1.20 and the
    // SAA5050's characters.
    {
        id: "bbcb",
        label: "BBC Micro Model B",
        detail: "6502 at 2 MHz, MOS 1.20, BASIC II, DNFS 1.20 and 32 KB",
        configuration: { machine: "bbc", model: "bbcb" },
        diskFormats: ["ssd", "dsd", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["uef"],
        basicDialects: ["bbcbasic"],
        dos: false,
        choices: [
            {
                option: "diskInterface",
                label: "Disk interface",
                values: [
                    { label: "Intel 8271", detail: "Acorn DFS and two drives", value: true },
                    { label: "None", detail: "Tapes only, with PAGE at &E00", value: false }
                ],
                default: true
            },
            ...printing, bbcSound
        ]
    },
    {
        id: "bbca",
        label: "BBC Micro Model A",
        detail: "6502 at 2 MHz, MOS 1.20, BASIC II and 16 KB",
        configuration: { machine: "bbc", model: "bbca" },
        diskFormats: [],
        tapeFormats: ["uef"],
        basicDialects: ["bbcbasic"],
        dos: false,
        choices: [bbcSound]
    },
    // Without dumps, the Atari 400 and 800 build their ROMs from the SDK's sources: the OS, the floating point package,
    // Atari BASIC and the disk drives' firmware.
    {
        id: "atari800",
        label: "Atari 800",
        detail: "6502 at 1.79 MHz, OS rev. B, Atari BASIC rev. C and 48 KB",
        configuration: { machine: "atari800", model: "atari800" },
        diskFormats: ["atr", "xfd", "atx", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["atari"],
        executableFormats: ["xex"],
        cartridgeFormats: ["rom", "car"],
        dos: false,
        choices: atariChoices
    },
    {
        id: "atari400",
        label: "Atari 400",
        detail: "6502 at 1.79 MHz, OS rev. B, Atari BASIC rev. C and 16 KB",
        configuration: { machine: "atari800", model: "atari400" },
        diskFormats: ["atr", "xfd", "atx", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["atari"],
        executableFormats: ["xex"],
        cartridgeFormats: ["rom", "car"],
        dos: false,
        choices: atariChoices
    },
    {
        id: "atari1200xl",
        label: "Atari 1200XL",
        detail: "6502C at 1.79 MHz, the XL OS rev. 11, F1 to F4, Atari BASIC rev. C and 64 KB",
        configuration: { machine: "atari800", model: "atari1200xl" },
        diskFormats: ["atr", "xfd", "atx", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["atari"],
        executableFormats: ["xex"],
        cartridgeFormats: ["rom", "car"],
        dos: false,
        choices: atari1200XlChoices
    },
    {
        id: "atari600xl",
        label: "Atari 600XL",
        detail: "6502C at 1.79 MHz, the XL OS rev. 1, built-in Atari BASIC rev. B and 16 KB",
        configuration: { machine: "atari800", model: "atari600xl" },
        diskFormats: ["atr", "xfd", "atx", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["atari"],
        executableFormats: ["xex"],
        cartridgeFormats: ["rom", "car"],
        dos: false,
        choices: atariXlChoices
    },
    {
        id: "atari800xl",
        label: "Atari 800XL",
        detail: "6502C at 1.79 MHz, the XL OS rev. 2, built-in Atari BASIC rev. B and 64 KB",
        configuration: { machine: "atari800", model: "atari800xl" },
        diskFormats: ["atr", "xfd", "atx", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["atari"],
        executableFormats: ["xex"],
        cartridgeFormats: ["rom", "car"],
        dos: false,
        choices: atariXlChoices
    },
    {
        id: "atari65xe",
        label: "Atari 65XE",
        detail: "6502C at 1.79 MHz, the XL OS rev. 2, built-in Atari BASIC rev. C and 64 KB",
        configuration: { machine: "atari800", model: "atari65xe" },
        diskFormats: ["atr", "xfd", "atx", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["atari"],
        executableFormats: ["xex"],
        cartridgeFormats: ["rom", "car"],
        dos: false,
        choices: atariXeChoices
    },
    {
        id: "atari130xe",
        label: "Atari 130XE",
        detail: "6502C at 1.79 MHz, the XL OS rev. 2, built-in Atari BASIC rev. C and 128 KB",
        configuration: { machine: "atari800", model: "atari130xe" },
        diskFormats: ["atr", "xfd", "atx", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        basicDialects: ["atari"],
        executableFormats: ["xex"],
        cartridgeFormats: ["rom", "car"],
        dos: false,
        choices: atariXeChoices
    },
    // The Atari ST, Mega ST, STacy, STE and Mega STE run MAME's dumps of TOS and the keyboard's firmware, from
    // romDirectory (or RETROCORE_ATARIST_ROMS, or the cache's atarist-roms/extract). The SDK builds
    // every TOS, the ST's boot ROM and the keyboard's where there is no dump.
    {
        id: "atarist",
        label: "Atari ST",
        detail: "68000 at 8 MHz, 512 KB to 4 MB, GEM on TOS in ROM, a mouse and 3.5-inch floppy drives",
        configuration: { machine: "atarist" },
        diskFormats: ["st", "msa", "stx", "ipf", "dmk", "imd", "hfe", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        executableFormats: ["prg", "app", "tos", "ttp"],
        cartridgeFormats: ["bin", "img", "rom"],
        choices: [stTos, stRam, stMonitor, ...printing, stSound]
    },
    {
        id: "megast",
        label: "Atari Mega ST",
        detail: "The ST of 1987 with the blitter, a clock and 2 or 4 MB",
        configuration: { machine: "atarist", model: "megast" },
        diskFormats: ["st", "msa", "stx", "ipf", "dmk", "imd", "hfe", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        executableFormats: ["prg", "app", "tos", "ttp"],
        cartridgeFormats: ["bin", "img", "rom"],
        choices: [megaStTos, megaStRam, stMonitor, ...printing, stSound]
    },
    {
        id: "stacy",
        label: "Atari STacy",
        detail: "The portable ST of 1989 with an LCD panel, a trackball, a clock and 1, 2 or 4 MB",
        configuration: { machine: "atarist", model: "stacy" },
        diskFormats: ["st", "msa", "stx", "ipf", "dmk", "imd", "hfe", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        executableFormats: ["prg", "app", "tos", "ttp"],
        cartridgeFormats: ["bin", "img", "rom"],
        choices: [stacyTos, stacyRam, stacyMonitor, ...printing, stSound]
    },
    {
        id: "atariste",
        label: "Atari STE",
        detail: "The ST of 1989 with 4096 colors, scrolling, sampled sound in stereo and the blitter",
        configuration: { machine: "atarist", model: "ste" },
        diskFormats: ["st", "msa", "stx", "ipf", "dmk", "imd", "hfe", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        executableFormats: ["prg", "app", "tos", "ttp"],
        cartridgeFormats: ["bin", "img", "rom"],
        choices: [steTos, steRam, stMonitor, ...printing, steSound]
    },
    {
        id: "megaste",
        label: "Atari Mega STE",
        detail: "The STE of 1991 at 8 or 16 MHz with a cache, a clock, more serial ports and high-density drives",
        configuration: { machine: "atarist", model: "megaste" },
        diskFormats: ["st", "msa", "stx", "ipf", "dmk", "imd", "hfe", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        executableFormats: ["prg", "app", "tos", "ttp"],
        cartridgeFormats: ["bin", "img", "rom"],
        choices: [megaSteTos, megaSteRam, stMonitor, ...printing, steSound]
    },
    // The Altair has no ROM: it starts in empty RAM or a boot PROM, and a launched source or program runs on its terminal.
    {
        id: "altair",
        label: "MITS Altair 8800",
        detail: "8080, a terminal on the 88-2SIO or 88-SIO, the 88-ACR cassette, 88-DCDD 8-inch or 88-MDS or North Star 5.25-inch disks and 64 KB",
        configuration: { machine: "altair" },
        // A disk boots through DBL, a Minidisk through MDBL or an .nsi through North Star's PROM, which a launch with disks
        // fits.
        diskFormats: ["dsk", "nsi"],
        // A tape alone loads through MBL, which a launch with one fits.
        tapeFormats: ["tap"],
        basicDialects: ["altair4k", "altair8k", "altairextended", "altairdisk"],
        basicImage: "Altair BASIC's memory image, or a Disk BASIC disk",
        basicImageFormats: ["bin", "dsk"],
        dos: false,
        choices: [
            {
                option: "ramKilobytes",
                label: "Memory",
                values: [
                    { label: "64 KB", value: 64 },
                    { label: "48 KB", value: 48 },
                    { label: "32 KB", value: 32 },
                    { label: "16 KB", value: 16 },
                    { label: "4 KB", detail: "As the first Altairs shipped", value: 4 }
                ],
                default: 64
            },
            {
                option: "console",
                label: "Terminal",
                values: [
                    { label: "On the 88-2SIO", detail: "Ports $10 and $11; 4.0 BASICs with the switches down", value: "2sio" },
                    { label: "On the 88-SIO", detail: "Ports $00 and $01; 4K BASIC 3.2 with the switches down", value: "sio" }
                ],
                default: "2sio"
            },
            {
                option: "terminal",
                label: "Display",
                values: [
                    { label: "Glass terminal", detail: "A Lear Siegler ADM-3A, 80 by 24", value: "glass" },
                    { label: "Teletype", detail: "A Model 33 that prints on paper, 10 characters a second", value: "teletype" },
                    { label: "Teletype, full speed", detail: "A Model 33 as fast as the glass terminal", value: "teletypeFast" }
                ],
                default: "glass"
            },
            {
                option: "upperCase",
                label: "Caps lock",
                values: [
                    { label: "Off", value: false },
                    { label: "On", detail: "Letters type as capitals, as Altair BASIC needs", value: true }
                ],
                default: false
            },
            {
                option: "diskController",
                label: "Disk controller",
                values: [
                    { label: "None", value: false },
                    { label: "88-DCDD", detail: "Four 8-inch drives, with DBL at $FF00 to boot drive 0", value: true },
                    { label: "88-MDS Minidisk", detail: "Four 5.25-inch drives, with MDBL at $FF00 to boot drive 0", value: "minidisk" },
                    {
                        label: "North Star MDS-A",
                        detail: "Three 5.25-inch drives, with its own PROM at $E900 to boot the first",
                        value: northStarController
                    }
                ],
                default: false
            },
            {
                option: "startProm",
                label: "Starts at",
                values: [
                    { label: "Automatic", detail: "The disk controller's PROM, MBL with a tape alone, or empty RAM", value: "auto" },
                    { label: "DBL", detail: "MITS's 8-inch disk boot loader, at $FF00", value: "dbl" },
                    { label: "DBL 3.3", detail: "DBL's early version, at $FF00, which does not wait for a disk in drive 0", value: "dbl33" },
                    { label: "MDBL", detail: "MITS's Minidisk boot loader, at $FF00", value: "mdbl" },
                    { label: "MBL", detail: "MITS's tape loader, at $FE00, with the switches set for the 88-ACR", value: "mbl" },
                    { label: "HDBL's monitor", detail: "The Turnkey Module's monitor in hexadecimal, at $FD00: M shows memory and J runs it", value: "hdbl" }
                ],
                default: "auto"
            },
            ...c700Printing
        ]
    },
    // The IMSAI has no ROM either: it runs empty RAM, IMSAI's software, a launched source or program, or a disk.
    {
        id: "imsai",
        label: "IMSAI 8080",
        detail: "8080, a terminal on the SIO 2, the front panel, FIF 8-inch disks and 64 KB",
        configuration: { machine: "imsai" },
        // The FIF, which a launch with disks fits, puts a loader for drive 0 in the RAM.
        diskFormats: ["dsk", "img", "imd", "dmk", "td0", "hfe", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [
            {
                option: "software",
                label: "Software",
                values: [
                    { label: "None", detail: "Empty RAM, or the disk in drive 0", value: "none" },
                    { label: "SCS-1", detail: "IMSAI's monitor, editor and assembler", value: "scs1" },
                    { label: "4K BASIC", detail: "Type NEW first", value: "basic4k" },
                    { label: "8K BASIC", detail: "Type NEW first", value: "basic8k" },
                    { label: "9K BASIC", detail: "With a line editor and a cassette; type NEW first", value: "basic9k" }
                ],
                default: "none"
            },
            {
                option: "ramKilobytes",
                label: "Memory",
                values: [
                    { label: "64 KB", value: 64 },
                    { label: "48 KB", value: 48 },
                    { label: "32 KB", value: 32 },
                    { label: "16 KB", value: 16 },
                    { label: "4 KB", detail: "One RAM 4A board", value: 4 }
                ],
                default: 64
            },
            {
                option: "upperCase",
                label: "Caps lock",
                values: [
                    { label: "Off", value: false },
                    { label: "On", detail: "Letters type as capitals, as IMSAI's BASICs need", value: true }
                ],
                default: false
            },
            {
                option: "diskController",
                label: "Disk controller",
                values: [
                    { label: "None", value: false },
                    { label: "FIF", detail: "Four 8-inch drives; a disk in drive 0 boots", value: true }
                ],
                default: false
            },
            {
                option: "vio",
                label: "Screen",
                values: [
                    { label: "Terminal", value: false },
                    { label: "VIO-C", detail: "IMSAI's video board, with the terminal as its keyboard, on channel B for CP/M 2.2", value: true }
                ],
                default: false
            },
            {
                option: "terminalPort",
                label: "Terminal's port",
                values: [
                    { label: "Channel A", value: "a" },
                    { label: "Channel B", detail: "Where CP/M 2.2 reads its keyboard with a VIO-C", value: "b" }
                ],
                default: "a"
            },
            ...lifPrinting
        ]
    },
    // The Processor Technology Sol-20 and Sol-10: SOLOS builds from Solos.asm without dumps; other personality modules load from romDirectory or RETROCORE_SOL_ROMS.
    {
        id: "sol20",
        label: "Processor Technology Sol-20",
        detail: "8080A at 2.045 MHz, 64x16 video, CUTS cassette recorders, five S-100 slots and 48 KB",
        configuration: { machine: "sol", model: "sol20" },
        diskFormats: ["nsi", "raw"],
        tapeFormats: ["wav", "svt", "ent"],
        tapeOption: "cassette1",
        basicDialects: [],
        dos: false,
        choices: [solPersonality, solRam, solDiskController, ...solCommonChoices]
    },
    {
        id: "sol10",
        label: "Processor Technology Sol-10",
        detail: "8080A at 2.045 MHz, 64x16 video, CUTS cassette recorders and onboard 1 KB system RAM",
        configuration: { machine: "sol", model: "sol10" },
        diskFormats: [],
        tapeFormats: ["wav", "svt", "ent"],
        tapeOption: "cassette1",
        basicDialects: [],
        dos: false,
        choices: [solPersonality, ...solCommonChoices]
    },
    // The Model 400 is a bare board with a serial terminal: reset starts OSI's monitor, its PROM a dump from
    // romDirectory (or RETROCORE_OSI_ROMS) or the SDK's build, and a launched source or program runs from its 1 KB.
    {
        id: "osi400-6502",
        label: "OSI Model 400 (6502)",
        detail: "6502, the 65A serial monitor, an ACIA terminal and 1 KB",
        configuration: { machine: "osi400", model: "6502" },
        diskFormats: [],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [
            {
                option: "bootProm",
                label: "Second PROM",
                values: [
                    { label: "None", detail: "The 65A answers $FF00 too", value: false },
                    { label: "H/D/M boot", detail: "At $FF00: H jumps to $FD00, D boots the floppy, any other key starts the monitor", value: true }
                ],
                default: false
            },
            {
                option: "pia",
                label: "PIA",
                values: [{ label: "None", value: false }, { label: "MC6821 at $FD00", value: true }],
                default: false
            }
        ]
    },
    {
        id: "osi400-6800",
        label: "OSI Model 400 (6800)",
        detail: "6800, the 68A serial monitor, an ACIA terminal and 1 KB",
        configuration: { machine: "osi400", model: "6800" },
        diskFormats: [],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [
            {
                option: "monitor",
                label: "Monitor",
                values: [
                    { label: "68A 8K", detail: "At $FE00", value: "68a" },
                    { label: "68A2", detail: "The same monitor at $FF00", value: "68a2" }
                ],
                default: "68a"
            },
            {
                option: "pia",
                label: "PIA",
                values: [{ label: "None", value: false }, { label: "MC6821 at $FD00", value: true }],
                default: false
            }
        ]
    },
    // The Kaypro II boots CP/M 2.2 from drive A, with its monitor ROM a dump or the SDK's build, as the launch's
    // roms option chooses.
    {
        id: "kaypro2",
        label: "Kaypro II",
        detail: "Z80 at 2.5 MHz, 64 KB, 80x24 and two drives, running CP/M 2.2",
        configuration: { machine: "kaypro2" },
        diskFormats: ["img", "dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: ["mbasic"],
        // CP/M boots from drive A and the launch types MBASIC at its prompt, so the disk must have both.
        basicDisk: "A CP/M system disk with MBASIC.COM",
        dos: false,
        choices: [...printing, kayproSound]
    },
    {
        id: "kaypro4",
        label: "Kaypro 4",
        detail: "The Kaypro II of 1983 with double-sided drives: 390 KB a disk, running CP/M 2.2",
        configuration: { machine: "kaypro2", model: "4" },
        diskFormats: ["img", "dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: ["mbasic"],
        basicDisk: "A CP/M system disk with MBASIC.COM",
        dos: false,
        choices: [...printing, kayproSound]
    },
    // The Apple IIgs runs MAME's dumps of its ROMs and its keyboard microcontroller's firmware, from romDirectory (or
    // RETROCORE_IIGS_ROMS, or the cache's apple2gs-roms/extract), or the SDK's build of them. A disk goes in the disk port's
    // first drive of its size, and a larger ProDOS volume in the Retrocore Block Controller in slot 7.
    {
        id: "apple2gs",
        label: "Apple IIgs (ROM 01)",
        detail: "65C816 at 2.8 MHz, 4.25 MB, Super Hi-Res, the Ensoniq 5503, a mouse and 3.5-inch and 5.25-inch drives",
        configuration: { machine: "apple2gs", model: "rom01" },
        diskFormats: iigsDisks,
        diskOption: "diskImage",
        tapeFormats: [],
        basicDialects: ["applesoft"],
        dos: false,
        choices: [iigsRam(256), uniDisks(4), ...iigsPrinting, gamePort, iigsSound]
    },
    {
        id: "apple2gs-rom03",
        label: "Apple IIgs (ROM 03)",
        detail: "The 1989 logic board: 65C816 at 2.8 MHz, 5.125 MB and Super Hi-Res",
        configuration: { machine: "apple2gs", model: "rom03" },
        diskFormats: iigsDisks,
        diskOption: "diskImage",
        tapeFormats: [],
        basicDialects: ["applesoft"],
        dos: false,
        choices: [iigsRam(1152), uniDisks(4), ...iigsPrinting, gamePort, iigsSound]
    },
    // The Lisa 2 runs MAME's dumps of its ROMs, from romDirectory (or RETROCORE_LISA_ROMS, or the cache's lisa-roms/extract),
    // or the SDK's build of them, and boots its 400K floppy, a DiskCopy 4.2 image, or the ProFile image a launch's profile option gives.
    {
        id: "lisa",
        label: "Apple Lisa 2",
        detail: "68000 at 5 MHz, 1 MB, a 720x364 screen, a 400K floppy drive and a ProFile",
        configuration: { machine: "lisa" },
        diskFormats: ["image", "dc42", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [lisaSound, lisaProFile]
    },
    // The Macintosh 128K, 512K, 512K enhanced, Plus, SE, SE FDHD and Classic run MAME's dumps of their ROMs, from
    // romDirectory (or RETROCORE_MAC_ROMS, or the cache's mac-roms/extract), or the SDK's build.
    // A disk is a DiskCopy 4.2 or raw image, in the internal drive, of a 400K disk, on the 512K enhanced and later an
    // 800K one too, and on the SE FDHD and the Classic a 720K or 1.4 MB one.
    {
        id: "mac128k",
        label: "Macintosh 128K",
        detail: "68000 at 7.8336 MHz, 128 KB, a 512x342 screen, a mouse and a 400K floppy drive",
        configuration: { machine: "mac128k" },
        diskFormats: ["dc42", "image", "img", "dsk", "moof", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [macDrive, ...macPrinting, macLocalTalk, macSound]
    },
    {
        id: "mac512k",
        label: "Macintosh 512K",
        detail: "68000 at 7.8336 MHz, 512 KB, a 512x342 screen, a mouse and a 400K floppy drive",
        configuration: { machine: "mac512k" },
        diskFormats: ["dc42", "image", "img", "dsk", "moof", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [macDrive, ...macPrinting, macLocalTalk, macSound]
    },
    {
        id: "mac512ke",
        label: "Macintosh 512K enhanced",
        detail: "The 512K of 1986 with the Plus's 128K ROM and an 800K floppy drive",
        configuration: { machine: "mac512k", model: "512ke" },
        diskFormats: ["dc42", "image", "img", "dsk", "moof", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [macPlusDrive, ...macPrinting, macLocalTalk, macSound]
    },
    {
        id: "macplus",
        label: "Macintosh Plus",
        detail: "68000 at 7.8336 MHz, 1 to 4 MB, a 512x342 screen, a mouse, an 800K floppy drive and SCSI hard disks",
        configuration: { machine: "macplus" },
        diskFormats: ["dc42", "image", "img", "dsk", "moof", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [macPlusRam, macPlusDrive, ...macPrinting, macLocalTalk, macSound]
    },
    {
        id: "macse",
        label: "Macintosh SE",
        detail: "68000 at 7.8336 MHz, 1 to 4 MB, a 512x342 screen, ADB, 800K floppy drives and SCSI hard disks",
        configuration: { machine: "macse" },
        diskFormats: ["dc42", "image", "img", "dsk", "moof", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [macPlusRam, macSEDrive, macPlusDrive, ...macPrinting, macLocalTalk, macSound]
    },
    {
        id: "macsefdhd",
        label: "Macintosh SE FDHD",
        detail: "The SE of 1989 with a SWIM and 1.4 MB floppy drives",
        configuration: { machine: "macse", model: "fdhd" },
        diskFormats: ["dc42", "image", "img", "dsk", "moof", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [macPlusRam, macFdhdUpperDrive, macFdhdDrive, ...macPrinting, macLocalTalk, macSound]
    },
    // The SDK's build of the Macintosh Classic's ROM has no startup disk in it, which MAME's dump has.
    {
        id: "macclassic",
        label: "Macintosh Classic",
        detail: "The 1990 model with a 1.4 MB floppy drive and a screen whose brightness software sets, on MAME's macclasc ROM set or the SDK's build",
        configuration: { machine: "macse", model: "classic" },
        diskFormats: ["dc42", "image", "img", "dsk", "moof", "a2r", "scp", "raw"],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [macPlusRam, macFdhdDrive, ...macPrinting, macLocalTalk, macSound]
    },
    // The ColecoVision runs MAME's dump of OS7, from romDirectory (or RETROCORE_COLECO_ROMS, or the cache's coleco-roms/extract),
    // or with no folder named and none in the cache the SDK's build, NTSC or PAL. A cartridge starts in
    // its slot; typed digits, * and # press the first controller's keypad.
    {
        id: "colecovision",
        label: "ColecoVision",
        detail: "Z80 at 3.58 MHz, 1 KB, the TMS9928A's 256x192 screen and sprites, the SN76489A and two controllers",
        configuration: { machine: "colecovision" },
        diskFormats: [],
        tapeFormats: [],
        basicDialects: [],
        cartridgeFormats: ["col", "rom", "bin"],
        dos: false,
        choices: [colecoVideo, colecoExpansion, colecoSound]
    },
    // The Adam runs MAME's dumps of SmartWriter and EOS (revision 57), OS7 and the 6801s' firmware, from romDirectory
    // (or RETROCORE_COLECO_ROMS, or the cache's coleco-roms/extract), or with no folder named and none in the cache (or
    // with roms: sdk) the SDK's build of them all, and starts SmartWriter, or a cartridge's game.
    {
        id: "adam",
        label: "Coleco Adam",
        detail: "Z80 at 3.58 MHz, 64 KB, the TMS9928A's 256x192 screen, the SN76489A, a keyboard and SmartWriter",
        configuration: { machine: "adam" },
        diskFormats: ["dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["ddp"],
        tapeOption: "dataPack1",
        basicDialects: ["smartbasic"],
        // EOS boots SmartBASIC from the first Data Pack drive, and the launch puts the program in once it is running.
        basicTape: "SmartBASIC's Data Pack",
        cartridgeFormats: ["col", "rom", "bin"],
        dos: false,
        choices: [adamExpander, adamSound]
    },
    // The Alto II XM runs its microcode from the SDK's ROM sources and boots the Diablo pack in drive 0, as its boot
    // button does, unless keys held then (altoBoot) pick another place; with no pack it waits for one.
    {
        id: "alto",
        label: "Xerox Alto II",
        detail: "Microcoded, a 170 ns cycle, 256K words (the XM), a 606x808 screen, a mouse, a keyboard and Diablo disk drives",
        configuration: { machine: "alto" },
        diskFormats: ["dsk", "dsk44"],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        programs: false,
        choices: [altoDrives, altoTridents, altoControlStore, altoEthernet, altoBoot, altoPrinter]
    },
    // The Alto I has its own ROM0, from the SDK's source, and no other control store.
    {
        id: "alto1",
        label: "Xerox Alto I",
        detail: "The Alto of 1973: microcoded, a 170 ns cycle, 64K words, the Alto II's screen, mouse, keyboard and disk drives",
        configuration: { machine: "alto", model: "alto1" },
        diskFormats: ["dsk", "dsk44"],
        tapeFormats: [],
        basicDialects: [],
        dos: false,
        programs: false,
        choices: [altoDrives, altoTridents, altoEthernet, altoBoot, altoPrinter, altoMusic]
    },
    // The TI-99/4A runs MAME's dumps of its console ROM and GROMs, from romDirectory (or RETROCORE_TI99_ROMS, or the
    // cache's ti99-roms/extract), else the SDK's build of them. A cartridge, a .rpk or a ROM image from >6000 (8 KB a
    // bank), goes in the cartridge port, a .wav tape in CS1, a sector dump or DMK disk in DSK1 of
    // the disk controller card, and the expansion box's memory card or the console's own 32K if chosen. A program loads
    // in the scratchpad at >8300, or with either at >A000.
    {
        id: "ti99-4a",
        label: "TI-99/4A",
        detail: "TMS 9900 at 3 MHz, 256 bytes of scratchpad, the TMS9918A's 256x192 screen, the SN76489 and a keyboard",
        configuration: { machine: "ti99-4a" },
        diskFormats: ["dsk", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["wav"],
        tapeOption: "cassette1",
        cartridgeFormats: ["rpk", "bin"],
        basicDialects: ["tibasic", "tiextendedbasic"],
        dos: false,
        choices: [ti99Video, ti99Expansion, ti99DiskController, ti99Rs232, ...cardPrinting, ti99Pcode, ti99Speech, ti99ExtendedBasic, ti99Sound]
    },
    {
        id: "ti99-4qi",
        label: "TI-99/4QI",
        detail: "The TI-99/4A of 1983, whose menu leaves out cartridges of ROM alone",
        configuration: { machine: "ti99-4a", model: "99-4qi" },
        diskFormats: ["dsk", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["wav"],
        tapeOption: "cassette1",
        cartridgeFormats: ["rpk", "bin"],
        basicDialects: ["tibasic", "tiextendedbasic"],
        dos: false,
        choices: [ti99Video, ti99Expansion, ti99DiskController, ti99Rs232, ...cardPrinting, ti99Pcode, ti99Speech, ti99ExtendedBasic, ti99Sound]
    },
    // No project targets the 99/4.
    {
        id: "ti99-4",
        label: "TI-99/4",
        detail: "The first of 1979: a 40-key keyboard, the TMS9918 and Equation Calculator in its menu",
        configuration: { machine: "ti99-4a", model: "99-4" },
        diskFormats: ["dsk", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["wav"],
        tapeOption: "cassette1",
        cartridgeFormats: ["rpk", "bin"],
        basicDialects: ["tibasic", "tiextendedbasic"],
        dos: false,
        programs: false,
        choices: [ti99Expansion, ti99DiskController, ti99Rs232, ...cardPrinting, ti99Pcode, ti99Speech, ti99ExtendedBasic, ti99Sound]
    },
    // The MSX: MAME's svi728 set, or without it the SDK's build. Its tapes load at BASIC's prompt.
    {
        id: "msx",
        label: "Spectravideo SVI-728 (MSX)",
        detail: "Z80 at 3.58 MHz, MSX BASIC 1.0, 64 KB, the TMS9918A's 256x192 screen and the AY-3-8910",
        configuration: { machine: "msx" },
        diskFormats: ["dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        cartridgeFormats: ["rom", "bin"],
        basicDialects: ["msx"],
        dos: false,
        choices: [ti99Video, msxDisk, ...printing, msxSound]
    },
    // Yamaha's music computer: MAME's yis503f and msx_cart_sfg05 sets or the SDK's builds of them.
    {
        id: "cx5m",
        label: "Yamaha CX5M (MSX)",
        detail: "Z80 at 3.58 MHz, MSX BASIC 1.0, 32 KB, a 256x192 screen and an FM synthesizer with a music keyboard and MIDI",
        configuration: { machine: "msx", model: "cx5m" },
        diskFormats: ["dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        cartridgeFormats: ["rom", "bin"],
        basicDialects: ["msx"],
        dos: false,
        choices: [cx5mVideo, cx5mFmUnit, msxDisk, ...printing, cx5mSound]
    },
    // The first MSX2: MAME's nms8250 set, or without it the SDK's build.
    {
        id: "nms8250",
        label: "Philips NMS 8250 (MSX2)",
        detail: "Z80 at 3.58 MHz, MSX BASIC 2.1, 128 KB, the V9938's 512x212 and 256-color screens and two disk drives",
        configuration: { machine: "msx", model: "nms8250" },
        diskFormats: ["dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        cartridgeFormats: ["rom", "bin"],
        basicDialects: ["msx"],
        dos: false,
        choices: [...printing, msxSound]
    },
    // The first MSX2+: MAME's fsa1wx set, or without it the SDK's build, which has no built-in programs.
    {
        id: "fsa1wx",
        label: "Panasonic FS-A1WX (MSX2+)",
        detail: "Z80 at 3.58 MHz, MSX BASIC 3.0, 64 KB, the V9958's 19,268 colors, FM music and a disk drive",
        configuration: { machine: "msx", model: "fsa1wx" },
        diskFormats: ["dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cas", "wav"],
        cartridgeFormats: ["rom", "bin"],
        basicDialects: ["msx"],
        dos: false,
        choices: [msxProgramSwitch, ...printing, msxPlusSound]
    },
    // The first MSX turbo R: MAME's fsa1st set, or without it the SDK's build, as the FS-A1WX. It has no cassette port.
    {
        id: "fsa1st",
        label: "Panasonic FS-A1ST (MSX turbo R)",
        detail: "R800 at 7.16 MHz and Z80, MSX BASIC 4.0, 256 KB, the V9958, FM music, PCM sound and a disk drive",
        configuration: { machine: "msx", model: "fsa1st" },
        diskFormats: ["dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: [],
        cartridgeFormats: ["rom", "bin"],
        basicDialects: ["msx"],
        dos: false,
        choices: [msxProgramSwitch, ...printing, msxTurboSound]
    },
    // The Spectrum: MAME's spectrum set, or without it the SDK's build, as with the models after it. Its tapes load at BASIC's prompt.
    {
        id: "spectrum",
        label: "ZX Spectrum 48K",
        detail: "Z80 at 3.5 MHz, Sinclair BASIC, 48 KB and a 256x192 screen in 8 colors, bright or not",
        configuration: { machine: "spectrum" },
        diskFormats: ["mdr"],
        diskOption: "microdrives",
        tapeFormats: ["tzx", "tap", "wav"],
        cartridgeFormats: ["rom", "bin"],
        executableFormats: ["z80", "sna"],
        basicDialects: ["spectrum"],
        dos: false,
        choices: [spectrumJoystick, interface1, ...spectrumPrinting, spectrumSound]
    },
    {
        id: "spectrum16",
        label: "ZX Spectrum 16K",
        detail: "The smaller model, with 16 KB",
        configuration: { machine: "spectrum", model: "16k" },
        diskFormats: ["mdr"],
        diskOption: "microdrives",
        tapeFormats: ["tzx", "tap", "wav"],
        cartridgeFormats: ["rom", "bin"],
        executableFormats: ["z80", "sna"],
        basicDialects: ["spectrum"],
        dos: false,
        choices: [spectrumJoystick, interface1, ...spectrumPrinting, spectrumSound]
    },
    // MAME's spec128 and specpls2 sets. A tape loads from the menu's Tape Loader.
    {
        id: "spectrum128",
        label: "ZX Spectrum 128",
        detail: "Z80 at 3.55 MHz, 128 BASIC and 48 BASIC, 128 KB and the AY-3-8912's sound",
        configuration: { machine: "spectrum", model: "128k" },
        diskFormats: ["mdr"],
        diskOption: "microdrives",
        tapeFormats: ["tzx", "tap", "wav"],
        cartridgeFormats: ["rom", "bin"],
        executableFormats: ["z80", "sna"],
        basicDialects: [],
        dos: false,
        choices: [spectrumJoystick, interface1, ...spectrumPrinting, spectrum128Sound]
    },
    {
        id: "spectrumplus2",
        label: "ZX Spectrum +2",
        detail: "Amstrad's grey one: the 128 with two joystick ports",
        configuration: { machine: "spectrum", model: "plus2" },
        diskFormats: ["mdr"],
        diskOption: "microdrives",
        tapeFormats: ["tzx", "tap", "wav"],
        cartridgeFormats: ["rom", "bin"],
        executableFormats: ["z80", "sna"],
        basicDialects: [],
        dos: false,
        choices: [plus2Joystick, interface1, ...spectrumPrinting, spectrum128Sound]
    },
    // MAME's specpl2a and specpls3 sets. Their menu's Loader starts the disk in drive A, or without one loads a tape.
    {
        id: "spectrumplus2a",
        label: "ZX Spectrum +2A",
        detail: "Amstrad's black one: +3 BASIC, more ways to page the RAM and a printer port",
        configuration: { machine: "spectrum", model: "plus2a" },
        diskFormats: [],
        tapeFormats: ["tzx", "tap", "wav"],
        executableFormats: ["z80", "sna"],
        basicDialects: [],
        dos: false,
        choices: [plus2Joystick, ...printing, spectrum128Sound]
    },
    {
        id: "spectrumplus3",
        label: "ZX Spectrum +3",
        detail: "The +2A with +3DOS and 3-inch disk drives",
        configuration: { machine: "spectrum", model: "plus3" },
        diskFormats: ["dsk", "ipf", "dmk", "imd", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["tzx", "tap", "wav"],
        executableFormats: ["z80", "sna"],
        basicDialects: [],
        dos: false,
        choices: [plus2Joystick, ...printing, spectrum128Sound]
    },
    // The ZX81, the ZX80 and Timex's models: MAME's sets, or the SDK's build of them.
    {
        id: "zx81",
        label: "Sinclair ZX81",
        detail: "Z80 at 3.25 MHz, which makes the 32x24 black and white screen itself, 8K BASIC and 1 or 16 KB",
        configuration: { machine: "zx81" },
        diskFormats: [],
        tapeFormats: ["tzx", "p", "p81", "wav"],
        executableFormats: ["p", "p81"],
        basicDialects: ["zx81"],
        dos: false,
        choices: [zx81Ram, ...zxPrinting]
    },
    {
        id: "zx80",
        label: "Sinclair ZX80",
        detail: "The first one, with 4K BASIC and no picture while a program runs",
        configuration: { machine: "zx81", model: "zx80" },
        diskFormats: [],
        tapeFormats: ["tzx", "o", "wav"],
        executableFormats: ["o"],
        basicDialects: [],
        dos: false,
        choices: [zx81Ram]
    },
    {
        id: "ts1000",
        label: "Timex Sinclair 1000",
        detail: "The ZX81 for America, with 2 or 16 KB",
        configuration: { machine: "zx81", model: "ts1000" },
        diskFormats: [],
        tapeFormats: ["tzx", "p", "p81", "wav"],
        executableFormats: ["p", "p81"],
        basicDialects: ["zx81"],
        dos: false,
        choices: [ts1000Ram, ...zxPrinting]
    },
    {
        id: "ts1500",
        label: "Timex Sinclair 1500",
        detail: "The TS1000 with 16 KB inside and a better keyboard",
        configuration: { machine: "zx81", model: "ts1500" },
        diskFormats: [],
        tapeFormats: ["tzx", "p", "p81", "wav"],
        executableFormats: ["p", "p81"],
        basicDialects: ["zx81"],
        dos: false,
        choices: [...zxPrinting]
    },
    // The Jupiter Ace: MAME's jupace set, or the SDK's build of it.
    {
        id: "jupiterace",
        label: "Jupiter Ace",
        detail: "Z80 at 3.25 MHz with FORTH in place of BASIC, a 32x24 white on black screen and 3 to 51 KB",
        configuration: { machine: "jupiterace" },
        diskFormats: [],
        tapeFormats: ["tap", "tzx", "wav"],
        executableFormats: ["ace"],
        basicDialects: [],
        dos: false,
        choices: [aceRam, aceSound]
    },
    // The Amstrad CPC: MAME's cpc464, cpc664 and cpc6128 sets, or the SDK's build of them.
    {
        id: "cpc464",
        label: "Amstrad CPC 464",
        detail: "Z80 at 4 MHz, Locomotive BASIC 1.0, 64 KB, 27 colors, the AY-3-8912 and a cassette recorder",
        configuration: { machine: "cpc", model: "464" },
        diskFormats: ["dsk", "ipf", "dmk", "imd", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cdt", "tzx", "wav"],
        basicDialects: ["locomotive"],
        dos: false,
        choices: [cpcDisks, ...printing, cpcSound]
    },
    {
        id: "cpc664",
        label: "Amstrad CPC 664",
        detail: "The 464 with a 3-inch disk drive in place of the recorder, and Locomotive BASIC 1.1",
        configuration: { machine: "cpc", model: "664" },
        diskFormats: ["dsk", "ipf", "dmk", "imd", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cdt", "tzx", "wav"],
        basicDialects: ["locomotive"],
        dos: false,
        choices: [...printing, cpcSound]
    },
    {
        id: "cpc6128",
        label: "Amstrad CPC 6128",
        detail: "The 664 with 128 KB, which runs CP/M Plus",
        configuration: { machine: "cpc" },
        diskFormats: ["dsk", "ipf", "dmk", "imd", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["cdt", "tzx", "wav"],
        basicDialects: ["locomotive"],
        dos: false,
        choices: [...printing, cpcSound]
    },
    // The IBM PC, on the ROM library's ROMs. It starts PC DOS from a disk, and without one Cassette BASIC, which loads
    // from a tape.
    {
        id: "ibmpc",
        label: "IBM PC",
        detail: "8088 at 4.77 MHz, 640 KB, a CGA, an EGA, a VGA or an MDA, Cassette BASIC and PC DOS",
        configuration: { machine: "ibmpc" },
        diskFormats: ["img", "ima", "imd", "td0", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["wav"],
        cartridgeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [pcRam, pcAdapter, pcCgaVersion, pcEgaMonitor, pcEgaMemory, pcVgaMonitor, pcDrives, ...printing, pcSerialPort, pcSoundCard, pcMidiCard, pcMidiOut, pcSound]
    },
    // The PC XT, on the ROM library's ROMs. It has no cassette port.
    {
        id: "ibmpcxt",
        label: "IBM PC XT",
        detail: "8088 at 4.77 MHz, 640 KB, hard disks, a CGA, an EGA, a VGA or an MDA, Cassette BASIC and PC DOS",
        configuration: { machine: "ibmpc", model: "5160" },
        diskFormats: ["img", "ima", "imd", "td0", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: [],
        cartridgeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [xtBios, xtRam, pcAdapter, pcCgaVersion, pcEgaMonitor, pcEgaMemory, pcVgaMonitor, xtDrives, xtHardDisk, ...printing, pcSerialPort, pcSoundCard, pcMidiCard, pcMidiOut, pcSound]
    },
    // The PC AT, on the ROM library's ROMs.
    {
        id: "ibmpcat",
        label: "IBM PC AT",
        detail: "80286 at 6 or 8 MHz, 640 KB and extended memory, a CGA, an EGA, a VGA or an MDA, 1.2 MB diskettes, fixed disks and PC DOS",
        configuration: { machine: "ibmpc", model: "5170" },
        diskFormats: ["img", "ima", "imd", "td0", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: [],
        cartridgeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [atClock, atRam, atExtended, pcAdapter, pcCgaVersion, pcEgaMonitor, pcEgaMemory, pcVgaMonitor, atDrives, ...printing, pcSerialPort, pcSoundCard, pcMidiCard, pcMidiOut, pcSound]
    },
    // A clone of the PC AT, always on the SDK's build of the ROMs, but for a biosImage.
    {
        id: "clone286",
        label: "286 clone",
        detail: "A PC AT as other makers built it later: an 80286 at 12 to 25 MHz, with its cards at 8 MHz, 3.5-inch diskettes and hard disks of any size",
        configuration: { machine: "ibmpc", model: "clone286" },
        diskFormats: ["img", "ima", "imd", "td0", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: [],
        cartridgeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [cloneClock, cloneBios, atRam, atExtended, pcAdapter, pcCgaVersion, pcEgaMonitor, pcEgaMemory, pcVgaMonitor, cloneDrives, ...printing, pcSerialPort, pcSoundCard, pcMidiCard, pcMidiOut, pcSound]
    },
    // The PCjr: MAME's ibmpcjr set, or without it the SDK's build of the same ROMs. It starts a cartridge, PC DOS from a disk,
    // or Cassette BASIC.
    {
        id: "pcjr",
        label: "IBM PCjr",
        detail: "8088 at 4.77 MHz, 128 KB, 16 colors at 320x200, three voices of sound, two cartridge slots and Cassette BASIC",
        configuration: { machine: "pcjr" },
        diskFormats: ["img", "ima", "imd", "td0", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: ["wav"],
        cartridgeFormats: ["rom", "bin"],
        basicDialects: [],
        dos: false,
        choices: [pcjrRam, pcjrDrive, ...printing, pcjrSound]
    },
    // The Tandy 1000s: MAME's t1000 and t1000sx sets, or without them the SDK's build of the same ROMs. They start MS-DOS from a disk.
    {
        id: "tandy1000",
        label: "Tandy 1000",
        detail: "8088 at 4.77 MHz, 640 KB, CGA's modes and 16 colors at 320x200, three voices of sound, and MS-DOS",
        configuration: { machine: "tandy1000" },
        diskFormats: ["img", "ima", "imd", "td0", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: [],
        cartridgeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [tandyRam, tandyDrives, tandyHardDisk, ...printing, pcSerialPort, pcSoundCard, pcMidiCard, pcMidiOut, tandySound]
    },
    {
        id: "tandy1000sx",
        label: "Tandy 1000 SX",
        detail: "The 1000 of 1986: an 8088 at 7.16 or 4.77 MHz and DMA on the main board",
        configuration: { machine: "tandy1000", model: "1000sx" },
        diskFormats: ["img", "ima", "imd", "td0", "dmk", "hfe", "a2r", "scp", "raw"],
        tapeFormats: [],
        cartridgeFormats: [],
        basicDialects: [],
        dos: false,
        choices: [tandyRam, tandyAdapter, pcVgaMonitor, tandyDrives, tandyHardDisk, ...printing, pcSerialPort, pcSoundCard, pcMidiCard, pcMidiOut, tandySound]
    }
];

/** Finds a machine by its id. */
export function machineById(id: string): Machine | undefined {
    return machines.find(machine => machine.id === id);
}

/**
 * A launch configuration that starts a machine as it is: booting, with the debug host packaged with the extension and
 * the SDK's ROMs where available.
 */
export function launchConfiguration(machine: Machine, name = `${machine.label} (Retrocore)`): Record<string, unknown> {
    return { type: "retrocore", request: "launch", name, ...machine.configuration, stopOnEntry: false };
}

// The models a launch option names, as the debug host reads them, by machine: an alias, or none for its default.
const models: Record<string, Record<string, string>> = {
    apple2: { "": "iie-enhanced", enhanced: "iie-enhanced", original: "iie" },
    apple3: { iii: "" },
    coco: { "": "coco2" },
    dragon: { "": "dragon64" },
    pet: { "": "pet2001-basic2" },
    apple2gs: { "": "rom01" },
    bbc: { "": "bbcb" },
    atari800: { "": "atari800" },
    osi400: { "": "6502" },
    sol: { "": "sol20", "sol-20": "sol20", "20": "sol20", "sol-10": "sol10", "10": "sol10" },
    mac512k: { "512k": "" },
    "ti99-4a": { "99-4a": "" },
    msx: { svi728: "" },
    spectrum: { "48k": "" },
    zx81: { zx81: "" },
    cpc: { "6128": "" },
    ibmpc: { "5150": "" },
    tandy1000: { "1000": "" },
    atarist: { st: "" },
    kaypro2: { "2": "", kaypro2: "", kaypro4: "4" },
    alto: { alto2: "" },
    "trs80-model3": { "": "3", III: "3", model3: "3", model4: "4", "4P": "4p", model4p: "4p" },
    "trs80-model2": { "": "2", II: "2", model2: "2", model12: "12", "16b": "16", "6000": "16", model16: "16" },
    "trs80-model100": { "": "100", m100: "100", model100: "100", t102: "102", tandy102: "102" }
};

// The machine names the debug host takes for another: the Model 4 is the Model III's machine, a 4 unless it says.
const machineAliases: Record<string, { machine: string; model: string }> = {
    apple2e: { machine: "apple2", model: "" },
    "trs80-model4": { machine: "trs80-model3", model: "4" }
};

/**
 * The catalog machine a launch configuration starts, as the debug host reads its machine, model and rom, so a
 * launch.json entry that leaves the model to its default is still its machine; none for a machine the catalog lacks.
 */
export function catalogMachine(configuration: Record<string, unknown>): Machine | undefined {
    const alias = machineAliases[String(configuration.machine ?? "")];
    const kind = alias?.machine ?? String(configuration.machine ?? "");
    const named = typeof configuration.model === "string" ? configuration.model : alias?.model ?? "";
    const model = models[kind]?.[named] ?? named;
    // The Model I and the Model III choose Level I or Level II BASIC by their rom.
    const roms = kind === "trs80-model1" || kind === "trs80-model3";
    const rom = roms ? String(configuration.rom ?? "level2") : "";
    return machines.find(machine => machine.configuration.machine === kind
        && (machine.configuration.model ?? "") === model
        && (!roms || (machine.configuration.rom ?? "level2") === rom));
}

/** A Color Computer launch's multiPak slots, when it has a Multi-Pak; the disk controller is then one of them. */
function multiPakSlots(configuration: Record<string, unknown>): unknown[] | undefined {
    const multiPak = configuration.multiPak;
    if (typeof multiPak !== "object" || multiPak === null) return undefined;
    const slots = (multiPak as Record<string, unknown>).slots;
    return Array.isArray(slots) ? slots : [];
}

/**
 * A Color Computer launch with its Multi-Pak's disk controller put in or taken out: put in slot 4, where the owner's
 * manual suggests, or the first free slot; unchanged when the slots are full.
 */
function withMultiPakDisk(configuration: Record<string, unknown>, slots: unknown[], fitted: boolean): Record<string, unknown> {
    const next = [...slots, null, null, null, null].slice(0, 4);
    const at = next.indexOf("diskController");
    if (fitted === at >= 0) return configuration;
    if (!fitted) {
        if (at >= 0) next[at] = null;
    } else if (at < 0) {
        const free = next[3] === null || next[3] === undefined ? 3 : next.findIndex(slot => slot === null || slot === undefined);
        if (free >= 0) next[free] = "diskController";
    }
    return { ...configuration, multiPak: { ...configuration.multiPak as Record<string, unknown>, slots: next } };
}

/** Whether a launch configuration starts with disks in its drives, which brings a disk controller with them. */
export function startsWithDisks(configuration: Record<string, unknown>): boolean {
    return Array.isArray(configuration.disks) && configuration.disks.length !== 0;
}

/** Whether a ZX Spectrum's launch starts with cartridges in its Microdrives, which brings the ZX Interface 1. */
export function startsWithMicrodrives(configuration: Record<string, unknown>): boolean {
    return Array.isArray(configuration.microdrives) && configuration.microdrives.length !== 0;
}

// An image's name as it is when it isn't compressed.
function plainName(file: string): string {
    return file.replace(/\.gz$/i, "");
}

// An image's size, which the last four bytes of a gzip file say; or undefined for a .zip file, which doesn't.
function imageSize(file: string): number | undefined {
    if (/\.zip$/i.test(file)) return undefined;
    if (!/\.gz$/i.test(file)) return statSync(file).size;
    const opened = openSync(file, "r");
    try {
        const end = Buffer.alloc(4);
        return readSync(opened, end, 0, 4, Math.max(0, fstatSync(opened).size - 4)) === 4 ? end.readUInt32LE(0) : undefined;
    } finally {
        closeSync(opened);
    }
}

/**
 * Checks whether an existing uncompressed file starts with the `HELIOS raw` signature: true if it matches, false if
 * the file exists and does not match, or undefined when the file cannot be read directly (such as a `.gz` archive or a
 * missing path).
 */
function hasHeliosSignature(file: string): boolean | undefined {
    if (file.toLowerCase().endsWith(".gz")) return undefined;
    try {
        const opened = openSync(file, "r");
        try {
            const header = Buffer.alloc(10);
            return readSync(opened, header, 0, 10, 0) === 10 && header.toString("ascii") === "HELIOS raw";
        } finally {
            closeSync(opened);
        }
    } catch {
        return undefined;
    }
}

/**
 * Checks whether an existing `.zip` archive holds a single `.raw` entry beginning with `HELIOS raw`.
 */
function isZippedHeliosRaw(file: string): boolean {
    try {
        const data = readFileSync(file);
        if (data.length < 30 || data.readUInt32LE(0) !== 0x04034B50) return false;
        // Locate End of Central Directory (EOCD) record from the tail of the archive.
        const minOffset = Math.max(0, data.length - 65_557);
        let eocd = -1;
        for (let pos = data.length - 22; pos >= minOffset; pos--) {
            if (data.readUInt32LE(pos) === 0x06054B50) {
                eocd = pos;
                break;
            }
        }
        if (eocd < 0) return false;
        const entryCount = data.readUInt16LE(eocd + 10);
        let cdOffset = data.readUInt32LE(eocd + 16);
        let rawEntry: { method: number; compSize: number; localOffset: number } | undefined;
        for (let i = 0; i < entryCount && cdOffset + 46 <= data.length; i++) {
            if (data.readUInt32LE(cdOffset) !== 0x02014B50) return false;
            const method = data.readUInt16LE(cdOffset + 10);
            const compSize = data.readUInt32LE(cdOffset + 20);
            const nameLen = data.readUInt16LE(cdOffset + 28);
            const extraLen = data.readUInt16LE(cdOffset + 30);
            const commentLen = data.readUInt16LE(cdOffset + 32);
            const localOffset = data.readUInt32LE(cdOffset + 42);
            const name = data.subarray(cdOffset + 46, cdOffset + 46 + nameLen).toString("utf8");
            cdOffset += 46 + nameLen + extraLen + commentLen;
            if (!name.toLowerCase().endsWith(".raw")) continue;
            if (rawEntry !== undefined) return false;
            rawEntry = { method, compSize, localOffset };
        }
        if (rawEntry === undefined || rawEntry.localOffset + 30 > data.length) return false;
        if (data.readUInt32LE(rawEntry.localOffset) !== 0x04034B50) return false;
        const localNameLen = data.readUInt16LE(rawEntry.localOffset + 26);
        const localExtraLen = data.readUInt16LE(rawEntry.localOffset + 28);
        const payloadStart = rawEntry.localOffset + 30 + localNameLen + localExtraLen;
        if (payloadStart + rawEntry.compSize > data.length) return false;
        const payload = data.subarray(payloadStart, payloadStart + rawEntry.compSize);
        let prefix: Buffer;
        if (rawEntry.method === 0) {
            prefix = payload.subarray(0, 10);
        } else if (rawEntry.method === 8) {
            prefix = inflateRawSync(payload.subarray(0, 512), { finishFlush: zlibConstants.Z_SYNC_FLUSH }).subarray(0, 10);
        } else {
            return false;
        }
        return prefix.length === 10 && prefix.toString("ascii") === "HELIOS raw";
    } catch {
        return false;
    }
}

/** Whether a Sol-20 launch's first disk is a Helios II image (`HELIOS raw`, directly or inside a `.zip`). */
export function startsWithHeliosDisk(configuration: Record<string, unknown>): boolean {
    const isSol20 = configuration.machine === "sol"
        && !["sol10", "sol-10", "10"].includes(String(configuration.model ?? "").toLowerCase());
    if (!isSol20 || !Array.isArray(configuration.disks)) return false;
    const first: unknown = configuration.disks.find(disk => typeof disk === "string");
    if (typeof first !== "string") return false;
    if (plainName(first).toLowerCase().endsWith(".raw")) return hasHeliosSignature(first) === true;
    if (first.toLowerCase().endsWith(".zip")) return isZippedHeliosRaw(first);
    return false;
}

/**
 * The disk controller a Sol-20 launch's disks imply, matching SolDebugTarget.ImpliedController: Helios II when the
 * first disk is a `.raw` image (or `.zip` containing one `.raw` entry) with the `HELIOS raw` signature; MDS-A-D when
 * any disk image is 179,200 bytes (single-sided double density) or more than three drives are listed; undefined when a
 * disk's format or density cannot be read here (such as a `.zip` or `.raw` whose signature cannot be checked);
 * otherwise MDS-A when any disk is present.
 */
export function solDiskControllerFor(configuration: Record<string, unknown>): typeof northStarController | typeof northStarDoubleDensityController | typeof heliosController | undefined {
    if (configuration.machine !== "sol"
        || ["sol10", "sol-10", "10"].includes(String(configuration.model ?? "").toLowerCase())
        || !Array.isArray(configuration.disks)
        || configuration.disks.length === 0) {
        return undefined;
    }
    const first: unknown = configuration.disks.find(disk => typeof disk === "string");
    if (typeof first === "string" && plainName(first).toLowerCase().endsWith(".raw")) {
        const signature = hasHeliosSignature(first);
        if (signature === true) return heliosController;
        return undefined;
    }
    if (typeof first === "string" && first.toLowerCase().endsWith(".zip") && isZippedHeliosRaw(first)) {
        return heliosController;
    }
    if (configuration.disks.length > 3) return northStarDoubleDensityController;
    let hasZip = false;
    for (const disk of configuration.disks) {
        if (typeof disk !== "string") continue;
        if (/\.zip$/i.test(disk)) {
            hasZip = true;
            continue;
        }
        try {
            if (imageSize(disk) === 179_200) return northStarDoubleDensityController;
        } catch {
            // Missing or unreadable path; keep checking remaining disks.
        }
    }
    return hasZip ? undefined : northStarController;
}

/**
 * Why a Sol-20 launch with a double-density disk or more than three drives cannot switch its disk controller to the
 * single-density MDS-A.
 */
export function solDiskRefusal(label: string, configuration: Record<string, unknown>, option: string, value: unknown): string | undefined {
    if (option !== "diskController" || configuration.machine !== "sol" || value !== northStarController) return undefined;
    return solDiskControllerFor(configuration) === northStarDoubleDensityController
        ? `${label} starts with a double-density disk or more than three drives, so it keeps the North Star MDS-A-D.`
        : undefined;
}

/** Whether an Altair or Sol-20 launch's first disk is one for North Star's controller, which the debug host then fits. */
export function startsWithNorthStarDisk(configuration: Record<string, unknown>): boolean {
    const isSol20 = configuration.machine === "sol"
        && !["sol10", "sol-10", "10"].includes(String(configuration.model ?? "").toLowerCase());
    if ((configuration.machine !== "altair" && !isSol20) || !Array.isArray(configuration.disks)) return false;
    const first: unknown = configuration.disks.find(disk => typeof disk === "string");
    return typeof first === "string" && plainName(first).toLowerCase().endsWith(".nsi");
}

/** The Altair's disk controller that takes Minidisks. */
export const minidiskController = "minidisk";

/**
 * The disk controller an Altair launch's first disk is for, which the debug host then fits: North Star's for an .nsi, and
 * otherwise MITS's 88-DCDD, or the 88-MDS for a Minidisk, whose image is smaller. Undefined with no disk, or none that is
 * there, as when a variable names it, or a .zip file, whose image the debug host goes by.
 */
export function altairDiskController(configuration: Record<string, unknown>): true | typeof minidiskController | typeof northStarController | undefined {
    if (configuration.machine !== "altair" || !Array.isArray(configuration.disks)) return undefined;
    if (startsWithNorthStarDisk(configuration)) return northStarController;
    for (const disk of configuration.disks) {
        if (typeof disk !== "string") continue;
        try {
            const size = imageSize(disk);
            if (size !== undefined) return [76_720, 76_800].includes(size) ? minidiskController : true;
        } catch {
            // The launch refuses it; another disk can still say.
        }
    }

    return undefined;
}

// The TI-99/4A's disk controller that takes hard disks.
const hardDiskController = "myarc-hfdc";

/** Whether a TI-99/4A's launch starts with hard disks, which only Myarc's controller takes. */
export function bringsHardDiskController(choice: MachineChoice, configuration: Record<string, unknown>): boolean {
    return choice.option === "diskController"
        && choice.values.some(value => value.value === hardDiskController)
        && Array.isArray(configuration.hardDisks) && configuration.hardDisks.length !== 0;
}

/** Why a TI-99/4A keeps Myarc's hard disk controller, or undefined when a change leaves its hard disks one. */
export function hardDiskRefusal(name: string, choice: MachineChoice, configuration: Record<string, unknown>, value: string | number | boolean): string | undefined {
    return bringsHardDiskController(choice, configuration) && value !== hardDiskController
        ? `${name} starts with hard disks, so it keeps Myarc's hard disk controller.`
        : undefined;
}

/** Whether a Dragon's launch names its disk controller's DOS, which fits the controller. */
export function namesDragonDos(configuration: Record<string, unknown>): boolean {
    return configuration.machine === "dragon"
        && (typeof configuration.dragonDos === "string" || typeof configuration.dosRom === "string");
}

// The disk images that a 1541 cannot read and a 1571 can: of two sides, or of MFM sectors, as other machines' CP/M disks are.
const only1571 = /\.([dg]71|imd|dmk|td0|img|ima|hfe)$/i;

/** Whether a change would give a 128 the 1541 while it starts with a disk in a drive that a 1541 cannot read. */
export function drops1571(configuration: Record<string, unknown>, option: string, value: string | number | boolean): boolean {
    return option === "diskModel" && value === "1541" && Array.isArray(configuration.disks)
        && configuration.disks.some(disk => typeof disk === "string" && only1571.test(plainName(disk)));
}

/**
 * Whether a change would give a 128 the 1541 while a saved machine's drives hold a disk that it cannot read, such as
 * one put in while it ran: the disk would be left out.
 */
export function holds1571Disk(saved: unknown, option: string, value: string | number | boolean): boolean {
    const { media, cards } = (saved ?? {}) as { media?: unknown; cards?: Record<string, unknown> };
    if (option !== "diskModel" || value !== "1541" || typeof media !== "object" || media === null) return false;
    return Object.entries(media).some(([drive, medium]) => {
        // A 1581 is a card of its own, which stays whatever the model is.
        if (cards?.[drive.replace("disk", "")] === "1581") return false;
        const path = (medium as { path?: unknown } | null)?.path;
        return typeof path === "string" && only1571.test(path);
    });
}

// The machines whose rom launch option picks Level I or Level II BASIC.
const romMachines = new Set(["trs80-model1", "trs80-model3"]);

// Whether a launch configuration is a Model I's or a Model III's, whose rom picks its BASIC.
function isRomMachine(configuration: Record<string, unknown>): boolean {
    return romMachines.has(String(configuration.machine ?? ""));
}

/** Whether a launch configuration runs Level I BASIC, on a Model I or a Model III. */
export function isLevel1(configuration: Record<string, unknown>): boolean {
    return romMachines.has(String(configuration.machine ?? "")) && configuration.rom === "level1";
}

// The ROM a Model I or Model III configuration runs, as its ROM choice's value: level1, level2, or for the Model I's
// Level II 1.2, level2-1.2.
function romValue(configuration: Record<string, unknown>): string {
    const rom = typeof configuration.rom === "string" ? configuration.rom : "level2";
    return rom === "level2" && configuration.machine === "trs80-model1" && configuration.revision === "1.2" ? "level2-1.2" : rom;
}

// Whether a Model I has its Expansion Interface: as the launch says, or by default with Level II.
function hasExpansion(configuration: Record<string, unknown>): boolean {
    return typeof configuration.expansionInterface === "boolean" ? configuration.expansionInterface : !isLevel1(configuration);
}

// Whether an IMSAI's launch starts a program from the SDK's sources.
function runsSoftware(configuration: Record<string, unknown>): boolean {
    return typeof configuration.software === "string" && configuration.software !== "none";
}

// The printers a launch connects: to the machine, also with a Macintosh's former option, imageWriter, which the debug host
// still takes, or to a Grappler+, whose printer can also be only a kind of one.
function printersOf(configuration: Record<string, unknown>): unknown[] {
    const own = configuration.printer ?? (configuration.imageWriter === true ? "imagewriter" : undefined);
    const cards: unknown[] = Array.isArray(configuration.grapplerCards) ? configuration.grapplerCards : [];
    return [
        ...(typeof own === "string" && own !== "none" ? [own] : []),
        ...cards.map(card => (card as { printer?: unknown } | null)?.printer)
            .filter(printer => printerModels.some(model => model.value === printer))
    ];
}

/** Whether a launch connects a printer, to the machine or to a Grappler+. */
export function hasPrinter(configuration: Record<string, unknown>): boolean {
    return printersOf(configuration).length > 0;
}

// Whether a choice matters with the printers that a launch connects: a printer's own only with one that has it.
function isForPrinter(choice: MachineChoice, configuration: Record<string, unknown>): boolean {
    return choice.needs !== "printer"
        || printersOf(configuration).some(printer => printer === "zxprinter"
            ? choice.option === "printerSpeed" || choice.option === "printerPaper"
            : choice.onlyPrinter === undefined || choice.onlyPrinter === printer);
}

// Whether a ZX Spectrum has a printer that goes on the ZX Interface 1's serial port, and brings the interface. The +2A and +3
// have a port of their own.
function hasInterface1Printer(configuration: Record<string, unknown>): boolean {
    return configuration.machine === "spectrum" && configuration.model !== "plus2a" && configuration.model !== "plus3"
        && printerModels.some(model => model.value === configuration.printer);
}

// Whether a choice matters with the display adapter in a launch: a CGA for an IBM PC's that doesn't say, and for a Tandy
// 1000's its own video, which has no choices.
function isForAdapter(choice: MachineChoice, configuration: Record<string, unknown>): boolean {
    return choice.onlyAdapter === undefined || choice.onlyAdapter === (configuration.displayAdapter ?? "cga");
}

/**
 * A machine's choices that matter for a configuration: without a printer, its speed and its documents don't, nor do
 * another display adapter's, and without RS-232 on the user port, its speed.
 */
export function shownChoices(choices: MachineChoice[], configuration: Record<string, unknown>): MachineChoice[] {
    return choices.filter(choice => isForPrinter(choice, configuration) && isForAdapter(choice, configuration)
        && (choice.needs !== "rs232" || configuration.userPort === "rs232"));
}

/**
 * What a choice is when the configuration leaves it out, as the debug host decides: the choice's default, except that
 * a Color Computer's Multi-Pak has its disk controller when a slot holds it, and otherwise disks given, or a Dragon's DOS, bring theirs, which for an Altair's Minidisk is the 88-MDS and for its North Star disk North Star's, a TI-99/4A's P-Code card brings its memory expansion, its printer the RS232 card and its hard disks Myarc's controller, a Tandy 1000's their card, an Alto's Trident packs their drives, a ZX Spectrum's Microdrive cartridges or a printer but Sinclair's the ZX Interface 1, an Atari cartridge takes BASIC's place and an XL's or XE's executable leaves BASIC off, an IMSAI's software turns caps lock on, the ROM is Level II, the Model I's Expansion Interface comes with Level II,
 * and its memory is 48 KB with the interface, else 16 KB, or 4 KB for Level I. A TI-99/4A's `basic` for TI Extended BASIC
 * brings that cartridge too, but the program's file says so and isn't read here.
 */
export function impliedValue(choice: MachineChoice, configuration: Record<string, unknown>): string | number | boolean {
    // With a Multi-Pak, the disk controller is there when one of its slots holds it.
    const slots = choice.option === "diskController" ? multiPakSlots(configuration) : undefined;
    if (slots !== undefined) return slots.includes("diskController");
    if (bringsHardDiskController(choice, configuration)) return hardDiskController;
    const altair = choice.option === "diskController" ? altairDiskController(configuration) : undefined;
    if (altair !== undefined) return altair;
    if (isSol20DiskController(choice, configuration)) {
        return solDiskControllerFor(configuration) ?? choice.default;
    }
    if (choice.option === "diskController" && startsWithNorthStarDisk(configuration)) return northStarController;
    if (choice.option === "diskController" && (startsWithDisks(configuration) || namesDragonDos(configuration))) return true;
    // An Amstrad CPC 464's disks bring its disk interface.
    if (choice.option === "diskInterface" && startsWithDisks(configuration)) return true;
    // A TI-99/4A's P-Code card works only with the memory expansion and brings it.
    if (choice.option === "memoryExpansion" && configuration.pcodeCard === true) return true;
    // A Macintosh's second entry in disks plugs its external drive in, and the SE's third puts in its upper internal one.
    if (choice.option === "externalDrive") return Array.isArray(configuration.disks) && configuration.disks.length >= 2;
    if (choice.option === "upperDrive") return Array.isArray(configuration.disks) && configuration.disks.length >= 3;
    if (choice.option === "printer" && configuration.imageWriter === true) return "imagewriter";
    // A TI-99/4A's printer is on the RS232 card, and brings it.
    if (choice.option === "rs232Card" && hasPrinter(configuration)) return true;
    // The Alto has a Trident drive for each pack given.
    if (choice.option === "tridentDrives" && Array.isArray(configuration.hardDisks)) return configuration.hardDisks.length;
    // So has an Apple IIc or IIgs a UniDisk for each disk given.
    if (choice.option === "uniDisks" && Array.isArray(configuration.uniDiskImages)) return configuration.uniDiskImages.length;
    // A Tandy 1000's hard disks bring their card.
    if (choice.option === "hardDiskCard") return Array.isArray(configuration.hardDisks) && configuration.hardDisks.length !== 0;
    // A ZX Spectrum's Microdrive cartridges bring the ZX Interface 1, and so does a printer on it.
    if (choice.option === "interface1") return startsWithMicrodrives(configuration) || hasInterface1Printer(configuration);
    // An IMSAI's SCS-1 and BASICs know only capitals.
    if (choice.option === "upperCase" && runsSoftware(configuration)) return true;
    if (choice.option === "basicCartridge") return atariBasicDefault(configuration);
    if (choice.option === "rom" && isRomMachine(configuration)) return "level2";
    if (configuration.machine === "trs80-model1") {
        if (choice.option === "expansionInterface") return !isLevel1(configuration);
        if (choice.option === "ramKilobytes") return hasExpansion(configuration) ? 48 : isLevel1(configuration) ? 4 : 16;
    }
    return choice.default;
}

function isSol20DiskController(choice: MachineChoice, configuration: Record<string, unknown>): boolean {
    return choice.option === "diskController"
        && configuration.machine === "sol"
        && !["sol10", "sol-10", "10"].includes(String(configuration.model ?? "").toLowerCase());
}

/** The value a launch configuration gives one of its machine's choices: its own, or what it is left out. */
export function settingValue(choice: MachineChoice, configuration: Record<string, unknown>): string | number | boolean {
    if (choice.option === "rom" && isRomMachine(configuration)) return romValue(configuration);
    const value = configuration[choice.option];
    if (typeof value === "string" || typeof value === "number" || typeof value === "boolean") {
        if (isSol20DiskController(choice, configuration)) {
            if (value === true) return northStarController;
            if (value === "" || value === "none") return false;
        }
        return value;
    }
    return impliedValue(choice, configuration);
}

// Leaves an option out when it is what the debug host would make it anyway.
function dropImplied(configuration: Record<string, unknown>, choice: MachineChoice): void {
    // A 128 without one has the ROM library's default set, which can be another year's.
    if (choice.option === "romYear") return;
    const { [choice.option]: value, ...rest } = configuration;
    if (value !== undefined && value === impliedValue(choice, rest)) delete configuration[choice.option];
}

/**
 * A launch configuration with one choice set, leaving the option out when it is what it would be without it, and
 * keeping what still fits: a Model I given more than 16 KB gets its Expansion Interface, and one given more whose
 * interface comes out gets 16 KB; with no size given, its memory is what the host gives without the interface. A
 * change of ROM keeps the tape; Level I takes out the disks and their controller, as it has none, and a Model I's
 * printer, as its interface comes out, and the memory follows the new ROM's unless the launch gives its own. A Macintosh's
 * external or upper drive takes its disk with it, a Model I's Expansion Interface its printer, and an Alto's Trident
 * drives their packs. A Tandy 1000's hard disk card takes its disks, and a ZX Spectrum's Interface 1 its cartridges and its printer. An RS-232 interface on a
 * user port takes its speed. A TI-99/4A given the P-Code card gets the memory expansion it needs, and one given a printer the
 * RS232 card, which takes the printer with it. A Color Computer's printer takes out a line's cable. A setting of the
 * printer's goes once no printer that has it is left, on the machine or on a Grappler+.
 */
export function withSetting(configuration: Record<string, unknown>, choice: MachineChoice, value: string | number | boolean): Record<string, unknown> {
    // A Multi-Pak's disk controller is one of its slots, as the launch gives it no diskController.
    const slots = choice.option === "diskController" ? multiPakSlots(configuration) : undefined;
    if (slots !== undefined) return withMultiPakDisk(configuration, slots, value === true);
    const changed = { ...configuration };
    const rom = choice.option === "rom" && isRomMachine(configuration);
    if (rom) {
        const launch = choice.values.find(candidate => candidate.value === value)?.launch ?? { rom: String(value) };
        delete changed.rom;
        delete changed.revision;
        if (launch.rom !== "level2") changed.rom = launch.rom;
        if (launch.revision !== undefined) changed.revision = launch.revision;
        if (isLevel1(changed)) {
            for (const option of changed.machine === "trs80-model1" ? ["disks", "diskController", "doubler", "printer"] : ["disks", "diskController", "doubler"]) delete changed[option];
        }
    } else {
        changed[choice.option] = value;
        if (choice.option === "printer") delete changed.imageWriter;
        // The P-Code card needs the memory expansion, which it brings when the launch doesn't rule it out.
        if (choice.option === "pcodeCard" && value === true && changed.memoryExpansion === false) {
            delete changed.memoryExpansion;
        }
        // So does a printer the board that its port is on, which can't leave without it.
        if (choice.option === "printer" && value !== "none") {
            for (const board of ["rs232Card", "linePrinter"]) {
                if (changed[board] === false) delete changed[board];
            }
            if (changed.interface1 === false && hasInterface1Printer(changed)) delete changed.interface1;
            // A Color Computer's serial port has one cable.
            if (changed.serialCable === "line") delete changed.serialCable;
        }
        if (choice.option === "rs232Card" && value === false) delete changed.printer;
        // A Macintosh's external or upper drive takes its disk with it; the upper one's stays third without the external's.
        if (value === false && Array.isArray(changed.disks)) {
            const disks: unknown[] = changed.disks;
            if (choice.option === "externalDrive") changed.disks = disks.length > 2 ? [disks[0], null, disks[2]] : disks.slice(0, 1);
            else if (choice.option === "upperDrive") changed.disks = disks.slice(0, 2);
        }
        // A Tandy 1000's hard disk card takes its disks with it.
        if (choice.option === "hardDiskCard" && value === false) delete changed.hardDisks;
        // An RS-232 interface's speed leaves with it.
        if (choice.option === "userPort" && value !== "rs232") delete changed.serialBaud;
        // So does the ZX Interface 1 its cartridges, and the printer on it.
        if (choice.option === "interface1" && value === false) {
            delete changed.microdrives;
            if (hasInterface1Printer(changed)) delete changed.printer;
        }
        // The Alto's Trident drives take their packs with them, and the UniDisks their disks.
        if (choice.option === "tridentDrives" && typeof value === "number" && Array.isArray(changed.hardDisks)) {
            changed.hardDisks = changed.hardDisks.slice(0, value);
            if (value === 0) delete changed.hardDisks;
        }
        if (choice.option === "uniDisks" && typeof value === "number" && Array.isArray(changed.uniDiskImages)) {
            changed.uniDiskImages = changed.uniDiskImages.slice(0, value);
            if (value === 0) delete changed.uniDiskImages;
        }
    }

    if (changed.machine === "trs80-model1") {
        const ram = typeof changed.ramKilobytes === "number" ? changed.ramKilobytes : undefined;
        // More than 16 KB needs the Expansion Interface, and without it 16 KB is the most.
        if (choice.option === "expansionInterface" && value === false && ram !== undefined && ram > 16) changed.ramKilobytes = 16;
        else if (ram !== undefined && ram > 16) changed.expansionInterface = true;
        // The printer is on the interface's port, so each brings or takes the other.
        if (choice.option === "printer" && value !== "none" && changed.expansionInterface === false) delete changed.expansionInterface;
        else if (choice.option === "expansionInterface" && value === false) delete changed.printer;
        dropImplied(changed, model1Expansion(true));
        dropImplied(changed, model1Ram(48));
    }
    for (const setting of [...printerSettings, printerLineFeeds]) {
        if (!isForPrinter(setting, changed)) delete changed[setting.option];
    }
    if (!rom) dropImplied(changed, choice);
    return changed;
}

/** What a choice is when the configuration leaves it out, as the views mark it "default". */
export function defaultValue(choice: MachineChoice, configuration: Record<string, unknown>): string | number | boolean {
    const { [choice.option]: _given, ...rest } = configuration;
    return impliedValue(choice, rest);
}

/**
 * The groups the quick picks list the machines in, in order, by the machine option of their configurations. Retrocore
 * Desktop's machine picker has the same groups (MachineDirectory.cs), which a test checks.
 */
export const machineGroups: readonly { label: string; machines: readonly string[] }[] = [
    { label: "Apple", machines: ["apple1", "apple2", "apple2gs", "apple3", "lisa", "mac128k", "mac512k", "macplus", "macse"] },
    { label: "Commodore", machines: ["pet", "vic20", "c64", "c128"] },
    { label: "Atari", machines: ["atari800", "atarist"] },
    { label: "IBM PC", machines: ["ibmpc", "pcjr", "tandy1000"] },
    { label: "TRS-80", machines: ["trs80-model1", "trs80-model3", "trs80-model2", "trs80-model100"] },
    { label: "Color Computer", machines: ["coco", "dragon"] },
    { label: "Sinclair", machines: ["spectrum", "zx81"] },
    { label: "Amstrad", machines: ["cpc"] },
    { label: "MSX", machines: ["msx"] },
    { label: "Other makers", machines: ["altair", "imsai", "sol", "osi400", "kaypro2", "bbc", "colecovision", "adam", "ti99-4a", "jupiterace", "alto"] }
];

/** Each group with its machines, in the order {@link machines} has them. */
export const groupedMachines = (): { label: string; machines: Machine[] }[] => machineGroups.map(group => ({
    label: group.label,
    machines: machines.filter(machine => group.machines.includes(String(machine.configuration.machine)))
}));
