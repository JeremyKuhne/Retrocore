// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M6809;
using Retrocore.Machines.Coco;

namespace Retrocore.Hosting;

/// <summary>
///  Assembles the SDK's Color Computer ROM sources: Color BASIC 1.0 to 1.3, Extended Color BASIC 1.0 and 1.1, Disk
///  Extended Color BASIC 1.0 and 1.1, the CoCo 3's ROM, the Deluxe RS-232 Program Pak's terminal ROM, the clones' ROMs,
///  and the Dragons' BASIC, DragonDOS 1.0 and the 200-E's character ROM.
/// </summary>
internal static class CocoSdkModules
{
    /// <summary>
    ///  Gets the address Color BASIC's ROM starts at.
    /// </summary>
    internal const int ColorBasicOrigin = 0xA000;

    /// <summary>
    ///  Gets the address Extended Color BASIC's ROM starts at.
    /// </summary>
    internal const int ExtendedBasicOrigin = 0x8000;

    /// <summary>
    ///  Gets the address Disk Extended Color BASIC's ROM starts at.
    /// </summary>
    internal const int DiskBasicOrigin = 0xC000;

    /// <summary>
    ///  Gets the size of each BASIC ROM: 8 KB.
    /// </summary>
    internal const int RomSize = 0x2000;

    /// <summary>
    ///  Gets the address the CoCo 3's own part of its ROM, <c>Coco3.asm</c>, starts at.
    /// </summary>
    internal const int Coco3Origin = 0xC000;

    /// <summary>
    ///  The Micro-SEP 1600's Spanish BASIC's base address.
    /// </summary>
    internal const int SpanishBasicOrigin = 0xF000;

    /// <summary>
    ///  Gets the address the RS-232 Pak's ROM starts at.
    /// </summary>
    internal const int Rs232PakOrigin = 0xC000;

    /// <summary>
    ///  Gets the address a Dragon's BASIC starts at.
    /// </summary>
    internal const int DragonBasicOrigin = 0x8000;

    /// <summary>
    ///  Gets the address a Dragon 64's second BASIC runs at, in RAM.
    /// </summary>
    internal const int DragonBasic64Origin = 0xC000;

    /// <summary>
    ///  Gets the address DragonDOS's ROM starts at.
    /// </summary>
    internal const int DragonDosOrigin = 0xC000;

    /// <summary>
    ///  Color BASIC's source, in <see cref="SdkDirectory"/>.
    /// </summary>
    internal const string ColorBasicSource = "ColorBasic.asm";

    /// <summary>
    ///  Extended Color BASIC's source.
    /// </summary>
    internal const string ExtendedBasicSource = "ExtendedBasic.asm";

    /// <summary>
    ///  Disk Extended Color BASIC's source.
    /// </summary>
    internal const string DiskBasicSource = "DiskBasic.asm";

    /// <summary>
    ///  The source of the CoCo 3's own part of its ROM.
    /// </summary>
    internal const string Coco3Source = "Coco3.asm";

    /// <summary>
    ///  The source of the Micro-SEP 1600's Spanish BASIC.
    /// </summary>
    internal const string SpanishBasicSource = "SpanishBasic.asm";

    /// <summary>
    ///  The source of the RS-232 Pak's ROM.
    /// </summary>
    internal const string Rs232PakSource = "Rs232Pak.asm";

    /// <summary>
    ///  The source of the Dragons' BASIC.
    /// </summary>
    internal const string DragonBasicSource = "Dragon/DragonBasic.asm";

    /// <summary>
    ///  DragonDOS's source.
    /// </summary>
    internal const string DragonDosSource = "Dragon/DragonDos.asm";

    // The sign-on messages, "COLOR BASIC 1." and "EXTENDED COLOR BASIC 1." and then the version's digit, in every
    // version; Disk BASIC's, "DISK EXTENDED COLOR BASIC 1.", moves in 1.1.
    private const int ColorSignOn = 0x147;
    private const int ExtendedSignOn = 0xE8;
    private const int DiskSignOn10 = 0x126;
    private const int DiskSignOn11 = 0x139;

    /// <summary>
    ///  Gets the directory the host's copy of the sources is in.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Coco");

