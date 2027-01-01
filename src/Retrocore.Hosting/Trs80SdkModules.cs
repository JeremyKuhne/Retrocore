// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the TRS-80 ROMs, each byte-identical to the chips: the Model I's Level II BASIC
///  (revisions 1.2 and 1.3), Level I BASIC and MCM6670P character generator; the Model III's and Model 4's BASIC
///  and character generator; the Model 4P's boot ROM and character generator; and the Model II's boot ROMs and
///  character generator.
/// </summary>
internal static class Trs80SdkModules
{
    /// <summary>
    ///  Gets the size of the Level II ROM, $0000-$2FFF.
    /// </summary>
    internal const int Level2Size = 0x3000;

    /// <summary>
    ///  Gets the size of the Level I ROM, $0000-$0FFF.
    /// </summary>
    internal const int Level1Size = 0x1000;

    /// <summary>
    ///  Gets the size of the character generator.
    /// </summary>
    internal const int CharacterGeneratorSize = 0x400;

    /// <summary>
    ///  Gets the size of the Model III's and Model 4's ROM, $0000-$37FF.
    /// </summary>
    internal const int Model3Size = 0x3800;

    /// <summary>
    ///  Gets the size of the Model 4P's boot ROM.
    /// </summary>
    internal const int Model4PBootSize = 0x1000;

    /// <summary>
    ///  Gets the size of the Model II's boot ROM.
    /// </summary>
    internal const int Model2BootSize = 0x800;

    /// <summary>
    ///  Gets the size of the Model III's, 4P's and Model II's character generators.
    /// </summary>
    internal const int LargeCharacterGeneratorSize = 0x800;

    // Where the power-up messages differ: 1.2 asks "MEMORY SIZE", 1.3 "MEM SIZE".
    private const int MemorySizeMessage = 0x0105;

    /// <summary>
    ///  Gets the versions of the Model II's boot ROM, the SDK's own first, each with whether its $11BE is filled.
    /// </summary>
    internal static IReadOnlyList<(int Version, bool Fill11Be)> Model2BootVersions { get; } =
        [(5, false), (3, false), (3, true), (2, false), (1, false)];

