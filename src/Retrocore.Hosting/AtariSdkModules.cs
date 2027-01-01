// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using System.Security.Cryptography;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's sources of the Atari 8-bit computers' ROMs: the 400's and 800's OS (<c>Os.asm</c>) and floating point
///  package (<c>FloatingPoint.asm</c>), the XL's and XE's OS (<c>OsXl.asm</c>), Atari BASIC (<c>AtariBasic.asm</c>) and
///  the 810's and 1050's firmware (<c>Atari810.asm</c> and <c>Atari1050.asm</c>), with each build's SHA-256, by which a
///  dump is known to be the build the source makes; and of DOS 2.0S (<c>Dos2.asm</c>), which a disk brings into RAM.
/// </summary>
internal static class AtariSdkModules
{
    /// <summary>
    ///  Rev. A's OS, the 400's and 800's first.
    /// </summary>
    internal const int OsRevisionA = 1;

    /// <summary>
    ///  Rev. B's OS, the NTSC 400's and 800's last.
    /// </summary>
    internal const int OsRevisionB = 2;

    /// <summary>
    ///  The PAL machines' OS, rev. A with PAL's timing.
    /// </summary>
    internal const int OsPal = 3;

    /// <summary>
    ///  The 600XL's OS, revision 1.
    /// </summary>
    internal const int Os600XL = 1;

    /// <summary>
    ///  The 800XL's, 65XE's and 130XE's OS, revision 2.
    /// </summary>
    internal const int Os800XL = 2;

    /// <summary>
    ///  The 800XE's and the last 65XEs' and 130XEs' OS, revision 3.
    /// </summary>
    internal const int Os800XE = 3;

    /// <summary>
    ///  The 1200XL's first OS, revision 10.
    /// </summary>
    internal const int Os1200XLFirst = 10;

    /// <summary>
    ///  The 1200XL's OS, revision 11.
    /// </summary>
    internal const int Os1200XL = 11;

    /// <summary>
    ///  Atari BASIC rev. A.
    /// </summary>
    internal const int BasicRevisionA = 1;

    /// <summary>
    ///  Atari BASIC rev. B.
    /// </summary>
    internal const int BasicRevisionB = 2;

    /// <summary>
    ///  Atari BASIC rev. C.
    /// </summary>
    internal const int BasicRevisionC = 3;

    /// <summary>
    ///  Where the OS's two chips start.
    /// </summary>
    internal const int OsOrigin = 0xE000;

    /// <summary>
    ///  Where the XL's OS starts.
    /// </summary>
    internal const int XlOsOrigin = 0xC000;

    /// <summary>
    ///  Where the floating point package's chip starts.
    /// </summary>
    internal const int FloatingPointOrigin = 0xD800;

    /// <summary>
    ///  Where the left cartridge, and Atari BASIC, start.
    /// </summary>
    internal const int BasicOrigin = 0xA000;

    /// <summary>
    ///  Where DOS 2.0S starts: its boot sectors.
    /// </summary>
    internal const int DosOrigin = 0x0700;

    /// <summary>
    ///  Where DOS 2.0S's menu, DUP.SYS, starts: past DOS.SYS and the buffers.
    /// </summary>
    internal const int DosMenuOrigin = 0x1F0C;

    /// <summary>
    ///  The bytes of DOS 2.0S's source: the boot sectors up to where DOS.SYS takes over, DOS.SYS, the buffers after it,
    ///  and DUP.SYS.
    /// </summary>
    internal const int DosSize = 0x2C06;

    /// <summary>
    ///  The bytes of the OS's two chips.
    /// </summary>
    internal const int OsSize = 0x2000;

    /// <summary>
    ///  The bytes of the floating point package's chip.
    /// </summary>
    internal const int FloatingPointSize = 0x0800;

    /// <summary>
    ///  The bytes of Atari BASIC.
    /// </summary>
    internal const int BasicSize = 0x2000;

    /// <summary>
    ///  Where the 810's firmware starts.
    /// </summary>
    internal const int DriveOrigin = 0x0800;

    /// <summary>
    ///  The bytes of the 810's firmware.
    /// </summary>
    internal const int DriveSize = 0x0800;

