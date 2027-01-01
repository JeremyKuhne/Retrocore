// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Pc;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the ROMs of the IBM PC, the PC AT and the PCjr, byte-identical to them: each
///  machine's BIOS, the PC's and the PC AT's in three versions and the AT's for its clone in one of ours,
///  Retrocore's own for the clone, Cassette
///  BASIC in three too, the display adapters' characters, the Enhanced Graphics Adapter's BIOS, the VGA card's and a
///  hard disk card's.
/// </summary>
internal static class PcSdkModules
{
    /// <summary>
    ///  Gets the BIOS's source, which includes the others in its folder.
    /// </summary>
    internal static string BiosSource { get; } = Path.Join("Bios", "PcBios.asm");

    /// <summary>
    ///  Gets the characters' source, which includes the others in its folder.
    /// </summary>
    internal static string CharacterSource { get; } = Path.Join("Characters", "CharacterRom.asm");

    /// <summary>
    ///  Gets Cassette BASIC's source, which includes the others in its folder.
    /// </summary>
    internal static string BasicSource { get; } = Path.Join("Basic", "CassetteBasic.asm");

    /// <summary>
    ///  Cassette BASIC C1.10, which the PC and the PC AT run without dumps. Version 1 is C1.00.
    /// </summary>
    internal const int UsualBasic = 2;

    /// <summary>
    ///  The PCjr's Cassette BASIC, C1.20.
    /// </summary>
    internal const int PcjrBasic = 3;

    /// <summary>
    ///  Gets the source of the Enhanced Graphics Adapter's BIOS, which includes the others in its folder, and
    ///  the shapes that it shares with the PC's BIOS and the characters' ROM.
    /// </summary>
    internal static string EgaSource { get; } = Path.Join("Ega", "EgaBios.asm");

    /// <summary>
    ///  Gets the source of the VGA card's BIOS, which includes the others in its folder, and the shapes that it shares
    ///  with the EGA's, the PC's BIOS and the characters' ROM.
    /// </summary>
    internal static string VgaSource { get; } = Path.Join("Vga", "VgaBios.asm");

    /// <summary>
    ///  Gets the PCjr's BIOS's source, which includes the others in its folder and the PC's font.
    /// </summary>
    internal static string PcjrBiosSource { get; } = Path.Join("Pcjr", "PcjrBios.asm");

    /// <summary>
    ///  Gets the source of the BIOS of the card in <see cref="XtFixedDiskAdapter"/>, which includes the others in its folder.
    /// </summary>
    internal static string HardDiskSource { get; } = Path.Join("HardDisk", "HardDiskBios.asm");

    /// <summary>
    ///  The newest version of the BIOS, of October 27, 1982, which a launch without dumps runs. Version 1 is the one of
    ///  April 24, 1981, and 2 that of October 19, 1981.
    /// </summary>
    internal const int NewestBios = 3;

    /// <summary>
    ///  Gets the PC AT's BIOS's source, which includes the others in its folder and the PC's <c>Font.asm</c>.
    /// </summary>
    internal static string AtBiosSource { get; } = Path.Join("AtBios", "AtBios.asm");

    /// <summary>
    ///  Gets the source of Retrocore's own BIOS, which the 286 clone runs, with the others in its folder.
    /// </summary>
    internal static string RetroBiosSource { get; } = Path.Join("RetroBios", "RetroBios.asm");

    /// <summary>
    ///  The newest version of the PC AT's BIOS, of November 15, 1985, for 8 MHz. Version 1 is the one of January 10,
    ///  1984, and 2 that of June 10, 1985, both for 6 MHz.
    /// </summary>
    internal const int NewestAtBios = 3;

    // What Retrocore's own BIOS begins with.
    private static ReadOnlySpan<byte> RetroBiosTitle => "Retrocore BIOS"u8;

    private const int BiosAddress = 0xF_E000;
    private const int BasicAddress = 0xF_6000;
    private const int BasicVersions = 3;
    private const int AtBiosAddress = 0xF_0000;
    private const int AtBiosSize = AtRoms.HalfSize * 2;

    // Where Cassette BASIC is in the PC AT's ROM.
    private const int AtBasicStart = 0x6000;
    private const int AtBasicEnd = 0xE000;
    private const int PcjrBiosAddress = 0xF_0000;
    private const int HardDiskAddress = 0xC_8000;