    /// <summary>
    ///  Gets the symbol files of the models' ROMs.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        "Symbols",
        [
            "Level1Model1", "Level1Model3", "Level2Rom12", "Level2Rom13", "Model3RomC", "Model4Rom", "Model4PRom",
            .. Model2BootVersions.Select(version => Model2BootVariant(version.Version, version.Fill11Be))
        ],
        static directory =>
        [
            .. ((string[])["Level1.asm", "Level2.asm", "Model3.asm", "Model4PBoot.asm", "Model2Boot.asm"])
                .Select(source => Path.Join(SourceDirectory(directory), source))
        ],
        new()
        {
            ["trs80-model1-level1"] = "Level1Model1",
            ["trs80-model1-level2"] = "Level2Rom13",
            ["trs80-model3"] = "Model3RomC",
            ["trs80-model3-level1"] = "Level1Model3",
            ["trs80-model4"] = "Model4Rom",
            ["trs80-model4p"] = "Model4PRom",
            ["trs80-model2"] = Model2BootVariant(version: 5),
            ["trs80-model12"] = Model2BootVariant(version: 5),
            ["trs80-model16"] = Model2BootVariant(version: 5)
        });

    /// <summary>
    ///  Gets the name that the symbol file of a version of the Model II's boot ROM has for it.
    /// </summary>
    /// <param name="version">The source's <c>VERSION</c>.</param>
    /// <param name="fill11Be">Whether $11BE is filled.</param>
    /// <returns>The name.</returns>
    internal static string Model2BootVariant(int version, bool fill11Be = false) =>
        FormattableString.Invariant($"Model2RomV{version}{(fill11Be ? "Filled" : "")}");

    /// <summary>
    ///  Gets the SDK's Model I ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Trs80");

    /// <summary>
    ///  Gets the directory that holds the sources or their symbol files: the one given if it holds them, else its
    ///  <c>Trs80</c> folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        string root = directory ?? SdkModules.RomDirectory;
        return SdkFiles.Exists(Path.Join(root, "Level2.asm")) || SdkFiles.DirectoryExists(Path.Join(root, "Symbols"))
            ? root
            : Path.Join(root, "Trs80");
    }

    /// <summary>
    ///  Identifies the Level II revision of a ROM image.
    /// </summary>
    /// <param name="rom">The 12K Level II image.</param>
    /// <returns>12 or 13, or null when the image is neither revision's power-up message.</returns>
    internal static int? RevisionOf(ReadOnlySpan<byte> rom)
    {
        if (rom.Length < Level2Size) { return null; }
        ReadOnlySpan<byte> message = rom.Slice(MemorySizeMessage, 12);
        if (message.SequenceEqual("MEMORY SIZE\0"u8)) { return 12; }
        return message[..9].SequenceEqual("MEM SIZE\0"u8) ? 13 : null;
    }

    /// <summary>
    ///  Assembles Level II BASIC for a revision.
    /// </summary>
    /// <param name="path">The <c>Level2.asm</c> source.</param>
    /// <param name="revision">12 or 13, given to the source as <c>REVISION</c>.</param>
    /// <returns>The assembly, byte-identical to that revision's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleLevel2(string path, int revision) =>
        Assemble(path, Level2Size, new Dictionary<string, long> { ["REVISION"] = revision });

    /// <summary>
    ///  Assembles Level I BASIC.
    /// </summary>
    /// <param name="path">The <c>Level1.asm</c> source.</param>
    /// <param name="model">
    ///  1 for the Model I's ROM, or 3 for the Model III's, given to the source as <c>MODEL</c>.
    /// </param>
    /// <returns>The assembly, byte-identical to that model's Level I ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleLevel1(string path, int model = 1) =>
        Assemble(path, Level1Size, new Dictionary<string, long> { ["MODEL"] = model });

    /// <summary>
    ///  Assembles the character generator.
    /// </summary>
    /// <param name="path">
    ///  The <c>CharacterGenerator.asm</c> source, or <c>CharacterGeneratorKit.asm</c> for the lowercase kit's.
    /// </param>
    /// <returns>The 1K assembly: for the stock source, byte-identical to the MCM6670P.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleCharacterGenerator(string path) =>
        Assemble(path, CharacterGeneratorSize, symbols: null);

    /// <summary>
    ///  Assembles the Model III's or Model 4's ROM.
    /// </summary>
    /// <param name="path">The <c>Model3.asm</c> source.</param>
    /// <param name="model">3 or 4, given to the source as <c>MODEL</c>.</param>
    /// <param name="romC">For the Model III, the revision of ROM C: 'B' or 'C', given as <c>ROMC</c>.</param>
    /// <returns>The 14K assembly, byte-identical to that ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleModel3(string path, int model, char romC = 'C') =>
        Assemble(path, Model3Size, new Dictionary<string, long> { ["MODEL"] = model, ["ROMC"] = romC });

    /// <summary>
    ///  Assembles the Model 4P's boot ROM.
    /// </summary>
    /// <param name="path">The <c>Model4PBoot.asm</c> source.</param>
    /// <returns>The 4K assembly, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleModel4PBoot(string path) => Assemble(path, Model4PBootSize, symbols: null);

    /// <summary>
    ///  Assembles a Model II boot ROM.
    /// </summary>
    /// <param name="path">The <c>Model2Boot.asm</c> source.</param>
    /// <param name="version">1, 2, 3 or 5, given to the source as <c>VERSION</c>.</param>
    /// <param name="fill11Be">
    ///  Whether to build MAME's <c>cpu_11be</c>, version 3 with stray bytes in its unused space.
    /// </param>
    /// <returns>The 2K assembly, byte-identical to that ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleModel2Boot(string path, int version, bool fill11Be = false) =>
        Assemble(
            path,
            Model2BootSize,
            new Dictionary<string, long> { ["VERSION"] = version, ["FILL_11BE"] = fill11Be ? 1 : 0 });

    /// <summary>
    ///  Assembles the Model III's and Model 4's character generator, or the 4P's.
    /// </summary>
    /// <param name="path">The <c>Model3CharacterGenerator.asm</c> source.</param>
    /// <param name="model4P">Whether to build the 4P's, given to the source as <c>MODEL4P</c>.</param>
    /// <returns>The 2K assembly, byte-identical to the chip.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleModel3CharacterGenerator(string path, bool model4P) =>
        Assemble(path, LargeCharacterGeneratorSize, new Dictionary<string, long> { ["MODEL4P"] = model4P ? 1 : 0 });

    /// <summary>
    ///  Assembles the Model II's character generator.
    /// </summary>
    /// <param name="path">The <c>Model2CharacterGenerator.asm</c> source.</param>
    /// <returns>The 2K assembly, byte-identical to the chip.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleModel2CharacterGenerator(string path) =>
        Assemble(path, LargeCharacterGeneratorSize, symbols: null);

    private static AssemblyResult Assemble(string path, int size, Dictionary<string, long>? symbols)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new("Z80", 0, size)
        {
            SourceResolver = new SdkSourceResolver(SdkFiles.IsUsers(full)),
            PredefinedSymbols = symbols ?? []
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new AssemblySource(SdkFiles.ReadAllText(full), full), options, symbols: true);
        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