    /// <summary>
    ///  Where the 1050's firmware starts.
    /// </summary>
    internal const int Drive1050Origin = 0xF000;

    private static readonly Dictionary<string, int> s_os = new(StringComparer.Ordinal)
    {
        ["0838DA6141ECFE8555FE75E7A04F8C4111257E154D41DEFDC2D4D45D264090F5"] = OsRevisionA,
        ["C360F85832D56B377F51533C2B2E00179E8D61361BF2CB53BC0B546425D6F766"] = OsRevisionB,
        ["13DB31CCFE5432BFEAED7D89F09638D9E6C08888B0DADAB5527A9E3DEEA88C4D"] = OsPal
    };

    private static readonly Dictionary<string, int> s_xlOs = new(StringComparer.Ordinal)
    {
        ["01FD400F0CB80EB786A219BC637FF7E99B0B227C1CEE1C5E3C7BF2AF7A994A11"] = Os600XL,
        ["A77050B2D81DB2D11EAA3DBAFD8EC2531B478ABCC3BCC4B0D846B634E885EDB1"] = Os800XL,
        ["942B8038A8B88F4914BD624CE107835058DDAA7C85CE9D431C667E5813FF4FFB"] = Os800XE,
        ["A904CE4B3AA61A0DD32F6BC2350FC3FFB8A98F4FB3C94D37C9DFAA346C62844A"] = Os1200XLFirst,
        ["FD56422E23F3CB99B5F732A1963FB1518C90B982FAD3E68E2411D550440BEA0D"] = Os1200XL
    };

    private static readonly Dictionary<string, int> s_basic = new(StringComparer.Ordinal)
    {
        ["0ACE07D4ED099D700D63B3220A7F6BCFC5E2627975B2B0BB3157796BB12852DA"] = BasicRevisionA,
        ["43DE6502B77D3E7058FCE6F4ED261CAFBEC37926B797BB1AE24470D39C998EA9"] = BasicRevisionB,
        ["4988CB41121921F997AB17A59DD1909FECE9273699EBA0C6FBAAFAE104AA27B0"] = BasicRevisionC
    };

    private const string FloatingPointHash = "B1F7774BAD07E02E03EF53ECE3C29A5B7546FE967A42A73D0A4F65CE6248BDE7";

