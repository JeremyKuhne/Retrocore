// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Pc;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the ROMs of the IBM PC, the PC XT, the PC AT and the PCjr, byte-identical to them: each
///  machine's BIOS, the PC's and the PC AT's in three versions, the XT's in four and the AT's for its clone in one of ours,
///  Retrocore's own for the clone, Cassette BASIC in three too, the display adapters' characters, the Enhanced Graphics
///  Adapter's BIOS, the VGA card's and three hard disk cards'.
/// </summary>
internal static class PcSdkModules
{
    /// <summary>
    ///  Gets the addresses, first and last, of Cassette BASIC in the PC AT's ROM and the PCjr's.
    /// </summary>
    internal static (int From, int To) BasicAddresses => (BasicAddress, BasicAddress + PcRoms.BasicSize - 1);

    private const string FolderOfSymbols = "Symbols";

    // The variants of the symbol files: a machine's BIOS with its version, or Cassette BASIC's version. A card is for any
    // machine.
    private const string AtClone = "AtClone";
    private const string Pcjr = "Pcjr";
    private const string Card = "PcCard";
    private const string UsualBasicName = "BasicC110";
    private const string PcjrBasicName = "BasicC120";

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
    ///  Gets the source of Western Digital's BIOS for <see cref="XtFixedDiskAdapter"/>, the Tandy 1000's card, which includes the others in its folder.
    /// </summary>
    internal static string HardDiskSource { get; } = Path.Join("HardDisk", "HardDiskBios.asm");

    /// <summary>
    ///  Gets the source of IBM's BIOS of 1982 for <see cref="XtFixedDiskAdapter"/>, the PC XT's card, which includes the
    ///  others in its folder.
    /// </summary>
    internal static string FixedDiskSource { get; } = Path.Join("FixedDisk", "FixedDiskBios.asm");

    /// <summary>
    ///  Gets the source of the same card's BIOS of 1985, which a PC XT of 1986 has, with the others in its folder and the
    ///  other one's <c>Equates.asm</c>.
    /// </summary>
    internal static string FixedDisk1985Source { get; } = Path.Join("FixedDisk1985", "FixedDiskBios1985.asm");

    /// <summary>
    ///  The newest version of the PC's BIOS, of October 27, 1982, which a launch without dumps runs. Version 1 is the one of
    ///  April 24, 1981, and 2 that of October 19, 1981.
    /// </summary>
    internal const int NewestBios = 3;

    /// <summary>
    ///  The PC XT's usual BIOS, of November 8, 1982, which a launch without dumps runs. Version 4 is the one of August 16,
    ///  1982, in the first of them.
    /// </summary>
    internal const int XtBios = 5;

    /// <summary>
    ///  Gets the source of the PC XT's BIOS of 1986, which includes the others in its folder and the PC's <c>Font.asm</c>.
    /// </summary>
    internal static string XtBios1986Source { get; } = Path.Join("XtBios", "XtBios.asm");

    /// <summary>
    ///  The newest version of the PC XT's BIOS of 1986, of May 9. Version 1 is the one of January 10.
    /// </summary>
    internal const int NewestXtBios1986 = 2;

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