    // Where the PCjr has Cassette BASIC, another ROM's contents, for which its BIOS's source has zeros.
    private const int PcjrBasicOffset = 0x6000;
    private const int PcjrBasicEnd = 0xE000;

    // The PCjr's characters are the last of the character generator's three sets, the color/graphics adapter's.
    private const int ColorCharacters = 0x1800;

    /// <summary>
    ///  Gets the SDK's IBM PC ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Pc");

    /// <summary>
    ///  Gets the directory that holds the sources' folders: the one given if it holds them, else its <c>Pc</c> folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        return SdkFiles.Exists(Path.Join(directory, BiosSource)) ? directory : Path.Join(directory, "Pc");
    }

    /// <summary>
    ///  Assembles the BIOS.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <param name="version">The version, 1 to 3.</param>
    /// <returns>The 8K assembly at <c>$FE000</c>, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleBios(string directory, int version = NewestBios) =>
        Assemble(
            Path.Join(directory, BiosSource),
            BiosAddress,
            PcRoms.BiosSize,
            new() { ["VERSION"] = version });

    /// <summary>
    ///  Assembles the PC AT's BIOS.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <param name="version">The version, 1 to 3.</param>
    /// <param name="anySpeed">Whether version 3 takes a machine of any speed, as no ROM of IBM's does.</param>
    /// <returns>The 64K assembly at <c>$F0000</c>, the ROM's but for the 32K of Cassette BASIC.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleAtBios(string directory, int version = NewestAtBios, bool anySpeed = false) =>
        Assemble(
            Path.Join(directory, AtBiosSource),
            AtBiosAddress,
            AtBiosSize,
            new() { ["VERSION"] = version, ["ANY_SPEED"] = anySpeed ? 1 : 0 },
            "I80286");

    /// <summary>
    ///  Assembles Retrocore's own BIOS for the 286 clone.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <returns>The 64K assembly at <c>$F0000</c>.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleRetroBios(string directory) =>
        Assemble(Path.Join(directory, RetroBiosSource), AtBiosAddress, AtBiosSize, [], "I80286");

    /// <summary>
    ///  Assembles Cassette BASIC.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <param name="version">The version, 1 to 3.</param>
    /// <returns>The 32K assembly at <c>$F6000</c>, byte-identical to the ROMs.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleBasic(string directory, int version = UsualBasic) =>
        Assemble(Path.Join(directory, BasicSource), BasicAddress, PcRoms.BasicSize, new() { ["VERSION"] = version });

    /// <summary>
    ///  Assembles the character generator of the color/graphics and the monochrome adapter.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <returns>The 8K assembly, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleCharacters(string directory) =>
        Assemble(Path.Join(directory, CharacterSource), 0, PcRoms.CharacterSize, []);

    /// <summary>
    ///  Assembles the PCjr's BIOS.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <returns>
    ///  The 64K assembly at <c>$F0000</c>, byte-identical to the ROMs but for Cassette BASIC, from <c>$F6000</c> to
    ///  <c>$FDFFF</c>, where it has zeros.
    /// </returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssemblePcjrBios(string directory) =>
        Assemble(Path.Join(directory, PcjrBiosSource), PcjrBiosAddress, PcjrRoms.BiosSize, []);

    /// <summary>
    ///  Assembles the hard disk card's BIOS.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <returns>The 8K assembly at <c>$C8000</c>, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleHardDisk(string directory) =>
        Assemble(Path.Join(directory, HardDiskSource), HardDiskAddress, XtFixedDiskAdapter.RomSize, []);

    /// <summary>
    ///  Assembles the Enhanced Graphics Adapter's BIOS.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <returns>
    ///  The 16K assembly at <c>$C0000</c>, byte-identical to the ROM in the order that the processor sees, where a dump
    ///  of the chip has the bytes backwards.
    /// </returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleEgaBios(string directory) =>
        Assemble(Path.Join(directory, EgaSource), (int)Ega.BiosAddress, PcRoms.EgaBiosSize, []);

    /// <summary>
    ///  Assembles the BIOS of the VGA card, IBM's PS/2 Display Adapter.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <returns>The 24K assembly at <c>$C0000</c>, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleVgaBios(string directory) =>
        Assemble(Path.Join(directory, VgaSource), (int)Vga.BiosAddress, PcRoms.VgaBiosSize, []);

    /// <summary>
    ///  Builds the ROMs of an IBM PC from the SDK's sources, with those of its display adapter.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="adapter">
    ///  The display adapter: an enhanced graphics adapter and a VGA have their BIOS, and the others the characters.
    /// </param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static PcRoms Build(
        string? directory,
        PcAdapter adapter = PcAdapter.Cga)
    {
        string sources = SourceDirectory(directory);
        ReadOnlySpan<byte> bios = AssembleBios(sources).Sections[0].Bytes.Span;
        ReadOnlySpan<byte> basic = AssembleBasic(sources).Sections[0].Bytes.Span;
        return adapter switch
        {
            PcAdapter.Ega => new(bios, basic, [], AssembleEgaBios(sources).Sections[0].Bytes.Span),
            PcAdapter.Vga => new(bios, basic, [], vgaBios: AssembleVgaBios(sources).Sections[0].Bytes.Span),
            _ => new(bios, basic, AssembleCharacters(sources).Sections[0].Bytes.Span)
        };
    }

    /// <summary>
    ///  Builds the ROMs of a PC AT from the SDK's sources, Cassette BASIC C1.10 among them, with those of its display
    ///  adapter. The system board's are byte-identical to IBM's.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="version">The BIOS's version, 1 to 3.</param>
    /// <param name="adapter">
    ///  The display adapter: an enhanced graphics adapter and a VGA have their BIOS, and the others the characters.
    /// </param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static AtRoms BuildAt(string? directory, int version, PcAdapter adapter = PcAdapter.Cga) =>
        WithCard(SourceDirectory(directory), AtSystem(directory, version, anySpeed: false), adapter);

    /// <summary>
    ///  Builds the ROMs of a clone of the PC AT: the BIOS of November 15, 1985 for any speed, or another, with those of its
    ///  display adapter.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="adapter">The display adapter, as for <see cref="BuildAt"/>.</param>
    /// <param name="bios">The 64K of another BIOS, or null.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static AtRoms BuildAtClone(string? directory, PcAdapter adapter, byte[]? bios = null) =>
        WithCard(SourceDirectory(directory), bios ?? AtSystem(directory, NewestAtBios, anySpeed: true), adapter);

    /// <summary>
    ///  Builds the ROMs of a clone of the PC AT with Retrocore's own BIOS, and those of its display adapter.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="adapter">The display adapter, as for <see cref="BuildAt"/>.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static AtRoms BuildRetroClone(string? directory, PcAdapter adapter)
    {
        string sources = SourceDirectory(directory);
        return WithCard(sources, AssembleRetroBios(sources).Sections[0].Bytes.ToArray(), adapter);
    }

    private static byte[] AtSystem(string? directory, int version, bool anySpeed)
    {
        string sources = SourceDirectory(directory);
        byte[] system = AssembleAtBios(sources, version, anySpeed).Sections[0].Bytes.ToArray();
        AssembleBasic(sources).Sections[0].Bytes.Span.CopyTo(system.AsSpan(AtBasicStart));
        return system;
    }

    private static AtRoms WithCard(string sources, byte[] system, PcAdapter adapter)
    {
        byte[] even = new byte[AtRoms.HalfSize];
        byte[] odd = new byte[AtRoms.HalfSize];
        for (int index = 0; index < AtRoms.HalfSize; index++)
        {
            even[index] = system[index * 2];
            odd[index] = system[(index * 2) + 1];
        }

        return adapter switch
        {
            PcAdapter.Ega => new(even, odd, [], AssembleEgaBios(sources).Sections[0].Bytes.Span),
            PcAdapter.Vga => new(even, odd, [], vgaBios: AssembleVgaBios(sources).Sections[0].Bytes.Span),
            _ => new(even, odd, AssembleCharacters(sources).Sections[0].Bytes.Span)
        };
    }

    /// <summary>
    ///  Adds the PC AT's BIOS's and Cassette BASIC's sources to a session's debug information, each when the machine runs
    ///  a version that it assembles to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="system">The 64K of ROM that the machine runs.</param>
    internal static void AddAt(DebugInfo debug, string? directory, ReadOnlySpan<byte> system)
    {
        string sources = SourceDirectory(directory);
        if (system.StartsWith(RetroBiosTitle))
        {
            if (!SdkFiles.Exists(Path.Join(sources, RetroBiosSource))) { return; }
            AssemblyResult own = AssembleRetroBios(sources);
            if (own.Sections[0].Bytes.Span.SequenceEqual(system))
            {
                debug.Add(new SourceMapModule(own, PcMemoryArea.Rom));
            }

            return;
        }

        if (!SdkFiles.Exists(Path.Join(sources, AtBiosSource))) { return; }

        // IBM's, and the newest for any speed, which a clone runs.
        (int Version, bool AnySpeed)[] builds = [(NewestAtBios, false), (NewestAtBios, true), (2, false), (1, false)];
        foreach ((int version, bool anySpeed) in builds)
        {
            AssemblyResult result = AssembleAtBios(sources, version, anySpeed);
            ReadOnlySpan<byte> built = result.Sections[0].Bytes.Span;

            if (!built[..AtBasicStart].SequenceEqual(system[..AtBasicStart])
                || !built[AtBasicEnd..].SequenceEqual(system[AtBasicEnd..]))
            {
                continue;
            }

            debug.Add(new SourceMapModule(result, PcMemoryArea.Rom));
            break;
        }

        if (SdkFiles.Exists(Path.Join(sources, BasicSource)))
        {
            AddMatch(debug, sources, system[AtBasicStart..AtBasicEnd], BasicVersions, AssembleBasic, PcMemoryArea.Rom);
        }
    }

    /// <summary>
    ///  Builds the ROMs of a PCjr, its Cassette BASIC among them, from the SDK's sources. They are byte-identical to IBM's.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static PcjrRoms BuildPcjr(string? directory)
    {
        string sources = SourceDirectory(directory);
        byte[] bios = AssemblePcjrBios(sources).Sections[0].Bytes.ToArray();
        AssembleBasic(sources, PcjrBasic).Sections[0].Bytes.Span.CopyTo(bios.AsSpan(PcjrBasicOffset));
        return new(
            bios,
            AssembleCharacters(sources).Sections[0].Bytes.Span[ColorCharacters..]);
    }

    /// <summary>
    ///  Adds the PCjr's BIOS's and Cassette BASIC's sources to a session's debug information, each when the machine runs
    ///  what it assembles to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bios">The 64K of ROM that the machine runs.</param>
    internal static void AddPcjr(DebugInfo debug, string? directory, ReadOnlySpan<byte> bios)
    {
        string sources = SourceDirectory(directory);
        if (!SdkFiles.Exists(Path.Join(sources, PcjrBiosSource))) { return; }
        AssemblyResult result = AssemblePcjrBios(sources);
        ReadOnlySpan<byte> built = result.Sections[0].Bytes.Span;
        if (built[..PcjrBasicOffset].SequenceEqual(bios[..PcjrBasicOffset])
            && built[PcjrBasicEnd..].SequenceEqual(bios[PcjrBasicEnd..]))
        {
            debug.Add(new SourceMapModule(result, PcjrMemoryArea.Rom));
        }

        if (SdkFiles.Exists(Path.Join(sources, BasicSource)))
        {
            AddMatch(
                debug,
                sources,
                bios[PcjrBasicOffset..PcjrBasicEnd],
                BasicVersions,
                AssembleBasic,
                PcjrMemoryArea.Rom);
        }
    }

    /// <summary>
    ///  Adds the BIOS's and Cassette BASIC's sources to a session's debug information, each when the machine runs a
    ///  version that it assembles to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bios">The BIOS the machine runs.</param>
    /// <param name="basic">The BASIC the machine runs, or nothing.</param>
    internal static void Add(DebugInfo debug, string? directory, ReadOnlySpan<byte> bios, ReadOnlySpan<byte> basic)
    {
        string sources = SourceDirectory(directory);
        if (SdkFiles.Exists(Path.Join(sources, BiosSource)))
        {
            AddMatch(debug, sources, bios, NewestBios, AssembleBios, PcMemoryArea.Rom);
        }

        if (!basic.IsEmpty && SdkFiles.Exists(Path.Join(sources, BasicSource)))
        {
            AddMatch(debug, sources, basic, BasicVersions, AssembleBasic, PcMemoryArea.Rom);
        }
    }

    private static void AddMatch(
        DebugInfo debug,
        string sources,
        ReadOnlySpan<byte> rom,
        int versions,
        Func<string, int, AssemblyResult> assemble,
        Enum area)
    {
        for (int version = versions; version > 0; version--)
        {
            AssemblyResult result = assemble(sources, version);
            if (!result.Sections[0].Bytes.Span.SequenceEqual(rom)) { continue; }
            debug.Add(new SourceMapModule(result, area));
            return;
        }
    }

    /// <summary>
    ///  Adds the source of the Enhanced Graphics Adapter's BIOS to a session's debug information when the adapter has it.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bios">The adapter's BIOS, in the order that the processor sees.</param>
    internal static void AddEga(DebugInfo debug, string? directory, ReadOnlySpan<byte> bios)
    {
        string sources = SourceDirectory(directory);
        if (!SdkFiles.Exists(Path.Join(sources, EgaSource))) { return; }
        AssemblyResult result = AssembleEgaBios(sources);
        if (result.Sections[0].Bytes.Span.SequenceEqual(bios))
        {
            debug.Add(new SourceMapModule(result, PcMemoryArea.AdapterRom));
        }
    }

    /// <summary>
    ///  Adds the source of the VGA card's BIOS to a session's debug information when the adapter has it.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bios">The adapter's BIOS.</param>
    /// <param name="area">The machine's memory area that the BIOS is in.</param>
    internal static void AddVga(DebugInfo debug, string? directory, ReadOnlySpan<byte> bios, Enum area)
    {
        string sources = CardDirectory(directory, VgaSource);
        if (!SdkFiles.Exists(Path.Join(sources, VgaSource))) { return; }
        AssemblyResult result = AssembleVgaBios(sources);
        if (result.Sections[0].Bytes.Span.SequenceEqual(bios))
        {
            debug.Add(new SourceMapModule(result, area));
        }
    }

    /// <summary>
    ///  Adds the hard disk card's BIOS's source to a session's debug information when the machine runs what it
    ///  assembles to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bios">The BIOS that the card has.</param>
    /// <param name="area">The machine's memory area that the card's BIOS is in.</param>
    internal static void AddHardDisk(DebugInfo debug, string? directory, ReadOnlySpan<byte> bios, Enum area)
    {
        string sources = CardDirectory(directory, HardDiskSource);
        if (!SdkFiles.Exists(Path.Join(sources, HardDiskSource))) { return; }
        AssemblyResult result = AssembleHardDisk(sources);
        if (result.Sections[0].Bytes.Span.SequenceEqual(bios)) { debug.Add(new SourceMapModule(result, area)); }
    }

    /// <summary>
    ///  Gets the directory that holds the folder of a card's source. A machine that takes the card can have a source
    ///  directory of its own without it, and then it is the IBM PC's beside that, as in the SDK, or else the one beside
    ///  the host.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="source">The card's source, with its folder.</param>
    /// <returns>The directory.</returns>
    internal static string CardDirectory(string? directory, string source)
    {
        string sources = SourceDirectory(directory);
        if (directory is null || SdkFiles.Exists(Path.Join(sources, source))) { return sources; }
        string beside = Path.GetFullPath(Path.Join(directory, "..", "Pc"));
        return SdkFiles.Exists(Path.Join(beside, source)) ? beside : RomDirectory;
    }

    /// <summary>
    ///  Assembles a source for an IBM PC or a compatible.
    /// </summary>
    /// <param name="path">The source.</param>
    /// <param name="origin">Where it begins.</param>
    /// <param name="size">The most bytes that it has.</param>
    /// <param name="symbols">The symbols that it is given.</param>
    /// <param name="cpu">The processor that it is for.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult Assemble(
        string path,
        int origin,
        int size,
        Dictionary<string, long> symbols,
        string cpu = "I8086")
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new(cpu, origin, size)
        {
            SourceResolver = new SdkSourceResolver(),
            PredefinedSymbols = symbols
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new(SdkFiles.ReadAllText(full), full), options);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
