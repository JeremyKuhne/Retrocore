// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting.Catalog;

/// <summary>
///  The machines Retrocore can start, with their settings, as the extension's catalog (<c>machines.ts</c>) has them.
/// </summary>
internal static class MachineCatalog
{
    // The Model 100's and Tandy 102's RAM: 8 KB modules from $FFFF down.
    private static readonly MachineChoice s_model100Ram = new("ramKilobytes", "Memory",
    [
        new("32 KB", 32),
        new("24 KB", 24),
        new("16 KB", 16),
        new("8 KB", 8, "The smallest RAM size"),
    ], 32);

    // The KoalaPad, for the machines Koala and Radio Shack sold one for. These come before the choices that use them.
    private static readonly ChoiceValue s_koalaPad = new("KoalaPad", "koalaPad",
        "The pointer over the picture is the pad's stylus, and the left and right mouse buttons its own; it goes in the first port");

    private static readonly MachineChoice s_gamePort = new("controllerType", "Game port",
    [
        new("Joysticks", "joystick", "Game controllers"),
        new("KoalaPad", "koalaPad", "The pointer over the picture is the pad's stylus, and the left and right mouse buttons its own"),
    ], "joystick");

    private static readonly MachineChoice s_iicPort = new("controllerType", "Mouse and joystick port",
    [
        new("Mouse", "mouse", "The pointer over the picture moves it"),
        new("Joystick", "joystick", "Game controllers"),
        s_gamePort.Values[1],
    ], "mouse");

    private static readonly MachineChoice s_iicRom = new("romVersion", "ROM",
    [
        new("Newest there is", "auto"),
        new("Version 255", "255", "The first Apple IIc's, 16 KB"),
        new("Version 0", "0", "For the UniDisk 3.5"),
        new("Version 3", "3", "For the memory expansion card"),
        new("Version 4", "4", "The revised one for the memory expansion card"),
    ], "auto");

    private static readonly MachineChoice s_iicMemoryCard = new("memoryCard", "Memory expansion card",
    [
        new("None", 0),
        new("256 KB", 256, "A RAM disk in port 4"),
        new("512 KB", 512, "A RAM disk in port 4"),
        new("768 KB", 768, "A RAM disk in port 4"),
        new("1 MB", 1024, "A RAM disk in port 4"),
    ], 0);

    private static readonly MachineChoice s_iicUniDisks = UniDisks(3);

    private static readonly MachineChoice s_iicAccelerator = new("accelerator", "Accelerator",
    [
        new("4 MHz", Value: true, "Slower for its ports and the speaker, as the ROM sets it"),
        new("Off, 1 MHz", Value: false, "As with Escape held at the start, until the next reset"),
    ], Default: true);

    private static readonly MachineChoice s_iigsUniDisks = UniDisks(4);

    private static MachineChoice UniDisks(int most) => new(
        "uniDisks",
        "UniDisk 3.5 drives",
        [
            new("None", 0),
            .. Enumerable.Range(1, most).Select(count => new ChoiceValue($"{count}", count, "800K drives on the disk port"))
        ],
        0);

    private static readonly MachineChoice s_controlPort = new("controllerType", "Controllers",
    [
        new("Joysticks", "joystick", "Game controllers, or the arrow keys or numeric keypad"),
        s_koalaPad,
    ], "joystick");

    // The 64's and the 128's, which Commodore's mouse plugs into too.
    private static readonly MachineChoice s_mousePort = new("controllerType", "Controllers",
    [
        .. s_controlPort.Values,
        new("1351 mouse", "mouse1351", "Commodore's mouse, in the first port, for GEOS and other programs that know it"),
        new("1351 mouse as a joystick", "mouse1351Joystick", "Its joystick mode, for programs that know no mouse"),
    ], "joystick");

    private static readonly MachineChoice s_touchPad = new("controllerType", "Controllers",
    [
        new("Joysticks", "joystick", "Game controllers, or the arrow keys or numeric keypad"),
        new("TRS-80 Touch Pad", "koalaPad",
            "Koala's KoalaPad, as the right joystick: the pointer over the picture is its stylus, and the mouse buttons press the joystick's"),
    ], "joystick");

    private static readonly MachineChoice s_sound = new("sound", "Sound",
    [
        new("Speaker", "speaker"),
        new("Speaker and Mockingboard", "mockingboard", "Puts the Mockingboard in slot 4"),
        new("Off", "off"),
    ], "speaker");

    private static readonly MachineChoice s_iicSound =
        new("sound", "Sound", [new("Speaker", "speaker"), new("Off", "off")], "speaker");

    private static readonly MachineChoice s_ram = new("ramKilobytes", "Memory",
        [new("48 KB", 48), new("32 KB", 32), new("16 KB", 16)], 48);

    private static readonly MachineChoice s_lowercase = new("lowercase", "Lowercase",
        [new("Without the lowercase modification", Value: false), new("With the lowercase modification", Value: true)], Default: false);

    private static readonly MachineChoice s_model4Ram = new("ramKilobytes", "Memory", [new("128 KB", 128), new("64 KB", 64)], 128);

    private static readonly MachineChoice s_model2Ram = new("ramKilobytes", "Memory",
        [new("64 KB", 64), new("128 KB", 128), new("256 KB", 256), new("512 KB", 512), new("32 KB", 32)], 64);

    private static readonly MachineChoice s_cocoSound = new("sound", "Sound",
        [new("On", "speaker", "The DAC, cassette and single-bit sound through the TV"), new("Off", "off")], "speaker");

    private static readonly MachineChoice s_petRam = new("ramKilobytes", "Memory",
        [new("8 KB", 8), new("16 KB", 16), new("32 KB", 32), new("4 KB", 4, "As the 2001-4 shipped")], 8);

    private static readonly MachineChoice s_pet4032Ram = new("ramKilobytes", "Memory",
        [new("32 KB", 32, "The 4032"), new("16 KB", 16, "The 4016"), new("8 KB", 8)], 32);

    private static readonly MachineChoice s_basic4Revision = new("basicRevision", "BASIC 4",
    [
        new("Revised", "revised", "901465-23 at $B000"),
        new("Original", "original", "901465-19, the first chip"),
    ], "revised");

    private static readonly MachineChoice s_petSnow = new("snow", "Snow",
        [new("On", Value: true, "Video RAM contention artifacts (2001 hardware)"), new("Off", Value: false)],
        Default: true);

    // The 2001 with BASIC 2 launches without snow, so its choice starts off.
    private static readonly MachineChoice s_petSnowOff = s_petSnow with { Default = false };

    private static readonly MachineChoice s_model100Sound = new("sound", "Sound",
        [new("On", "speaker", "Piezo buzzer"), new("Off", "off")], "speaker");

    private static readonly MachineChoice s_kayproSound = new("sound", "Sound",
        [new("On", "speaker", "The keyboard's bell and key clicks"), new("Off", "off")], "speaker");

    private static readonly MachineChoice s_lisaSound = new("sound", "Sound",
        [new("On", "speaker", "Built-in speaker"), new("Off", "off")], "speaker");

    // The Apple IIgs's RAM: its logic board's, 256 KB with ROM 01 and 1,152 KB with ROM 03, and a memory expansion
    // card's.
    private static MachineChoice IigsRam(int board) => new("ramKilobytes", "Memory",
    [
        new(board == 256 ? "4.25 MB" : "5.125 MB", board + 4096, "With a 4 MB memory expansion card"),
        new(board == 256 ? "1.25 MB" : "2.125 MB", board + 1024, "With a 1 MB memory expansion card"),
        new(board == 256 ? "256 KB" : "1.125 MB", board, "The logic board's alone"),
    ], board + 4096);

    private static readonly MachineChoice s_iigsSound = new("sound", "Sound",
        [new("Speaker", "speaker", "The speaker's clicks and the Ensoniq 5503's 32 oscillators"), new("Off", "off")], "speaker");

    // A blank ProFile of a size, each the most some Lisa software uses, which Save As keeps.
    private static readonly MachineChoice s_lisaProFile = new("profileSize", "Hard disk",
    [
        new("None", "none"),
        new("5 MB ProFile", "5MB", "Blank (9,728 blocks; max for Lisa OS 1.0)"),
        new("10 MB ProFile", "10MB", "Blank (19,456 blocks, Lisa 2/10; max for Office System)"),
        new("16 MB", "16MB", "Blank (max for MacWorks XL)"),
        new("32 MB", "32MB", "Blank (max for MacWorks Plus 1.0.18)"),
    ], "none");

    private static readonly MachineChoice s_macSound = new("sound", "Sound",
        [new("On", "speaker", "Built-in speaker"), new("Off", "off")], "speaker");

    private static readonly MachineChoice s_macDrive = new("externalDrive", "External drive",
        [new("None", Value: false), new("400K", Value: true, "The Macintosh External Disk Drive")], Default: false);

    private static readonly MachineChoice s_macPlusDrive = new("externalDrive", "External drive",
        [new("None", Value: false), new("800K", Value: true, "The Macintosh 800K External Drive")], Default: false);

    private static readonly MachineChoice s_macSEDrive = new("upperDrive", "Second internal drive",
        [new("None", Value: false), new("800K", Value: true, "Above the first, where a hard disk could be fitted")],
        Default: false);

    private static readonly MachineChoice s_macFdhdDrive = new("externalDrive", "External drive",
        [new("None", Value: false), new("1.4 MB", Value: true, "The Apple FDHD External Drive")], Default: false);

    private static readonly MachineChoice s_macFdhdUpperDrive = new("upperDrive", "Second internal drive",
        [new("None", Value: false), new("1.4 MB", Value: true, "Above the first, where a hard disk could be fitted")],
        Default: false);

    private static readonly MachineChoice s_printerSpeed = new("printerSpeed", "Printer speed",
    [
        new("Its own", "real", "The computer waits while it prints"),
        new("Full", "full", "It takes characters as fast as they come"),
    ], "real") { NeedsPrinter = true };

    private static readonly MachineChoice s_printerLayout = new("printerLayout", "Printed documents",
    [
        new("Flowing", "flowing", "Lines that a program wrapped are paragraphs again in a Word document"),
        new("As printed", "printed", "Every line of a Word document stays where it was printed"),
    ], "flowing") { NeedsPrinter = true };

    private static readonly MachineChoice s_printerFonts = new("printerFonts", "Fonts in documents",
    [
        new("What is used", "used", "A Word document has only what its text uses of the printer's fonts, and is small"),
        new("Complete", "complete", "It has every style and mode, to edit it with where the fonts aren't installed"),
    ], "used") { NeedsPrinter = true };

    private static readonly MachineChoice s_printerPaper = new("printerPaper", "Pages start",
    [
        new("Below the perforation", "margin", "With a margin above the first line, as the printer's paper is usually loaded"),
        new("At the perforation", "perforation", "For programs that leave the margin themselves, such as The Print Shop"),
    ], "margin") { NeedsPrinter = true };

    private static readonly MachineChoice s_printerDensity = new("printerDensity", "Print density",
    [
        new("10 to the inch", 10, "80 characters on a line"),
        new("12 to the inch", 12, "96 characters on a line"),
        new("15 to the inch", 15, "120 characters on a line"),
        new("16.5 to the inch", 16.5, "132 characters on a line, all that the printer holds"),
    ], 10) { NeedsPrinter = true, OnlyPrinter = "centronics779" };

    // Only an Altair has this one, whose software doesn't agree on it.
    private static readonly MachineChoice s_printerLineFeeds = new("printerLineFeeds", "Line feeds",
    [
        new("From the printer", "printer", "The printer feeds the paper after each return, as Altair BASIC needs"),
        new("From the computer", "computer", "As CP/M needs, which sends a line feed after each return"),
    ], "printer") { NeedsPrinter = true };

    private static readonly MachineChoice[] s_printerSettings =
        [s_printerSpeed, s_printerLayout, s_printerFonts, s_printerPaper, s_printerDensity];

    // What a machine's port can have at the end of its cable, and how that prints.
    private static readonly MachineChoice[] s_printing = Printing("What is printed goes to a file as it is", "On the parallel port");
    private static readonly MachineChoice[] s_serialPrinting = Printing(
        "Nothing on the serial port but its file or terminal",
        "On the serial port, through a serial interface");

    // Apple's printers, for the serial ports of its computers.
    private static readonly ChoiceValue[] s_imageWriters =
    [
        new("ImageWriter", "imagewriter", "Apple's own; its pages go into a PDF, Word or text file"),
        new("ImageWriter II", "imagewriter2", "Also with near letter quality, MouseText and a four-color ribbon"),
    ];

    private static readonly MachineChoice[] s_iigsPrinting =
    [
        s_serialPrinting[0] with { Values = [.. s_serialPrinting[0].Values, .. s_imageWriters] },
        .. s_printerSettings,
    ];

    private static readonly MachineChoice[] s_macPrinting =
    [
        new("printer", "Printer", [new("None", "none", "Nothing on the printer port but its file or terminal"), .. s_imageWriters], "none"),
        .. s_printerSettings.Where(setting => setting.OnlyPrinter is null),
    ];

    private static readonly MachineChoice[] s_cardPrinting = Printing(
        "Nothing on the card's serial ports but their files",
        "On the RS232 card's first port, through a serial interface, with the card");

    private static readonly MachineChoice[] s_lifPrinting = Printing("No printer on the LIF", "On the LIF's cable");

    private static readonly MachineChoice[] s_c700Printing =
    [
        .. Printing("No 88-C700 printer interface", "On the 88-C700's cable, with the board; Altair BASIC's printer C"),
        s_printerLineFeeds,
    ];

    private static readonly MachineChoice[] s_serialBusPrinting =
    [
        new("printer", "Printer",
        [
            new("None", "none", "Nothing on the serial bus as device 4"),
            new("MPS-801", "mps801", "On the serial bus as device 4; its pages go into a PDF, Word or text file"),
            new("MPS-802", "mps802", "Also with formatted columns and a character of a program's own, but no pictures"),
            new("MPS-803", "mps803", "As the MPS-801, printing both ways"),
        ], "none"),
        s_printerSpeed,
        s_printerLayout,
        s_printerFonts,
        s_printerPaper,
    ];

    private static readonly MachineChoice[] s_zxPrinting =
    [
        new("printer", "Printer",
        [
            new("None", "none", "Nothing on the expansion port"),
            new("ZX Printer", "zxprinter", "Sinclair's own, for LPRINT, LLIST and COPY in the ZX81's BASIC or 48 BASIC; its paper goes into a PDF"),
        ], "none"),
        s_printerSpeed,
    ];

    // A ZX Spectrum before the +2A also takes the others, on the ZX Interface 1.
    private static readonly MachineChoice[] s_spectrumPrinting = WithZxPrinter(Printing(
        "Nothing on the expansion port or the ZX Interface 1",
        "On the ZX Interface 1's serial port, with the interface"));

    // The settings that take out a board which a printer's port is on: a TI-99/4A's RS232 card, an IMSAI's LIF and
    // an Altair's 88-C700.
    private static readonly string[] s_printerBoards = ["rs232Card", "linePrinter"];

    private static MachineChoice[] WithZxPrinter(MachineChoice[] printing) =>
    [
        printing[0] with { Values = [printing[0].Values[0], s_zxPrinting[0].Values[1], .. printing[0].Values.Skip(1)] },
        .. printing[1..],
    ];

    private static MachineChoice[] Printing(string none, string port) =>
    [
        new("printer", "Printer",
        [
            new("None", "none", none),
            new("Epson MX-80", "mx80", $"{port}; its pages go into a PDF, Word or text file"),
            new("Epson FX-80", "fx80", "Also with proportional letters and finer pictures"),
            new("Epson JX-80", "jx80", "An FX-80 with a color ribbon"),
            new("Epson FX-850", "fx850", "Also with near letter quality, Roman and Sans Serif"),
            new("Star Gemini-10X", "gemini10x", "Like the MX-80, with more pitches, and symbols and blocks"),
            new("Okidata Microline 80", "ml80", "Seven pins, with block graphics"),
            new("Okidata Microline 82A", "ml82a", "Nine pins, with block graphics and form lengths"),
            new("Okidata Microline 83A", "ml83a", "The 82A for wide paper, 136 characters to the line"),
            new("Centronics 779", "centronics779", "The first TRS-80 Line Printer: capitals only, and no other modes"),
            new("Radio Shack DMP-100", "dmp100", "The TRS-80s' and Color Computers' own, for their programs that print pictures"),
        ], "none"),
        .. s_printerSettings,
    ];

    // What the Macintosh's LocalTalk cable reaches, on its printer port too.
    private static readonly MachineChoice s_macLocalTalk = new("localTalk", "LocalTalk",
    [
        new("None", "none", "Leaves the printer port to a printer, a file or a terminal"),
        new("This computer", "computer", "Reaches the other Macintoshes running on this computer"),
        new("Local network", "network", "Reaches the network's Macintoshes set to this, and others over LToUDP"),
    ], "none");

    private static readonly MachineChoice s_macPlusRam = new("ramKilobytes", "Memory",
        [new("1 MB", 1024), new("2 MB", 2048), new("2.5 MB", 2560), new("4 MB", 4096)], 1024);

    // The Alto's disk drives.
    private static readonly MachineChoice s_altoDrives = new("diabloModel", "Disk drives",
    [
        new("As the packs", "auto", "A Model 44 for a Model 44 pack, otherwise two Model 31s"),
        new("Two Model 31", "31", "A removable pack each, 2.5 MB"),
        new("One Model 44", "44", "A removable and a fixed pack, 5 MB each"),
    ], "auto");

    // The Alto's control store.
    private static readonly MachineChoice s_altoControlStore = new("controlStore", "Microcode",
    [
        new("2K ROM", "2kRom", "ROM0, ROM1 with the Mesa emulator, and 1K of RAM"),
        new("1K ROM", "1kRom", "ROM0 and 1K of RAM, which a few programs, such as Othello, need"),
        new("3K RAM", "3kRam", "ROM0 and 3K of RAM"),
    ], "2kRom");

    // The Alto's Ethernet board and what its cable reaches.
    private static readonly MachineChoice s_altoEthernet = new("ethernet", "Ethernet",
    [
        new("None", "none", "No Ethernet board"),
        new("This computer", "computer", "Reaches the other Altos running on this computer"),
        new("Local network", "network", "Reaches the network's Altos set to this, and ContrAlto's"),
    ], "none");

    // The keys held as the Alto boots, which pick what from.
    private static readonly MachineChoice s_altoBoot = new("bootKeys", "Boot from",
    [
        new("The disk pack", "", "Drive 0's"),
        new("The network", "BS", "A boot server's first file, as with BS held; wants the Ethernet"),
        new("The network's Executive", "BS '", "The Executive that starts a boot server's programs, as with BS and ' held; wants the Ethernet"),
    ], "");

    // The Alto's Trident controller and drives.
    private static readonly MachineChoice s_altoTridents = new("tridentDrives", "Trident disks",
    [
        new("None", 0, "No Trident controller"),
        new("One drive", 1, "For a T-80 or T-300 pack, 76 or 289 MB"),
        new("Two drives", 2, "Each for a T-80 or T-300 pack"),
    ], 0);

    // The Alto's laser printer, with the Orbit that drives it.
    private static readonly MachineChoice s_altoPrinter = new("doverPrinter", "Printer",
    [
        new("None", Value: false, "No Orbit and no printer"),
        new("Dover", Value: true, "The Orbit and a Dover laser printer, whose pages go into a PDF file"),
    ], Default: false);

