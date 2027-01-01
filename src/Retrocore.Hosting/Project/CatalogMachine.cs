// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Project;

/// <summary>
///  A machine as the extension's catalog names it, the names Start Machine and machine files use: the launch options
///  that make it that machine, its family's platform folder, and its CPU; and what the SDK knows of it, its RAM and
///  text screen, the environments a project builds for it and whether it has a <c>machine.inc</c>.
/// </summary>
/// <remarks>
///  <para>
///   The ids and launch options are the extension's (<c>extension/src/machines.ts</c>), which
///   <c>launchConfiguration</c> there spreads into the launch configuration that <c>startFlow.ts</c> starts; a test keeps the two tables the same.
///  </para>
///  <para>
///   It gives a machine's SDK facts: the <c>RC_RAM_KB</c> and <c>RC_SCREEN_*</c> defines (<c>TargetDefines</c>, which
///   still sizes the Model I's and VIC-20's RAM from their options), the environments a target may pair it with
///   (<c>ProjectTarget.Runs</c>), and which machines have a header. Tests keep the schema's machine list, the
///   extension's catalog and the SDK's headers in step with it.
///  </para>
/// </remarks>
/// <param name="Id">The catalog's id, such as <c>apple2-iiplus</c>; it also names the model's platform folder.</param>
/// <param name="Machine">The launch's <c>machine</c>, such as <c>apple2</c>.</param>
/// <param name="Model">The launch's <c>model</c>, or null for a machine that has none.</param>
/// <param name="Rom">The launch's <c>rom</c>, or null for the machine's default ROM.</param>
/// <param name="Family">
///  The family's platform folder, <c>src/platform/&lt;family&gt;/</c>, such as <c>apple2</c>.
/// </param>
/// <param name="Cpu">
///  The CPU a project's code for the machine is assembled for, or null for a machine no project targets: the Xerox
///  Alto, whose programs are its emulator's instructions and microcode, which the project build does not assemble,
///  and the TI-99/4, whose ROMs a project's headers don't describe.
/// </param>
/// <param name="LoadAddress">
///  Where a bare program loads when no linker configuration or <c>.org</c> places it: the launch's default load
///  address for the machine, such as <c>$6000</c> on the Apple II. On the IBM PC, the PC AT, the PCjr and the
///  Tandy 1000 it is an offset in the segment that the memory map gives.
/// </param>
/// <param name="RamKilobytes">
///  The machine's RAM in kilobytes when its target gives no <c>ramKilobytes</c>: the launch's own default, counted as
///  the option counts it, so the Apple II's is the RAM on its board, 48K, without a language card or auxiliary memory.
///  The Model I's, the VIC-20's and the TI-99/4A's follow their options instead (<c>TargetDefines.RamKilobytes</c>).
///  A part of a kilobyte counts as one: the TI-99/4A's 256-byte scratchpad is 1.
/// </param>
/// <param name="Columns">
///  The text screen's columns as the machine's ROM starts it: the Model 4 and 4P start in the Model III's 64 by 16,
///  the Model II, 12 and 16 in 80 by 24, the Altair's, IMSAI's, Model 400's and Kaypro's terminals are 80 by 24, and the Model
///  100's LCD is 40 by 8. The Lisa has no text screen: by convention it is 90 columns of 8 dots by 30 rows of 12 of
///  its 720 by 364 bitmap's lines, and the Macintosh 64 of 8 by 28 of 12 of its 512 by 342. The Atari ST's is the 40 by
///  25 of TOS's low resolution, its color monitor's, and the STacy's the 80 by 25 of its panel. The ColecoVision's is
///  the video chip's 32 by 24 pattern names.
/// </param>
/// <param name="Rows">The text screen's rows, as <paramref name="Columns"/> gives them.</param>
/// <param name="Environments">
///  The environments besides <c>bare</c> a target may pair the machine with, as docs/Sdk.md lists them; every machine a
///  project targets runs <c>bare</c>. Some of these pairs don't build yet: <c>trsdos</c> on the Model I, and
///  <c>cpm</c> on the Model 4P and on the Apple II without its Plus.
/// </param>
/// <param name="Header">
///  Whether the SDK has a <c>machine.inc</c> for the machine: its own folder's, or its family's that asserts it is
///  for it (the TRS-80's is for the Level II models, not Level I, the Model II family or the 4P).
/// </param>
/// <param name="Upgrade">
///  The CPU the launch's <c>cpu</c> can put in <paramref name="Cpu"/>'s place, as a target whose code needs it has, or
///  null for a machine with none: the Color Computers' and the Dragon's 6309.
/// </param>
internal sealed record CatalogMachine(
    string Id,
    string Machine,
    string? Model,
    string? Rom,
    string Family,
    ProjectCpu? Cpu,
    int LoadAddress,
    int RamKilobytes,
    int Columns,
    int Rows,
    IReadOnlyList<string> Environments,
    bool Header,
    ProjectCpu? Upgrade)
{
    /// <summary>
    ///  Gets every machine in the catalog, in its order.
    /// </summary>
    internal static IReadOnlyList<CatalogMachine> All { get; } =
    [
        Of("apple2-iie-enhanced", "apple2", "apple2", ProjectCpu.Rockwell65C02, 0x6000, model: "iie-enhanced", ram: 48, screen: (40, 24), environments: ["dos33", "prodos", "cpm"], header: true),
        Of("apple2-iie", "apple2", "apple2", ProjectCpu.Mos6502, 0x6000, model: "iie", ram: 48, screen: (40, 24), environments: ["dos33", "prodos", "cpm"], header: true),
        Of("apple2-iic", "apple2", "apple2", ProjectCpu.Cmos65C02, 0x6000, model: "iic", ram: 48, screen: (40, 24), environments: ["dos33", "prodos"], header: true),
        Of("apple2-iic-plus", "apple2", "apple2", ProjectCpu.Cmos65C02, 0x6000, model: "iic-plus", ram: 48, screen: (40, 24), environments: ["dos33", "prodos"], header: true),
        Of("apple2-iiplus", "apple2", "apple2", ProjectCpu.Mos6502, 0x6000, model: "iiplus", ram: 48, screen: (40, 24), environments: ["dos33", "prodos", "cpm"], header: true),
        Of("apple2-ii", "apple2", "apple2", ProjectCpu.Mos6502, 0x6000, model: "ii", ram: 48, screen: (40, 24), environments: ["dos33", "cpm"], header: true),
        Of("apple3", "apple3", "apple3", ProjectCpu.Mos6502, 0x2000, ram: 256, screen: (40, 24), environments: ["sos"], header: true),
        Of("apple3-plus", "apple3", "apple3", ProjectCpu.Mos6502, 0x2000, model: "iiiplus", ram: 256, screen: (40, 24), environments: ["sos"], header: true),
        Of("trs80-model1-level2", "trs80-model1", "trs80", ProjectCpu.Z80, 0x7000, ram: 48, screen: (64, 16), environments: ["level2", "trsdos"], header: true),
        Of("trs80-model1-level1", "trs80-model1", "trs80", ProjectCpu.Z80, 0x7000, rom: "level1", ram: 4, screen: (64, 16)),
        Of("trs80-model3", "trs80-model3", "trs80", ProjectCpu.Z80, 0x7000, model: "3", ram: 48, screen: (64, 16), environments: ["level2", "trsdos"], header: true),
        Of("trs80-model3-level1", "trs80-model3", "trs80", ProjectCpu.Z80, 0x7000, model: "3", rom: "level1", ram: 48, screen: (64, 16)),
        Of("trs80-model4", "trs80-model3", "trs80", ProjectCpu.Z80, 0x7000, model: "4", ram: 128, screen: (64, 16), environments: ["trsdos", "cpm"], header: true),
        Of("trs80-model4p", "trs80-model3", "trs80", ProjectCpu.Z80, 0x7000, model: "4p", ram: 128, screen: (64, 16), environments: ["trsdos", "cpm"]),
        Of("trs80-model2", "trs80-model2", "trs80", ProjectCpu.Z80, 0x7000, model: "2", ram: 64, screen: (80, 24)),
        Of("trs80-model12", "trs80-model2", "trs80", ProjectCpu.Z80, 0x7000, model: "12", ram: 64, screen: (80, 24)),
        Of("trs80-model16", "trs80-model2", "trs80", ProjectCpu.Z80, 0x7000, model: "16", ram: 64, screen: (80, 24)),
        Of("trs80-model100", "trs80-model100", "trs80-model100", ProjectCpu.I8085, 0xE000, model: "100", ram: 32, screen: (40, 8)),
        Of("tandy102", "trs80-model100", "trs80-model100", ProjectCpu.I8085, 0xE000, model: "102", ram: 32, screen: (40, 8)),
        Of("apple1", "apple1", "apple1", ProjectCpu.Mos6502, 0x0300, ram: 4, screen: (40, 24), environments: ["wozmon"], header: true),
        Of("coco1", "coco", "coco", ProjectCpu.M6809, 0x3000, model: "coco1", ram: 16, screen: (32, 16), environments: ["colorbasic", "diskbasic"], header: true, upgrade: ProjectCpu.HD6309),
        Of("coco2", "coco", "coco", ProjectCpu.M6809, 0x3000, model: "coco2", ram: 64, screen: (32, 16), environments: ["colorbasic", "diskbasic"], header: true, upgrade: ProjectCpu.HD6309),
        Of("coco3", "coco", "coco", ProjectCpu.M6809, 0x3000, model: "coco3", ram: 128, screen: (32, 16), environments: ["colorbasic", "diskbasic"], header: true, upgrade: ProjectCpu.HD6309),
        Of("cp400", "coco", "coco", ProjectCpu.M6809, 0x3000, model: "cp400", ram: 64, screen: (32, 16), upgrade: ProjectCpu.HD6309),
        Of("mx1600", "coco", "coco", ProjectCpu.M6809, 0x3000, model: "mx1600", ram: 64, screen: (32, 16), upgrade: ProjectCpu.HD6309),
        Of("color64", "coco", "coco", ProjectCpu.M6809, 0x3000, model: "color64", ram: 64, screen: (32, 16), upgrade: ProjectCpu.HD6309),
        Of("cd6809", "coco", "coco", ProjectCpu.M6809, 0x3000, model: "cd6809", ram: 64, screen: (32, 16), upgrade: ProjectCpu.HD6309),
        Of("microsep1600", "coco", "coco", ProjectCpu.M6809, 0x3000, model: "microsep1600", ram: 64, screen: (32, 16), upgrade: ProjectCpu.HD6309),
        Of("microsep3", "coco", "coco", ProjectCpu.M6809, 0x3000, model: "microsep3", ram: 128, screen: (32, 16), upgrade: ProjectCpu.HD6309),
        Of("dragon32", "dragon", "dragon", ProjectCpu.M6809, 0x3000, model: "dragon32", ram: 32, screen: (32, 16), upgrade: ProjectCpu.HD6309),
        Of("dragon64", "dragon", "dragon", ProjectCpu.M6809, 0x3000, model: "dragon64", ram: 64, screen: (32, 16), upgrade: ProjectCpu.HD6309),
        Of("tano64", "dragon", "dragon", ProjectCpu.M6809, 0x3000, model: "tano64", ram: 64, screen: (32, 16), upgrade: ProjectCpu.HD6309),
        Of("dragon200", "dragon", "dragon", ProjectCpu.M6809, 0x3000, model: "dragon200", ram: 64, screen: (32, 16), upgrade: ProjectCpu.HD6309),
        Of("dragon200e", "dragon", "dragon", ProjectCpu.M6809, 0x3000, model: "dragon200e", ram: 64, screen: (32, 16), upgrade: ProjectCpu.HD6309),
        Of("pet2001-basic2", "pet", "pet", ProjectCpu.Mos6502, 0x0800, model: "pet2001-basic2", ram: 8, screen: (40, 25), environments: ["basic"], header: true),
        Of("pet2001", "pet", "pet", ProjectCpu.Mos6502, 0x0800, model: "pet2001", ram: 8, screen: (40, 25), environments: ["basic"], header: true),
        Of("pet4032", "pet", "pet", ProjectCpu.Mos6502, 0x0800, model: "pet4032", ram: 32, screen: (40, 25), environments: ["basic"], header: true),
        Of("pet4032-business", "pet", "pet", ProjectCpu.Mos6502, 0x0800, model: "pet4032-business", ram: 32, screen: (40, 25), environments: ["basic"], header: true),
        Of("vic20", "vic20", "vic20", ProjectCpu.Mos6502, 0x1400, ram: 5, screen: (22, 23), environments: ["basic"], header: true),
        Of("c64", "c64", "c64", ProjectCpu.Mos6502, 0xC000, ram: 64, screen: (40, 25), environments: ["basic"], header: true),
        Of("c128", "c128", "c128", ProjectCpu.Mos6502, 0x1300, ram: 128, screen: (40, 25)),
        Of("bbcb", "bbc", "bbc", ProjectCpu.Mos6502, 0x2000, model: "bbcb", ram: 32, screen: (40, 25), environments: ["dfs"], header: true),
        Of("bbca", "bbc", "bbc", ProjectCpu.Mos6502, 0x2000, model: "bbca", ram: 16, screen: (40, 25), environments: ["dfs"], header: true),
        Of("atari800", "atari800", "atari", ProjectCpu.Mos6502, 0x2000, model: "atari800", ram: 48, screen: (40, 24)),
        Of("atari400", "atari800", "atari", ProjectCpu.Mos6502, 0x2000, model: "atari400", ram: 16, screen: (40, 24)),
        Of("atari1200xl", "atari800", "atari", ProjectCpu.Mos6502, 0x2000, model: "atari1200xl", ram: 64, screen: (40, 24)),
        Of("atari600xl", "atari800", "atari", ProjectCpu.Mos6502, 0x2000, model: "atari600xl", ram: 16, screen: (40, 24)),
        Of("atari800xl", "atari800", "atari", ProjectCpu.Mos6502, 0x2000, model: "atari800xl", ram: 64, screen: (40, 24)),
        Of("atari65xe", "atari800", "atari", ProjectCpu.Mos6502, 0x2000, model: "atari65xe", ram: 64, screen: (40, 24)),
        Of("atari130xe", "atari800", "atari", ProjectCpu.Mos6502, 0x2000, model: "atari130xe", ram: 128, screen: (40, 24)),
        // The Atari ST's load address is its debug target's default; its screen is the 40x25 of TOS's low
        // resolution, or the 80x25 of the high one on the STacy's panel.
        Of("atarist", "atarist", "atarist", ProjectCpu.M68000, 0x1_0000, ram: 1024, screen: (40, 25)),
        Of("megast", "atarist", "atarist", ProjectCpu.M68000, 0x1_0000, model: "megast", ram: 2048, screen: (40, 25)),
        Of("stacy", "atarist", "atarist", ProjectCpu.M68000, 0x1_0000, model: "stacy", ram: 1024, screen: (80, 25)),
        Of("atariste", "atarist", "atarist", ProjectCpu.M68000, 0x1_0000, model: "ste", ram: 1024, screen: (40, 25)),
        Of("megaste", "atarist", "atarist", ProjectCpu.M68000, 0x1_0000, model: "megaste", ram: 2048, screen: (40, 25)),
        Of("altair", "altair", "altair", ProjectCpu.I8080, 0x0100, ram: 64, screen: (80, 24), environments: ["cpm"]),
        Of("imsai", "imsai", "imsai", ProjectCpu.I8080, 0x0100, ram: 64, screen: (80, 24), environments: ["cpm"]),
        Of("sol20", "sol", "sol", ProjectCpu.I8080, 0x0100, model: "sol20", ram: 48, screen: (64, 16), environments: ["solos"], header: true),
        Of("sol10", "sol", "sol", ProjectCpu.I8080, 0xCAB4, model: "sol10", ram: 1, screen: (64, 16), environments: ["solos"], header: true),
        Of("osi400-6502", "osi400", "osi", ProjectCpu.Mos6502, 0x0200, model: "6502", ram: 1, screen: (80, 24)),
        Of("osi400-6800", "osi400", "osi", ProjectCpu.M6800, 0x0200, model: "6800", ram: 1, screen: (80, 24)),
        Of("kaypro2", "kaypro2", "kaypro", ProjectCpu.Z80, 0x0100, ram: 64, screen: (80, 24), environments: ["cpm"]),
        Of("kaypro4", "kaypro2", "kaypro", ProjectCpu.Z80, 0x0100, model: "4", ram: 64, screen: (80, 24)),
        // The Apple IIgs's load address, in bank $00, is its debug target's default.
        Of("apple2gs", "apple2gs", "apple2gs", ProjectCpu.W65C816, 0x2000, model: "rom01", ram: 4352, screen: (40, 24), header: true),
        Of("apple2gs-rom03", "apple2gs", "apple2gs", ProjectCpu.W65C816, 0x2000, model: "rom03", ram: 5248, screen: (40, 24), header: true),
        Of("lisa", "lisa", "lisa", ProjectCpu.M68000, 0x2_0000, ram: 1024, screen: (90, 30)),
        Of("mac128k", "mac128k", "macintosh", ProjectCpu.M68000, 0x1_0000, ram: 128, screen: (64, 28)),
        Of("mac512k", "mac512k", "macintosh", ProjectCpu.M68000, 0x1_0000, ram: 512, screen: (64, 28)),
        Of("mac512ke", "mac512k", "macintosh", ProjectCpu.M68000, 0x1_0000, model: "512ke", ram: 512, screen: (64, 28)),
        Of("macplus", "macplus", "macintosh", ProjectCpu.M68000, 0x1_0000, ram: 1024, screen: (64, 28)),
        Of("macse", "macse", "macintosh", ProjectCpu.M68000, 0x1_0000, ram: 1024, screen: (64, 28)),
        Of("macsefdhd", "macse", "macintosh", ProjectCpu.M68000, 0x1_0000, model: "fdhd", ram: 1024, screen: (64, 28)),
        Of(
            "macclassic",
            "macse",
            "macintosh",
            ProjectCpu.M68000,
            0x1_0000,
            model: "classic",
            ram: 1024,
            screen: (64, 28)),
        Of("colecovision", "colecovision", "coleco", ProjectCpu.Z80, 0x8000, ram: 1, screen: (32, 24)),
        Of("adam", "adam", "coleco", ProjectCpu.Z80, 0x8000, ram: 64, screen: (32, 24)),
        // The Alto's load address is its debug target's default (word 1000B); no project loads a program there.
        Of("alto", "alto", "alto", cpu: null, 0x400, ram: 0, screen: (0, 0)),
        Of("alto1", "alto", "alto", cpu: null, 0x400, model: "alto1", ram: 0, screen: (0, 0)),
        // The TI-99/4A's load address is its debug target's default without the memory expansion, the scratchpad; its
        // screen is the TMS9918A's 32x24 names, as the ColecoVision's.
        Of("ti99-4a", "ti99-4a", "ti99", ProjectCpu.Tms9900, 0x8300, ram: 1, screen: (32, 24), header: true),
        Of("ti99-4qi", "ti99-4a", "ti99", ProjectCpu.Tms9900, 0x8300, model: "99-4qi", ram: 1, screen: (32, 24), header: true),
        // The TI-99/4's ROMs aren't those that the sources of a project's headers know.
        Of("ti99-4", "ti99-4a", "ti99", cpu: null, 0x8300, model: "99-4", ram: 1, screen: (32, 24)),
        Of("msx", "msx", "msx", ProjectCpu.Z80, 0xC000, ram: 64, screen: (40, 24)),
        Of("cx5m", "msx", "msx", ProjectCpu.Z80, 0xC000, model: "cx5m", ram: 32, screen: (40, 24)),
        Of("nms8250", "msx", "msx", ProjectCpu.Z80, 0xC000, model: "nms8250", ram: 128, screen: (40, 24)),
        Of("fsa1wx", "msx", "msx", ProjectCpu.Z80, 0xC000, model: "fsa1wx", ram: 64, screen: (32, 24)),
        Of("fsa1st", "msx", "msx", ProjectCpu.R800, 0xC000, model: "fsa1st", ram: 256, screen: (32, 24)),
        Of("spectrum", "spectrum", "spectrum", ProjectCpu.Z80, 0x8000, ram: 48, screen: (32, 24)),
        Of("spectrum16", "spectrum", "spectrum", ProjectCpu.Z80, 0x6000, model: "16k", ram: 16, screen: (32, 24)),
        Of("spectrum128", "spectrum", "spectrum", ProjectCpu.Z80, 0x8000, model: "128k", ram: 128, screen: (32, 24)),
        Of("spectrumplus2", "spectrum", "spectrum", ProjectCpu.Z80, 0x8000, model: "plus2", ram: 128, screen: (32, 24)),
        Of("spectrumplus2a", "spectrum", "spectrum", ProjectCpu.Z80, 0x8000, model: "plus2a", ram: 128, screen: (32, 24)),
        Of("spectrumplus3", "spectrum", "spectrum", ProjectCpu.Z80, 0x8000, model: "plus3", ram: 128, screen: (32, 24)),
        Of("zx81", "zx81", "zx81", ProjectCpu.Z80, 0x6000, ram: 16, screen: (32, 24)),
        Of("zx80", "zx81", "zx81", ProjectCpu.Z80, 0x6000, model: "zx80", ram: 16, screen: (32, 24)),
        Of("ts1000", "zx81", "zx81", ProjectCpu.Z80, 0x6000, model: "ts1000", ram: 16, screen: (32, 24)),
        Of("ts1500", "zx81", "zx81", ProjectCpu.Z80, 0x6000, model: "ts1500", ram: 16, screen: (32, 24)),
        Of("jupiterace", "jupiterace", "jupiterace", ProjectCpu.Z80, 0x6000, ram: 19, screen: (32, 24)),
        Of("cpc464", "cpc", "cpc", ProjectCpu.Z80, 0x4000, model: "464", ram: 64, screen: (40, 25)),
        Of("cpc664", "cpc", "cpc", ProjectCpu.Z80, 0x4000, model: "664", ram: 64, screen: (40, 25)),
        Of("cpc6128", "cpc", "cpc", ProjectCpu.Z80, 0x4000, ram: 128, screen: (40, 25)),
        Of("ibmpc", "ibmpc", "ibmpc", ProjectCpu.I8088, 0x0100, ram: 640, screen: (80, 25), environments: ["msdos"], header: true),
        Of("ibmpcxt", "ibmpc", "ibmpc", ProjectCpu.I8088, 0x0100, model: "5160", ram: 640, screen: (80, 25), environments: ["msdos"], header: true),
        // Its 80286 runs the 8088's programs in real mode. No project names the 80286 itself yet.
        Of("ibmpcat", "ibmpc", "ibmpc", ProjectCpu.I8088, 0x0100, model: "5170", ram: 640, screen: (80, 25), environments: ["msdos"], header: true),
        Of("clone286", "ibmpc", "ibmpc", ProjectCpu.I8088, 0x0100, model: "clone286", ram: 640, screen: (80, 25), environments: ["msdos"], header: true),
        Of("pcjr", "pcjr", "pcjr", ProjectCpu.I8088, 0x0100, ram: 128, screen: (40, 25), environments: ["msdos"], header: true),
        Of("tandy1000", "tandy1000", "tandy1000", ProjectCpu.I8088, 0x0100, ram: 640, screen: (80, 25), environments: ["msdos"], header: true),
        Of("tandy1000sx", "tandy1000", "tandy1000", ProjectCpu.I8088, 0x0100, model: "1000sx", ram: 640, screen: (80, 25), environments: ["msdos"], header: true)
    ];

    /// <summary>
    ///  Gets whether the machine may need dumps of its ROMs: the Dragon, the Macintoshes, the Apple IIgs, the Atari
    ///  ST, the MSX, the ZX Spectrum, the ZX81 and ZX80, the Jupiter Ace, the Amstrad CPC, the IBM PC, the
    ///  PC XT, the PC AT, the PCjr, the Tandy 1000 and the Apple IIc and IIc Plus do when the launch asks for them.
    /// </summary>
    internal bool NeedsDumps => (Machine == DebugMachines.Apple2 && Model is "iic" or "iic-plus") || Machine is DebugMachines.Mac128K
        or DebugMachines.Mac512K
        or DebugMachines.MacPlus
        or DebugMachines.MacSE
        or DebugMachines.Apple2gs
        or DebugMachines.Dragon
        or DebugMachines.AtariSt
        or DebugMachines.Msx
        or DebugMachines.Spectrum
        or DebugMachines.Zx81
        or DebugMachines.JupiterAce
        or DebugMachines.Cpc
        or DebugMachines.IbmPc
        or DebugMachines.Pcjr
        or DebugMachines.Tandy1000;

    /// <summary>
    ///  Gets how much of <see cref="RamKilobytes"/>, or of the target's own, the BIOS keeps for the screen, at its end:
    ///  16K on the PCjr and the Tandy 1000.
    /// </summary>
    internal int VideoKilobytes => Machine is DebugMachines.Pcjr or DebugMachines.Tandy1000 ? 16 : 0;

    /// <summary>
    ///  Gets every machine a project can target: the catalog's, but the ones without a project CPU.
    /// </summary>
    internal static IEnumerable<CatalogMachine> Targets => All.Where(machine => machine.Cpu is not null);

    /// <summary>
    ///  Finds a machine by its catalog id.
    /// </summary>
    /// <param name="id">The id, such as <c>pet4032</c>; ids are lowercase and compared exactly.</param>
    /// <returns>The machine, or null when the catalog has no such id.</returns>
    internal static CatalogMachine? Find(string id) => All.FirstOrDefault(machine => machine.Id == id);

    /// <summary>
    ///  Gets the launch option a disk the machine starts with goes in: an Apple II's or IIgs's <c>diskImage</c>, a Model 100's
    ///  or Tandy 102's <c>tpdd</c>, a ZX Spectrum's but the +2A's and +3's <c>microdrives</c> list, and every other machine's
    ///  <c>disks</c> list.
    /// </summary>
    internal string DiskOption => Machine switch
    {
        "apple2" or "apple2gs" => "diskImage",
        "trs80-model100" => "tpdd",
        "spectrum" when Id is not ("spectrumplus2a" or "spectrumplus3") => "microdrives",
        _ => "disks",
    };

    /// <summary>
    ///  Gets the launch option a tape the machine starts with goes in: a PET's built-in Datasette is cassette #1
    ///  (<c>cassette1</c>), as the TI-99/4A's CS1 is, the Adam's first Data Pack drive is <c>dataPack1</c>, and every
    ///  other machine's player is <c>cassette</c>.
    /// </summary>
    internal string TapeOption => Machine switch
    {
        "pet" or "ti99-4a" or "sol" => "cassette1",
        "adam" => "dataPack1",
        _ => "cassette",
    };

    private static CatalogMachine Of(
        string id,
        string machine,
        string family,
        ProjectCpu? cpu,
        int loadAddress,
        int ram,
        (int Columns, int Rows) screen,
        string? model = null,
        string? rom = null,
        string[]? environments = null,
        bool header = false,
        ProjectCpu? upgrade = null) => new(
            id,
            machine,
            model,
            rom,
            family,
            cpu,
            loadAddress,
            ram,
            screen.Columns,
            screen.Rows,
            environments ?? [],
            header,
            upgrade);
}