    /// <summary>
    ///  Gets the symbol files of the ROMs, which stand for their sources where those are missing. Retrocore's own BIOS always
    ///  has its source.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        FolderOfSymbols,
        ["Pc3", "Pc2", "Pc1", "Xt4", "Xt3", "Xt2", "Xt1", "At3", "At2", "At1", AtClone, Pcjr, UsualBasicName, PcjrBasicName, "BasicC100", Card],
        static directory =>
        [
            .. from source in (string[])
               [
                   BiosSource,
                   XtBios1986Source,
                   AtBiosSource,
                   PcjrBiosSource,
                   BasicSource,
                   EgaSource,
                   VgaSource,
                   HardDiskSource,
                   FixedDiskSource,
                   FixedDisk1985Source
               ]
               select Path.Join(SourceDirectory(directory), source)
        ],
        new() { ["ibmpc"] = "Pc3", ["ibmpcxt"] = "Xt2", ["ibmpcat"] = "At3", ["clone286"] = AtClone, ["pcjr"] = Pcjr })
    {
        // A card's names and those of the machine's own BASIC are nearer than another machine's.
        Nearness = static (other, variant) => other == Card || other == (variant == Pcjr ? PcjrBasicName : UsualBasicName) ? 1 : 2
    };

    private const int BiosAddress = 0xF_E000;
    private const int BasicAddress = 0xF_6000;
    private const int AtBiosAddress = 0xF_0000;
    private const int AtBiosSize = AtRoms.HalfSize * 2;

    // Where Cassette BASIC is in the PC AT's ROM.
    private const int AtBasicStart = 0x6000;
    private const int AtBasicEnd = 0xE000;

    // Where it is in the PC XT's.
    private const int XtBasicStart = 0x6000;
    private const int XtBios1986Address = 0xF_0000;

    // The fixed disk adapter's BIOS of 1985, which its ROM has twice.
    private const int FixedDisk1985Size = XtFixedDiskAdapter.RomSize / 2;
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
        return SdkFiles.Exists(Path.Join(directory, BiosSource))
            || SdkFiles.Exists(Path.Join(directory, FolderOfSymbols, "PcBios.Pc3.asm"))
                ? directory
                : Path.Join(directory, "Pc");
    }

    /// <summary>
    ///  Assembles the BIOS.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <param name="version">The version, 1 to 3, or 4 or 5 for the PC XT's.</param>
    /// <returns>The 8K assembly at <c>$FE000</c>, byte-identical to the ROM, or to the end of the PC XT's.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleBios(string directory, int version = NewestBios) =>
        AssembleBiosAt(Path.Join(directory, BiosSource), version);

    private static AssemblyResult AssembleBiosAt(string path, int version) =>
        Assemble(path, BiosAddress, PcRoms.BiosSize, new() { ["VERSION"] = version });

    /// <summary>
    ///  Assembles the PC XT's BIOS of 1986.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <param name="version">The version, 1 or 2.</param>
    /// <returns>The 64K assembly at <c>$F0000</c>, the ROMs' but for the 32K of Cassette BASIC.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleXtBios1986(string directory, int version = NewestXtBios1986) =>
        AssembleXtBios1986At(Path.Join(directory, XtBios1986Source), version);

    private static AssemblyResult AssembleXtBios1986At(string path, int version) =>
        Assemble(path, XtBios1986Address, PcRoms.XtBiosSize, new() { ["VERSION"] = version });

    /// <summary>
    ///  Assembles the PC AT's BIOS.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <param name="version">The version, 1 to 3.</param>
    /// <param name="anySpeed">Whether version 3 takes a machine of any speed, as no ROM of IBM's does.</param>
    /// <returns>The 64K assembly at <c>$F0000</c>, the ROM's but for the 32K of Cassette BASIC.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleAtBios(string directory, int version = NewestAtBios, bool anySpeed = false) =>
        AssembleAtBiosAt(Path.Join(directory, AtBiosSource), version, anySpeed);

    private static AssemblyResult AssembleAtBiosAt(string path, int version, bool anySpeed) =>
        Assemble(
            path,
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
        AssembleBasicAt(Path.Join(directory, BasicSource), version);

    private static AssemblyResult AssembleBasicAt(string path, int version) =>
        Assemble(path, BasicAddress, PcRoms.BasicSize, new() { ["VERSION"] = version });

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
        AssemblePcjrBiosAt(Path.Join(directory, PcjrBiosSource));

    private static AssemblyResult AssemblePcjrBiosAt(string path) => Assemble(path, PcjrBiosAddress, PcjrRoms.BiosSize, []);

    /// <summary>
    ///  Assembles the hard disk card's BIOS.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <returns>The 8K assembly at <c>$C8000</c>, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleHardDisk(string directory) =>
        AssembleHardDiskAt(Path.Join(directory, HardDiskSource));

    private static AssemblyResult AssembleHardDiskAt(string path) => Assemble(path, HardDiskAddress, XtFixedDiskAdapter.RomSize, []);

    /// <summary>
    ///  Assembles the PC XT's fixed disk adapter's BIOS.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <returns>The 8K assembly at <c>$C8000</c>, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleFixedDisk(string directory) =>
        AssembleHardDiskAt(Path.Join(directory, FixedDiskSource));

    /// <summary>
    ///  Assembles the same adapter's BIOS of 1985.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <returns>The 4K assembly at <c>$C8000</c>, which the ROM has twice.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleFixedDisk1985(string directory) =>
        AssembleFixedDisk1985At(Path.Join(directory, FixedDisk1985Source));

    private static AssemblyResult AssembleFixedDisk1985At(string path) =>
        Assemble(path, HardDiskAddress, FixedDisk1985Size, []);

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
        AssembleEgaBiosAt(Path.Join(directory, EgaSource));

    private static AssemblyResult AssembleEgaBiosAt(string path) => Assemble(path, (int)Ega.BiosAddress, PcRoms.EgaBiosSize, []);

    /// <summary>
    ///  Assembles the BIOS of the VGA card, IBM's PS/2 Display Adapter.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <returns>The 24K assembly at <c>$C0000</c>, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleVgaBios(string directory) =>
        AssembleVgaBiosAt(Path.Join(directory, VgaSource));

    private static AssemblyResult AssembleVgaBiosAt(string path) => Assemble(path, (int)Vga.BiosAddress, PcRoms.VgaBiosSize, []);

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
    ///  Builds the ROMs of a PC XT from the SDK's sources, with those of its display adapter. The system board's are
    ///  byte-identical to IBM's: Cassette BASIC C1.10, the BIOS of November 8, 1982, and the first 8K of BASIC three times,
    ///  which IBM left in the part that nothing uses; or with <paramref name="is1986"/> the BIOS of May 9, 1986 around BASIC.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="adapter">The display adapter, as for <see cref="Build"/>.</param>
    /// <param name="hasFixedDisks">Whether the machine has the fixed disk adapter.</param>
    /// <param name="is1986">Whether the BIOS is that of May 9, 1986, with the fixed disk adapter's of 1985.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static PcRoms BuildXt(
        string? directory,
        PcAdapter adapter = PcAdapter.Cga,
        bool hasFixedDisks = false,
        bool is1986 = false)
    {
        string sources = SourceDirectory(directory);
        return new(
            is1986 ? XtSystem1986(directory) : XtSystem(directory),
            basic: [],
            adapter is PcAdapter.Ega or PcAdapter.Vga ? [] : AssembleCharacters(sources).Sections[0].Bytes.Span,
            adapter == PcAdapter.Ega ? AssembleEgaBios(sources).Sections[0].Bytes.Span : [],
            adapter == PcAdapter.Vga ? AssembleVgaBios(sources).Sections[0].Bytes.Span : [],
            !hasFixedDisks ? [] : is1986 ? FixedDisk1985(sources) : AssembleFixedDisk(sources).Sections[0].Bytes.Span);
    }

    /// <summary>
    ///  Builds the 64K of a PC XT's system board from the SDK's sources, as <see cref="BuildXt"/> says.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="version">The BIOS's version, 4 or 5.</param>
    /// <returns>The bytes.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static byte[] XtSystem(string? directory, int version = XtBios)
    {
        string sources = SourceDirectory(directory);
        ReadOnlySpan<byte> basic = AssembleBasic(sources).Sections[0].Bytes.Span;
        byte[] system = new byte[PcRoms.XtBiosSize];
        for (int start = 0; start < XtBasicStart; start += PcRoms.BiosSize)
        {
            basic[..PcRoms.BiosSize].CopyTo(system.AsSpan(start));
        }

        basic.CopyTo(system.AsSpan(XtBasicStart));
        AssembleBios(sources, version).Sections[0].Bytes.Span.CopyTo(system.AsSpan(XtBasicStart + PcRoms.BasicSize));
        return system;
    }

    /// <summary>
    ///  Builds the 64K of the system board of a PC XT of 1986 from the SDK's sources, as <see cref="BuildXt"/> says.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="version">The BIOS's version, 1 or 2.</param>
    /// <returns>The bytes.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static byte[] XtSystem1986(string? directory, int version = NewestXtBios1986)
    {
        string sources = SourceDirectory(directory);
        byte[] system = AssembleXtBios1986(sources, version).Sections[0].Bytes.ToArray();
        AssembleBasic(sources).Sections[0].Bytes.Span.CopyTo(system.AsSpan(XtBasicStart));
        return system;
    }

    /// <summary>
    ///  Builds the ROM of the fixed disk adapter of 1985, which has its BIOS twice.
    /// </summary>
    /// <param name="sources">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <returns>The bytes.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] FixedDisk1985(string sources)
    {
        byte[] rom = AssembleFixedDisk1985(sources).Sections[0].Bytes.ToArray();
        return [.. rom, .. rom];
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

    /// <summary>
    ///  Builds the 64K of a PC AT's system board from the SDK's sources: a BIOS, with Cassette BASIC C1.10.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="version">The BIOS's version, 1 to 3.</param>
    /// <param name="anySpeed">Whether it is for a clone, whose processor can have any speed.</param>
    /// <returns>The bytes.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static byte[] AtSystem(string? directory, int version, bool anySpeed = false)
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
    ///  a version that it assembles to, or their symbol files'.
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

        // IBM's, and the newest for any speed, which a clone runs.
        Part(sources, AtBiosSource, system, AtBiosAddress, "I80286", hasBasic: true).Add(
            debug,
            PcMemoryArea.Rom,
            path => AssembleAtBiosAt(path, NewestAtBios, anySpeed: false),
            path => AssembleAtBiosAt(path, NewestAtBios, anySpeed: true),
            path => AssembleAtBiosAt(path, 2, anySpeed: false),
            path => AssembleAtBiosAt(path, 1, anySpeed: false));

        AddBasic(debug, sources, system[AtBasicStart..AtBasicEnd], PcMemoryArea.Rom);
    }

    /// <summary>
    ///  Adds the sources of the PC XT's BIOS of 1986 and its Cassette BASIC to a session's debug information, each when the
    ///  machine runs a version that it assembles to, or their symbol files'.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="system">The 64K of ROM that the machine runs.</param>
    internal static void AddXt1986(DebugInfo debug, string? directory, ReadOnlySpan<byte> system)
    {
        string sources = SourceDirectory(directory);
        Part(sources, XtBios1986Source, system, XtBios1986Address, hasBasic: true).Add(
            debug,
            PcMemoryArea.Rom,
            path => AssembleXtBios1986At(path, NewestXtBios1986),
            path => AssembleXtBios1986At(path, 1));

        AddBasic(debug, sources, system.Slice(XtBasicStart, PcRoms.BasicSize), PcMemoryArea.Rom);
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
    ///  what it assembles to, or their symbol files'.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bios">The 64K of ROM that the machine runs.</param>
    internal static void AddPcjr(DebugInfo debug, string? directory, ReadOnlySpan<byte> bios)
    {
        string sources = SourceDirectory(directory);
        Part(sources, PcjrBiosSource, bios, PcjrBiosAddress, hasBasic: true).Add(debug, PcjrMemoryArea.Rom, AssemblePcjrBiosAt);
        AddBasic(debug, sources, bios[PcjrBasicOffset..PcjrBasicEnd], PcjrMemoryArea.Rom);
    }

    /// <summary>
    ///  Adds the BIOS's and Cassette BASIC's sources to a session's debug information, each when the machine runs a
    ///  version that it assembles to, or their symbol files'.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bios">The 8K of BIOS the machine runs.</param>
    /// <param name="basic">The BASIC the machine runs, or nothing.</param>
    internal static void Add(DebugInfo debug, string? directory, ReadOnlySpan<byte> bios, ReadOnlySpan<byte> basic)
    {
        string sources = SourceDirectory(directory);
        Part(sources, BiosSource, bios, BiosAddress).Add(
            debug,
            PcMemoryArea.Rom,
            path => AssembleBiosAt(path, NewestBios),
            path => AssembleBiosAt(path, XtBios),
            path => AssembleBiosAt(path, 4),
            path => AssembleBiosAt(path, 2),
            path => AssembleBiosAt(path, 1));

        if (!basic.IsEmpty) { AddBasic(debug, sources, basic, PcMemoryArea.Rom); }
    }

    private static void AddBasic(DebugInfo debug, string sources, ReadOnlySpan<byte> rom, Enum area) =>
        Part(sources, BasicSource, rom, BasicAddress).Add(
            debug,
            area,
            path => AssembleBasicAt(path, UsualBasic),
            path => AssembleBasicAt(path, PcjrBasic),
            path => AssembleBasicAt(path, 1));

    /// <summary>
    ///  Gets a part of an installed ROM, for its source or its symbol file to be added.
    /// </summary>
    /// <param name="directory">The sources' directory.</param>
    /// <param name="source">The source, from that directory.</param>
    /// <param name="rom">The installed ROM.</param>
    /// <param name="origin">Its first address.</param>
    /// <param name="cpu">The processor that it is for.</param>
    /// <param name="hasBasic">Whether it has Cassette BASIC in it, for which the source has nothing.</param>
    /// <returns>The part.</returns>
    private static RomPart Part(
        string directory,
        string source,
        ReadOnlySpan<byte> rom,
        int origin,
        string cpu = "I8086",
        bool hasBasic = false)
    {
        byte[] bytes = rom.ToArray();
        RomPart part = new(Symbols, directory, source, Path.GetFileNameWithoutExtension(source), bytes, origin, cpu);
        return !hasBasic ? part : part with { IsBuildOf = IsBuildButForBasic };

        bool IsBuildButForBasic(AssemblyResult result)
        {
            ReadOnlySpan<byte> built = result.Sections[0].Bytes.Span;
            return built.Length == bytes.Length
                && built[..AtBasicStart].SequenceEqual(bytes.AsSpan(0, AtBasicStart))
                && built[AtBasicEnd..].SequenceEqual(bytes.AsSpan(AtBasicEnd));
        }
    }

    /// <summary>
    ///  Adds the source of the Enhanced Graphics Adapter's BIOS to a session's debug information when the adapter has it,
    ///  or its symbol file's.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bios">The adapter's BIOS, in the order that the processor sees.</param>
    internal static void AddEga(DebugInfo debug, string? directory, ReadOnlySpan<byte> bios)
    {
        string sources = SourceDirectory(directory);
        Part(sources, EgaSource, bios, (int)Ega.BiosAddress).Add(debug, PcMemoryArea.AdapterRom, AssembleEgaBiosAt);
    }

    /// <summary>
    ///  Adds the source of the VGA card's BIOS to a session's debug information when the adapter has it,
    ///  or its symbol file's.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bios">The adapter's BIOS.</param>
    /// <param name="area">The machine's memory area that the BIOS is in.</param>
    internal static void AddVga(DebugInfo debug, string? directory, ReadOnlySpan<byte> bios, Enum area)
    {
        string sources = CardDirectory(directory, VgaSource);
        Part(sources, VgaSource, bios, (int)Vga.BiosAddress).Add(debug, area, AssembleVgaBiosAt);
    }

    /// <summary>
    ///  Adds the hard disk card's BIOS's source to a session's debug information when the machine runs what it
    ///  assembles to, or its symbol file's.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bios">The BIOS that the card has.</param>
    /// <param name="area">The machine's memory area that the card's BIOS is in.</param>
    internal static void AddHardDisk(DebugInfo debug, string? directory, ReadOnlySpan<byte> bios, Enum area)
    {
        string sources = CardDirectory(directory, HardDiskSource);
        Part(sources, HardDiskSource, bios, HardDiskAddress).Add(debug, area, AssembleHardDiskAt);
    }

    /// <summary>
    ///  Adds the source of the PC XT's fixed disk adapter's BIOS to a session's debug information when the adapter has it, or
    ///  its symbol file's.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bios">The adapter's BIOS.</param>
    internal static void AddFixedDisk(DebugInfo debug, string? directory, ReadOnlySpan<byte> bios)
    {
        string sources = SourceDirectory(directory);
        ReadOnlySpan<byte> half = bios[..FixedDisk1985Size];
        if (half.SequenceEqual(bios[FixedDisk1985Size..]))
        {
            Part(sources, FixedDisk1985Source, half, HardDiskAddress).Add(
                debug,
                PcMemoryArea.AdapterRom,
                AssembleFixedDisk1985At);

            return;
        }

        Part(sources, FixedDiskSource, bios, HardDiskAddress).Add(debug, PcMemoryArea.AdapterRom, AssembleHardDiskAt);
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
        if (directory is null || Has(sources)) { return sources; }
        string beside = Path.GetFullPath(Path.Join(directory, "..", "Pc"));
        return Has(beside) ? beside : RomDirectory;

        bool Has(string folder) => SdkFiles.Exists(Path.Join(folder, source))
            || SdkFiles.Exists(Path.Join(folder, FolderOfSymbols, $"{Path.GetFileNameWithoutExtension(source)}.{Card}.asm"));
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
            SourceResolver = new SdkSourceResolver(usersFirst: SdkFiles.IsUsers(full)),
            PredefinedSymbols = symbols
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new(SdkFiles.ReadAllText(full), full), options);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