    // The Alto I's digital-to-analog converter and organ keyboard.
    private static readonly MachineChoice s_altoMusic = new("musicHardware", "Music hardware",
    [
        new("None", Value: false, "No sound"),
        new("Converter and organ keyboard", Value: true, "For the Smalltalk-72 music system, which wants the Ethernet too"),
    ], Default: false);

    // The ColecoVision's video standard, which picks the video chip and OS7, and its sound.
    private static readonly MachineChoice s_colecoVideo = new("video", "Video",
    [
        new("NTSC", "ntsc", "The TMS9928A at 60 Hz, with OS7 from MAME's coleco set or the SDK's source"),
        new("PAL", "pal", "The TMS9929A at 50 Hz, with OS7 from MAME's colecop set or the SDK's source"),
    ], "ntsc");

    private static readonly MachineChoice s_colecoExpansion = new("superGameModule", "Expansion",
    [
        new("None", Value: false),
        new("Super Game Module", Value: true, "32K more RAM and an AY-3-8910, for the games written for it"),
    ], Default: false);

    private static readonly MachineChoice s_colecoSound = new("sound", "Sound",
        [new("On", "speaker", "The SN76489A's three tones and noise, as the TV plays them"), new("Off", "off")], "speaker");

    // The MSX's video standard, disk drives and sound.
    private static readonly MachineChoice s_msxVideo = new("video", "Video",
        [new("NTSC", "ntsc", "The TMS9918A at 60 Hz"), new("PAL", "pal", "The TMS9929A at 50 Hz")], "ntsc");

    // The CX5M's video standard, FM unit and sound.
    private static readonly MachineChoice s_cx5mVideo = new("video", "Video",
        [new("PAL", "pal", "The CX5M, a TMS9929A at 50 Hz"), new("NTSC", "ntsc", "The CX5MU, a TMS9918A at 60 Hz")], "pal");

    private static readonly MachineChoice s_cx5mFmUnit = new("fmUnit", "FM unit",
    [
        new("Fitted", Value: true, "The FM synthesizer, which CALL MUSIC starts, with a music keyboard and MIDI"),
        new("None", Value: false, "As the YIS503F was sold")
    ], Default: true);

    private static readonly MachineChoice s_cx5mSound = new("sound", "Sound",
    [
        new("On", "speaker", "The YM2149's three tones and noise, the YM2151's FM music and the key click"),
        new("Off", "off")
    ], "speaker");

    private static readonly MachineChoice s_msxDisk = new("diskController", "Disk drives",
    [
        new("None", Value: false, "Tapes and cartridges"),
        new("Two 3.5-inch drives", Value: true, "A disk interface with Disk BASIC, which starts MSX-DOS"),
    ], Default: false);

    private static readonly MachineChoice s_msxSound = new("sound", "Sound",
        [new("On", "speaker", "The AY-3-8910's three tones and noise, and the key click"), new("Off", "off")], "speaker");

    // The Panasonics' front switch and sound.
    private static readonly MachineChoice s_msxProgramSwitch = new("programSwitch", "Program switch",
    [
        new("Off", Value: false, "Starts MSX BASIC, or the disk or cartridge in it"),
        new("On", Value: true, "Starts Panasonic's own programs, a menu with a word processor, in Japanese"),
    ], Default: false);

    private static readonly MachineChoice s_msxPlusSound = new("sound", "Sound",
    [
        new("On", "speaker", "The AY-3-8910's three tones and noise, the YM2413's FM music and the key click"),
        new("Off", "off")
    ], "speaker");

    private static readonly MachineChoice s_msxTurboSound = new("sound", "Sound",
    [
        new("On", "speaker", "The AY-3-8910's three tones and noise, the YM2413's FM music, PCM and the key click"),
        new("Off", "off")
    ], "speaker");

    // The Spectrum's joystick interface and sound.
    private static readonly MachineChoice s_spectrumJoystick = new("joystickInterface", "Joystick",
    [
        new("Kempston", "kempston", "One joystick, which most games take"),
        new("Sinclair", "sinclair", "Two, on the ZX Interface 2, as the keys 6 to 0 and 1 to 5"),
        new("Cursor", "cursor", "One, as the cursor keys and 0"),
        new("None", "none"),
    ], "kempston");

    private static readonly MachineChoice s_interface1 = new("interface1", "ZX Interface 1",
    [
        new("None", Value: false, "Tapes only"),
        new("ZX Interface 1", Value: true, "Two Microdrives, whose cartridges BASIC saves on and loads from, and a serial port"),
    ], Default: false);

    // The ZX80's and ZX81's RAM: the 16K RAM pack, or what is inside.
    private static readonly MachineChoice s_zx81Ram = new("ramKilobytes", "Memory",
    [
        new("16 KB", 16, "With the RAM pack, which most programs need"),
        new("1 KB", 1, "What is inside"),
    ], 16);

    private static readonly MachineChoice s_ts1000Ram = new("ramKilobytes", "Memory",
    [
        new("16 KB", 16, "With the RAM pack, which most programs need"),
        new("2 KB", 2, "What is inside"),
    ], 16);

    // The Jupiter Ace's RAM: what is inside, 1K of it for programs, or a RAM pack too.
    private static readonly MachineChoice s_aceRam = new("ramKilobytes", "Memory",
    [
        new("19 KB", 19, "With a 16 KB RAM pack, which most programs need"),
        new("3 KB", 3, "What is inside, 1 KB of it for programs"),
        new("35 KB", 35, "With a 32 KB RAM pack"),
        new("51 KB", 51, "With a 48 KB RAM pack"),
    ], 19);

    private static readonly MachineChoice s_aceSound = new("sound", "Sound",
        [new("On", "speaker", "The loudspeaker"), new("Off", "off")], "speaker");

    // The +2's joystick ports are Sinclair's interface, built in.
    private static readonly MachineChoice s_plus2Joystick = new("joystickInterface", "Joystick",
    [
        new("Built in", "sinclair", "Two, as the keys 6 to 0 and 1 to 5"),
        new("Kempston", "kempston", "One, on an interface that most games take"),
        new("Cursor", "cursor", "One, as the cursor keys and 0"),
        new("None", "none"),
    ], "sinclair");

    private static readonly MachineChoice s_spectrumSound = new("sound", "Sound",
        [new("On", "speaker", "The loudspeaker, as the ULA drives it"), new("Off", "off")], "speaker");

    private static readonly MachineChoice s_spectrum128Sound = new("sound", "Sound",
        [new("On", "speaker", "The loudspeaker and the AY-3-8912's three tones and noise"), new("Off", "off")], "speaker");

    // The CPC 464's disk drives, and every CPC's sound.
    private static readonly MachineChoice s_cpcDisks = new("diskInterface", "Disk drives",
    [
        new("None", Value: false, "Tapes, in the computer's own recorder"),
        new("Two 3-inch drives", Value: true, "The DDI-1 disk interface, with AMSDOS and CP/M 2.2"),
    ], Default: false);

    private static readonly MachineChoice s_cpcSound = new("sound", "Sound",
        [new("On", "speaker", "The AY-3-8912's three tones and noise, in stereo"), new("Off", "off")], "speaker");

    // The IBM PC's memory, display adapter, diskette drives and sound.
    private static readonly MachineChoice s_pcRam = new("ramKilobytes", "Memory",
    [
        new("640 KB", 640, "The most it takes"),
        new("256 KB", 256, "The most that later system boards hold"),
        new("64 KB", 64, "Enough for Cassette BASIC and the first PC DOS"),
        new("128 KB", 128),
        new("512 KB", 512),
    ], 640);

    /// <summary>
    ///  The IBM PC's display adapters.
    /// </summary>
    internal static readonly MachineChoice s_pcAdapter = new("displayAdapter", "Display adapter",
    [
        new("CGA", "cga", "Color/Graphics Monitor Adapter: 4 colors at 320x200, and composite output"),
        new("EGA", "ega", "Enhanced Graphics Adapter: 16 colors at 640x350"),
        new("VGA", "vga", "PS/2 Display Adapter: 256 colors at 320x200 and 16 at 640x480"),
        new("MDA", "mda", "Monochrome Display and Printer Adapter: sharp green text"),
    ], "cga");

    private static readonly MachineChoice s_pcCgaVersion = new("cgaVersion", "CGA's version",
    [
        new("Old", "old", "Its six composite hues are equally bright"),
        new("New", "new", "A composite monitor shows each color with a brightness of its own"),
    ], "old") { OnlyAdapter = "cga" };

    private static readonly MachineChoice s_pcEgaMonitor = new("monitor", "EGA's monitor",
    [
        new("Enhanced color", "enhanced", "IBM's 5154, with 350 lines and 64 colors"),
        new("Color", "color", "IBM's 5153, with 200 lines and 16 colors"),
        new("Monochrome", "monochrome", "IBM's 5151, green"),
    ], "enhanced") { OnlyAdapter = "ega" };

    private static readonly MachineChoice s_pcEgaMemory = new("egaKilobytes", "EGA's memory",
    [
        new("256 KB", 256),
        new("128 KB", 128),
        new("64 KB", 64, "As it shipped: 4 colors at 640x350"),
    ], 256) { OnlyAdapter = "ega" };

    private static readonly MachineChoice s_pcVgaMonitor = new("vgaMonitor", "VGA's monitor",
    [
        new("Color", "color", "IBM's 8513"),
        new("Monochrome", "monochrome", "IBM's 8503, with 64 grays"),
    ], "color") { OnlyAdapter = "vga" };

    private static readonly MachineChoice s_tandyAdapter = new("displayAdapter", "Display adapter",
    [
        new("Tandy's own", "tandy", "The CGA's modes, and 16 colors at 320x200"),
        new("VGA", "vga", "PS/2 Display Adapter in a slot: 256 colors at 320x200 and 16 at 640x480"),
    ], "tandy");

    private static readonly MachineChoice s_xtBios = new("biosYear", "BIOS",
    [
        new("1982", 1982, "IBM's of November 8, 1982, with the keyboard of 83 keys"),
        new("1986", 1986, "IBM's of May 9, 1986, with the keyboard of 101 keys and 720K diskettes"),
    ], 1982);

    private static readonly MachineChoice s_xtRam = new("ramKilobytes", "Memory",
    [
        new("640 KB", 640, "The most it takes"),
        new("256 KB", 256, "The most that the system board holds"),
        new("128 KB", 128, "As it shipped"),
        new("512 KB", 512),
    ], 640);

    private static readonly MachineChoice s_xtDrives = new("floppyDrives", "Diskette drives",
    [
        new("Two", "auto", "360K each"),
        new("One", "360", "360K, as it shipped"),
        new("5.25-inch and 3.5-inch", "360,720", "A is a 360K drive and B a 720K one, which the BIOS of 1986 knows"),
        new("Four", "360,360,360,360", "360K each, two of them outside the machine"),
    ], "auto");

    private static readonly MachineChoice s_xtHardDisk = new("hardDiskCard", "Hard disk card",
    [
        new("None", Value: false),
        new("IBM Fixed Disk Adapter", Value: true, "Two hard disks of 5 to 26 MB, or with the BIOS of 1986 10 and 20 MB. Without a first one it starts with error 1701, and F1 goes on"),
    ], Default: false);

    private static readonly MachineChoice s_pcDrives = new("floppyDrives", "Diskette drives",
    [
        new("Two", "auto", "360K each"),
        new("One", "360", "360K"),
        new("None", "none", "It starts Cassette BASIC"),
        new("Four", "360,360,360,360", "360K each, two of them outside the machine"),
    ], "auto");

    private static readonly MachineChoice s_pcSerialPort = new("serialPort", "Serial port",
    [
        new("Ready device", "file", "What the machine sends goes to a file, and it takes what the host sends"),
        new("Mouse", "mouse", "A mouse of two buttons like Microsoft's, which DOS needs a driver for"),
    ], "file");

    private static readonly MachineChoice s_pcSoundCard = new("soundCard", "Sound card",
    [
        new("None", "none"),
        new("Ad Lib", "adlib", "The Music Synthesizer Card of 1987: nine voices of FM sound, or six and five drums"),
    ], "none");

    private static readonly MachineChoice s_pcMidiCard = new("midiCard", "MIDI card",
    [
        new("None", "none"),
        new("Roland MPU-401", "mpu401", "Roland's MIDI interface, for a sound module such as the MT-32"),
        new("Roland LAPC-I", "lapci", "The MPU-401 and a CM-32L sound module on one card. It needs Roland's ROMs"),
    ], "none");

    private static readonly MachineChoice s_pcMidiOut = new("midiOut", "MIDI out",
    [
        new("File only", "none", "What the MIDI card sends goes to the file that its device names"),
        new("Roland MT-32", "mt32", "A sound module of 1987. It needs Roland's ROMs"),
        new("Roland CM-32L", "cm32l", "The MT-32's successor of 1989, with more sounds. It needs Roland's ROMs"),
        new("MIDI device", "auto", "Plays on a MIDI device of this computer: one named MT-32, or the first. Windows only"),
    ], "none");

    private static readonly MachineChoice s_pcSound = new("sound", "Sound",
        [new("On", "speaker", "The speaker, from the timer or a program"), new("Off", "off")], "speaker");

    // The PC AT's clock, with its BIOS, memory and diskette drives.
    private static readonly MachineChoice s_atClock = new("processorMegahertz", "Processor",
        [new("6 MHz", 6, "The AT of 1984"), new("8 MHz", 8, "The AT of 1986, with the BIOS of November 15, 1985")], 6);

    // The 286 clone's.
    private static readonly MachineChoice s_cloneClock = new("processorMegahertz", "Processor",
    [
        new("12 MHz", 12, "As many clones of about 1988 ran"),
        new("16 MHz", 16, "Twice the last AT's"),
        new("20 MHz", 20, "What the fastest of the chipset's boards ran at"),
        new("25 MHz", 25, "The fastest 80286 that was made"),
    ], 16);

    private static readonly MachineChoice s_cloneBios = new("bios", "BIOS",
    [
        new("Retrocore's", "retrocore", "Our own, which starts in a second or two"),
        new("IBM's", "ibm", "The AT's of November 15, 1985, with its tests, changed to take any speed"),
    ], "retrocore");

    private static readonly MachineChoice s_atRam = new("ramKilobytes", "Memory",
    [
        new("640 KB", 640, "The most below the first megabyte"),
        new("512 KB", 512, "What the system board holds"),
        new("256 KB", 256, "As the first model shipped"),
    ], 640);

    private static readonly MachineChoice s_atExtended = new("extendedKilobytes", "Extended memory",
    [
        new("None", 0),
        new("512 KB", 512, "Above the first megabyte, for protected mode and VDISK"),
        new("1 MB", 1024),
        new("2 MB", 2048),
        new("4 MB", 4096),
        new("14.5 MB", 14_848, "The most that it takes"),
    ], 0);

    private static readonly MachineChoice s_atDrives = new("floppyDrives", "Diskette drives",
    [
        new("1.2 MB and 360K", "auto", "A High Capacity Diskette Drive, and a PC's"),
        new("One 1.2 MB", "1200"),
        new("Two 1.2 MB", "1200,1200"),
        new("One 360K", "360"),
        new("Two 360K", "360,360"),
    ], "auto");

    private static readonly MachineChoice s_cloneDrives = new("floppyDrives", "Diskette drives",
    [
        new("1.2 MB and 360K", "auto", "A High Capacity Diskette Drive, and a PC's; or a 3.5-inch 1.44 MB one for a disk that needs it"),
        new("1.2 MB and 1.44 MB", "1200,1440", "A is 5.25-inch and B 3.5-inch, which needs Retrocore's BIOS"),
        new("1.44 MB and 1.2 MB", "1440,1200", "A is 3.5-inch and B 5.25-inch"),
        new("One 1.44 MB", "1440", "3.5-inch, for 720K disks too"),
        new("Two 1.44 MB", "1440,1440"),
        new("One 720K", "720", "3.5-inch"),
        new("Two 720K", "720,720"),
        new("One 1.2 MB", "1200"),
        new("Two 1.2 MB", "1200,1200"),
        new("One 360K", "360"),
        new("Two 360K", "360,360"),
    ], "auto");

    // The PCjr's memory, diskette drive and sound.
    private static readonly MachineChoice s_pcjrRam = new("ramKilobytes", "Memory",
    [
        new("128 KB", 128, "With IBM's memory expansion, which 80 columns and 16 colors at 320x200 need"),
        new("64 KB", 64, "The less expensive model's"),
    ], 128);

    private static readonly MachineChoice s_pcjrDrive = new("floppyDrives", "Diskette drive",
    [
        new("One", "auto", "360K, the most it takes"),
        new("None", "none", "It starts a cartridge or Cassette BASIC"),
    ], "auto");

    private static readonly MachineChoice s_pcjrSound = new("sound", "Sound",
        [new("On", "speaker", "The SN76496's three tones and noise, the timer's and the cassette"), new("Off", "off")],
        "speaker");

    // The Tandy 1000's memory, disk drives and sound.
    private static readonly MachineChoice s_tandyRam = new("ramKilobytes", "Memory",
    [
        new("640 KB", 640, "The most either model takes"),
        new("384 KB", 384, "As the SX shipped"),
        new("256 KB", 256),
        new("128 KB", 128, "As the 1000 shipped; a 1000 then has no DMA chip"),
        new("512 KB", 512),
    ], 640);

    private static readonly MachineChoice s_tandyDrives = new("floppyDrives", "Disk drives",
    [
        new("Two, for the disks", "auto", "5.25-inch 360K drives, or a 3.5-inch 720K one for a disk of 80 tracks"),
        new("5.25-inch and 3.5-inch", "360,720", "A is a 360K drive and B a 720K one"),
        new("Two 3.5-inch", "720,720", "720K each"),
        new("One 5.25-inch", "360", "360K, as the 1000 shipped"),
    ], "auto");

    private static readonly MachineChoice s_tandyHardDisk = new("hardDiskCard", "Hard disk card",
    [
        new("None", Value: false),
        new("Western Digital WD1002S-WX2", Value: true, "Two hard disks of 20 to 42 MB, from the card's own BIOS"),
    ], Default: false);

    private static readonly MachineChoice s_tandySound = new("sound", "Sound",
        [new("On", "speaker", "The sound chip's three tones and noise, and the timer's"), new("Off", "off")], "speaker");

    // The Adam's memory expander in the right expansion slot, and its sound.
    private static readonly MachineChoice s_adamExpander = new("memoryExpander", "Memory expander",
    [
        new("64K memory expander", Value: true, "128 KB in all, as MAME's Adam has"),
        new("None", Value: false, "The Adam's own 64 KB"),
    ], Default: true);

    private static readonly MachineChoice s_adamSound = new("sound", "Sound",
        [new("On", "speaker", "The SN76489A's three tones and noise, as the TV plays them"), new("Off", "off")], "speaker");

    // The TI-99/4A's and 99/4QI's video standard, and theirs and the 99/4's expansion box with its 32K memory
    // expansion, its disk controller, its RS232 card and its P-Code card, the Speech Synthesizer,
    // the TI Extended BASIC cartridge, and sound.
    private static readonly MachineChoice s_ti99Video = new("video", "Video",
        [new("NTSC", "ntsc", "The TMS9918A at 60 Hz"), new("PAL", "pal", "The TMS9929A at 50 Hz")], "ntsc");