    /// <summary>
    ///  Gets the symbol files of the ROMs, whose variants are their versions, by number for Tandy's own and by machine for
    ///  the others.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        "Symbols",
        [
            "Coco12", "Coco13", "Coco11", "Coco10", "CocoPak", "Cp400", "Mx1600", "Color64", "Cd6809", "Microsep1600", "Coco3",
            "Dragon32", "Dragon64", "Dragon64Ram", "Dragon200E", "Dragon200ERam", "DragonDos10", "SuperDosE7T"
        ],
        static directory =>
        [
            .. from name in (string[])
               [
                   ColorBasicSource, ExtendedBasicSource, DiskBasicSource, Coco3Source, SpanishBasicSource, Rs232PakSource,
                   DragonBasicSource, DragonDosSource
               ]
               select Path.Join(SdkDirectory(directory), name)
        ],
        new()
        {
            ["coco1"] = "Coco12",
            ["coco2"] = "Coco12",
            ["coco3"] = "Coco3",
            ["cp400"] = "Cp400",
            ["mx1600"] = "Mx1600",
            ["color64"] = "Color64",
            ["cd6809"] = "Cd6809",
            ["microsep1600"] = "Microsep1600",
            ["microsep3"] = "Coco3",
            ["dragon32"] = "Dragon32",
            ["dragon64"] = "Dragon64",
            ["tano64"] = "SuperDosE7T",
            ["dragon200"] = "Dragon64",
            ["dragon200e"] = "Dragon200E"
        })
    {
        // A Dragon's own are before the Color Computers', and for those Tandy's, by their place above, before a clone's or
        // the CoCo 3's.
        Nearness = static (other, variant) =>
        {
            const int Count = 20;

            // The Tano, whose DOS is SuperDOS, has the Dragon 64's names in BASIC.
            if (other == "Dragon64" && variant == "SuperDosE7T") { return 1; }

            // The CP 400's, the Color 64's and the CD-6809's Color BASIC is 1.1. The last two have Extended BASIC 1.0, which
            // has the same addresses but for one.
            if (other == "Coco11" && variant is ("Cp400" or "Color64" or "Cd6809")) { return 1; }
            int place = Array.IndexOf(Symbols?.Variants ?? [], other) + 2;
            return IsDragon(other) == IsDragon(variant) ? place : Count + place;
        }
    };

    /// <summary>
    ///  Gets the names BASIC debugging looks up in Color BASIC.
    /// </summary>
    internal static string[] BasicNames { get; } = ["GONE2", "OKPRMT", "ERROR", "RUN", "CONT", "STOP", "END", "ENDPRG"];

    /// <summary>
    ///  Gets the names it looks up in Extended Color BASIC: where the statement loop runs CLOAD and CSAVE
    ///  itself, and where it runs a statement.
    /// </summary>
    internal static string[] CassetteNames { get; } = ["XVEC20_CLOAD", "XVEC20_CSAVE", "XVEC20_RUN"];

    /// <summary>
    ///  The name it looks up in the CoCo 3's own part: where a missing <c>ON ERR</c> or <c>ON BRK</c> line raises its error.
    /// </summary>
    internal const string UnhookedErrorName = "ONTRAP_UL_RAISE";

    /// <summary>
    ///  Gets the directory of the Color Computer ROM sources: a directory's <c>Coco</c> folder, or the directory itself
    ///  when it has none.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the copy beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SdkDirectory(string? directory) => SdkFamily.Directory(directory, "Coco");

    /// <summary>
    ///  Identifies the Color BASIC version of a ROM image from its sign-on message.
    /// </summary>
    /// <param name="rom">The 8K Color BASIC image.</param>
    /// <returns>10, 11, 12 or 13, or null when the image has no Color BASIC sign-on.</returns>
    internal static int? VersionOf(ReadOnlySpan<byte> rom) => Version(rom, ColorSignOn, "COLOR BASIC 1."u8, 3);

    /// <summary>
    ///  Identifies the Extended Color BASIC version of a ROM image from its sign-on message.
    /// </summary>
    /// <param name="rom">The 8K Extended Color BASIC image.</param>
    /// <returns>10 or 11, or null when the image has no Extended Color BASIC sign-on.</returns>
    internal static int? ExtendedVersionOf(ReadOnlySpan<byte> rom) =>
        Version(rom, ExtendedSignOn, "EXTENDED COLOR BASIC 1."u8, 1);

    /// <summary>
    ///  Identifies the Disk Extended Color BASIC version of a ROM image from its sign-on message.
    /// </summary>
    /// <param name="rom">The 8K Disk Extended Color BASIC image.</param>
    /// <returns>10 or 11, or null when the image has neither version's sign-on.</returns>
    internal static int? DiskVersionOf(ReadOnlySpan<byte> rom)
    {
        if (Version(rom, DiskSignOn11, "DISK EXTENDED COLOR BASIC 1."u8, 1) is 11) { return 11; }
        return Version(rom, DiskSignOn10, "DISK EXTENDED COLOR BASIC 1."u8, 1) is 10 ? 10 : null;
    }

    /// <summary>
    ///  Assembles Color BASIC for a version.
    /// </summary>
    /// <param name="path">The <c>ColorBasic.asm</c> source.</param>
    /// <param name="version">10, 11, 12 or 13, given to the source as <c>VERSION</c>.</param>
    /// <param name="model">A clone, for its maker's ROM, or any other model for Tandy's.</param>
    /// <returns>The assembly, byte-identical to that version's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleColorBasic(string path, int version, CocoModel model = CocoModel.Coco2) =>
        Assemble(path, ColorBasicOrigin, RomSize, version, Clone(model));

    /// <summary>
    ///  Assembles Extended Color BASIC for a version.
    /// </summary>
    /// <param name="path">The <c>ExtendedBasic.asm</c> source.</param>
    /// <param name="version">10 or 11, given to the source as <c>VERSION</c>.</param>
    /// <param name="model">A clone, for its maker's ROM, or any other model for Tandy's.</param>
    /// <returns>The assembly, byte-identical to that version's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleExtendedBasic(string path, int version, CocoModel model = CocoModel.Coco2) =>
        Assemble(path, ExtendedBasicOrigin, RomSize, version, Clone(model));

    /// <summary>
    ///  Assembles Disk Extended Color BASIC for a version.
    /// </summary>
    /// <param name="path">The <c>DiskBasic.asm</c> source.</param>
    /// <param name="version">10 or 11, given to the source as <c>VERSION</c>.</param>
    /// <param name="model">
    ///  The CP 400, for its CP 450's ROM, which is 11's; the CD-6809, for its controller's, 10's with ADOS; or a Color
    ///  Computer for Tandy's.
    /// </param>
    /// <returns>The assembly, byte-identical to that version's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleDiskBasic(string path, int version, CocoModel model = CocoModel.Coco2) =>
        Assemble(path, DiskBasicOrigin, RomSize, version, Clone(model));

    /// <summary>
    ///  Identifies the CoCo 3's ROM from Extended Color BASIC 2.0's sign-on message, in its lower half.
    /// </summary>
    /// <param name="rom">The 32K CoCo 3 image.</param>
    /// <returns>Whether the image is the CoCo 3's ROM.</returns>
    internal static bool IsCoco3Rom(ReadOnlySpan<byte> rom) =>
        rom.Length == 4 * RomSize && rom.Slice(ExtendedSignOn, 24).SequenceEqual("EXTENDED COLOR BASIC 2.0"u8);

    /// <summary>
    ///  Assembles the CoCo 3's 32 KB ROM: Extended Color BASIC 1.1 and Color BASIC 1.2 with <c>COCO3</c> set, which
    ///  applies the CoCo 3's patches, and <c>Coco3.asm</c> on top.
    /// </summary>
    /// <param name="directory">
    ///  The directory that holds <c>ExtendedBasic.asm</c>, <c>ColorBasic.asm</c> and <c>Coco3.asm</c>.
    /// </param>
    /// <param name="model">The Micro-SEP Model 3, for its ROM, or any other model for Tandy's.</param>
    /// <returns>The three assemblies and the image, byte-identical to the CoCo 3's ROM.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static Coco3Assembly AssembleCoco3(string directory, CocoModel model = CocoModel.Coco3)
    {
        AssemblyResult extended = AssembleCoco3Part(Path.Join(directory, ExtendedBasicSource), ExtendedBasicOrigin, model);
        AssemblyResult color = AssembleCoco3Part(Path.Join(directory, ColorBasicSource), ColorBasicOrigin, model);
        AssemblyResult top = AssembleCoco3Part(Path.Join(directory, Coco3Source), Coco3Origin, model);
        byte[] image = [.. extended.Sections[0].Bytes.Span, .. color.Sections[0].Bytes.Span, .. top.Sections[0].Bytes.Span];
        return new(extended, color, top, image);
    }

    /// <summary>
    ///  Assembles one of the three parts of the CoCo 3's ROM.
    /// </summary>
    /// <param name="path">The part's source.</param>
    /// <param name="origin">The part's first address, which tells which it is.</param>
    /// <param name="model">The Micro-SEP Model 3, for its ROM, or any other model for Tandy's.</param>
    /// <returns>The assembly, byte-identical to that part.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleCoco3Part(string path, int origin, CocoModel model = CocoModel.Coco3)
    {
        Dictionary<string, long> symbols = Clone(model);
        if (origin == Coco3Origin) { return Assemble(path, origin, 2 * RomSize, version: null, symbols); }
        symbols["COCO3"] = 1;
        return Assemble(path, origin, RomSize, origin == ExtendedBasicOrigin ? 11 : 12, symbols);
    }

    /// <summary>
    ///  Builds a clone's ROMs.
    /// </summary>
    /// <param name="directory">The directory that holds the sources.</param>
    /// <param name="model">The clone.</param>
    /// <returns>The ROMs, byte-identical to the maker's.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static CocoRoms BuildClone(string directory, CocoModel model)
    {
        if (model == CocoModel.Microsep3) { return CocoRoms.ForCoco3(AssembleCoco3(directory, model).Image); }
        CocoBoard board = CocoBoard.For(model);
        AssemblyResult color = AssembleColorBasic(Path.Join(directory, "ColorBasic.asm"), board.ColorBasicVersion, model);
        AssemblyResult extended = AssembleExtendedBasic(Path.Join(directory, "ExtendedBasic.asm"), board.ExtendedBasicVersion, model);
        if (model != CocoModel.Microsep1600)
        {
            return CocoRoms.ForCoco12(color.Sections[0].Bytes.Span, extended.Sections[0].Bytes.Span);
        }

        // One 32 KB ROM, with $FF where it is empty.
        AssemblyResult spanish = AssembleSpanishBasic(Path.Join(directory, "SpanishBasic.asm"));
        byte[] image = new byte[4 * RomSize];
        image.AsSpan().Fill(0xFF);
        extended.Sections[0].Bytes.Span.CopyTo(image);
        color.Sections[0].Bytes.Span.CopyTo(image.AsSpan(RomSize));
        spanish.Sections[0].Bytes.Span.CopyTo(image.AsSpan(SpanishBasicOrigin - ExtendedBasicOrigin));
        return CocoRoms.ForMicrosep1600(image);
    }

    /// <summary>
    ///  Assembles the Micro-SEP 1600's Spanish BASIC, <c>SpanishBasic.asm</c>, its ROM at <c>$F000-$FEFF</c>.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <returns>The assembly, byte-identical to that part of the machine's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleSpanishBasic(string path) =>
        Assemble(path, SpanishBasicOrigin, CocoRoms.HighRomSize, version: null, []);

    /// <summary>
    ///  Assembles a Dragon's BASIC, <c>DragonBasic.asm</c>.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <param name="model">The Dragon; the Tano's ROMs are the Dragon 200's.</param>
    /// <param name="ram64K">Whether to assemble the second ROM, which the 64K mode runs at <c>$C000</c>.</param>
    /// <returns>The assembly, byte-identical to the ROM.</returns>
    /// <exception cref="ArgumentException">The Dragon 32 has no second ROM.</exception>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleDragonBasic(string path, CocoModel model, bool ram64K = false)
    {
        if (ram64K && model == CocoModel.Dragon32)
        {
            throw new ArgumentException("The Dragon 32 has one BASIC ROM.", nameof(ram64K));
        }

        Dictionary<string, long> symbols = new()
        {
            ["DRAGON"] = model switch
            {
                CocoModel.Dragon32 => 32,
                CocoModel.Dragon64 => 64,
                _ => 200
            },
            ["RAM64K"] = ram64K ? 1 : 0,
            ["SPANISH"] = model == CocoModel.Dragon200E ? 1 : 0
        };

        return Assemble(path, ram64K ? DragonBasic64Origin : DragonBasicOrigin, CocoRoms.DragonBasicSize, version: null, symbols);
    }

    /// <summary>
    ///  Builds a Dragon's ROMs.
    /// </summary>
    /// <param name="directory">The directory that holds the sources.</param>
    /// <param name="model">The Dragon.</param>
    /// <returns>The ROMs, byte-identical to the maker's.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static CocoRoms BuildDragon(string directory, CocoModel model)
    {
        string path = Path.Join(directory, "Dragon", "DragonBasic.asm");
        ReadOnlySpan<byte> basic = AssembleDragonBasic(path, model).Sections[0].Bytes.Span;
        CocoBoard board = CocoBoard.For(model);
        if (!board.IsDragon64) { return CocoRoms.ForDragon32(basic); }
        ReadOnlySpan<byte> basic64 = AssembleDragonBasic(path, model, ram64K: true).Sections[0].Bytes.Span;
        ReadOnlySpan<byte> characters = board.IsSpanishDragon
            ? AssembleDragonCharacters(Path.Join(directory, "Dragon", "CharacterGenerator.asm")).Sections[0].Bytes.Span
            : [];

        return CocoRoms.ForDragon64(basic, basic64, characters);
    }

    /// <summary>
    ///  Assembles the Dragon 200-E's character ROM, <c>CharacterGenerator.asm</c>.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <returns>The result, its bytes the 4 KB ROM.</returns>
    /// <exception cref="InvalidDataException">The source does not assemble.</exception>
    internal static AssemblyResult AssembleDragonCharacters(string path) =>
        Assemble(path, origin: 0, CocoRoms.CharacterRomSize, version: null, []);

    /// <summary>
    ///  Assembles DragonDOS 1.0 or SuperDOS E7T, <c>DragonDos.asm</c>.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <param name="superDos">
    ///  Whether to build SuperDOS, for Tandy's controller, given to the source as <c>SUPERDOS</c>.
    /// </param>
    /// <returns>The assembly, byte-identical to the disk controller's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleDragonDos(string path, bool superDos = false) =>
        Assemble(path, DragonDosOrigin, CocoDiskPak.RomSize, version: null, new() { ["SUPERDOS"] = superDos ? 1 : 0 });

    /// <summary>
    ///  Assembles the Deluxe RS-232 Program Pak's 4 KB terminal ROM, <c>Rs232Pak.asm</c>.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <returns>The assembly, byte-identical to the pak's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleRs232Pak(string path) =>
        Assemble(path, Rs232PakOrigin, CocoRs232Pak.RomSize, version: null, []);

    private static bool IsDragon(string variant) =>
        variant.StartsWith("Dragon", StringComparison.Ordinal) || variant.StartsWith("SuperDos", StringComparison.Ordinal);

    // The CLONE symbol that builds a clone's ROMs, as CloneEquates.asm numbers them, or nothing for Tandy's.
    private static Dictionary<string, long> Clone(CocoModel model) => model switch
    {
        CocoModel.Cp400 => new() { ["CLONE"] = 1 },
        CocoModel.Mx1600 => new() { ["CLONE"] = 2 },
        CocoModel.Color64 => new() { ["CLONE"] = 3 },
        CocoModel.Cd6809 => new() { ["CLONE"] = 4 },
        CocoModel.Microsep3 => new() { ["CLONE"] = 5 },
        CocoModel.Microsep1600 => new() { ["CLONE"] = 6 },
        _ => []
    };

    // The version digit after a sign-on's text, as 10 plus it.
    private static int? Version(ReadOnlySpan<byte> rom, int offset, ReadOnlySpan<byte> text, int highest)
    {
        if (rom.Length < RomSize || !rom.Slice(offset, text.Length).SequenceEqual(text))
        {
            return null;
        }

        int digit = rom[offset + text.Length] - '0';
        return digit >= 0 && digit <= highest ? 10 + digit : null;
    }

    // Assembles a ROM source at its origin, with VERSION, when given, and other symbols set.
    private static AssemblyResult Assemble(string path, int origin, int size, int? version, Dictionary<string, long> symbols)
    {
        string full = Path.GetFullPath(path);
        if (version is { } value) { symbols["VERSION"] = value; }
        AssemblyOptions options = new(M6809Isa.Name, origin, size)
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
