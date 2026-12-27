// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Pc;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the IBM PC's and the PC AT's ROMs, byte-identical to them: each machine's BIOS, in its
///  three versions, the display adapters' characters, and the Enhanced Graphics Adapter's BIOS. What a machine runs without
///  Cassette BASIC differs in BASIC's place, and a PC AT's in the byte that makes the sum right too.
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
    ///  Gets the source of the Enhanced Graphics Adapter's BIOS, which includes the others in its folder, and
    ///  the shapes that it shares with the PC's BIOS and the characters' ROM.
    /// </summary>
    internal static string EgaSource { get; } = Path.Join("Ega", "EgaBios.asm");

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
    ///  The newest version of the PC AT's BIOS, of November 15, 1985, for 8 MHz. Version 1 is the one of January 10,
    ///  1984, and 2 that of June 10, 1985, both for 6 MHz.
    /// </summary>
    internal const int NewestAtBios = 3;

    private const int BiosAddress = 0xF_E000;
    private const int AtBiosAddress = 0xF_0000;
    private const int AtBiosSize = AtRoms.HalfSize * 2;

    // Where Cassette BASIC is in the PC AT's ROM.
    private const int AtBasicStart = 0x6000;
    private const int AtBasicEnd = 0xE000;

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
        return File.Exists(Path.Join(directory, BiosSource)) ? directory : Path.Join(directory, "Pc");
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
            "I8086",
            BiosAddress,
            PcRoms.BiosSize,
            new() { ["VERSION"] = version });

    /// <summary>
    ///  Assembles the PC AT's BIOS.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <param name="version">The version, 1 to 3.</param>
    /// <returns>The 64K assembly at <c>$F0000</c>, the ROM's but for the 32K of Cassette BASIC.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleAtBios(string directory, int version = NewestAtBios) =>
        Assemble(
            Path.Join(directory, AtBiosSource),
            "I80286",
            AtBiosAddress,
            AtBiosSize,
            new() { ["VERSION"] = version });

    /// <summary>
    ///  Assembles the character generator of the color/graphics and the monochrome adapter.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <returns>The 8K assembly, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleCharacters(string directory) =>
        Assemble(Path.Join(directory, CharacterSource), "I8086", 0, PcRoms.CharacterSize, []);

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
        Assemble(Path.Join(directory, EgaSource), "I8086", (int)Ega.BiosAddress, PcRoms.EgaBiosSize, []);

    /// <summary>
    ///  Builds the ROMs of an IBM PC without Cassette BASIC from the SDK's sources, with those of its display adapter.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="adapter">
    ///  The display adapter: an enhanced graphics adapter has its BIOS, and the others have the characters.
    /// </param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static PcRoms Build(string? directory, PcAdapter adapter = PcAdapter.Cga)
    {
        string sources = SourceDirectory(directory);
        ReadOnlySpan<byte> bios = AssembleBios(sources).Sections[0].Bytes.Span;
        return adapter == PcAdapter.Ega
            ? new(bios, [], [], AssembleEgaBios(sources).Sections[0].Bytes.Span)
            : new(bios, [], AssembleCharacters(sources).Sections[0].Bytes.Span);
    }

    /// <summary>
    ///  Builds the ROMs of a PC AT without Cassette BASIC from the SDK's sources, with those of its display adapter.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   In Cassette BASIC's place, where the BIOS goes when there is no disk to start, are <c>STI</c> and a loop of
    ///   <c>HLT</c>, so that the machine waits with its interrupts at work, and then <c>FFh</c>. The last byte is another one
    ///   than IBM's, as the BIOS halts unless all 64K add up to 0.
    ///  </para>
    /// </remarks>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="version">The BIOS's version, 1 to 3.</param>
    /// <param name="adapter">
    ///  The display adapter: an enhanced graphics adapter has its BIOS, and the others have the characters.
    /// </param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static AtRoms BuildAt(string? directory, int version, PcAdapter adapter = PcAdapter.Cga)
    {
        string sources = SourceDirectory(directory);
        byte[] system = AssembleAtBios(sources, version).Sections[0].Bytes.ToArray();
        system.AsSpan(AtBasicStart..AtBasicEnd).Fill(0xFF);
        ReadOnlySpan<byte> wait = [0xFB, 0xF4, 0xEB, 0xFD];
        wait.CopyTo(system.AsSpan(AtBasicStart));
        byte sum = 0;
        foreach (byte value in system) { sum += value; }
        system[^1] -= sum;

        byte[] even = new byte[AtRoms.HalfSize];
        byte[] odd = new byte[AtRoms.HalfSize];
        for (int index = 0; index < AtRoms.HalfSize; index++)
        {
            even[index] = system[index * 2];
            odd[index] = system[(index * 2) + 1];
        }

        return adapter == PcAdapter.Ega
            ? new(even, odd, [], AssembleEgaBios(sources).Sections[0].Bytes.Span)
            : new(even, odd, AssembleCharacters(sources).Sections[0].Bytes.Span);
    }

    /// <summary>
    ///  Adds the PC AT's BIOS's source to a session's debug information when the machine runs a version that it assembles
    ///  to, with Cassette BASIC or without.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="system">The 64K of ROM that the machine runs.</param>
    internal static void AddAt(DebugInfo debug, string? directory, ReadOnlySpan<byte> system)
    {
        string sources = SourceDirectory(directory);
        if (!File.Exists(Path.Join(sources, AtBiosSource))) { return; }
        for (int version = NewestAtBios; version > 0; version--)
        {
            AssemblyResult result = AssembleAtBios(sources, version);
            ReadOnlySpan<byte> built = result.Sections[0].Bytes.Span;

            // The last byte only makes the sum right, with what Cassette BASIC's place has.
            if (!built[..AtBasicStart].SequenceEqual(system[..AtBasicStart])
                || !built[AtBasicEnd..^1].SequenceEqual(system[AtBasicEnd..^1]))
            {
                continue;
            }

            debug.Add(new SourceMapModule(result, PcMemoryArea.Rom));
            return;
        }
    }

    /// <summary>
    ///  Adds the BIOS's source to a session's debug information when the machine runs a version that it assembles to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bios">The BIOS the machine runs.</param>
    internal static void Add(DebugInfo debug, string? directory, ReadOnlySpan<byte> bios)
    {
        string sources = SourceDirectory(directory);
        if (!File.Exists(Path.Join(sources, BiosSource))) { return; }
        for (int version = NewestBios; version > 0; version--)
        {
            AssemblyResult result = AssembleBios(sources, version);
            if (!result.Sections[0].Bytes.Span.SequenceEqual(bios)) { continue; }
            debug.Add(new SourceMapModule(result, PcMemoryArea.Rom));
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
        if (!File.Exists(Path.Join(sources, EgaSource))) { return; }
        AssemblyResult result = AssembleEgaBios(sources);
        if (result.Sections[0].Bytes.Span.SequenceEqual(bios))
        {
            debug.Add(new SourceMapModule(result, PcMemoryArea.AdapterRom));
        }
    }

    private static AssemblyResult Assemble(
        string path,
        string cpu,
        int origin,
        int size,
        Dictionary<string, long> symbols)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new(cpu, origin, size)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = symbols
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new(File.ReadAllText(full), full), options, cacheImage: true);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