    private static readonly MachineChoice s_ti99Expansion = new("memoryExpansion", "Memory expansion",
    [
        new("None", Value: false, "The console's own 256-byte scratchpad"),
        new("32K memory expansion", Value: true, "The expansion box's card, at >2000->3FFF and >A000->FFFF"),
        new("32K on the 16-bit bus", "16-bit", "The console modified to hold the 32K itself, without wait states"),
        new("Super AMS card, 128K", "ams-128k", "128K in 4K pages, which a program maps at >2000->3FFF and >A000->FFFF"),
        new("Super AMS card, 256K", "ams-256k", "256K in 4K pages"),
        new("Super AMS card, 512K", "ams-512k", "512K in 4K pages"),
        new("Super AMS card, 1 MB", "ams-1m", "1 MB in 4K pages"),
        new("Foundation 128K card", "foundation-128k", "Four 32K banks, switched at CRU >1E00, without its RAM disk"),
        new("Myarc 128K card", "myarc-128k", "Four 32K banks, switched at CRU >1000, without its RAM disk"),
        new("Myarc 512K card", "myarc-512k", "Sixteen 32K banks, switched at CRU >1000, without its RAM disk"),
    ], Default: false);

    // The TI-99/4A's disk controller that takes hard disks.
    private const string HardDiskController = "myarc-hfdc";

    private static readonly MachineChoice s_ti99DiskController = new("diskController", "Disk controller",
    [
        new("None", Value: false, "Tapes and cartridges"),
        new(
            "Disk controller",
            Value: true,
            "The expansion box's card with drives DSK1-DSK3"),
        new("CorComp disk controller", "corcomp", "Four drives, DSK1-DSK4, in single or double density"),
        new("Myarc disk controller", "myarc", "Four drives, DSK1-DSK4, in single or double density"),
        new("Myarc hard disk controller", HardDiskController, "Hard disks WDS1-WDS3 and drives DSK1-DSK4"),
    ], Default: false);

    private static readonly MachineChoice s_ti99Rs232 = new("rs232Card", "RS232 card",
    [
        new("None", Value: false, "No serial ports"),
        new(
            "RS232 card",
            Value: true,
            "The expansion box's card with serial ports RS232/1 and RS232/2"),
    ], Default: false);

    private static readonly MachineChoice s_ti99Pcode = new("pcodeCard", "P-Code card",
    [
        new("None", Value: false, "The console's own title screen and TI BASIC"),
        new(
            "P-Code card",
            Value: true,
            "The UCSD p-System, with the 32K memory expansion"),
    ], Default: false);

    private static readonly MachineChoice s_ti99Speech = new("speech", "Speech Synthesizer",
    [
        new("None", Value: false, "No speech"),
        new(
            "Speech Synthesizer",
            Value: true,
            "The TMS 5220 module on the side port"),
    ], Default: false);

    private static readonly MachineChoice s_ti99ExtendedBasic = new("tiExtendedBasic", "TI Extended BASIC",
    [
        new("None", Value: false, "No cartridge but one that is started, or a program for TI Extended BASIC brings"),
        new(
            "TI Extended BASIC",
            Value: true,
            "The cartridge, from the SDK's source, unless another is started"),
    ], Default: false);

    private static readonly MachineChoice s_ti99Sound = new("sound", "Sound",
        [new("On", "speaker", "The SN76489's three tones and noise, as the TV plays them"), new("Off", "off")], "speaker");

    private static readonly MachineChoice s_petSound = new("sound", "Sound",
        [new("On", "speaker", "The VIA's CB2, as a speaker on the user port plays it"), new("Off", "off")], "speaker");

    // The VIC-20's video standard, which picks the VIC and the kernal, the RAM in its expansion port, and its sound.
    private static readonly MachineChoice s_vic20Video = new("video", "Video",
    [
        new("NTSC", "ntsc", "The 6560: 60 Hz, a 1.02 MHz 6502 and kernal 901486-06"),
        new("PAL", "pal", "The 6561: 50 Hz, a 1.11 MHz 6502 and kernal 901486-07"),
    ], "ntsc");

    private static readonly MachineChoice s_vic20Ram = new("ramExpansion", "Memory",
    [
        new("Unexpanded", "none", "5 KB, 3583 bytes free for BASIC"),
        new("3K expansion", "3k", "At $0400, as the VIC-1210 adds; BASIC starts at $0401"),
        new("8K expansion", "8k", "Block 1, as the VIC-1110 adds; BASIC starts at $1201 and the screen moves to $1000"),
        new("16K expansion", "16k", "Blocks 1 and 2, as the VIC-1111 adds"),
        new("24K expansion", "24k", "Blocks 1 to 3, the most BASIC can use"),
        new("32K expansion", "32k", "The 3K and blocks 1 to 3"),
    ], "none");

    private static readonly MachineChoice s_vic20Sound = new("sound", "Sound",
        [new("On", "speaker", "The VIC's three tones and noise, as the TV plays them"), new("Off", "off")], "speaker");

    // The 64's video standard, which picks the VIC-II and the clock, its SID, and its sound.
    private static readonly MachineChoice s_c64Video = new("video", "Video",
    [
        new("NTSC", "ntsc", "The 6567R8: 60 Hz and a 1.02 MHz 6510"),
        new("PAL", "pal", "The 6569: 50 Hz and a 0.99 MHz 6510"),
    ], "ntsc");

    // The 64's and the 128's RAM expansion units, in the expansion port.
    private static readonly MachineChoice s_ramExpansionUnit = new("ramExpansion", "RAM expansion",
    [
        new("None", "none", "No memory expansion in the expansion port"),
        new("1700, 128 KB", "1700", "Commodore's smaller unit for the 128"),
        new("1764, 256 KB", "1764", "Commodore's unit for the 64"),
        new("1750, 512 KB", "1750", "Commodore's larger unit for the 128"),
    ], "none");

    // What a VIC-20, 64 or 128 has on its user port. A program gives the kernal its rate with OPEN.
    private static readonly MachineChoice[] s_userPort =
    [
        new("userPort", "User port",
        [
            new("None", "none", "Nothing on the user port"),
            new("RS-232", "rs232", "An RS-232 interface, device 2; what programs send goes to a file or a terminal"),
        ], "none"),
        new("serialBaud", "RS-232 speed",
        [
            new("300 baud", 300, "As OPEN 2,2,0,CHR$(6) has it"),
            new("600 baud", 600, "As OPEN 2,2,0,CHR$(7) has it"),
            new("1200 baud", 1200, "As OPEN 2,2,0,CHR$(8) has it"),
            new("2400 baud", 2400, "As OPEN 2,2,0,CHR$(10) has it"),
        ], 1200) { NeedsRs232 = true },
    ];

    private static readonly MachineChoice s_c64Sid = new("sid", "SID",
    [
        new("6581", "6581", "The 64's first SID, with its filter and the volume register's samples"),
        new("8580", "8580", "The 64C's SID"),
    ], "6581");

    private static readonly MachineChoice s_c64Sound = new("sound", "Sound",
        [new("On", "speaker", "The SID's three voices, as the TV plays them"), new("Off", "off")], "speaker");

    // The 128's video standard, which picks the VIC-IIe and the clock.
    private static readonly MachineChoice s_c128Video = new("video", "Video",
    [
        new("NTSC", "ntsc", "The VIC-IIe 8564: 60 Hz and an 8502 at 1.02 or 2.04 MHz"),
        new("PAL", "pal", "The VIC-IIe 8566: 50 Hz and an 8502 at 0.99 or 1.97 MHz"),
    ], "ntsc");

    private static readonly MachineChoice s_c128RomYear = new("romYear", "ROMs",
    [
        new("1986", 1986, "BASIC 318018-04 and 318019-04, kernal 318020-05"),
        new("1985", 1985, "BASIC 318018-02 and 318019-02, kernal 318020-03"),
    ], 1986);

    private static readonly MachineChoice s_c128Display = new("display", "Display",
    [
        new("40 columns", "40", "The VIC-IIe's screen"),
        new("80 columns", "80", "The editor starts on the VDC's screen, as with 40/80 DISPLAY down; that screen is shown first"),
    ], "40");

    private static readonly MachineChoice s_c128DiskModel = new("diskModel", "Disk drive model",
        [new("1571", "1571", "Double-sided, with the fast serial bus"), new("1541", "1541", "The 64's drive")], "1571");

    private static readonly MachineChoice s_c128Sound = new("sound", "Sound",
        [new("Speaker", "speaker", "The SID's three voices"), new("Off", "off")], "speaker");

    // The monitors and GIMEs a Color Computer 3 has.
    private static readonly MachineChoice s_cocoMonitor = new("monitor", "Monitor",
    [
        new("Composite", "composite", "A TV or composite monitor"),
        new("RGB", "rgb", "The CM-8 RGB monitor"),
    ], "composite");

    private static readonly MachineChoice s_cocoGime = new("gime", "GIME",
    [
        new("1986", "1986", "Early CoCo 3 GIME (timer period = value + 2)"),
        new("1987", "1987", "Late CoCo 3 GIME (timer period = value + 1)"),
    ], "1986");

    private static readonly MachineChoice s_cocoCpu = new("cpu", "Processor",
    [
        new("6809", "6809", "The Motorola MC6809E it was sold with"),
        new("6309", "6309", "A Hitachi HD6309E in its place"),
    ], "6809");

    private static readonly MachineChoice s_cocoDisk = new("diskController", "Disk controller",
    [
        new("None", Value: false, "Tapes and ROM packs"),
        new("Disk controller", Value: true, "Disk Extended Color BASIC and four drives"),
    ], Default: false);

    private static readonly MachineChoice s_dragonDisk = DragonDisk("DragonDOS");
    private static readonly MachineChoice s_tanoDisk = DragonDisk("SuperDOS");

    private static MachineChoice DragonDisk(string dos) => new("diskController", "Disk controller",
    [
        new("None", Value: false, "Tapes and cartridges"),
        new("Disk controller", Value: true, $"{dos} and four drives"),
    ], Default: false);

    private static readonly MachineChoice s_bbcSound = new("sound", "Sound",
        [new("On", "speaker", "The SN76489 through the internal speaker"), new("Off", "off")], "speaker");

    private static readonly MachineChoice s_atariBasic = new("basicCartridge", "Cartridge",
    [
        new("Atari BASIC rev. C", "c", "The last revision"),
        new("Atari BASIC rev. B", "b", "The 600XL's and 800XL's, with its bugs"),
        new("Atari BASIC rev. A", "a", "The first"),
        new("None", "none", "Memo Pad, or a disk's or tape's program"),
    ], "c");

    private static readonly MachineChoice s_atari1200XlBasic = s_atariBasic with
    {
        Values = [.. s_atariBasic.Values.SkipLast(1), new("None", "none", "The rainbow logo, or a disk's or tape's program")]
    };

    private static readonly MachineChoice s_atariXlBasic = AtariBuiltInBasic("b");

    private static readonly MachineChoice s_atariXeBasic = AtariBuiltInBasic("c");

    private static readonly MachineChoice s_atariXlVideo = new("video", "Video",
        [new("NTSC", "ntsc", "60 frames a second"), new("PAL", "pal", "50 frames a second")], "ntsc");

    private static readonly MachineChoice s_atariVideo = new("video", "Video",
        [new("NTSC", "ntsc", "60 frames a second, OS rev. B"), new("PAL", "pal", "50 frames a second, the PAL OS")], "ntsc");

    private static readonly MachineChoice s_atariDriveModel = new("diskDrive", "Disk drive model",
    [
        new("Atari 810", "atari810", "The drive's own 6507 runs its firmware, at the 810's speed"),
        new("Atari 1050", "atari1050", "The drive's own 6507 runs its firmware; reads and writes enhanced density (130 KB) too"),
        new("SIO", "sio", "Commands answered at once, at the bus's speed"),
    ], "atari810");

    private static readonly MachineChoice s_atariDrives = new("diskDrives", "Disk drives",
        [new("None", 0), new("One drive", 1, "D1:"), new("Two drives", 2, "D1: and D2:"), new("Three drives", 3, "D1: to D3:"), new("Four drives", 4, "D1: to D4:")], 0);

    // Paddles are not offered, as only a game controller's sticks turn them.
    private static readonly MachineChoice s_atariControllers = new("controllerType", "Controllers",
    [
        new("Joysticks", "joystick", "Game controllers, or the arrow keys or numeric keypad in port 1 or 2"),
        new("Light pen", "lightPen", "The pointer over the picture is the pen, in port 1"),
        s_koalaPad,
    ], "joystick");

    private static readonly MachineChoice s_atariSound = new("sound", "Sound",
        [new("On", "speaker", "POKEY and the console speaker through the TV"), new("Off", "off")], "speaker");

    // The Atari ST's TOS, memory, monitor, which the machine can't change as it runs, and sound.
    private static readonly MachineChoice s_stTos = new("tos", "TOS",
    [
        new("1.04", "1.04", "April 1989"),
        new("1.02", "1.02", "April 1987"),
        new("1.00", "1.00", "November 1985"),
        new("On a disk", "boot", "The first 520STs' boot ROM, which starts a disk"),
    ], "1.04");

    private static readonly MachineChoice s_stRam = new("ramKilobytes", "Memory",
        [new("1 MB", 1024, "The 1040ST"), new("512 KB", 512, "The 520ST"), new("2 MB", 2048), new("4 MB", 4096)], 1024);

    // The Mega ST came with TOS 1.02.
    private static readonly MachineChoice s_megaStTos = new("tos", "TOS",
        [new("1.04", "1.04", "April 1989"), new("1.02", "1.02", "April 1987")], "1.04");

    private static readonly MachineChoice s_megaStRam = new("ramKilobytes", "Memory",
        [new("2 MB", 2048, "The Mega ST 2"), new("4 MB", 4096, "The Mega ST 4")], 2048);

    private static readonly MachineChoice s_steTos = new("tos", "TOS",
        [new("1.62", "1.62", "January 1990"), new("1.06", "1.06", "July 1989")], "1.62");

    private static readonly MachineChoice s_steRam = new("ramKilobytes", "Memory",
        [new("1 MB", 1024, "The 1040STE"), new("512 KB", 512, "The 520STE"), new("2 MB", 2048), new("4 MB", 4096)], 1024);

    private static readonly MachineChoice s_megaSteTos = new("tos", "TOS",
        [new("2.06", "2.06", "November 1991"), new("2.05", "2.05", "December 1990")], "2.06");

    private static readonly MachineChoice s_megaSteRam = new("ramKilobytes", "Memory",
        [new("2 MB", 2048), new("1 MB", 1024), new("4 MB", 4096)], 2048);

    private static readonly MachineChoice s_steSound = new("sound", "Sound",
        [new("On", "speaker", "The YM2149 and the sampled sound, in stereo"), new("Off", "off")], "speaker");

    private static readonly MachineChoice s_stMonitor = new("monitor", "Monitor",
    [
        new("Color", "color", "The SC1224: 320x200 in 16 colors and 640x200 in 4"),
        new("Monochrome", "monochrome", "The SM124: 640x400 in black and white"),
    ], "color");

    private static readonly MachineChoice s_stacyTos = new("tos", "TOS",
        [new("1.04", "1.04", "April 1989")], "1.04");

    private static readonly MachineChoice s_stacyRam = new("ramKilobytes", "Memory",
        [new("1 MB", 1024), new("2 MB", 2048), new("4 MB", 4096)], 1024);

    private static readonly MachineChoice s_stacyMonitor = new("monitor", "Monitor",
        [new("Its own panel", "monochrome", "640 by 400"), new("Color, on its port", "color", "320 by 200 and 640 by 200")],
        "monochrome");

    private static readonly MachineChoice s_stSound = new("sound", "Sound",
        [new("On", "speaker", "The YM2149 through the monitor's speaker"), new("Off", "off")], "speaker");

    private static readonly MachineChoice s_model3Ram = new("ramKilobytes", "Memory",
        [new("48 KB", 48), new("32 KB", 32), new("16 KB", 16)], 48);

    // The Model III's drives were an option, and the Model 4 is sold with them, the 4P always.
    private static readonly MachineChoice s_model3Drives = new("diskController", "Disk drives",
    [
        new("Disk drives", Value: true, "The FD1793 and four 5.25-inch drives; with drive 0 empty the machine asks for a diskette until BREAK"),
        new("None", Value: false),
    ], Default: false);

    private static MachineChoice AtariBuiltInBasic(string sold) => new("basicCartridge", "BASIC",
    [
        new("Atari BASIC rev. C", "c", "The last revision, the XE's"),
        new("Atari BASIC rev. B", "b", "The 600XL's and 800XL's, with its bugs"),
        new("Atari BASIC rev. A", "a", "The first, the cartridge's"),
        new("Off", "none", "As holding OPTION at power-on leaves it, or under a cartridge; with nothing to run, the self-test"),
    ], sold);

    private static MachineChoice Slot0(string initial) => new("slot0", "Slot 0",
    [
        new("Language card", "languageCard", "16 KB of RAM at $D000-$FFFF, which DOS 3.3 loads the other BASIC into"),
        new("Firmware card", "firmwareCard", "The other BASIC in ROM"),
        new("Empty", "empty"),
    ], initial);

    private static Dictionary<string, string> Options(params (string Key, string Value)[] options) =>
        options.ToDictionary(option => option.Key, option => option.Value);

