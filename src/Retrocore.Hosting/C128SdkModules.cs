// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Serial;

namespace Retrocore.Hosting;

/// <summary>
///  Assembles the SDK's sources for the 128's ROMs: the character ROM, 390059-01, BASIC 7.0, <c>$4000-$AFFF</c> of
///  318018 and 318019, the Z80 BIOS, <c>$D000-$DFFF</c> of the kernal chip (318020-03 and -05 alike), the screen
///  editor, <c>$C000-$CFFF</c> of the kernal chip, the kernal, <c>$E000-$FFFF</c> of the kernal chip, and the monitor,
///  <c>$B000-$BFFF</c> of 318019; and the 1571's DOS, 310654, <c>$8000-$FFFF</c> in the drive. <see cref="BuildRoms"/>
///  and <see cref="BuildDriveRoms"/> put them together as the chips.
/// </summary>
internal static class C128SdkModules
{
    /// <summary>
    ///  The size of the character ROM: the 64's sets, then the 128's.
    /// </summary>
    internal const int CharacterRomSize = 0x2000;

    /// <summary>
    ///  The size of the Z80 BIOS, which the Z80 sees at <c>$0000</c>.
    /// </summary>
    internal const int Z80BiosSize = 0x1000;

    /// <summary>
    ///  Where BASIC starts, at the lower BASIC chip, 318018.
    /// </summary>
    internal const int BasicOrigin = 0x4000;

    /// <summary>
    ///  The size of BASIC: all of 318018 and the first 12K of 318019.
    /// </summary>
    internal const int BasicSize = 0x7000;

    /// <summary>
    ///  Where the 1571's DOS starts in the drive.
    /// </summary>
    internal const int DosOrigin = 0x8000;

    /// <summary>
    ///  The size of the 1571's DOS, all of 310654.
    /// </summary>
    internal const int DosSize = 0x8000;

    /// <summary>
    ///  Where the monitor starts, the last 4K of 318019.
    /// </summary>
    internal const int MonitorOrigin = 0xB000;

    /// <summary>
    ///  The size of the monitor.
    /// </summary>
    internal const int MonitorSize = 0x1000;

    /// <summary>
    ///  Where the screen editor starts, the first 4K of 318020.
    /// </summary>
    internal const int ScreenEditorOrigin = 0xC000;

    /// <summary>
    ///  The size of the screen editor.
    /// </summary>
    internal const int ScreenEditorSize = 0x1000;

    /// <summary>
    ///  Where the kernal starts, the last 8K of 318020.
    /// </summary>
    internal const int KernalOrigin = 0xE000;

    /// <summary>
    ///  The size of the kernal.
    /// </summary>
    internal const int KernalSize = 0x2000;

    /// <summary>
    ///  Gets the 128's sources' directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Commodore", "C128");

