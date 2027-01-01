// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Machines.Imsai;

namespace Retrocore.Hosting;

/// <summary>
///  The IMSAI's firmware as SDK sources: the FIF floppy controller's and the VIO-C video board's. And its
///  programs: SCS-1 and its BASICs.
/// </summary>
internal static class ImsaiSdkModules
{
    /// <summary>
    ///  The FIF firmware's source.
    /// </summary>
    internal const string FirmwareSource = "Fifware.asm";

    /// <summary>
    ///  The VIO-C's VIOROM firmware's source.
    /// </summary>
    internal const string VioFirmwareSource = "Viorom.asm";

    /// <summary>
    ///  The VIO-C's character generator's source.
    /// </summary>
    internal const string VioCharactersSource = "VioCharacters.asm";

    /// <summary>
    ///  Gets the symbol files of the floppy controller's firmware and the VIO's.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        "Symbols",
        ["ImsaiVio", "ImsaiFif"],
        static directory =>
        [
            Path.Join(SourceDirectory(directory), VioFirmwareSource),
            Path.Join(SourceDirectory(directory), FirmwareSource)
        ],
        new() { ["imsai"] = "ImsaiVio" });

    /// <summary>
    ///  Gets the folder of the sources in the SDK.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Imsai");

    /// <summary>
    ///  Gets the folder of the IMSAI's sources: a folder's <c>Imsai</c> folder, as the SDK lays them out, when the
    ///  FIF firmware's source is there, or else the folder itself.
    /// </summary>
    /// <param name="directory">The folder, or null for the SDK's.</param>
    /// <returns>The folder.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        string imsai = Path.Join(directory, "Imsai");
        return SdkFiles.Exists(Path.Join(imsai, FirmwareSource)) || SdkFiles.DirectoryExists(Path.Join(imsai, Symbols.Folder))
            ? imsai
            : directory;
    }

    /// <summary>
    ///  Assembles the FIF's firmware.
    /// </summary>
    /// <param name="path">The source, or null for the SDK's.</param>
    /// <returns>The assembly, 2 KB at $0000 of the IFM's memory.</returns>
    /// <exception cref="InvalidDataException">The source has an error.</exception>
    internal static AssemblyResult AssembleFirmware(string? path = null) =>
        Assemble(path ?? Path.Join(RomDirectory, FirmwareSource), origin: 0, ImsaiFloppyController.FirmwareSize);

    /// <summary>
    ///  Assembles the VIO-C's firmware.
    /// </summary>
    /// <param name="folder">The folder of the source, or null for the SDK's.</param>
    /// <returns>The assembly, 2 KB at $F800.</returns>
    /// <exception cref="InvalidDataException">The source has an error.</exception>
    internal static AssemblyResult AssembleVioFirmware(string? folder = null) =>
        Assemble(
            Path.Join(folder ?? RomDirectory, VioFirmwareSource),
            ImsaiVio.BaseAddress + ImsaiVio.ScreenSize,
            ImsaiVio.FirmwareSize);

    /// <summary>
    ///  Assembles the VIO-C's character generator.
    /// </summary>
    /// <param name="folder">The folder of the source, or null for the SDK's.</param>
    /// <returns>The assembly, its three 1 KB chips one after the other.</returns>
    /// <exception cref="InvalidDataException">The source has an error.</exception>
    internal static AssemblyResult AssembleVioCharacters(string? folder = null) =>
        Assemble(Path.Join(folder ?? RomDirectory, VioCharactersSource), origin: 0, ImsaiVio.CharacterGeneratorSize);

    /// <summary>
    ///  Assembles one of the programs that load at address 0.
    /// </summary>
    /// <param name="program">The program.</param>
    /// <param name="folder">The folder of the source, or null for the SDK's.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has an error.</exception>
    internal static AssemblyResult AssembleProgram(ImsaiProgram program, string? folder = null)
    {
        (string source, int size) = program switch
        {
            ImsaiProgram.SelfContained => ("Scs1.asm", 0xDAC),
            ImsaiProgram.Basic4K => ("Basic4K.asm", 0xFFF),
            ImsaiProgram.Basic8K => ("Basic8K.asm", 0x1FE3),
            ImsaiProgram.Basic9K => ("Basic8K.asm", 0x221A),
            _ => throw new ArgumentOutOfRangeException(nameof(program), program, "Unknown program.")
        };

        Dictionary<string, long>? predefined = program == ImsaiProgram.Basic9K ? new() { ["LARGE"] = 1 } : null;
        return Assemble(Path.Join(folder ?? RomDirectory, source), origin: 0, size, predefined);
    }

    /// <summary>
    ///  Assembles CP/M 1.31's BOOT, of a disk's first two sectors.
    /// </summary>
    /// <param name="folder">The folder of the source, or null for the SDK's.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has an error.</exception>
    internal static AssemblyResult AssembleCpmBoot(string? folder = null) =>
        Assemble(Path.Join(folder ?? RomDirectory, "CpmBoot.asm"), origin: 0, size: 0xF5);

    /// <summary>
    ///  Assembles CP/M 1.31's BIOS, for 16 KB of memory.
    /// </summary>
    /// <param name="folder">The folder of the source, or null for the SDK's.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has an error.</exception>
    internal static AssemblyResult AssembleCpmBios(string? folder = null) =>
        Assemble(Path.Join(folder ?? RomDirectory, "CpmBios.asm"), origin: 0x3D00, size: 0x300);

    private static AssemblyResult Assemble(
        string path,
        int origin,
        int size,
        IReadOnlyDictionary<string, long>? predefined = null)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new(I8080Isa.Name, origin, size)
        {
            SourceResolver = new SdkSourceResolver(SdkFiles.IsUsers(full)),
            PredefinedSymbols = predefined ?? new Dictionary<string, long>()
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new AssemblySource(SdkFiles.ReadAllText(full), full), options, symbols: true);
        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