    /// <summary>
    ///  Gets the machines, in the order the extension lists them; <c>MachineDirectory</c> has the picker's.
    /// </summary>
    internal static IReadOnlyList<CatalogMachine> Machines { get; } =
    [
        new("apple2-iie-enhanced", "Apple IIe (enhanced)", "65C02, 128 KB, 80 columns and MouseText",
            Options(("machine", "apple2"), ("model", "iie-enhanced")), [s_gamePort, s_sound]),
        new("apple2-iie", "Apple IIe", "6502, 128 KB and 80 columns",
            Options(("machine", "apple2"), ("model", "iie")), [s_gamePort, s_sound]),
        new("apple2-iic", "Apple IIc", "65C02, 128 KB, two serial ports, a mouse and the built-in drive",
            Options(("machine", "apple2"), ("model", "iic")), [s_iicRom, s_iicMemoryCard, s_iicUniDisks, s_iicPort, .. s_iigsPrinting, s_iicSound]),
        new("apple2-iic-plus", "Apple IIc Plus", "65C02 at 4 MHz, 128 KB, two serial ports, a mouse and a built-in 3.5-inch drive",
            Options(("machine", "apple2"), ("model", "iic-plus")),
            [s_iicAccelerator, s_iicMemoryCard, s_iicUniDisks, s_iicPort, .. s_iigsPrinting, s_iicSound]),
        new("apple2-iiplus", "Apple II Plus", "6502, Applesoft and the Autostart Monitor, 48 KB and a language card",
            Options(("machine", "apple2"), ("model", "iiplus")), [Slot0("languageCard"), s_ram, s_gamePort, s_sound]),
        new("apple2-ii", "Apple II", "6502, Integer BASIC and the original Monitor, 48 KB",
            Options(("machine", "apple2"), ("model", "ii")),
            [
                new("monitor", "Monitor",
                [
                    new("Original", "original", "Reset stops at the Monitor's * prompt"),
                    new("Autostart", "autostart", "Boots a disk or starts BASIC"),
                ], "original"),
                Slot0("empty"),
                s_ram,
                new("boardRevision", "Board", [new("Revision 1 and later", 1), new("Revision 0", 0, "Four hi-res colors")], 1),
                new("programmersAid", "D0 socket",
                [
                    new("Empty", Value: false),
                    new("Programmer's Aid #1", Value: true, "Hi-res graphics, renumber, tape verify and more"),
                ], Default: false),
                s_gamePort,
                s_sound,
            ]),
        new("apple3", "Apple III", "6502A at 1 or 2 MHz, 256 KB and the built-in drive",
            Options(("machine", "apple3")),
            [
                new("ramKilobytes", "Memory",
                [
                    new("256 KB", 256),
                    new("128 KB", 128, "The first Apple III"),
                    new("512 KB", 512, "With a third-party upgrade"),
                ], 256),
            ]),
        new("apple3-plus", "Apple III Plus", "The Apple III of 1983: 256 KB and video that can be interlaced",
            Options(("machine", "apple3"), ("model", "iiiplus")),
            [
                new("ramKilobytes", "Memory",
                [
                    new("256 KB", 256),
                    new("512 KB", 512, "With a third-party upgrade"),
                ], 256),
            ]),
        new("trs80-model1-level2", "TRS-80 Model I (Level II)", "Z80, Level II BASIC, 48 KB and the Expansion Interface",
            Options(("machine", "trs80-model1")),
            [
                new("expansionInterface", "Expansion Interface",
                [
                    new("With the Expansion Interface", Value: true, "48 KB, the clock interrupt and disks"),
                    new("Without it", Value: false, "16 KB, tapes only"),
                ], Default: true),
                .. s_printing,
                s_lowercase,
            ]),
        new("trs80-model1-level1", "TRS-80 Model I (Level I)", "Z80, Level I BASIC and 4 KB",
            Options(("machine", "trs80-model1"), ("rom", "level1")), [s_lowercase]),
        new("trs80-model3", "TRS-80 Model III", "Z80 at 2 MHz, the Model III ROM, 48 KB and the FD1793",
            Options(("machine", "trs80-model3"), ("model", "3")), [s_model3Ram, s_model3Drives, .. s_printing]),
        new("trs80-model3-level1", "TRS-80 Model III (Level I)", "Z80 at 2 MHz, the Model III's Level I BASIC and 250 baud tapes",
            Options(("machine", "trs80-model3"), ("model", "3"), ("rom", "level1")), [s_model3Ram, .. s_printing]),
        new("trs80-model4", "TRS-80 Model 4", "Z80 at 4 MHz, the Model III ROM, 128 KB, 80x24 and the FD1793",
            Options(("machine", "trs80-model3"), ("model", "4")), [s_model4Ram, s_model3Drives, .. s_printing]),
        new("trs80-model4p", "TRS-80 Model 4P", "Z80 at 4 MHz, the 4P's boot ROM, 128 KB, 80x24 and the FD1793",
            Options(("machine", "trs80-model3"), ("model", "4p")), [s_model4Ram, .. s_printing]),
        new("trs80-model2", "TRS-80 Model II", "Z80 at 4 MHz, 64 KB, 80x24 and 8-inch disks",
            Options(("machine", "trs80-model2"), ("model", "2")), [s_model2Ram, .. s_printing]),
        new("trs80-model12", "TRS-80 Model 12", "The Model II's successor: Z80 at 4 MHz, 80x24 and 8-inch disks",
            Options(("machine", "trs80-model2"), ("model", "12")), [s_model2Ram, .. s_printing]),
        new("trs80-model16", "TRS-80 Model 16 (Z80 side)", "The Model 16, 16B or Tandy 6000 running Model II software; the 68000 board is not emulated",
            Options(("machine", "trs80-model2"), ("model", "16")), [s_model2Ram, .. s_printing]),
        new("trs80-model100", "TRS-80 Model 100", "80C85 at 2.4 MHz, a 240x64 LCD and 32 KB",
            Options(("machine", "trs80-model100"), ("model", "100")),
            [s_model100Ram, .. s_printing, s_model100Sound]),
        new("tandy102", "Tandy 102", "The Model 100 with its revised ROM: 80C85, a 240x64 LCD and 32 KB",
            Options(("machine", "trs80-model100"), ("model", "102")),
            [s_model100Ram, .. s_printing, s_model100Sound]),
        new("apple1", "Apple-1", "6502, the Woz Monitor, 4 KB plus 4 KB at $E000, and the cassette interface",
            Options(("machine", "apple1")),
            [
                new("ramKilobytes", "Memory", [new("4 KB", 4), new("8 KB", 8)], 4),
                new("highRam", "$E000 bank", [new("4 KB at $E000", Value: true, "Where BASIC loads and runs"), new("Empty", Value: false)], Default: true),
                new("cassetteInterface", "Cassette interface",
                [
                    new("The Apple Cassette Interface", Value: true, "Started from the Monitor with C100R"),
                    new("Empty slot", Value: false),
                ], Default: true),
            ]),
        new("coco1", "TRS-80 Color Computer", "6809, Extended Color BASIC 1.1 and 16 KB",
            Options(("machine", "coco"), ("model", "coco1")),
            [
                new("ramKilobytes", "Memory",
                [
                    new("16 KB", 16),
                    new("32 KB", 32),
                    new("64 KB", 64),
                    new("4 KB", 4, "Color BASIC alone"),
                ], 16),
                s_cocoCpu,
                s_cocoDisk,
                .. s_serialPrinting,
                s_touchPad,
                s_cocoSound,
            ]),
        new("coco2", "TRS-80 Color Computer 2", "6809, Extended Color BASIC 1.1 and 64 KB",
            Options(("machine", "coco"), ("model", "coco2")),
            [
                new("lowercase", "Video chip",
                [
                    new("MC6847", Value: false, "Uppercase, lowercase shown inverse"),
                    new("MC6847T1", Value: true, "True lowercase, as on the CoCo 2B"),
                ], Default: false),
                s_cocoCpu,
                s_cocoDisk,
                .. s_serialPrinting,
                s_touchPad,
                s_cocoSound,
            ]),
        new("coco3", "TRS-80 Color Computer 3", "6809, Extended Color BASIC 2.0, the GIME and 128 KB",
            Options(("machine", "coco"), ("model", "coco3")),
            [
                new("ramKilobytes", "Memory", [new("128 KB", 128), new("512 KB", 512)], 128),
                s_cocoMonitor,
                s_cocoGime,
                s_cocoCpu,
                s_cocoDisk,
                .. s_serialPrinting,
                s_touchPad,
                s_cocoSound,
            ]),
        new("cp400", "CP 400", "Prológica's Color Computer, from Brazil: 6809, Extended Color BASIC and 64 KB, on PAL-M",
            Options(("machine", "coco"), ("model", "cp400")),
            [
                new("ramKilobytes", "Memory", [new("64 KB", 64), new("16 KB", 16)], 64),
                s_cocoCpu,
                s_cocoDisk,
                .. s_serialPrinting,
                s_cocoSound,
            ]),
        new("mx1600", "MX-1600", "Dynacom's Color Computer, from Brazil: 6809, Extended Color BASIC and 64 KB, on PAL-M",
            Options(("machine", "coco"), ("model", "mx1600")),
            [s_cocoCpu, s_cocoDisk, .. s_serialPrinting, s_cocoSound]),
        new("color64", "Color 64", "LZ's Color Computer, from Brazil: 6809, Extended Color BASIC and 64 KB",
            Options(("machine", "coco"), ("model", "color64")),
            [s_cocoCpu, s_cocoDisk, .. s_serialPrinting, s_cocoSound]),
        new("cd6809", "CD-6809", "Codimex's Color Computer, from Brazil: 6809, Extended Color BASIC and 64 KB, on PAL-M",
            Options(("machine", "coco"), ("model", "cd6809")),
            [
                new("ramKilobytes", "Memory", [new("64 KB", 64), new("16 KB", 16)], 64),
                s_cocoCpu,
                s_cocoDisk,
                .. s_serialPrinting,
                s_cocoSound,
            ]),
        new("microsep1600", "Micro-SEP 1600", "A Color Computer for Mexico's schools: 6809, a BASIC with Spanish words and 64 KB",
            Options(("machine", "coco"), ("model", "microsep1600")),
            [s_cocoCpu, s_cocoDisk, .. s_serialPrinting, s_cocoSound]),
        new("microsep3", "Micro-SEP Model 3", "A Color Computer 3 for Mexico's schools: 6809, Extended Color BASIC, the GIME and 128 KB",
            Options(("machine", "coco"), ("model", "microsep3")),
            [
                new("ramKilobytes", "Memory", [new("128 KB", 128), new("512 KB", 512)], 128),
                s_cocoMonitor,
                s_cocoGime,
                s_cocoCpu,
                s_cocoDisk,
                .. s_serialPrinting,
                s_cocoSound,
            ]),
        new("dragon32", "Dragon 32", "6809, Extended Color BASIC, a parallel printer port and 32 KB, on PAL",
            Options(("machine", "dragon"), ("model", "dragon32")),
            [
                new("ramKilobytes", "Memory", [new("32 KB", 32), new("64 KB", 64, "A later board's")], 32),
                s_cocoCpu,
                s_dragonDisk,
                .. s_printing,
                s_cocoSound,
            ]),
        new("dragon64", "Dragon 64", "6809, Extended Color BASIC with a 64K mode, serial and printer ports and 64 KB, on PAL",
            Options(("machine", "dragon"), ("model", "dragon64")),
            [s_cocoCpu, s_dragonDisk, .. s_printing, s_cocoSound]),
        new("tano64", "Tano Dragon 64", "The Dragon 64 made for the United States, on NTSC",
            Options(("machine", "dragon"), ("model", "tano64")),
            [s_cocoCpu, s_tanoDisk, .. s_printing, s_cocoSound]),
        new("dragon200", "Dragon 200", "Eurohard's Dragon 64, on PAL",
            Options(("machine", "dragon"), ("model", "dragon200")),
            [s_cocoCpu, s_dragonDisk, .. s_printing, s_cocoSound]),
        new("dragon200e", "Dragon 200-E", "A Dragon 200 with a Spanish keyboard, lowercase and accented letters",
            Options(("machine", "dragon"), ("model", "dragon200e")),
            [s_cocoCpu, s_dragonDisk, .. s_printing, s_cocoSound]),
        new("pet2001-basic2", "Commodore PET 2001 with BASIC 2", "6502, BASIC 2 (the upgrade ROMs), two Datasettes and 8 KB",
            Options(("machine", "pet"), ("model", "pet2001-basic2")),
            [s_petRam, s_petSnowOff, s_petSound]),
        new("pet2001", "Commodore PET 2001", "6502, BASIC 1, two Datasettes and 8 KB",
            Options(("machine", "pet"), ("model", "pet2001")),
            [
                s_petRam,
                new("basicRevision", "BASIC 1",
                [
                    new("Revised", "revised", "901447-09, as most 2001s have"),
                    new("Original", "original", "901447-01, the first chip"),
                ], "revised"),
                s_petSnow,
                s_petSound,
            ]),
        new("pet4032", "Commodore PET 4032", "6502, BASIC 4 with its disk commands, a 4040 disk drive and 32 KB",
            Options(("machine", "pet"), ("model", "pet4032")),
            [s_pet4032Ram, s_basic4Revision, s_petSound]),
        new("pet4032-business", "Commodore PET 4032 (business keyboard)",
            "6502, BASIC 4, the business keyboard, a 4040 disk drive and 32 KB",
            Options(("machine", "pet"), ("model", "pet4032-business")),
            [s_pet4032Ram, s_basic4Revision, s_petSound]),
        new("vic20", "Commodore VIC-20", "6502, BASIC 2, the VIC's 22x23 colour screen, the Datasette and 5 KB",
            Options(("machine", "vic20")),
            [s_vic20Video, s_vic20Ram, .. s_serialBusPrinting, .. s_userPort, s_controlPort, s_vic20Sound]),
        new("c64", "Commodore 64", "6510, BASIC 2, the VIC-II's 40x25 colour screen and sprites, the SID and 64 KB",
            Options(("machine", "c64")),
            [s_c64Video, s_c64Sid, s_ramExpansionUnit, .. s_serialBusPrinting, .. s_userPort, s_mousePort, s_c64Sound]),
        new("c128", "Commodore 128",
            "8502 and Z80, BASIC 7.0, 128 KB, the VIC-IIe's 40-column and the VDC's 80-column screens, and the SID",
            Options(("machine", "c128")),
            [s_c128Video, s_c128RomYear, s_c128Display, s_ramExpansionUnit, s_c128DiskModel, .. s_serialBusPrinting, .. s_userPort, s_mousePort, s_c128Sound]),
        new("bbcb", "BBC Micro Model B", "6502 at 2 MHz, MOS 1.20, BASIC II, DNFS 1.20 and 32 KB",
            Options(("machine", "bbc"), ("model", "bbcb")),
            [
                new("diskInterface", "Disk interface",
                [
                    new("Intel 8271", Value: true, "Acorn DFS and two drives"),
                    new("None", Value: false, "Tapes only, with PAGE at &E00"),
                ], Default: true),
                .. s_printing,
                s_bbcSound,
            ]),
        new("bbca", "BBC Micro Model A", "6502 at 2 MHz, MOS 1.20, BASIC II and 16 KB",
            Options(("machine", "bbc"), ("model", "bbca")),
            [s_bbcSound]),
        new("atari800", "Atari 800", "6502 at 1.79 MHz, ANTIC, GTIA, POKEY, OS rev. B, Atari BASIC and 48 KB",
            Options(("machine", "atari800"), ("model", "atari800")),
            [s_atariBasic, s_atariVideo, s_atariDrives, s_atariDriveModel, s_atariControllers, .. s_printing, s_atariSound]),
        new("atari400", "Atari 400", "6502 at 1.79 MHz, ANTIC, GTIA, POKEY, OS rev. B, Atari BASIC and 16 KB",
            Options(("machine", "atari800"), ("model", "atari400")),
            [s_atariBasic, s_atariVideo, s_atariDrives, s_atariDriveModel, s_atariControllers, .. s_printing, s_atariSound]),
        new("atari1200xl", "Atari 1200XL", "6502C at 1.79 MHz, ANTIC, GTIA, POKEY, the XL OS rev. 11, F1 to F4, Atari BASIC and 64 KB",
            Options(("machine", "atari800"), ("model", "atari1200xl")),
            [s_atari1200XlBasic, s_atariXlVideo, s_atariDrives, s_atariDriveModel, s_atariControllers, .. s_printing, s_atariSound]),
        new("atari600xl", "Atari 600XL", "6502C at 1.79 MHz, ANTIC, GTIA, POKEY, the XL OS rev. 1, built-in Atari BASIC and 16 KB",
            Options(("machine", "atari800"), ("model", "atari600xl")),
            [s_atariXlBasic, s_atariXlVideo, s_atariDrives, s_atariDriveModel, s_atariControllers, .. s_printing, s_atariSound]),
        new("atari800xl", "Atari 800XL", "6502C at 1.79 MHz, ANTIC, GTIA, POKEY, the XL OS rev. 2, built-in Atari BASIC and 64 KB",
            Options(("machine", "atari800"), ("model", "atari800xl")),
            [s_atariXlBasic, s_atariXlVideo, s_atariDrives, s_atariDriveModel, s_atariControllers, .. s_printing, s_atariSound]),
        new("atari65xe", "Atari 65XE", "6502C at 1.79 MHz, ANTIC, GTIA, POKEY, the XL OS rev. 2, built-in Atari BASIC and 64 KB",
            Options(("machine", "atari800"), ("model", "atari65xe")),
            [s_atariXeBasic, s_atariXlVideo, s_atariDrives, s_atariDriveModel, s_atariControllers, .. s_printing, s_atariSound]),
        new("atari130xe", "Atari 130XE", "6502C at 1.79 MHz, ANTIC, GTIA, POKEY, the XL OS rev. 2, built-in Atari BASIC and 128 KB",
            Options(("machine", "atari800"), ("model", "atari130xe")),
            [s_atariXeBasic, s_atariXlVideo, s_atariDrives, s_atariDriveModel, s_atariControllers, .. s_printing, s_atariSound]),
        new("atarist", "Atari ST", "68000 at 8 MHz, 512 KB to 4 MB, GEM on TOS in ROM, a mouse and 3.5-inch floppy drives",
            Options(("machine", "atarist")), [s_stTos, s_stRam, s_stMonitor, .. s_printing, s_stSound]),
        new("megast", "Atari Mega ST", "The ST of 1987 with the blitter, a clock and 2 or 4 MB",
            Options(("machine", "atarist"), ("model", "megast")), [s_megaStTos, s_megaStRam, s_stMonitor, .. s_printing, s_stSound]),
        new("stacy", "Atari STacy", "The portable ST of 1989 with an LCD panel, a trackball, a clock and 1, 2 or 4 MB",
            Options(("machine", "atarist"), ("model", "stacy")), [s_stacyTos, s_stacyRam, s_stacyMonitor, .. s_printing, s_stSound]),
        new("atariste", "Atari STE", "The ST of 1989 with 4096 colors, scrolling, sampled sound in stereo and the blitter",
            Options(("machine", "atarist"), ("model", "ste")), [s_steTos, s_steRam, s_stMonitor, .. s_printing, s_steSound]),
        new("megaste", "Atari Mega STE", "The STE of 1991 at 8 or 16 MHz with a cache, a clock, more serial ports and high-density drives",
            Options(("machine", "atarist"), ("model", "megaste")), [s_megaSteTos, s_megaSteRam, s_stMonitor, .. s_printing, s_steSound]),
        new("altair", "MITS Altair 8800", "8080, a terminal on the 88-2SIO or 88-SIO, the 88-ACR cassette, 88-DCDD 8-inch or 88-MDS or North Star 5.25-inch disks and 64 KB",
            Options(("machine", "altair")),
            [
                new("ramKilobytes", "Memory",
                [
                    new("64 KB", 64),
                    new("48 KB", 48),
                    new("32 KB", 32),
                    new("16 KB", 16),
                    new("4 KB", 4, "As the first Altairs shipped"),
                ], 64),
                new("console", "Terminal",
                [
                    new("On the 88-2SIO", "2sio", "Ports $10 and $11; 4.0 BASICs with the switches down"),
                    new("On the 88-SIO", "sio", "Ports $00 and $01; 4K BASIC 3.2 with the switches down"),
                ], "2sio"),
                new("terminal", "Display",
                [
                    new("Glass terminal", AltairDebugTarget.GlassTerminal, "A Lear Siegler ADM-3A, 80 by 24"),
                    new("Teletype", AltairDebugTarget.Teletype, "A Model 33 that prints on paper, 10 characters a second"),
                    new("Teletype, full speed", AltairDebugTarget.FastTeletype, "A Model 33 as fast as the glass terminal"),
                ], AltairDebugTarget.GlassTerminal),
                new("upperCase", "Caps lock", [new("Off", Value: false), new("On", Value: true, "Letters type as capitals, as Altair BASIC needs")], Default: false),
                new("diskController", "Disk controller",
                [
                    new("None", Value: false),
                    new("88-DCDD", Value: true, "Four 8-inch drives, with DBL at $FF00 to boot drive 0"),
                    new("88-MDS Minidisk", AltairDebugTarget.Minidisk, "Four 5.25-inch drives, with MDBL at $FF00 to boot drive 0"),
                    new("North Star MDS-A", AltairDebugTarget.NorthStar, "Three 5.25-inch drives, with its own PROM at $E900 to boot the first"),
                ], Default: false),
                new("startProm", "Starts at",
                [
                    new("Automatic", "auto", "The disk controller's PROM, MBL with a tape alone, or empty RAM"),
                    new("DBL", "dbl", "MITS's 8-inch disk boot loader, at $FF00"),
                    new("DBL 3.3", "dbl33", "DBL's early version, at $FF00, which does not wait for a disk in drive 0"),
                    new("MDBL", "mdbl", "MITS's Minidisk boot loader, at $FF00"),
                    new("MBL", "mbl", "MITS's tape loader, at $FE00, with the switches set for the 88-ACR"),
                    new("HDBL's monitor", "hdbl", "The Turnkey Module's monitor in hexadecimal, at $FD00: M shows memory and J runs it"),
                ], "auto"),
                .. s_c700Printing,
            ]),
        new("imsai", "IMSAI 8080", "8080, a terminal on the SIO 2, the front panel, FIF 8-inch disks and 64 KB",
            Options(("machine", "imsai")),
            [
                new("software", "Software",
                [
                    new("None", "none", "Empty RAM, or the disk in drive 0"),
                    new("SCS-1", "scs1", "IMSAI's monitor, editor and assembler"),
                    new("4K BASIC", "basic4k", "Type NEW first"),
                    new("8K BASIC", "basic8k", "Type NEW first"),
                    new("9K BASIC", "basic9k", "With a line editor and a cassette; type NEW first"),
                ], "none"),
                new("ramKilobytes", "Memory",
                [
                    new("64 KB", 64),
                    new("48 KB", 48),
                    new("32 KB", 32),
                    new("16 KB", 16),
                    new("4 KB", 4, "One RAM 4A board"),
                ], 64),
                new("upperCase", "Caps lock", [new("Off", Value: false), new("On", Value: true, "Letters type as capitals, as IMSAI's BASICs need")], Default: false),
                new("diskController", "Disk controller",
                [
                    new("None", Value: false),
                    new("FIF", Value: true, "Four 8-inch drives; a disk in drive 0 boots"),
                ], Default: false),
                new("vio", "Screen",
                [
                    new("Terminal", Value: false),
                    new("VIO-C", Value: true, "IMSAI's video board, with the terminal as its keyboard, on channel B for CP/M 2.2"),
                ], Default: false),
                new("terminalPort", "Terminal's port",
                [
                    new("Channel A", "a"),
                    new("Channel B", "b", "Where CP/M 2.2 reads its keyboard with a VIO-C"),
                ], "a"),
                .. s_lifPrinting,
            ]),
        new("sol20", "Processor Technology Sol-20", "8080A at 2.045 MHz, 64x16 video, CUTS cassette recorders, five S-100 slots and 48 KB",
            Options(("machine", "sol"), ("model", "sol20")),
            [
                new("personality", "Personality module",
                [
                    new("SOLOS", "solos", "2 KB monitor with tape and terminal commands"),
                    new("CONSOL", "consol", "1 KB basic console personality module"),
                    new("BOOTLOAD", "bootload", "Disk boot loader personality module"),
                    new("DPMON", "dpmon", "DPMON personality module"),
                ], "solos"),
                new("ramKilobytes", "S-100 memory",
                [
                    new("48 KB", 48),
                    new("32 KB", 32),
                    new("16 KB", 16),
                    new("8 KB", 8),
                    new("None", 0, "Onboard 1 KB system RAM only"),
                ], 48),
                new("characterSet", "Character ROM",
                [
                    new("MCM6574", "6574", "Geometric control symbols"),
                    new("MCM6575", "6575", "ASCII control mnemonics"),
                ], "6574"),
                new("cursor", "Cursor",
                [
                    new("Solid", "solid"),
                    new("Blinking", "blinking"),
                    new("None", "none"),
                ], "solid"),
                new("blankControlCharacters", "Control characters",
                [
                    new("Shown", Value: false),
                    new("Blanked", Value: true, "S1-3: blank $00-$1F"),
                ], Default: false),
                new("reverseVideo", "Video polarity",
                [
                    new("Normal", Value: false),
                    new("Reverse", Value: true, "Dark characters on a light background"),
                ], Default: false),
                new("upperCase", "UPPER CASE",
                [
                    new("Off", Value: false),
                    new("On", Value: true, "Letters type as capitals"),
                ], Default: false),
                new("diskController", "Disk controller",
                [
                    new("None", Value: false),
                    new(
                        "North Star MDS-A",
                        AltairDebugTarget.NorthStar,
                        "5.25-inch single-density S-100 disk controller at $E800 (boot with EXEC E900)"),
                    new(
                        "North Star MDS-A-D",
                        SolDebugTarget.NorthStarDoubleDensity,
                        "5.25-inch double-density S-100 disk controller at $E800, 4 drives (boot with EXEC E800)"),
                    new(
                        "Helios II",
                        SolDebugTarget.Helios,
                        "8-inch PerSci 270 dual-drive disk controller at ports $F0-$F7 (boot with BOOTLOAD)"),
                ], Default: false),
                .. s_printing,
            ]),
        new("sol10", "Processor Technology Sol-10", "8080A at 2.045 MHz, 64x16 video, CUTS cassette recorders and onboard 1 KB system RAM",
            Options(("machine", "sol"), ("model", "sol10")),
            [
                new("personality", "Personality module",
                [
                    new("SOLOS", "solos", "2 KB monitor with tape and terminal commands"),
                    new("CONSOL", "consol", "1 KB basic console personality module"),
                    new("BOOTLOAD", "bootload", "Disk boot loader personality module"),
                    new("DPMON", "dpmon", "DPMON personality module"),
                ], "solos"),
                new("characterSet", "Character ROM",
                [
                    new("MCM6574", "6574", "Geometric control symbols"),
                    new("MCM6575", "6575", "ASCII control mnemonics"),
                ], "6574"),
                new("cursor", "Cursor",
                [
                    new("Solid", "solid"),
                    new("Blinking", "blinking"),
                    new("None", "none"),
                ], "solid"),
                new("blankControlCharacters", "Control characters",
                [
                    new("Shown", Value: false),
                    new("Blanked", Value: true, "S1-3: blank $00-$1F"),
                ], Default: false),
                new("reverseVideo", "Video polarity",
                [
                    new("Normal", Value: false),
                    new("Reverse", Value: true, "Dark characters on a light background"),
                ], Default: false),
                new("upperCase", "UPPER CASE",
                [
                    new("Off", Value: false),
                    new("On", Value: true, "Letters type as capitals"),
                ], Default: false),
                .. s_printing,
            ]),
        new("osi400-6502", "OSI Model 400 (6502)", "6502, the 65A serial monitor, an ACIA terminal and 1 KB",
            Options(("machine", "osi400"), ("model", "6502")),
            [
                new("bootProm", "Second PROM",
                [
                    new("None", Value: false, "The 65A answers $FF00 too"),
                    new("H/D/M boot", Value: true, "At $FF00: H jumps to $FD00, D boots the floppy, any other key starts the monitor"),
                ], Default: false),
                new("pia", "PIA", [new("None", Value: false), new("MC6821 at $FD00", Value: true)], Default: false),
            ]),
        new("osi400-6800", "OSI Model 400 (6800)", "6800, the 68A serial monitor, an ACIA terminal and 1 KB",
            Options(("machine", "osi400"), ("model", "6800")),
            [
                new("monitor", "Monitor",
                [
                    new("68A 8K", "68a", "At $FE00"),
                    new("68A2", "68a2", "The same monitor at $FF00"),
                ], "68a"),
                new("pia", "PIA", [new("None", Value: false), new("MC6821 at $FD00", Value: true)], Default: false),
            ]),
        new("kaypro2", "Kaypro II", "Z80 at 2.5 MHz, 64 KB, 80x24 and two drives, running CP/M 2.2",
            Options(("machine", "kaypro2")), [.. s_printing, s_kayproSound]),
        new("kaypro4", "Kaypro 4", "The Kaypro II of 1983 with double-sided drives: 390 KB a disk, running CP/M 2.2",
            Options(("machine", "kaypro2"), ("model", "4")), [.. s_printing, s_kayproSound]),
        new("apple2gs", "Apple IIgs (ROM 01)",
            "65C816 at 2.8 MHz, 4.25 MB, Super Hi-Res, the Ensoniq 5503, a mouse and 3.5-inch and 5.25-inch drives",
            Options(("machine", "apple2gs"), ("model", "rom01")), [IigsRam(256), s_iigsUniDisks, .. s_iigsPrinting, s_gamePort, s_iigsSound]),
        new("apple2gs-rom03", "Apple IIgs (ROM 03)",
            "The 1989 logic board: 65C816 at 2.8 MHz, 5.125 MB and Super Hi-Res",
            Options(("machine", "apple2gs"), ("model", "rom03")), [IigsRam(1152), s_iigsUniDisks, .. s_iigsPrinting, s_gamePort, s_iigsSound]),
        new("lisa", "Apple Lisa 2", "68000 at 5 MHz, 1 MB, a 720x364 screen, a 400K floppy drive and a ProFile",
            Options(("machine", "lisa")), [s_lisaSound, s_lisaProFile]),
        new("mac128k", "Macintosh 128K", "68000 at 7.8336 MHz, 128 KB, a 512x342 screen, a mouse and a 400K floppy drive",
            Options(("machine", "mac128k")), [s_macDrive, .. s_macPrinting, s_macLocalTalk, s_macSound]),
        new("mac512k", "Macintosh 512K", "68000 at 7.8336 MHz, 512 KB, a 512x342 screen, a mouse and a 400K floppy drive",
            Options(("machine", "mac512k")), [s_macDrive, .. s_macPrinting, s_macLocalTalk, s_macSound]),
        new("mac512ke", "Macintosh 512K enhanced", "The 512K of 1986 with the Plus's 128K ROM and an 800K floppy drive",
            Options(("machine", "mac512k"), ("model", "512ke")),
            [s_macPlusDrive, .. s_macPrinting, s_macLocalTalk, s_macSound]),
        new("macplus", "Macintosh Plus",
            "68000 at 7.8336 MHz, 1 to 4 MB, a 512x342 screen, a mouse, an 800K floppy drive and SCSI hard disks",
            Options(("machine", "macplus")), [s_macPlusRam, s_macPlusDrive, .. s_macPrinting, s_macLocalTalk, s_macSound]),
        new("macse", "Macintosh SE",
            "68000 at 7.8336 MHz, 1 to 4 MB, a 512x342 screen, ADB, 800K floppy drives and SCSI hard disks",
            Options(("machine", "macse")),
            [s_macPlusRam, s_macSEDrive, s_macPlusDrive, .. s_macPrinting, s_macLocalTalk, s_macSound]),
        new("macsefdhd", "Macintosh SE FDHD", "The SE of 1989 with a SWIM and 1.4 MB floppy drives",
            Options(("machine", "macse"), ("model", "fdhd")),
            [s_macPlusRam, s_macFdhdUpperDrive, s_macFdhdDrive, .. s_macPrinting, s_macLocalTalk, s_macSound]),
        new("macclassic", "Macintosh Classic",
            "The 1990 model with a 1.4 MB floppy drive and, in Apple's own ROM, a startup disk",
            Options(("machine", "macse"), ("model", "classic")),
            [s_macPlusRam, s_macFdhdDrive, .. s_macPrinting, s_macLocalTalk, s_macSound]),
        new("colecovision", "ColecoVision",
            "Z80 at 3.58 MHz, 1 KB, the TMS9928A's 256x192 screen and sprites, the SN76489A and two controllers",
            Options(("machine", "colecovision")), [s_colecoVideo, s_colecoExpansion, s_colecoSound]),
        new("adam", "Coleco Adam",
            "Z80 at 3.58 MHz, 64 KB, the TMS9928A's 256x192 screen, the SN76489A, a keyboard and SmartWriter",
            Options(("machine", "adam")), [s_adamExpander, s_adamSound]),
        new("alto", "Xerox Alto II",
            "Microcoded, a 170 ns cycle, 256K words (the XM), a 606x808 screen, a mouse, a keyboard and Diablo disk drives",
            Options(("machine", "alto")), [s_altoDrives, s_altoTridents, s_altoControlStore, s_altoEthernet, s_altoBoot, s_altoPrinter]),
        new("alto1", "Xerox Alto I",
            "The Alto of 1973: microcoded, a 170 ns cycle, 64K words, the Alto II's screen, mouse, keyboard and disk drives",
            Options(("machine", "alto"), ("model", "alto1")),
            [s_altoDrives, s_altoTridents, s_altoEthernet, s_altoBoot, s_altoPrinter, s_altoMusic]),
        new("ti99-4a", "TI-99/4A",
            "TMS 9900 at 3 MHz, 256 bytes of scratchpad, the TMS9918A's 256x192 screen, the SN76489 and a keyboard",
            Options(("machine", "ti99-4a")),
            [s_ti99Video, s_ti99Expansion, s_ti99DiskController, s_ti99Rs232, .. s_cardPrinting, s_ti99Pcode, s_ti99Speech, s_ti99ExtendedBasic, s_ti99Sound]),
        new("ti99-4qi", "TI-99/4QI",
            "The TI-99/4A of 1983, whose menu leaves out cartridges of ROM alone",
            Options(("machine", "ti99-4a"), ("model", "99-4qi")),
            [s_ti99Video, s_ti99Expansion, s_ti99DiskController, s_ti99Rs232, .. s_cardPrinting, s_ti99Pcode, s_ti99Speech, s_ti99ExtendedBasic, s_ti99Sound]),
        new("ti99-4", "TI-99/4",
            "The first of 1979: a 40-key keyboard, the TMS9918 and Equation Calculator in its menu",
            Options(("machine", "ti99-4a"), ("model", "99-4")),
            [s_ti99Expansion, s_ti99DiskController, s_ti99Rs232, .. s_cardPrinting, s_ti99Pcode, s_ti99Speech, s_ti99ExtendedBasic, s_ti99Sound]),
        new("msx", "Spectravideo SVI-728 (MSX)",
            "Z80 at 3.58 MHz, MSX BASIC 1.0, 64 KB, the TMS9918A's 256x192 screen and the AY-3-8910",
            Options(("machine", "msx")), [s_msxVideo, s_msxDisk, .. s_printing, s_msxSound]),
        new("cx5m", "Yamaha CX5M (MSX)",
            "Z80 at 3.58 MHz, MSX BASIC 1.0, 32 KB, a 256x192 screen and an FM synthesizer with a music keyboard and MIDI",
            Options(("machine", "msx"), ("model", "cx5m")), [s_cx5mVideo, s_cx5mFmUnit, s_msxDisk, .. s_printing, s_cx5mSound]),
        new("nms8250", "Philips NMS 8250 (MSX2)",
            "Z80 at 3.58 MHz, MSX BASIC 2.1, 128 KB, the V9938's 512x212 and 256-color screens and two disk drives",
            Options(("machine", "msx"), ("model", "nms8250")), [.. s_printing, s_msxSound]),
        new("fsa1wx", "Panasonic FS-A1WX (MSX2+)",
            "Z80 at 3.58 MHz, MSX BASIC 3.0, 64 KB, the V9958's 19,268 colors, FM music and a disk drive",
            Options(("machine", "msx"), ("model", "fsa1wx")), [s_msxProgramSwitch, .. s_printing, s_msxPlusSound]),
        new("fsa1st", "Panasonic FS-A1ST (MSX turbo R)",
            "R800 at 7.16 MHz and Z80, MSX BASIC 4.0, 256 KB, the V9958, FM music, PCM sound and a disk drive",
            Options(("machine", "msx"), ("model", "fsa1st")), [s_msxProgramSwitch, .. s_printing, s_msxTurboSound]),
        new("spectrum", "ZX Spectrum 48K",
            "Z80 at 3.5 MHz, Sinclair BASIC, 48 KB and a 256x192 screen in 8 colors, bright or not",
            Options(("machine", "spectrum")), [s_spectrumJoystick, s_interface1, .. s_spectrumPrinting, s_spectrumSound]),
        new("spectrum16", "ZX Spectrum 16K",
            "The smaller model, with 16 KB",
            Options(("machine", "spectrum"), ("model", "16k")), [s_spectrumJoystick, s_interface1, .. s_spectrumPrinting, s_spectrumSound]),
        new("spectrum128", "ZX Spectrum 128",
            "Z80 at 3.55 MHz, 128 BASIC and 48 BASIC, 128 KB and the AY-3-8912's sound",
            Options(("machine", "spectrum"), ("model", "128k")), [s_spectrumJoystick, s_interface1, .. s_spectrumPrinting, s_spectrum128Sound]),
        new("spectrumplus2", "ZX Spectrum +2",
            "Amstrad's grey one: the 128 with two joystick ports",
            Options(("machine", "spectrum"), ("model", "plus2")), [s_plus2Joystick, s_interface1, .. s_spectrumPrinting, s_spectrum128Sound]),
        new("spectrumplus2a", "ZX Spectrum +2A",
            "Amstrad's black one: +3 BASIC, more ways to page the RAM and a printer port",
            Options(("machine", "spectrum"), ("model", "plus2a")), [s_plus2Joystick, .. s_printing, s_spectrum128Sound]),
        new("spectrumplus3", "ZX Spectrum +3",
            "The +2A with +3DOS and 3-inch disk drives",
            Options(("machine", "spectrum"), ("model", "plus3")), [s_plus2Joystick, .. s_printing, s_spectrum128Sound]),
        new("zx81", "Sinclair ZX81",
            "Z80 at 3.25 MHz, which makes the 32x24 black and white screen itself, 8K BASIC and 1 or 16 KB",
            Options(("machine", "zx81")), [s_zx81Ram, .. s_zxPrinting]),
        new("zx80", "Sinclair ZX80",
            "The first one, with 4K BASIC and no picture while a program runs",
            Options(("machine", "zx81"), ("model", "zx80")), [s_zx81Ram]),
        new("ts1000", "Timex Sinclair 1000",
            "The ZX81 for America, with 2 or 16 KB",
            Options(("machine", "zx81"), ("model", "ts1000")), [s_ts1000Ram, .. s_zxPrinting]),
        new("ts1500", "Timex Sinclair 1500",
            "The TS1000 with 16 KB inside and a better keyboard",
            Options(("machine", "zx81"), ("model", "ts1500")), [.. s_zxPrinting]),
        new("jupiterace", "Jupiter Ace",
            "Z80 at 3.25 MHz with FORTH in place of BASIC, a 32x24 white on black screen and 3 to 51 KB",
            Options(("machine", "jupiterace")), [s_aceRam, s_aceSound]),
        new("cpc464", "Amstrad CPC 464",
            "Z80 at 4 MHz, Locomotive BASIC 1.0, 64 KB, 27 colors, the AY-3-8912 and a cassette recorder",
            Options(("machine", "cpc"), ("model", "464")), [s_cpcDisks, .. s_printing, s_cpcSound]),
        new("cpc664", "Amstrad CPC 664",
            "The 464 with a 3-inch disk drive in place of the recorder, and Locomotive BASIC 1.1",
            Options(("machine", "cpc"), ("model", "664")), [.. s_printing, s_cpcSound]),
        new("cpc6128", "Amstrad CPC 6128",
            "The 664 with 128 KB, which runs CP/M Plus",
            Options(("machine", "cpc")), [.. s_printing, s_cpcSound]),
        new("ibmpc", "IBM PC",
            "8088 at 4.77 MHz, 640 KB, a CGA, an EGA, a VGA or an MDA, Cassette BASIC and PC DOS",
            Options(("machine", "ibmpc")),
                [s_pcRam, s_pcAdapter, s_pcCgaVersion, s_pcEgaMonitor, s_pcEgaMemory, s_pcVgaMonitor, s_pcDrives, .. s_printing, s_pcSerialPort, s_pcSoundCard, s_pcMidiCard, s_pcMidiOut, s_pcSound]),
        new("ibmpcxt", "IBM PC XT",
            "8088 at 4.77 MHz, 640 KB, hard disks, a CGA, an EGA, a VGA or an MDA, Cassette BASIC and PC DOS",
            Options(("machine", "ibmpc"), ("model", "5160")),
            [s_xtBios, s_xtRam, s_pcAdapter, s_pcCgaVersion, s_pcEgaMonitor, s_pcEgaMemory, s_pcVgaMonitor, s_xtDrives, s_xtHardDisk, .. s_printing, s_pcSerialPort, s_pcSoundCard, s_pcMidiCard, s_pcMidiOut, s_pcSound]),
        new("ibmpcat", "IBM PC AT",
            "80286 at 6 or 8 MHz, 640 KB and extended memory, a CGA, an EGA, a VGA or an MDA, 1.2 MB diskettes, fixed disks and PC DOS",
            Options(("machine", "ibmpc"), ("model", "5170")),
            [s_atClock, s_atRam, s_atExtended, s_pcAdapter, s_pcCgaVersion, s_pcEgaMonitor, s_pcEgaMemory, s_pcVgaMonitor, s_atDrives, .. s_printing, s_pcSerialPort, s_pcSoundCard, s_pcMidiCard, s_pcMidiOut, s_pcSound]),
        new("clone286", "286 clone",
            "A PC AT as other makers built it later: an 80286 at 12 to 25 MHz, with its cards at 8 MHz, 3.5-inch diskettes and hard disks of any size",
            Options(("machine", "ibmpc"), ("model", "clone286")),
            [s_cloneClock, s_cloneBios, s_atRam, s_atExtended, s_pcAdapter, s_pcCgaVersion, s_pcEgaMonitor, s_pcEgaMemory, s_pcVgaMonitor, s_cloneDrives, .. s_printing, s_pcSerialPort, s_pcSoundCard, s_pcMidiCard, s_pcMidiOut, s_pcSound]),
        new("pcjr", "IBM PCjr",
            "8088 at 4.77 MHz, 128 KB, 16 colors at 320x200, three voices of sound, two cartridge slots and Cassette BASIC",
            Options(("machine", "pcjr")), [s_pcjrRam, s_pcjrDrive, .. s_printing, s_pcjrSound]),
        new("tandy1000", "Tandy 1000",
            "8088 at 4.77 MHz, 640 KB, CGA's modes and 16 colors at 320x200, three voices of sound, and MS-DOS",
            Options(("machine", "tandy1000")), [s_tandyRam, s_tandyDrives, s_tandyHardDisk, .. s_printing, s_pcSerialPort, s_pcSoundCard, s_pcMidiCard, s_pcMidiOut, s_tandySound]),
        new("tandy1000sx", "Tandy 1000 SX",
            "The 1000 of 1986: an 8088 at 7.16 or 4.77 MHz and DMA on the main board",
            Options(("machine", "tandy1000"), ("model", "1000sx")), [s_tandyRam, s_tandyAdapter, s_pcVgaMonitor, s_tandyDrives, s_tandyHardDisk, .. s_printing, s_pcSerialPort, s_pcSoundCard, s_pcMidiCard, s_pcMidiOut, s_tandySound]),
    ];

