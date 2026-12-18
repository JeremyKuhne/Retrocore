// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Project;

/// <summary>
///  A machine as the extension's catalog names it, the names Start Machine and machine files use: the launch options
///  that make it that machine, its family's platform folder, and its CPU.
/// </summary>
/// <remarks>
///  <para>
///   The ids and launch options are the extension's (<c>extension/src/machines.ts</c>), which
///   <c>launchConfiguration</c> there spreads into the launch configuration that <c>startFlow.ts</c> starts; a test keeps the two tables the same.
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
///  Alto, whose programs are its emulator's instructions and microcode, which the project build does not assemble.
/// </param>
/// <param name="LoadAddress">
///  Where a bare program loads when no linker configuration or <c>.org</c> places it: the launch's default load
///  address for the machine, such as <c>$6000</c> on the Apple II.
/// </param>
internal sealed record CatalogMachine(string Id, string Machine, string? Model, string? Rom, string Family, ProjectCpu? Cpu, int LoadAddress)
{
    /// <summary>
    ///  Gets every machine in the catalog, in its order.
    /// </summary>
    internal static IReadOnlyList<CatalogMachine> All { get; } =
    [
        Of("apple2-iie-enhanced", "apple2", "apple2", ProjectCpu.Rockwell65C02, 0x6000, model: "iie-enhanced"),
        Of("apple2-iie", "apple2", "apple2", ProjectCpu.Mos6502, 0x6000, model: "iie"),
        Of("apple2-iiplus", "apple2", "apple2", ProjectCpu.Mos6502, 0x6000, model: "iiplus"),
        Of("apple2-ii", "apple2", "apple2", ProjectCpu.Mos6502, 0x6000, model: "ii"),
        Of("apple3", "apple3", "apple3", ProjectCpu.Mos6502, 0x2000),
        Of("trs80-model1-level2", "trs80-model1", "trs80", ProjectCpu.Z80, 0x7000),
        Of("trs80-model1-level1", "trs80-model1", "trs80", ProjectCpu.Z80, 0x7000, rom: "level1"),
        Of("trs80-model3", "trs80-model3", "trs80", ProjectCpu.Z80, 0x7000, model: "3"),
        Of("trs80-model3-level1", "trs80-model3", "trs80", ProjectCpu.Z80, 0x7000, model: "3", rom: "level1"),
        Of("trs80-model4", "trs80-model3", "trs80", ProjectCpu.Z80, 0x7000, model: "4"),
        Of("trs80-model4p", "trs80-model3", "trs80", ProjectCpu.Z80, 0x7000, model: "4p"),
        Of("trs80-model2", "trs80-model2", "trs80", ProjectCpu.Z80, 0x7000, model: "2"),
        Of("trs80-model12", "trs80-model2", "trs80", ProjectCpu.Z80, 0x7000, model: "12"),
        Of("trs80-model16", "trs80-model2", "trs80", ProjectCpu.Z80, 0x7000, model: "16"),
        Of("trs80-model100", "trs80-model100", "trs80-model100", ProjectCpu.I8085, 0xE000, model: "100"),
        Of("tandy102", "trs80-model100", "trs80-model100", ProjectCpu.I8085, 0xE000, model: "102"),
        Of("apple1", "apple1", "apple1", ProjectCpu.Mos6502, 0x0300),
        Of("coco1", "coco", "coco", ProjectCpu.M6809, 0x3000, model: "coco1"),
        Of("coco2", "coco", "coco", ProjectCpu.M6809, 0x3000, model: "coco2"),
        Of("coco3", "coco", "coco", ProjectCpu.M6809, 0x3000, model: "coco3"),
        Of("pet2001-basic2", "pet", "pet", ProjectCpu.Mos6502, 0x0800, model: "pet2001-basic2"),
        Of("pet2001", "pet", "pet", ProjectCpu.Mos6502, 0x0800, model: "pet2001"),
        Of("pet4032", "pet", "pet", ProjectCpu.Mos6502, 0x0800, model: "pet4032"),
        Of("pet4032-business", "pet", "pet", ProjectCpu.Mos6502, 0x0800, model: "pet4032-business"),
        Of("vic20", "vic20", "vic20", ProjectCpu.Mos6502, 0x1400),
        Of("c64", "c64", "c64", ProjectCpu.Mos6502, 0xC000),
        Of("bbcb", "bbc", "bbc", ProjectCpu.Mos6502, 0x2000, model: "bbcb"),
        Of("bbca", "bbc", "bbc", ProjectCpu.Mos6502, 0x2000, model: "bbca"),
        Of("atari800", "atari800", "atari", ProjectCpu.Mos6502, 0x2000, model: "atari800"),
        Of("atari400", "atari800", "atari", ProjectCpu.Mos6502, 0x2000, model: "atari400"),
        Of("altair", "altair", "altair", ProjectCpu.I8080, 0x0100),
        Of("osi400-6502", "osi400", "osi", ProjectCpu.Mos6502, 0x0200, model: "6502"),
        Of("osi400-6800", "osi400", "osi", ProjectCpu.M6800, 0x0200, model: "6800"),
        Of("kaypro2", "kaypro2", "kaypro", ProjectCpu.Z80, 0x0100),
        Of("lisa", "lisa", "lisa", ProjectCpu.M68000, 0x2_0000),
        Of("colecovision", "colecovision", "coleco", ProjectCpu.Z80, 0x8000),
        Of("adam", "adam", "coleco", ProjectCpu.Z80, 0x8000),
        // The Alto's load address is its debug target's default (word 1000B); no project loads a program there.
        Of("alto", "alto", "alto", cpu: null, 0x400)
    ];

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
    ///  Gets the launch option a disk the machine starts with goes in: an Apple II's <c>diskImage</c>, a Model 100's
    ///  or Tandy 102's <c>tpdd</c>, and every other machine's <c>disks</c> list.
    /// </summary>
    internal string DiskOption => Machine switch
    {
        "apple2" => "diskImage",
        "trs80-model100" => "tpdd",
        _ => "disks",
    };

    /// <summary>
    ///  Gets the launch option a tape the machine starts with goes in: a PET's built-in Datasette is cassette #1
    ///  (<c>cassette1</c>), the Adam's first Data Pack drive is <c>dataPack1</c>, and every other machine's player is
    ///  <c>cassette</c>.
    /// </summary>
    internal string TapeOption => Machine switch
    {
        "pet" => "cassette1",
        "adam" => "dataPack1",
        _ => "cassette",
    };

    private static CatalogMachine Of(
        string id,
        string machine,
        string family,
        ProjectCpu? cpu,
        int loadAddress,
        string? model = null,
        string? rom = null) => new(id, machine, model, rom, family, cpu, loadAddress);
}