    /// <summary>
    ///  Gets the symbol files of the OSes, the floating point package, Atari BASIC and the drives' firmware, whose variants
    ///  are their revisions.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        "Symbols",
        [
            "AtariB", "AtariA", "AtariC", "AtariPal", "AtariXl2", "AtariXl1", "AtariXl3", "AtariXl11", "AtariXl10", "AtariH", "AtariJ",
            "AtariK", "AtariL"
        ],
        static directory =>
        [
            .. from name in (string[])["Os", "OsXl", "FloatingPoint", "AtariBasic", "Atari810", "Atari1050"]
               select Path.Join(SdkDirectory(directory), $"{name}.asm")
        ],
        new()
        {
            ["atari400"] = "AtariB",
            ["atari800"] = "AtariB",
            ["atari600xl"] = "AtariXl1",
            ["atari800xl"] = "AtariXl2",
            ["atari65xe"] = "AtariXl2",
            ["atari130xe"] = "AtariXl2",
            ["atari1200xl"] = "AtariXl11"
        })
    {
        // An XL's own OS is before the 800's, and BASIC's revision B, which has revision C's names, before A.
        Nearness = static (other, variant) => (other.StartsWith("AtariXl", StringComparison.Ordinal), other) switch
        {
            (true, _) when variant.StartsWith("AtariXl", StringComparison.Ordinal) => 1,
            (true, _) => 3,
            (_, "AtariB") => 1,
            _ => 2
        }
    };

    /// <summary>
    ///  Gets the names BASIC debugging looks up in Atari BASIC.
    /// </summary>
    internal static string[] BasicNames { get; } =
    [
        "EXECUTE_NEXT_STATEMENT", "EXECUTE_STATEMENT", "EDIT_LINE", "HANDLE_ERROR", "STATEMENT_RUN", "STATEMENT_CONT",
        "STATEMENT_STOP", "STATEMENT_END"
    ];

    /// <summary>
    ///  Gets the directory that holds the Atari's sources: a directory's <c>Atari</c> folder, or the directory itself
    ///  when it has none.
    /// </summary>
    /// <param name="directory">The SDK's ROM sources, or null for those beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SdkDirectory(string? directory) => SdkFamily.Directory(directory, "Atari");

    /// <summary>
    ///  Gets the version that a source of the user's own builds exactly a ROM as, when Retrocore doesn't know the ROM.
    /// </summary>
    /// <param name="directory">The Atari's sources.</param>
    /// <param name="source">The source's name.</param>
    /// <param name="rom">The ROM.</param>
    /// <param name="origin">Its first address.</param>
    /// <param name="versions">The source's versions.</param>
    /// <returns>The version, or null when there is no such source.</returns>
    internal static int? UsersVersion(string directory, string source, ReadOnlySpan<byte> rom, int origin, params int[] versions)
    {
        int size = rom.Length;
        return SdkFamily.UsersVersion(
            Path.Join(directory, source),
            versions,
            (path, version) => Assemble(path, origin, size, version),
            rom,
            origin);
    }

    /// <summary>
    ///  Identifies the OS a ROM's two chips are.
    /// </summary>
    /// <param name="os">The 8K at <c>$E000</c>.</param>
    /// <returns>The <c>VERSION</c> of the build that makes it, or null when no build does.</returns>
    internal static int? OsVersionOf(ReadOnlySpan<byte> os) => s_os.TryGetValue(Hash(os), out int version) ? version : null;

    /// <summary>
    ///  Identifies the OS an XL's or XE's ROM is.
    /// </summary>
    /// <param name="os">The 16K at <c>$C000</c>.</param>
    /// <returns>The <c>VERSION</c> of the build that makes it, or null when no build does.</returns>
    internal static int? XlOsVersionOf(ReadOnlySpan<byte> os) => s_xlOs.TryGetValue(Hash(os), out int version) ? version : null;

    /// <summary>
    ///  Identifies Atari BASIC's revision.
    /// </summary>
    /// <param name="rom">The cartridge's 8K.</param>
    /// <returns>The <c>VERSION</c> of the build that makes it, or null when no build does.</returns>
    internal static int? BasicVersionOf(ReadOnlySpan<byte> rom) =>
        s_basic.TryGetValue(Hash(rom), out int version) ? version : null;

    /// <summary>
    ///  Tells whether a chip is the floating point package the SDK's source builds.
    /// </summary>
    /// <param name="rom">The 2K at <c>$D800</c>.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsFloatingPoint(ReadOnlySpan<byte> rom) => Hash(rom) == FloatingPointHash;

    /// <summary>
    ///  Assembles the OS.
    /// </summary>
    /// <param name="directory">The Atari's sources.</param>
    /// <param name="version">
    ///  The build: <see cref="OsRevisionA"/>, <see cref="OsRevisionB"/> or <see cref="OsPal"/>.
    /// </param>
    /// <returns>The assembly, its one section the two chips' 8K.</returns>
    internal static AssemblyResult AssembleOs(string directory, int version) =>
        Assemble(Path.Join(directory, "Os.asm"), OsOrigin, OsSize, version);

    /// <summary>
    ///  Assembles the XL's OS, which has the floating point package in it.
    /// </summary>
    /// <param name="directory">The Atari's sources.</param>
    /// <param name="version">
    ///  The build: <see cref="Os600XL"/>, <see cref="Os800XL"/>, <see cref="Os800XE"/>, <see cref="Os1200XLFirst"/> or
    ///  <see cref="Os1200XL"/>.
    /// </param>
    /// <returns>The assembly, its one section the ROM's 16K.</returns>
    internal static AssemblyResult AssembleXlOs(string directory, int version) =>
        Assemble(Path.Join(directory, "OsXl.asm"), XlOsOrigin, Machines.Atari.AtariRoms.XlSize, version);

    /// <summary>
    ///  Assembles the floating point package.
    /// </summary>
    /// <param name="directory">The Atari's sources.</param>
    /// <returns>The assembly, its one section the chip's 2K.</returns>
    internal static AssemblyResult AssembleFloatingPoint(string directory) =>
        Assemble(Path.Join(directory, "FloatingPoint.asm"), FloatingPointOrigin, FloatingPointSize, version: null);

    /// <summary>
    ///  Assembles Atari BASIC.
    /// </summary>
    /// <param name="directory">The Atari's sources.</param>
    /// <param name="version">The revision: <see cref="BasicRevisionA"/> to <see cref="BasicRevisionC"/>.</param>
    /// <returns>The assembly, its one section the cartridge's 8K.</returns>
    internal static AssemblyResult AssembleBasic(string directory, int version) =>
        Assemble(Path.Join(directory, "AtariBasic.asm"), BasicOrigin, BasicSize, version);

    /// <summary>
    ///  Assembles the 810's firmware.
    /// </summary>
    /// <param name="directory">The Atari's sources.</param>
    /// <param name="revision">The revision, <c>'B'</c> or <c>'C'</c>.</param>
    /// <returns>The assembly, its one section the ROM's 2K.</returns>
    internal static AssemblyResult Assemble810(string directory, char revision) =>
        Assemble(Path.Join(directory, "Atari810.asm"), DriveOrigin, DriveSize, revision == 'B' ? 2 : 3);

    /// <summary>
    ///  Assembles the 1050's firmware.
    /// </summary>
    /// <param name="directory">The Atari's sources.</param>
    /// <param name="revision">The revision, <c>'H'</c>, <c>'J'</c>, <c>'K'</c> or <c>'L'</c>.</param>
    /// <returns>The assembly, its one section the ROM's 4K.</returns>
    internal static AssemblyResult Assemble1050(string directory, char revision) =>
        Assemble(Path.Join(directory, "Atari1050.asm"), Drive1050Origin, Machines.Atari.Atari1050.RomSize, revision - 'A' + 1);

    /// <summary>
    ///  Assembles DOS 2.0S as it is in memory with its menu, and with zeros in its buffers.
    /// </summary>
    /// <param name="directory">The Atari's sources.</param>
    /// <returns>The assembly, its one section <see cref="DosSize"/> bytes from <see cref="DosOrigin"/>.</returns>
    internal static AssemblyResult AssembleDos(string directory) =>
        Assemble(Path.Join(directory, "Dos2.asm"), DosOrigin, DosSize, version: null);

    /// <summary>
    ///  Gets the OS and floating point package's ROM image from their sources, as <see cref="Machines.Atari.AtariRoms"/>
    ///  takes it: the package at <c>$D800</c>, then the OS.
    /// </summary>
    /// <param name="directory">The Atari's sources.</param>
    /// <param name="version">The OS's build.</param>
    /// <returns>The 10K image.</returns>
    internal static byte[] BuildImage(string directory, int version) =>
    [
        .. AssembleFloatingPoint(directory).Sections[0].Bytes.Span,
        .. AssembleOs(directory, version).Sections[0].Bytes.Span
    ];

    private static string Hash(ReadOnlySpan<byte> bytes) => Convert.ToHexString(SHA256.HashData(bytes));

    /// <summary>
    ///  Assembles a ROM's source, the SDK's or one of the user's own.
    /// </summary>
    /// <param name="path">The source.</param>
    /// <param name="origin">The ROM's first address.</param>
    /// <param name="size">Its size.</param>
    /// <param name="version">The source's <c>VERSION</c>, or null when it has none.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult Assemble(string path, int origin, int size, int? version)
    {
        string full = Path.GetFullPath(path);
        Dictionary<string, long> symbols = [];
        if (version is { } value) { symbols["VERSION"] = value; }
        AssemblyOptions options = new(ProcessorVariant.Mos6502, origin, size)
        {
            SourceResolver = new SdkSourceResolver(SdkFiles.IsUsers(full)),
            PredefinedSymbols = symbols
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new AssemblySource(SdkFiles.ReadAllText(full), full), options, symbols: true);
        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