    private static readonly string[] s_appleDisks = ["dsk", "do", "po", "woz", "nib", "d13", "2mg", "hdv", "a2r", "scp", "raw"];
    private static readonly string[] s_iicDisks = ["dsk", "do", "po", "woz", "nib", "a2r", "scp", "raw"];
    private static readonly string[] s_iicPlusDisks = ["2mg", "po", "img", "dsk", "do", "woz", "nib", "a2r", "scp", "raw"];
    private static readonly string[] s_iigsDisks = ["2mg", "po", "hdv", "img", "dsk", "do", "woz", "nib", "a2r", "scp", "raw"];
    private static readonly string[] s_trs80Disks = ["dsk", "jv1", "jv3", "dmk", "imd", "td0", "hfe", "a2r", "scp", "raw"];
    private static readonly string[] s_model2Disks = ["imd", "dmk", "jv3", "dsk", "td0", "hfe", "a2r", "scp", "raw"];
    private static readonly string[] s_petDisks = ["d64", "d67", "g64", "a2r", "scp", "raw"];
    private static readonly string[] s_commodoreDisks = ["d64", "g64", "nib", "nbz", "a2r", "scp", "raw"];
    private static readonly string[] s_commodoreTapes = ["tap", "wav", "prg", "t64"];
    private static readonly string[] s_msxDisks = ["dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"];
    private static readonly string[] s_stDisks = ["st", "msa", "stx", "ipf", "dmk", "imd", "hfe", "a2r", "scp", "raw"];
    private static readonly string[] s_pcDisks = ["img", "ima", "imd", "td0", "dmk", "hfe", "a2r", "scp", "raw"];
    private static readonly string[] s_stCartridges = ["bin", "img", "rom"];
    private static readonly string[] s_stExecutables = ["prg", "app", "tos", "ttp"];
    private static readonly string[] s_threeInchDisks = ["dsk", "ipf", "dmk", "imd", "hfe", "a2r", "scp", "raw"];
    private static readonly string[] s_cpcTapes = ["cdt", "tzx", "wav"];
    private static readonly string[] s_spectrumTapes = ["tzx", "tap", "wav"];
    private static readonly string[] s_spectrumCartridges = ["rom", "bin"];
    private static readonly string[] s_spectrumSnapshots = ["z80", "sna"];