    /// <summary>
    ///  Assembles the character ROM, 390059-01.
    /// </summary>
    /// <param name="directory">The 128's sources' directory.</param>
    /// <returns>The ROM's bytes.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] AssembleCharacters(string directory) => C64SdkModules.Assemble(
        Path.Join(directory, "CharacterGenerator.asm"),
        0,
        CharacterRomSize,
        []).Sections[0].Bytes.ToArray();

    /// <summary>
    ///  Assembles the Z80 BIOS, <c>$D000-$DFFF</c> of the kernal chip, 318020.
    /// </summary>
    /// <param name="directory">The 128's sources' directory.</param>
    /// <returns>The ROM's bytes.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or doesn't fill <c>$0000-$0FFF</c>.</exception>
    internal static byte[] AssembleZ80Bios(string directory) => Bytes(AssembleZ80BiosSource(directory));

    /// <summary>
    ///  Assembles the Z80 BIOS's source, at the Z80's addresses, <c>$0000-$0FFF</c>.
    /// </summary>
    /// <param name="directory">The 128's sources' directory.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or doesn't fill <c>$0000-$0FFF</c>.</exception>
    internal static AssemblyResult AssembleZ80BiosSource(string directory) =>
        Part(directory, "Z80Bios.asm", 0, Z80BiosSize, revision: null, "The Z80 BIOS");

    /// <summary>
    ///  Assembles the monitor, <c>$B000-$BFFF</c> of 318019.
    /// </summary>
    /// <param name="directory">The 128's sources' directory.</param>
    /// <param name="revision">The chip's revision, 2 or 4.</param>
    /// <returns>The ROM's bytes.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or doesn't fill <c>$B000-$BFFF</c>.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 2 or 4.</exception>
    internal static byte[] AssembleMonitor(string directory, int revision) =>
        Bytes(AssembleMonitorSource(directory, revision));

    /// <summary>
    ///  Assembles the monitor's source, <c>$B000-$BFFF</c> of 318019.
    /// </summary>
    /// <param name="directory">The 128's sources' directory.</param>
    /// <param name="revision">The chip's revision, 2 or 4.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or doesn't fill <c>$B000-$BFFF</c>.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 2 or 4.</exception>
    internal static AssemblyResult AssembleMonitorSource(string directory, int revision) => Part(
        directory,
        "MachineLanguageMonitor.asm",
        MonitorOrigin,
        MonitorSize,
        Revision(revision, 2, 4, "The monitor"),
        "The monitor");

    /// <summary>
    ///  Assembles the screen editor, <c>$C000-$CFFF</c> of the kernal chip, 318020.
    /// </summary>
    /// <param name="directory">The 128's sources' directory.</param>
    /// <param name="revision">The chip's revision, 3 or 5.</param>
    /// <returns>The ROM's bytes.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or doesn't fill <c>$C000-$CFFF</c>.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 3 or 5.</exception>
    internal static byte[] AssembleScreenEditor(string directory, int revision) =>
        Bytes(AssembleScreenEditorSource(directory, revision));

    /// <summary>
    ///  Assembles the screen editor's source, <c>$C000-$CFFF</c> of the kernal chip, 318020.
    /// </summary>
    /// <param name="directory">The 128's sources' directory.</param>
    /// <param name="revision">The chip's revision, 3 or 5.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or doesn't fill <c>$C000-$CFFF</c>.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 3 or 5.</exception>
    internal static AssemblyResult AssembleScreenEditorSource(string directory, int revision) => Part(
        directory,
        "ScreenEditor.asm",
        ScreenEditorOrigin,
        ScreenEditorSize,
        Revision(revision, 3, 5, "The screen editor"),
        "The screen editor");

    /// <summary>
    ///  Assembles the kernal, <c>$E000-$FFFF</c> of the kernal chip, 318020.
    /// </summary>
    /// <param name="directory">The 128's sources' directory.</param>
    /// <param name="revision">The chip's revision, 3 or 5.</param>
    /// <returns>The ROM's bytes.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or doesn't fill <c>$E000-$FFFF</c>.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 3 or 5.</exception>
    internal static byte[] AssembleKernal(string directory, int revision) =>
        Bytes(AssembleKernalSource(directory, revision));

    /// <summary>
    ///  Assembles the kernal's source, <c>$E000-$FFFF</c> of the kernal chip, 318020.
    /// </summary>
    /// <param name="directory">The 128's sources' directory.</param>
    /// <param name="revision">The chip's revision, 3 or 5.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or doesn't fill <c>$E000-$FFFF</c>.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 3 or 5.</exception>
    internal static AssemblyResult AssembleKernalSource(string directory, int revision) => Part(
        directory,
        "Kernal.asm",
        KernalOrigin,
        KernalSize,
        Revision(revision, 3, 5, "The kernal"),
        "The kernal");

    /// <summary>
    ///  Assembles BASIC 7.0, <c>$4000-$AFFF</c>: 318018 and the first 12K of 318019.
    /// </summary>
    /// <param name="directory">The directory holding the sources.</param>
    /// <param name="revision">The chips' revision, 2 or 4.</param>
    /// <returns>The 28K image.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or doesn't fill <c>$4000-$AFFF</c>.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 2 or 4.</exception>
    internal static byte[] AssembleBasic(string directory, int revision) =>
        Bytes(AssembleBasicSource(directory, revision));

    /// <summary>
    ///  Assembles BASIC 7.0's source, <c>$4000-$AFFF</c>: 318018 and the first 12K of 318019.
    /// </summary>
    /// <param name="directory">The directory holding the sources.</param>
    /// <param name="revision">The chips' revision, 2 or 4.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or doesn't fill <c>$4000-$AFFF</c>.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 2 or 4.</exception>
    internal static AssemblyResult AssembleBasicSource(string directory, int revision) => Part(
        directory,
        "Basic7.asm",
        BasicOrigin,
        BasicSize,
        Revision(revision, 2, 4, "BASIC"),
        "BASIC",
        keepSymbols: true);

    // Checks a chip's revision, one of two.
    private static int Revision(int revision, int earlier, int later, string part) =>
        revision == earlier || revision == later
            ? revision
            : throw new ArgumentOutOfRangeException(
                nameof(revision),
                revision,
                $"{part}'s revision is {earlier} or {later}.");

    // Assembles a part of a chip from its source, which must fill its addresses in one section.
    private static AssemblyResult Part(
        string directory,
        string file,
        int origin,
        int size,
        int? revision,
        string part,
        bool keepSymbols = false)
    {
        Dictionary<string, long> symbols = revision is { } value ? new() { ["REVISION"] = value } : [];
        AssemblyResult result = C64SdkModules.Assemble(Path.Join(directory, file), origin, size, symbols, keepSymbols);
        return result.Sections is [AssemblySection section] && section.Origin == origin && section.Size == size
            ? result
            : throw new InvalidDataException($"{part}'s source must fill ${origin:X4}-${origin + size - 1:X4}.");
    }

    // A part's bytes.
    private static byte[] Bytes(AssemblyResult result) => result.Sections[0].Bytes.ToArray();

    /// <summary>
    ///  Assembles the 1571's DOS 3.0, <c>Dos1571.asm</c>, from the drives' sources (<c>Commodore/Serial</c>).
    /// </summary>
    /// <param name="directory">The directory holding the sources.</param>
    /// <param name="revision">310654's revision, 3 or 5.</param>
    /// <returns>The 32K image.</returns>
    internal static byte[] AssembleDos(string directory, int revision) => Bytes(AssembleDosSource(directory, revision));

    /// <summary>
    ///  Assembles the source of the 1571's DOS 3.0, at the drive's <c>$8000-$FFFF</c>.
    /// </summary>
    /// <param name="directory">The directory holding the sources.</param>
    /// <param name="revision">310654's revision, 3 or 5.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or doesn't fill <c>$8000-$FFFF</c>.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 3 or 5.</exception>
    internal static AssemblyResult AssembleDosSource(string directory, int revision) => Part(
        directory,
        "Dos1571.asm",
        DosOrigin,
        DosSize,
        Revision(revision, 3, 5, "The 1571's DOS"),
        "The 1571's DOS");

    /// <summary>
    ///  Builds the 128's chips from the sources, byte-identical to them: 318018, 318019 and 318020 of a year,
    ///  390059-01, and C64 mode's 251913-01 (the 64's BASIC and its third kernal, from the 64's sources).
    /// </summary>
    /// <param name="year">1986 (318018-04, 318019-04 and 318020-05) or 1985 (-02, -02 and -03).</param>
    /// <param name="directory">The 128's sources' directory, or null for the copy beside the host.</param>
    /// <param name="sixtyFourDirectory">The 64's sources' directory, or null for the copy beside the host.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The year is not 1985 or 1986.</exception>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static C128Roms BuildRoms(int year = 1986, string? directory = null, string? sixtyFourDirectory = null)
    {
        C128ProgramRoms board = BuildBoard(year, directory);
        C64Roms sixtyFour = C64SdkModules.BuildRoms(3, sixtyFourDirectory);
        return new(
            board.BasicLow,
            board.BasicHigh,
            board.Kernal,
            AssembleCharacters(directory ?? RomDirectory),
            [.. sixtyFour.Basic, .. sixtyFour.Kernal]);
    }

    /// <summary>
    ///  Builds the 128's own program chips: 318018, 318019 and 318020 of a year.
    /// </summary>
    /// <param name="year">The ROMs' year, 1986 or 1985.</param>
    /// <param name="directory">The 128's sources' directory, or null for the copy beside the host.</param>
    /// <returns>The chips.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The year is not 1985 or 1986.</exception>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static C128ProgramRoms BuildBoard(int year, string? directory = null)
    {
        (int basic, int kernal) = year switch
        {
            1986 => (4, 5),
            1985 => (2, 3),
            _ => throw new ArgumentOutOfRangeException(nameof(year), year, "The 128's ROMs are from 1985 or 1986.")
        };

        string roms = directory ?? RomDirectory;
        byte[][] built = ParallelRomBuild.InOrder(
            () => AssembleBasic(roms, basic),
            () => AssembleMonitor(roms, basic),
            () => AssembleScreenEditor(roms, kernal),
            () => AssembleZ80Bios(roms),
            () => AssembleKernal(roms, kernal));

        byte[] basicImage = built[0];
        byte[] high = [.. basicImage.AsSpan(0x4000), .. built[1]];
        return new(basicImage[..0x4000], high, [.. built[2], .. built[3], .. built[4]]);
    }

    /// <summary>
    ///  Builds the 1571's ROM, 310654, from the source, byte-identical to the chip.
    /// </summary>
    /// <param name="revision">310654's revision, 3 or 5.</param>
    /// <param name="directory">The drives' sources' directory, or null for the copy beside the host.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 3 or 5.</exception>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static Cbm1571Roms BuildDriveRoms(int revision = 5, string? directory = null) =>
        new(AssembleDos(directory ?? Cbm1541SdkModules.RomDirectory, revision));
}