    // What the Spectrums before the +2A take, whose disks are the ZX Interface 1's Microdrive cartridges.
    private static readonly MachineMedia s_spectrumMedia = new(
        ["mdr"],
        s_spectrumTapes,
        s_spectrumCartridges,
        s_spectrumSnapshots,
        DiskOption: "microdrives");

    private static readonly string[] s_zx81Tapes = ["tzx", "p", "p81", "wav"];
    private static readonly string[] s_zx81Programs = ["p", "p81"];

    // What the Color Computers and their clones take.
    private static readonly MachineMedia s_cocoMedia = new(
        ["dsk", "jvc", "vdk", "dmk", "hfe", "a2r", "scp", "raw"],
        ["cas", "wav"],
        ["ccc", "rom"],
        []);

    // What the Dragons take.
    private static readonly MachineMedia s_dragonMedia = new(["vdk", "dsk", "jvc", "dmk", "hfe", "a2r", "scp", "raw"], ["cas", "wav"], ["dgn", "rom"], []);

    // What the 8-bit Ataris take.
    private static readonly MachineMedia s_atariMedia = new(
        ["atr", "xfd", "atx", "a2r", "scp", "raw"],
        ["cas", "wav"],
        ["rom", "car"],
        ["xex"]);

    private static readonly string[] s_macDisks = ["dc42", "image", "img", "dsk", "moof", "a2r", "scp", "raw"];
    private static readonly string[] s_c128Disks = ["d64", "g64", "d71", "g71", "d81", "nib", "nbz", "a2r", "scp", "raw"];

    // What each machine starts with, by its id, as machines.ts's diskFormats, diskOption, tapeFormats, tapeOption,
    // cartridgeFormats and executableFormats have it; a test reads that file to keep the two the same. A machine left
    // out starts with nothing but itself.
    private static readonly Dictionary<string, MachineMedia> s_media = new()
    {
        ["apple2-iie-enhanced"] = new(s_appleDisks, [], [], [], DiskOption: "diskImage"),
        ["apple2-iie"] = new(s_appleDisks, [], [], [], DiskOption: "diskImage"),
        ["apple2-iic"] = new(s_iicDisks, [], [], [], DiskOption: "diskImage"),
        ["apple2-iic-plus"] = new(s_iicPlusDisks, [], [], [], DiskOption: "diskImage"),
        ["apple2-iiplus"] = new(s_appleDisks, [], [], [], DiskOption: "diskImage"),
        ["apple2-ii"] = new(s_appleDisks, [], [], [], DiskOption: "diskImage"),
        ["apple3"] = new(["dsk", "do", "po", "woz", "nib", "a2r", "scp", "raw"], [], [], []),
        ["apple3-plus"] = new(["dsk", "do", "po", "woz", "nib", "a2r", "scp", "raw"], [], [], []),
        ["trs80-model1-level2"] = new(s_trs80Disks, ["cas"], [], []),
        ["trs80-model1-level1"] = new([], ["cas"], [], []),
        ["trs80-model3"] = new(s_trs80Disks, ["cas"], [], []),
        ["trs80-model3-level1"] = new([], ["cas"], [], []),
        ["trs80-model4"] = new(s_trs80Disks, ["cas"], [], []),
        ["trs80-model4p"] = new(s_trs80Disks, [], [], []),
        ["trs80-model2"] = new(s_model2Disks, [], [], []),
        ["trs80-model12"] = new(s_model2Disks, [], [], []),
        ["trs80-model16"] = new(s_model2Disks, [], [], []),
        ["trs80-model100"] = new(["pdd1", "pdd2"], ["wav", "ba", "do", "co"], [], [], DiskOption: "tpdd"),
        ["tandy102"] = new(["pdd1", "pdd2"], ["wav", "ba", "do", "co"], [], [], DiskOption: "tpdd"),
        ["apple1"] = new([], ["wav"], [], []),
        ["coco1"] = s_cocoMedia,
        ["coco2"] = s_cocoMedia,
        ["coco3"] = s_cocoMedia,
        ["cp400"] = s_cocoMedia,
        ["mx1600"] = s_cocoMedia,
        ["color64"] = s_cocoMedia,
        ["cd6809"] = s_cocoMedia,
        ["microsep1600"] = s_cocoMedia,
        ["microsep3"] = s_cocoMedia,
        ["dragon32"] = s_dragonMedia,
        ["dragon64"] = s_dragonMedia,
        ["tano64"] = s_dragonMedia,
        ["dragon200"] = s_dragonMedia,
        ["dragon200e"] = s_dragonMedia,
        ["pet2001-basic2"] = new([], s_commodoreTapes, [], [], "cassette1"),
        ["pet2001"] = new([], s_commodoreTapes, [], [], "cassette1"),
        ["pet4032"] = new(s_petDisks, s_commodoreTapes, [], [], "cassette1"),
        ["pet4032-business"] = new(s_petDisks, s_commodoreTapes, [], [], "cassette1"),
        ["vic20"] = new(s_commodoreDisks, s_commodoreTapes, ["a0", "b0", "20", "40", "60", "70", "prg", "crt", "bin"], []),
        ["c64"] = new(["d64", "g64", "d81", "nib", "nbz", "a2r", "scp", "raw"], s_commodoreTapes, ["crt", "bin"], []),
        ["c128"] = new(s_c128Disks, s_commodoreTapes, ["crt", "bin"], []),
        ["bbcb"] = new(["ssd", "dsd", "hfe", "a2r", "scp", "raw"], ["uef"], [], []),
        ["bbca"] = new([], ["uef"], [], []),
        ["atari800"] = s_atariMedia,
        ["atari400"] = s_atariMedia,
        ["atari1200xl"] = s_atariMedia,
        ["atari600xl"] = s_atariMedia,
        ["atari800xl"] = s_atariMedia,
        ["atari65xe"] = s_atariMedia,
        ["atari130xe"] = s_atariMedia,
        ["atarist"] = new(s_stDisks, [], s_stCartridges, s_stExecutables),
        ["megast"] = new(s_stDisks, [], s_stCartridges, s_stExecutables),
        ["stacy"] = new(s_stDisks, [], s_stCartridges, s_stExecutables),
        ["atariste"] = new(s_stDisks, [], s_stCartridges, s_stExecutables),
        ["megaste"] = new(s_stDisks, [], s_stCartridges, s_stExecutables),
        ["altair"] = new(["dsk", "nsi"], ["tap"], [], []),
        ["imsai"] = new(["dsk", "img", "imd", "dmk", "td0", "hfe", "a2r", "scp", "raw"], [], [], []),
        ["sol20"] = new(["nsi", "raw"], ["wav", "svt", "ent"], [], [], "cassette1"),
        ["sol10"] = new([], ["wav", "svt", "ent"], [], [], "cassette1"),
        ["kaypro2"] = new(["img", "dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"], [], [], []),
        ["kaypro4"] = new(["img", "dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"], [], [], []),
        ["apple2gs"] = new(s_iigsDisks, [], [], [], DiskOption: "diskImage"),
        ["apple2gs-rom03"] = new(s_iigsDisks, [], [], [], DiskOption: "diskImage"),
        ["lisa"] = new(["image", "dc42", "a2r", "scp", "raw"], [], [], []),
        ["mac128k"] = new(s_macDisks, [], [], []),
        ["mac512k"] = new(s_macDisks, [], [], []),
        ["mac512ke"] = new(s_macDisks, [], [], []),
        ["macplus"] = new(s_macDisks, [], [], []),
        ["macse"] = new(s_macDisks, [], [], []),
        ["macsefdhd"] = new(s_macDisks, [], [], []),
        ["macclassic"] = new(s_macDisks, [], [], []),
        ["colecovision"] = new([], [], ["col", "rom", "bin"], []),
        ["adam"] = new(["dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"], ["ddp"], ["col", "rom", "bin"], [], "dataPack1"),
        ["alto"] = new(["dsk", "dsk44"], [], [], []),
        ["alto1"] = new(["dsk", "dsk44"], [], [], []),
        ["ti99-4a"] = new(["dsk", "dmk", "hfe", "a2r", "scp", "raw"], ["wav"], ["rpk", "bin"], [], "cassette1"),
        ["ti99-4qi"] = new(["dsk", "dmk", "hfe", "a2r", "scp", "raw"], ["wav"], ["rpk", "bin"], [], "cassette1"),
        ["ti99-4"] = new(["dsk", "dmk", "hfe", "a2r", "scp", "raw"], ["wav"], ["rpk", "bin"], [], "cassette1"),
        ["msx"] = new(s_msxDisks, ["cas", "wav"], ["rom", "bin"], []),
        ["cx5m"] = new(s_msxDisks, ["cas", "wav"], ["rom", "bin"], []),
        ["nms8250"] = new(s_msxDisks, ["cas", "wav"], ["rom", "bin"], []),
        ["fsa1wx"] = new(s_msxDisks, ["cas", "wav"], ["rom", "bin"], []),
        ["fsa1st"] = new(s_msxDisks, [], ["rom", "bin"], []),
        ["spectrum"] = s_spectrumMedia,
        ["spectrum16"] = s_spectrumMedia,
        ["spectrum128"] = s_spectrumMedia,
        ["spectrumplus2"] = s_spectrumMedia,
        ["spectrumplus2a"] = new([], s_spectrumTapes, [], s_spectrumSnapshots),
        ["spectrumplus3"] = new(s_threeInchDisks, s_spectrumTapes, [], s_spectrumSnapshots),
        ["zx81"] = new([], s_zx81Tapes, [], s_zx81Programs),
        ["zx80"] = new([], ["tzx", "o", "wav"], [], ["o"]),
        ["ts1000"] = new([], s_zx81Tapes, [], s_zx81Programs),
        ["ts1500"] = new([], s_zx81Tapes, [], s_zx81Programs),
        ["jupiterace"] = new([], ["tap", "tzx", "wav"], [], ["ace"]),
        ["cpc464"] = new(s_threeInchDisks, s_cpcTapes, [], []),
        ["cpc664"] = new(s_threeInchDisks, s_cpcTapes, [], []),
        ["cpc6128"] = new(s_threeInchDisks, s_cpcTapes, [], []),
        ["ibmpc"] = new(s_pcDisks, ["wav"], [], []),
        ["ibmpcxt"] = new(s_pcDisks, [], [], []),
        ["ibmpcat"] = new(s_pcDisks, [], [], []),
        ["clone286"] = new(s_pcDisks, [], [], []),
        ["pcjr"] = new(s_pcDisks, ["wav"], ["rom", "bin"], []),
        ["tandy1000"] = new(s_pcDisks, [], [], []),
        ["tandy1000sx"] = new(s_pcDisks, [], [], []),
    };

    private static readonly string[] s_hardDisks = ["hda", "chd"];

    // The models a launch option names, as the debug host reads them, by machine: an alias, or none for its default.
    private static readonly Dictionary<string, Dictionary<string, string>> s_models = new()
    {
        ["apple2"] = new() { [""] = "iie-enhanced", ["enhanced"] = "iie-enhanced", ["original"] = "iie" },
        ["apple3"] = new() { ["iii"] = "" },
        ["coco"] = new() { [""] = "coco2" },
        ["dragon"] = new() { [""] = "dragon64" },
        ["pet"] = new() { [""] = "pet2001-basic2" },
        ["apple2gs"] = new() { [""] = "rom01" },
        ["bbc"] = new() { [""] = "bbcb" },
        ["atari800"] = new() { [""] = "atari800" },
        ["osi400"] = new() { [""] = "6502" },
        ["mac512k"] = new() { ["512k"] = "" },
        ["ti99-4a"] = new() { ["99-4a"] = "" },
        ["atarist"] = new() { ["st"] = "" },
        ["msx"] = new() { ["svi728"] = "" },
        ["spectrum"] = new() { ["48k"] = "" },
        ["zx81"] = new() { ["zx81"] = "" },
        ["cpc"] = new() { ["6128"] = "" },
        ["ibmpc"] = new() { ["5150"] = "" },
        ["tandy1000"] = new() { ["1000"] = "" },
        ["kaypro2"] = new() { ["2"] = "", ["kaypro2"] = "", ["kaypro4"] = "4" },
        ["alto"] = new() { ["alto2"] = "" },
        ["sol"] = new()
        {
            [""] = "sol20",
            ["sol-20"] = "sol20",
            ["20"] = "sol20",
            ["sol-10"] = "sol10",
            ["10"] = "sol10"
        },
        ["trs80-model3"] = new()
        {
            [""] = "3",
            ["III"] = "3",
            ["model3"] = "3",
            ["model4"] = "4",
            ["4P"] = "4p",
            ["model4p"] = "4p"
        },
        ["trs80-model100"] = new()
        {
            [""] = "100",
            ["m100"] = "100",
            ["model100"] = "100",
            ["t102"] = "102",
            ["tandy102"] = "102"
        },
        ["trs80-model2"] = new()
        {
            [""] = "2",
            ["II"] = "2",
            ["model2"] = "2",
            ["model12"] = "12",
            ["16b"] = "16",
            ["6000"] = "16",
            ["model16"] = "16"
        },
    };

    // The machine names the debug host takes for another: the Model 4 is the Model III's machine, a 4 unless it says.
    private static readonly Dictionary<string, (string Machine, string Model)> s_aliases = new()
    {
        ["apple2e"] = ("apple2", ""),
        ["trs80-model4"] = ("trs80-model3", "4"),
    };

    /// <summary>
    ///  Gets the machine a launch configuration's machine name is, as the debug host reads it: <c>apple2e</c> is an
    ///  Apple II, and <c>trs80-model4</c> a Model III.
    /// </summary>
    /// <param name="machine">The name.</param>
    /// <returns>The machine it names.</returns>
    internal static string Kind(string machine) => s_aliases.TryGetValue(machine, out (string Machine, string Model) alias) ? alias.Machine : machine;

    /// <summary>
    ///  Finds a machine by its id.
    /// </summary>
    /// <param name="id">The machine's id.</param>
    /// <returns>The machine, or null.</returns>
    internal static CatalogMachine? ById(string id) => Machines.FirstOrDefault(machine => machine.Id == id);

    /// <summary>
    ///  Gets the launch configuration that starts a machine as it is.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>Its configuration, named for it.</returns>
    internal static JsonObject Configuration(CatalogMachine machine)
    {
        JsonObject configuration = new() { ["name"] = machine.Label };
        foreach ((string key, string value) in machine.Configuration) { configuration[key] = value; }

        // The disk drives it was sold with, which a launch leaves out unless it is given disks.
        if (machine.Id is "trs80-model4" or "trs80-model4p") { configuration["diskController"] = true; }
        return configuration;
    }

    /// <summary>
    ///  Gets the files a machine can start with.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>Its disk, tape, cartridge and executable formats.</returns>
    internal static MachineMedia Media(CatalogMachine machine) => s_media.GetValueOrDefault(machine.Id, MachineMedia.None);

    /// <summary>
    ///  Gets what a machine can start with, in the order Start Machine's second quick pick lists them, as the
    ///  extension's <c>runChoices</c> words them: itself, then an executable, a cartridge, a disk and a tape, each only
    ///  where the machine takes one.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The choices, the bare machine first.</returns>
    internal static IReadOnlyList<StartChoice> StartChoices(CatalogMachine machine)
    {
        MachineMedia media = Media(machine);
        string kind = machine.Configuration["machine"];
        List<StartChoice> choices = [new(StartKind.Machine, "Just the machine", "Boots it as it is", [])];
        if (media.Executables.Count != 0)
        {
            (string label, string detail) = kind switch
            {
                "spectrum" or "jupiterace" => ("A snapshot", "Goes on from the moment it was saved"),
                "zx81" => ("A program's file", "Puts it in memory at once, as LOAD does from a tape"),
                _ => ("An executable", "Boots it from the first drive, on a disk built for it"),
            };

            choices.Add(new(StartKind.Executable, label, detail, media.Executables));
        }

        if (media.Cartridges.Count != 0)
        {
            // Only Atari's left slot shares BASIC; the other machines have a separate cartridge port or expansion slot.
            string detail = kind switch
            {
                "vic20" => "Plugs it into the expansion port; one that starts itself runs at power-on",
                "c64" => "Plugs it into the expansion port; one that starts itself runs at power-on. Cartridges with RAM or freezer state are launch-only",
                "c128" => "Plugs it into the expansion port: the 128's own, or a 64's, which starts C64 mode. Cartridges with RAM or freezer state are launch-only",
                "coco" or "dragon" => "Plugs it into the cartridge port at launch; a ROM pack can start itself",
                "colecovision" => "Plugs it into the cartridge slot; OS7 starts it after its title screen, or at once",
                "adam" => "Plugs it into the cartridge slot and starts it, as the cartridge reset switch does",
                "atari800" when machine.HasBuiltInAtariBasic => "Plugs it into the cartridge slot, over the built-in BASIC",
                "atari800" => "Plugs it into the left slot in place of BASIC",
                "atarist" => "Plugs it into the cartridge port, where TOS looks for one as it starts",
                "msx" => "Plugs it into the cartridge slot, where the BIOS starts it; one over 64 KB is banked as its program expects",
                "spectrum" => "Plugs it into the ZX Interface 2, in place of the Spectrum's own ROM",
                "pcjr" => "Plugs it into the left cartridge slot, where the BIOS or Cassette BASIC starts it",
                "ti99-4a" => "Plugs it in the cartridge port: a .rpk package, or a ROM image, banked when over 8 KB",
                _ => "Plugs it into the cartridge slot",
            };

            choices.Add(new(StartKind.Cartridge, "A cartridge", detail, media.Cartridges));
        }

        if (media.Disks.Count != 0)
        {
            // The BBC Micro boots a disk with SHIFT held as it starts, as SHIFT-BREAK does.
            string detail = kind switch
            {
                "pet" => "Puts it in drive 0 of the 4040 at device 8",
                "vic20" => "Puts it in a 1541 on the serial bus as device 8",
                "c64" => "Puts it in a 1541, or a .d81 in a 1581, on the serial bus as device 8",
                "c128" => "Puts it in the drive, or a .d81 in a 1581, on the serial bus as device 8",
                "bbc" => "Boots it from drive 0, as SHIFT-BREAK does",
                "trs80-model100" => "Puts it in the Portable Disk Drive on the RS-232 port",
                "ti99-4a" => "Puts it in DSK1 of the disk controller in the expansion box",
                "sol" => "Puts it in drive 1 of the North Star MDS-A (EXEC E900), MDS-A-D (EXEC E800) for a double-density disk, or Helios II (.raw)",
                "spectrum" when media == s_spectrumMedia => "Puts it in Microdrive 1 of the ZX Interface 1, where RUN starts one with a program named run",
                "spectrum" => "Puts it in drive A, and starts it with the menu's Loader",
                "apple2" when media.Disks == s_iicPlusDisks => "Boots it from the first drive of its size",
                "cpc" => "Puts it in drive A, where CAT lists its programs and RUN\" with a name starts one",
                "apple2gs" => "Boots it from the first drive of its size, or a hard disk from a controller in slot 7",
                _ => "Boots it from the first drive",
            };

            // Slot 7's controller takes a compressed hard disk too, and an Atari ST's drive a preserved disk.
            IReadOnlyList<string> formats = media.Disks != s_iicDisks && media.Disks != s_iicPlusDisks && kind is "apple2" or "apple2gs"
                ? [.. media.Disks, "chd"]
                : media.Disks == s_stDisks ? [.. s_stDisks, "ipf"] : media.Disks;

            string name = media == s_spectrumMedia ? "A Microdrive cartridge" : "A disk image";
            choices.Add(new(StartKind.Disk, name, detail, formats));
        }

        // Their hard disk ports, the PC XT's and AT's adapters and the Tandy 1000's card (docs/Macintosh.md, docs/AtariST.md,
        // docs/IbmPc.md, docs/IbmPcAt.md and docs/Tandy1000.md). An .img is a floppy's more often, and goes in the hard disk's row.
        if (kind is "macplus" or "macse" or "atarist" or "tandy1000" || machine.Id is "ibmpcxt" or "ibmpcat" or "clone286")
        {
            string from = machine.Id is "ibmpcxt" or "ibmpcat" or "clone286" || kind == "tandy1000"
                ? "Boots it as fixed disk 0, drive C"
                : "Boots it from its hard disk port";

            choices.Add(new(StartKind.HardDisk, "A hard disk image", from, s_hardDisks));
        }

        if (media.Tapes.Count != 0)
        {
            if (kind == "adam")
            {
                choices.Add(new(
                    StartKind.Tape,
                    "A Data Pack",
                    "Puts it in the first Data Pack drive, which EOS boots",
                    media.Tapes));
            }
            else
            {
                string player = kind switch
                {
                    "pet" or "vic20" or "c64" or "c128" => "the Datasette, with PLAY down",
                    "ti99-4a" => "CS1, played once the console reads it with the motor on",
                    _ => "the cassette player",
                };

                string detail = kind == "altair" ? "Loads it with MBL, MITS's tape loader" : $"Puts it in {player}";
                choices.Add(new(StartKind.Tape, "A tape", detail, media.Tapes));
            }
        }

        return choices;
    }

    /// <summary>
    ///  Gets the launch configuration that starts a machine with a file, as the extension's <c>setupConfiguration</c>
    ///  makes it: a disk goes in its <c>diskOption</c>, the first of <c>disks</c> unless a machine says otherwise,
    ///  which a BBC Micro <c>boot</c>s; a tape goes in the machine's tape option; a VIC-20's, 64's or 128's cartridge goes
    ///  in the expansion port beside BASIC, a CoCo's or Dragon's in its cartridge port, a ColecoVision's or Adam's in
    ///  its slot, and an Atari's takes BASIC's slot (<c>basicCartridge: "none"</c>).
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="kind">What it starts with.</param>
    /// <param name="path">The file, for any kind but the bare machine.</param>
    /// <returns>The configuration, named for the machine and the file.</returns>
    /// <exception cref="ArgumentException">
    ///  The machine takes no such thing, or the file is not one of its formats for it, or no file was given.
    /// </exception>
    internal static JsonObject Configuration(CatalogMachine machine, StartKind kind, string? path)
    {
        if (kind == StartKind.Machine) { return Configuration(machine); }
        StartChoice choice = StartChoices(machine).FirstOrDefault(candidate => candidate.Kind == kind)
            ?? throw new ArgumentException($"{machine.Label} does not start with {Article(machine, kind)}.", nameof(kind));

        if (string.IsNullOrEmpty(path))
        {
            throw new ArgumentException($"Choose {Article(machine, kind)} for {machine.Label}.", nameof(path));
        }

        // The file chooser's filter is a suggestion on some systems, so the file's extension is checked here.
        string extension = StartFile.KindOf(path);
        if (!choice.Formats.Contains(extension, StringComparer.OrdinalIgnoreCase))
        {
            throw new ArgumentException(
                $"{machine.Label} does not take {Path.GetFileName(path)} as {Article(machine, kind)}; it takes {string.Join(", ", choice.Formats.Select(format => "." + format))}.",
                nameof(path));
        }

        JsonObject configuration = Configuration(machine);
        configuration["name"] = $"{machine.Label}: {Path.GetFileName(path)}";
        string family = machine.Configuration["machine"];
        switch (kind)
        {
            case StartKind.Disk:
                string option = Media(machine).DiskOption;
                configuration[option] = Media(machine).ListsDisks ? new JsonArray(path) : path;
                if (family == "bbc") { configuration["boot"] = true; }
                break;
            case StartKind.HardDisk:
                configuration["hardDisks"] = new JsonArray(path);
                break;
            case StartKind.Tape:
                configuration[Media(machine).TapeOption] = path;

                // A Model 4 with drives and no disk waits for one, rather than starting the BASIC that loads the tape.
                if (machine.Id == "trs80-model4") { configuration.Remove("diskController"); }
                break;
            case StartKind.Executable:
                configuration["executable"] = path;
                break;
            case StartKind.Cartridge:
                configuration["cartridge"] = path;
                if (family == "atari800") { configuration["basicCartridge"] = "none"; }
                break;
        }

        return configuration;
    }

    /// <summary>
    ///  Gets why a launch configuration cannot take a setting, if it cannot, as the extension's <c>refusal</c> has it:
    ///  one that starts with disks keeps its drives, an Atari with a cartridge in BASIC's slot keeps BASIC out, a
    ///  Dragon with a cartridge in its one port takes no disk controller, a TI-99/4A with the P-Code card keeps its
    ///  memory expansion, a first Tandy 1000 has no hard disk card with 128 KB, and a 128 that starts with a disk that a
    ///  1541 cannot read, or has one in a drive now, keeps its 1571.
    /// </summary>
    /// <param name="name">The machine's name, for the message.</param>
    /// <param name="configuration">The configuration.</param>
    /// <param name="choice">The setting.</param>
    /// <param name="value">Its new value.</param>
    /// <param name="mediaFormats">The formats of the media in its drives now, such as <c>D71</c>, if known.</param>
    /// <returns>Why not, or null when it can.</returns>
    internal static string? Refusal(
        string name,
        JsonObject configuration,
        MachineChoice choice,
        object value,
        IEnumerable<string>? mediaFormats = null)
    {
        if (BringsHardDiskController(choice, configuration) && !Equals(value, HardDiskController))
        {
            return $"{name} starts with hard disks, so it keeps Myarc's hard disk controller.";
        }

        if (choice.Option == "diskController"
            && Text(configuration["machine"]) == "altair"
            && configuration["disks"] is JsonArray altairDisks
            && AltairDebugTarget.ImpliedController(altairDisks) is not null
            && Implied(choice, configuration) is var altairController
            && !Equals(value, altairController))
        {
            return altairController switch
            {
                AltairDebugTarget.Minidisk => $"{name} starts with a Minidisk, so it keeps the 88-MDS.",
                AltairDebugTarget.NorthStar => $"{name} starts with a North Star disk, so it keeps the North Star MDS-A.",
                _ => $"{name} starts with an 8-inch disk, so it keeps the 88-DCDD."
            };
        }

        if (choice.Option == "diskController"
            && Text(configuration["machine"]) == "sol"
            && configuration["disks"] is JsonArray solDisks
            && Equals(value, AltairDebugTarget.NorthStar)
            && SolDebugTarget.ImpliedController(solDisks) == SolDebugTarget.NorthStarDoubleDensity)
        {
            return $"{name} starts with a double-density disk or more than three drives, so it keeps the North Star MDS-A-D.";
        }

        if (choice.Option is "diskController" or "expansionInterface" or "diskInterface" && Equals(value, objB: false) && StartsWithDisks(configuration))
        {
            return $"{name} starts with disks in its drives, so it keeps its {choice.Label.ToLowerInvariant()}.";
        }

        if (choice.Option == "interface1" && Equals(value, objB: false) && StartsWithMicrodrives(configuration))
        {
            return $"{name} starts with a Microdrive cartridge, so it keeps its ZX Interface 1.";
        }

        // A disk that isn't there doesn't say which of MITS's controllers it is for, but it isn't North Star's.
        if (choice.Option == "diskController"
            && Text(configuration["machine"]) == "altair"
            && Equals(value, AltairDebugTarget.NorthStar)
            && configuration["disks"] is JsonArray named
            && named.Any(disk => Text(disk) is not null)
            && !StartsWithNorthStarDisk(configuration))
        {
            return $"{name} starts with a disk of MITS's, which the North Star MDS-A doesn't take.";
        }

        if (choice.Option == "diskDrives" && value is int drives && Implied(choice, configuration) is int needed && drives < needed)
        {
            return $"{name} starts with {(needed == 1 ? "a disk" : $"{needed} disks")}, so it keeps {(needed == 1 ? "a drive" : $"{needed} drives")}.";
        }

        if (choice.Option == "basicCartridge" && !Equals(value, objB: "none") && Text(configuration["cartridge"]) is not null)
        {
            return CatalogMachine.HasBuiltInBasic(Text(configuration["model"]))
                ? $"{name} starts with a cartridge, which covers the built-in BASIC."
                : $"{name} starts with a cartridge in BASIC's slot, so BASIC stays out.";
        }

        if (choice.Option == "diskController"
            && Equals(value, objB: true)
            && Text(configuration["machine"]) == "dragon"
            && Text(configuration["cartridge"]) is not null)
        {
            return $"{name} starts with a cartridge in its one port, so it takes no disk controller.";
        }

        if (choice.Option == "memoryExpansion" && Equals(value, objB: false) && HasPcodeCard(configuration))
        {
            return $"{name} has the P-Code card, so it keeps its memory expansion.";
        }

        if (Text(configuration["machine"]) == "tandy1000" && Text(configuration["model"]) != "1000sx")
        {
            if (choice.Option == "ramKilobytes" && Equals(value, objB: 128) && HasTandyHardDiskCard(configuration))
            {
                return $"{name} has the hard disk card, which needs more than 128 KB.";
            }

            if (choice.Option == "hardDiskCard"
                && Equals(value, objB: true)
                && configuration["ramKilobytes"] is JsonValue memory
                && memory.TryGetValue(out int kilobytes)
                && kilobytes == 128)
            {
                return $"{name} has 128 KB, and the hard disk card needs more.";
            }
        }

        if (choice.Option == "expansionInterface" && Equals(value, objB: false) && HasPrinter(configuration))
        {
            return $"{name} has a printer, so it keeps its Expansion Interface.";
        }

        if (choice.Option == "rs232Card" && Equals(value, objB: false) && HasPrinter(configuration))
        {
            return $"{name} has a printer, so it keeps its RS232 card.";
        }

        if (choice.Option == "interface1" && Equals(value, objB: false) && HasInterface1Printer(configuration))
        {
            return $"{name} has a printer on its ZX Interface 1, so it keeps the interface.";
        }

        if (choice.Option == "printer"
            && !Equals(value, objB: "none")
            && configuration["expansionInterface"] is JsonValue expansion
            && expansion.TryGetValue(out bool hasExpansion)
            && !hasExpansion)
        {
            return $"{name} has no Expansion Interface, whose port a printer needs.";
        }

        if (choice.Option == "printer" && !Equals(value, objB: "none") && Text(configuration["serialCable"]) == "line")
        {
            return $"{name} has a line's cable on its serial port, and a printer needs a printer's cable.";
        }

        if (choice.Option == "diskModel" && Equals(value, objB: "1541") && Starts1571Disk(configuration))
        {
            return $"{name} starts with a disk that a 1541 cannot read.";
        }

        if (choice.Option == "diskModel"
            && Equals(value, objB: "1541")
            && mediaFormats?.Any(Is1571Format) == true)
        {
            return $"{name} has a disk in a drive that a 1541 cannot read.";
        }

        return null;
    }

    /// <summary>
    ///  Gets a launch configuration without the start files it names that are gone: its disk image, disks, tapes,
    ///  cartridge and executable, as Start Machine or a launch puts them there, given as full paths. A gone disk
    ///  leaves its drive empty and an Apple II's <c>diskImage</c> its card, as <see cref="OffMachine"/> leaves out a
    ///  journal's gone images; any other gone file, an executable with the drive it would have made, is left out,
    ///  and with a gone cartridge the options for its board and RAM.
    /// </summary>
    /// <param name="configuration">The launch configuration.</param>
    /// <param name="problems">Where to say which files are gone.</param>
    /// <returns>The configuration, or a copy without the gone files.</returns>
    /// <remarks>
    ///  <para>
    ///   A machine kept in the settings names the files it was started with, so one moved or deleted since would
    ///   otherwise keep the app from starting. Relative paths, and files a launch reads that are not media, such as a
    ///   ROM, are the build's to refuse.
    ///  </para>
    /// </remarks>
    internal static JsonObject WithoutGoneMedia(JsonObject configuration, List<string> problems)
    {
        List<string> gone = GoneMedia(configuration);
        if (gone.Count == 0) { return configuration; }

        // Its own words, not the journal's, which speak of a disk kept from the last run.
        JsonObject without = OffMachine.WithoutGoneImages(configuration, gone, []);

        // What that keeps, an executable, or a disk image for a card the launch names itself, goes too.
        foreach (string option in s_goneOptions.Where(option => GonePath(without[option], option == "tpdd") is not null))
        {
            if (ReferenceEquals(without, configuration)) { without = (JsonObject)configuration.DeepClone(); }
            without.Remove(option);
        }

        // A TI-99/4A's or MSX's options for the launch's own cartridge are for nothing without it.
        if (configuration["cartridge"] is not null
            && without["cartridge"] is null
            && without[LaunchMedia.LaunchCartridge] is null)
        {
            without.Remove("cartridgeBoard");
            without.Remove("cartridgeRam");
        }

        if (configuration["cartridge2"] is not null
            && without["cartridge2"] is null
            && without[LaunchMedia.SecondLaunchCartridge] is null)
        {
            without.Remove("cartridge2Board");
            without.Remove("cartridge2Ram");
        }

        // A disk still named, as an Atari's first beside its executable, is the build's to refuse.
        List<string> left = GoneMedia(without);
        problems.AddRange(gone.Except(left).Select(path => $"{path} is gone, so the machine is built without it."));
        return without;
    }

    // A Lisa's ProFile is not one of them: a launch makes one that is not there (docs/Lisa.md), or refuses it.
    private static readonly string[] s_goneOptions = [.. LaunchMedia.StartOptions.Where(option => option != "profile")];

    // The full paths of the start files a configuration names that are not there.
    private static List<string> GoneMedia(JsonObject configuration)
    {
        List<string> gone = [];
        foreach (string option in s_goneOptions)
        {
            if (GonePath(configuration[option], option == "tpdd") is { } path) { gone.Add(path); }
        }

        foreach (string option in LaunchMedia.StartLists)
        {
            if (configuration[option] is not JsonArray disks) { continue; }
            foreach (JsonNode? disk in disks)
            {
                if (GonePath(disk) is { } path) { gone.Add(path); }
            }
        }

        return gone;
    }

    // A full path a launch option names whose file (or, for TPDD, folder) is not there, or null.
    private static string? GonePath(JsonNode? node, bool folder = false)
    {
        string? path = Text(node);
        if (string.IsNullOrEmpty(path) || !Path.IsPathFullyQualified(path) || File.Exists(path)) { return null; }
        return folder && Directory.Exists(path) ? null : path;
    }

    // A kind of file as a sentence names it.
    private static string Article(CatalogMachine machine, StartKind kind) => kind switch
    {
        StartKind.Disk when Media(machine) == s_spectrumMedia => "a Microdrive cartridge",
        StartKind.Disk => "a disk image",
        StartKind.HardDisk => "a hard disk image",
        StartKind.Tape => "a tape",
        StartKind.Cartridge => "a cartridge",
        StartKind.Executable => machine.Configuration["machine"] switch
        {
            "spectrum" or "jupiterace" => "a snapshot",
            "zx81" => "a program's file",
            _ => "an executable",
        },
        _ => "nothing",
    };

    /// <summary>
    ///  Gets the model a launch configuration's machine is, as the debug host reads it: <c>model4</c> is a Model III's
    ///  <c>4</c>, as <c>trs80-model4</c> without a model is.
    /// </summary>
    /// <param name="configuration">The launch configuration.</param>
    /// <returns>The model, or an empty string for a machine without one.</returns>
    internal static string Model(JsonObject configuration)
    {
        string machine = Text(configuration["machine"]) ?? "";
        string named = Text(configuration["model"])
            ?? (s_aliases.TryGetValue(machine, out (string Machine, string Model) alias) ? alias.Model : "");

        return s_models.TryGetValue(Kind(machine), out Dictionary<string, string>? models) && models.TryGetValue(named, out string? known)
            ? known
            : named;
    }

    /// <summary>
    ///  Gets the catalog machine a launch configuration starts, as the debug host reads its machine, model and rom.
    /// </summary>
    /// <param name="configuration">The launch configuration.</param>
    /// <returns>The machine, or null for one the catalog lacks.</returns>
    internal static CatalogMachine? Find(JsonObject configuration)
    {
        string kind = Kind(Text(configuration["machine"]) ?? "");
        string model = Model(configuration);

        // The Model I and the Model III choose Level I or Level II BASIC by their rom.
        bool roms = kind is "trs80-model1" or "trs80-model3";
        string rom = roms ? Text(configuration["rom"]) ?? "level2" : "";
        return Machines.FirstOrDefault(candidate => candidate.Configuration["machine"] == kind
            && (candidate.Configuration.TryGetValue("model", out string? own) ? own : "") == model
            && (!roms || (candidate.Configuration.TryGetValue("rom", out string? romOwn) ? romOwn : "level2") == rom));
    }

    /// <summary>
    ///  Gets the value a launch configuration gives a setting: its own, or what it is when left out, as the debug host
    ///  decides (<see cref="Implied"/>).
    /// </summary>
    /// <param name="choice">The setting.</param>
    /// <param name="configuration">The launch configuration.</param>
    /// <returns>The value.</returns>
    internal static object Value(MachineChoice choice, JsonObject configuration)
    {
        if (configuration[choice.Option] is JsonValue value && Plain(value) is { } plain)
        {
            return IsSol20DiskController(choice, configuration) ? NormalizeSolDiskController(plain) : plain;
        }

        return Implied(choice, configuration);
    }

    /// <summary>
    ///  Gets a launch configuration with a setting changed, leaving the option out when it is what it would be without
    ///  it. A TI-99/4A given the P-Code card gets the memory expansion it needs.
    /// </summary>
    /// <param name="configuration">The configuration.</param>
    /// <param name="choice">The setting.</param>
    /// <param name="value">Its new value.</param>
    /// <returns>A new configuration.</returns>
    internal static JsonObject WithSetting(JsonObject configuration, MachineChoice choice, object value)
    {
        JsonObject changed = (JsonObject)configuration.DeepClone();

        // A Macintosh's external or upper drive takes its disk with it.
        if (value is false && changed["disks"] is JsonArray disks)
        {
            if (choice.Option == "externalDrive" && disks.Count == 2) { disks.RemoveAt(1); }
            else if (choice.Option == "externalDrive" && disks.Count == 3) { disks[1] = null; }
            else if (choice.Option == "upperDrive" && disks.Count == 3) { disks.RemoveAt(2); }
        }

        // A TI-99/4A's P-Code card needs the memory expansion, which it brings when the launch doesn't rule it out.
        if (choice.Option == "pcodeCard"
            && value is true
            && changed["memoryExpansion"] is JsonValue expansion
            && expansion.TryGetValue(out bool has)
            && !has)
        {
            changed.Remove("memoryExpansion");
        }

        // So does a printer the board that its port is on, and its own settings leave with it.
        if (choice.Option == "printer")
        {
            changed.Remove(FormerImageWriter);
            changed["printer"] = Node(value);
            foreach (MachineChoice setting in s_printerSettings.Append(s_printerLineFeeds))
            {
                // A Grappler+'s own printer keeps them.
                if (!IsForPrinter(setting, changed)) { changed.Remove(setting.Option); }
            }

            if (!Equals(value, objB: "none"))
            {
                IEnumerable<string> boards = HasInterface1Printer(changed) ? [.. s_printerBoards, "interface1"] : s_printerBoards;
                foreach (string board in boards)
                {
                    if (changed[board] is JsonValue fitted && Plain(fitted) is false) { changed.Remove(board); }
                }
            }
        }

        // The Alto's Trident drives take their packs with them too, and the UniDisks their disks.
        if (DisksOf(choice) is { } images && value is int drives && changed[images] is JsonArray given)
        {
            while (given.Count > drives) { given.RemoveAt(given.Count - 1); }
            if (given.Count == 0) { changed.Remove(images); }
        }

        // A Tandy 1000's or a PC XT's hard disk card takes its disks with it, and the ZX Interface 1 its cartridges.
        if (choice.Option == "hardDiskCard" && value is false) { changed.Remove("hardDisks"); }
        if (choice.Option == "interface1" && value is false) { changed.Remove("microdrives"); }

        // An RS-232 interface's speed leaves with it.
        if (choice.Option == "userPort" && !Equals(value, objB: "rs232")) { changed.Remove("serialBaud"); }

        if (Equals(value, Implied(choice, changed)))
        {
            changed.Remove(choice.Option);
        }
        else
        {
            changed[choice.Option] = Node(value);
        }

        return changed;
    }

    /// <summary>
    ///  Gets whether a launch configuration starts with a disk in a drive that a 1541 cannot read and a 1571 can.
    /// </summary>
    /// <param name="configuration">The configuration.</param>
    /// <returns>True when it names one.</returns>
    internal static bool Starts1571Disk(JsonObject configuration)
    {
        if (configuration["disks"] is not JsonArray disks) { return false; }

        return disks.Select(Text).Any(path => path is not null && Is1571Format(StartFile.Extension(PackedImage.PlainPath(path)) ?? ""));
    }

    // Whether an image, by its extension or its format's name, is of a disk that a 1541 cannot read: one with two
    // sides, or an MFM one.
    private static bool Is1571Format(string format) => format.ToUpperInvariant() is
        "D71" or "G71" or "IMD" or "DMK" or "TD0" or "IMG" or "IMA" or "PC" or "HFE";

    /// <summary>
    ///  Gets whether a launch configuration starts with disks in its drives.
    /// </summary>
    /// <param name="configuration">The configuration.</param>
    /// <returns>True when it names disks.</returns>
    internal static bool StartsWithDisks(JsonObject configuration) => configuration["disks"] is JsonArray
    {
        Count: > 0
    };

    /// <summary>
    ///  Gets a value as JSON.
    /// </summary>
    /// <param name="value">A string, number or bool.</param>
    /// <returns>Its JSON.</returns>
    internal static JsonNode Node(object value) => value switch
    {
        bool flag => JsonValue.Create(flag),
        int number => JsonValue.Create(number),
        double real => JsonValue.Create(real),
        _ => JsonValue.Create(value.ToString() ?? ""),
    };

    /// <summary>
    ///  Gets what a setting is when a launch configuration leaves it out, as the debug host decides.
    /// </summary>
    /// <param name="choice">The setting.</param>
    /// <param name="configuration">The launch configuration; what it gives the setting itself doesn't matter.</param>
    /// <returns>
    ///  The setting's default, except that disks given, or a Dragon's DOS, bring their disk controller, which for an
    ///  Altair's Minidisk is the 88-MDS and for its North Star disk North Star's, a TI-99/4A's P-Code card its memory
    ///  expansion and its printer the RS232 card, a Macintosh's second disk its external drive and its third the upper
    ///  one, a TI-99/4A's hard disks Myarc's controller, a Tandy 1000's their card, a ZX Spectrum's
    ///  <c>microdrives</c> or printer, but for Sinclair's, the ZX Interface 1, an Alto's Trident packs and an Apple
    ///  IIc's or IIgs's <c>uniDiskImages</c> their drives, an Atari cartridge takes BASIC's place, an executable leaves
    ///  an XL's or XE's built-in BASIC off, and an IMSAI's software turns caps lock on. A Macintosh's former
    ///  <c>imageWriter</c> option is its printer. A TI-99/4A's program for TI Extended BASIC brings that cartridge too,
    ///  but only the program's file says so, and it isn't read here.
    /// </returns>
    internal static object Implied(MachineChoice choice, JsonObject configuration)
    {
        if (BringsHardDiskController(choice, configuration)) { return HardDiskController; }
        if (choice.Option == "diskController" && StartsWithMinidisk(configuration))
        {
            return AltairDebugTarget.Minidisk;
        }

        if (IsSol20DiskController(choice, configuration) && StartsWithHeliosDisk(configuration))
        {
            return SolDebugTarget.Helios;
        }

        if (IsSol20DiskController(choice, configuration) && StartsWithDisks(configuration))
        {
            return configuration["disks"] is JsonArray solDisks
                ? SolDebugTarget.ImpliedController(solDisks) ?? AltairDebugTarget.NorthStar
                : AltairDebugTarget.NorthStar;
        }

        if (choice.Option == "diskController" && StartsWithNorthStarDisk(configuration))
        {
            return AltairDebugTarget.NorthStar;
        }

        if (choice.Option is "diskController" or "diskInterface" && StartsWithDisks(configuration)) { return true; }
        if (choice.Option == "diskController" && NamesDragonDos(configuration)) { return true; }
        if (choice.Option == "memoryExpansion" && HasPcodeCard(configuration)) { return true; }
        if (choice.Option == "printer" && HasFormerImageWriter(configuration)) { return "imagewriter"; }
        if (choice.Option == "rs232Card" && HasPrinter(configuration)) { return true; }
        if (choice.Option == "diskDrives") { return DrivesNeeded(configuration); }
        if (choice.Option == "externalDrive" && NamesDisks(configuration, 2)) { return true; }
        if (choice.Option == "upperCase" && Text(configuration["software"]) is not (null or "none")) { return true; }
        if (choice.Option == "upperDrive" && NamesDisks(configuration, 3)) { return true; }
        if (DisksOf(choice) is { } images && configuration[images] is JsonArray disks) { return disks.Count; }

        if (choice.Option == "hardDiskCard" && configuration["hardDisks"] is JsonArray { Count: > 0 }) { return true; }
        if (choice.Option == "interface1" && BringsInterface1(configuration)) { return true; }

        bool basicOff = choice.Option == "basicCartridge"
            && (Text(configuration["cartridge"]) is not null
                || (Text(configuration["executable"]) is not null && CatalogMachine.HasBuiltInBasic(Text(configuration["model"]))));

        return basicOff ? "none" : choice.Default;
    }

    // Whether a ZX Spectrum has cartridges or a printer for the ZX Interface 1.
    private static bool BringsInterface1(JsonObject configuration) =>
        StartsWithMicrodrives(configuration) || HasInterface1Printer(configuration);

    // Whether a ZX Spectrum starts with cartridges in its Microdrives, which bring the ZX Interface 1.
    private static bool StartsWithMicrodrives(JsonObject configuration) => configuration["microdrives"] is JsonArray
    {
        Count: > 0
    };

    // Whether a ZX Spectrum has a printer that goes on the ZX Interface 1's serial port, and brings the interface. The +2A and
    // +3 have a port of their own.
    private static bool HasInterface1Printer(JsonObject configuration) =>
        Text(configuration["machine"]) == "spectrum"
            && Text(configuration["model"]) is not ("plus2a" or "plus3")
            && PrinterModel.FindParallel(Text(configuration["printer"]) ?? "") is not null;

    // The drives an Atari has for the disks it starts with, or the one a program boots from.
    private static int DrivesNeeded(JsonObject configuration) => Math.Max(
        (configuration["disks"] as JsonArray)?.Count ?? 0,
        Text(configuration["executable"]) is null ? 0 : 1);

    // Whether the choice is Sol-20's diskController option.
    private static bool IsSol20DiskController(MachineChoice choice, JsonObject configuration) =>
        choice.Option == "diskController"
            && Text(configuration["machine"]) == "sol"
            && Text(configuration["model"]) is not ("sol10" or "sol-10" or "10");

    // Normalizes documented Sol-20 diskController aliases (true -> "northStar", "none"/"" -> false).
    private static object NormalizeSolDiskController(object value) => value switch
    {
        true => AltairDebugTarget.NorthStar,
        "" or "none" => false,
        _ => value
    };

    // Whether a Sol-20's first disk is a Helios II image (.raw or .zip containing .raw).
    private static bool StartsWithHeliosDisk(JsonObject configuration) =>
        configuration["disks"] is JsonArray disks
            && disks.Select(Text).FirstOrDefault(disk => disk is not null) is { } first
            && SolDebugTarget.IsHeliosDiskPath(first);

    // Whether an Altair's or Sol-20's first disk is one for North Star's controller, which the debug host then fits.
    private static bool StartsWithNorthStarDisk(JsonObject configuration)
    {
        string? machine = Text(configuration["machine"]);
        bool supported = machine == "altair"
            || (machine == "sol" && Text(configuration["model"]) is not ("sol10" or "sol-10" or "10"));

        return supported
            && configuration["disks"] is JsonArray disks
            && disks.Select(Text).FirstOrDefault(disk => disk is not null) is { } first
            && StartFile.Extension(PackedImage.PlainPath(first)) == "nsi";
    }

    // The option with the disks that bring a setting's drives, or null for another setting.
    private static string? DisksOf(MachineChoice choice) => choice.Option switch
    {
        "tridentDrives" => "hardDisks",
        "uniDisks" => "uniDiskImages",
        _ => null
    };

    // Whether a TI-99/4A starts with hard disks, which only Myarc's controller takes.
    private static bool BringsHardDiskController(MachineChoice choice, JsonObject configuration) =>
        choice.Option == "diskController"
            && choice.Values.Any(value => Equals(value.Value, HardDiskController))
            && configuration["hardDisks"] is JsonArray { Count: > 0 };

    // Whether an Altair's first disk is one for the 88-MDS, which the debug host then fits.
    private static bool StartsWithMinidisk(JsonObject configuration) => Text(configuration["machine"]) == "altair"
        && configuration["disks"] is JsonArray disks
        && Text(AltairDebugTarget.ImpliedController(disks)) == AltairDebugTarget.Minidisk;

    // Whether a TI-99/4A has the P-Code card, which works only with the memory expansion and brings it.
    private static bool HasPcodeCard(JsonObject configuration) =>
        configuration["pcodeCard"] is JsonValue value && value.TryGetValue(out bool has) && has;

    // Whether a Tandy 1000 has the hard disk card, which its hard disks bring.
    private static bool HasTandyHardDiskCard(JsonObject configuration)
    {
        if (configuration["hardDisks"] is JsonArray { Count: > 0 }) { return true; }
        return configuration["hardDiskCard"] is JsonValue value && value.TryGetValue(out bool has) && has;
    }

    /// <summary>
    ///  Gets whether a launch configuration connects a printer, to the machine or to a Grappler+.
    /// </summary>
    /// <param name="configuration">The configuration.</param>
    /// <returns>True when it does.</returns>
    internal static bool HasPrinter(JsonObject configuration) => Printers(configuration).Any();

    // The option that connected a Macintosh's ImageWriter before printer did, which the debug host still takes.
    private const string FormerImageWriter = "imageWriter";

    private static bool HasFormerImageWriter(JsonObject configuration) =>
        configuration[FormerImageWriter] is JsonValue value && value.TryGetValue(out bool has) && has;

    // The printers that a launch configuration connects, to the machine and to its Grappler+ cards, which can also name
    // only a kind of printer.
    private static IEnumerable<string> Printers(JsonObject configuration)
    {
        string? own = Text(configuration["printer"]) ?? (HasFormerImageWriter(configuration) ? "imagewriter" : null);
        if (own is not (null or "none")) { yield return own; }
        if (configuration["grapplerCards"] is not JsonArray cards) { yield break; }
        foreach (JsonObject card in cards.OfType<JsonObject>())
        {
            if (Text(card["printer"]) is { } id && PrinterModel.FindParallel(id) is not null) { yield return id; }
        }
    }

    /// <summary>
    ///  Gets whether a setting matters with the printers that a launch configuration connects: one of a printer's own
    ///  only with a printer that has it, and a ZX Printer has only its speed and where its
    ///  pages start.
    /// </summary>
    /// <param name="choice">The setting.</param>
    /// <param name="configuration">The configuration.</param>
    /// <returns>True when it does.</returns>
    internal static bool IsForPrinter(MachineChoice choice, JsonObject configuration) =>
        !choice.NeedsPrinter
            || Printers(configuration).Any(printer => printer == "zxprinter"
                ? choice.Option is "printerSpeed" or "printerPaper"
                : choice.OnlyPrinter is null || choice.OnlyPrinter == printer);

    /// <summary>
    ///  Gets whether a setting matters for a launch configuration: one of a printer's own only with a printer that has
    ///  it (<see cref="IsForPrinter"/>), one of a display adapter's own only with that adapter, and one of an RS-232
    ///  interface's only with that.
    /// </summary>
    /// <param name="choice">The setting.</param>
    /// <param name="configuration">The configuration.</param>
    /// <returns>True when it does.</returns>
    /// <remarks>
    ///  <para>
    ///   The configuration keeps what an adapter's own setting was while another adapter is in, as it does no harm there.
    ///   Without a <c>displayAdapter</c>, the IBM PCs have a CGA and the Tandy 1000 its own video, which has no settings.
    ///  </para>
    /// </remarks>
    internal static bool IsShown(MachineChoice choice, JsonObject configuration) =>
        IsForPrinter(choice, configuration)
            && (!choice.NeedsRs232 || Text(configuration["userPort"]) == "rs232")
            && (choice.OnlyAdapter is null || choice.OnlyAdapter == (Text(configuration["displayAdapter"]) ?? "cga"));

    // Whether a Dragon's launch names its disk controller's DOS, which fits the controller.
    private static bool NamesDragonDos(JsonObject configuration) =>
        Text(configuration["machine"]) == "dragon"
            && (Text(configuration["dragonDos"]) is not null || Text(configuration["dosRom"]) is not null);

    // A Macintosh's second entry in disks plugs its external drive in, and the Macintosh SE's third puts in its upper
    // internal one.
    private static bool NamesDisks(JsonObject configuration, int count) =>
        configuration["disks"] is JsonArray disks && disks.Count >= count;

    // A JSON value as the catalog's values are: a string, a whole number or a bool.
    private static object? Plain(JsonValue value)
    {
        if (value.TryGetValue(out bool flag)) { return flag; }
        if (value.TryGetValue(out int number)) { return number; }
        if (value.TryGetValue(out double real))
        {
            return real == Math.Floor(real) && real is >= int.MinValue and <= int.MaxValue ? (int)real : real;
        }

        return value.TryGetValue(out string? text) ? text : null;
    }

    private static string? Text(JsonNode? node) => node is JsonValue value && value.TryGetValue(out string? text) ? text : null;
}