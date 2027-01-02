// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M6800;
using Retrocore.Machines.Osi;

namespace Retrocore.Hosting;

/// <summary>
///  The Model 400's PROMs as SDK sources: OSI's 65A serial monitor and H/D/M boot PROM for the 6502, and the 68A serial
///  monitor for the 6800, built as the 68A 8K at <c>$FE00</c> or the 68A2 at <c>$FF00</c>.
/// </summary>
/// <remarks>
///  <para>
///   A launch that doesn't take its PROMs from the ROM library has each from its image in <c>romDirectory</c> (or
///   <c>RETROCORE_OSI_ROMS</c>) where it is there, and builds it from its source otherwise. The 68A 8K has no image.
///  </para>
/// </remarks>
internal static class Osi400SdkModules
{
    /// <summary>
    ///  The 65A serial monitor's source.
    /// </summary>
    internal const string Monitor65ASource = "Monitor65A.asm";

    /// <summary>
    ///  The 68A serial monitor's source, which <c>MONITOR_PAGE</c> places.
    /// </summary>
    internal const string Monitor68ASource = "Monitor68A2.asm";

    /// <summary>
    ///  The H/D/M boot PROM's source.
    /// </summary>
    internal const string BootSource = "Boot.asm";

    /// <summary>
    ///  The 65A's image.
    /// </summary>
    internal const string Monitor65AImage = "65A_FE00.bin";

    /// <summary>
    ///  The 68A2's image.
    /// </summary>
    internal const string Monitor68A2Image = "68A2.bin";

    /// <summary>
    ///  The H/D/M boot PROM's image.
    /// </summary>
    internal const string BootImage = "65A_boot_FF00.bin";

    /// <summary>
    ///  Where the first PROM starts.
    /// </summary>
    internal const int PromOrigin = 0xFE00;

    /// <summary>
    ///  Where the second PROM starts.
    /// </summary>
    internal const int SecondPromOrigin = 0xFF00;

    /// <summary>
    ///  Gets the symbol files of the PROMs: the 6502's, the 68A 8K's and the 68A2's.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        "Symbols",
        ["Osi65A", "Osi68A", "Osi68A2"],
        static directory =>
        [
            .. from source in (string[])[Monitor65ASource, Monitor68ASource, BootSource]
               select Path.Join(SdkDirectory(directory), source)
        ],
        new() { ["osi400-6502"] = "Osi65A", ["osi400-6800"] = "Osi68A" });

    /// <summary>
    ///  Gets the folder of the sources in the SDK.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Osi");

    /// <summary>
    ///  Gets the folder of the Model 400's sources: a folder's <c>Osi</c> folder, or the folder itself when
    ///  it has none.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the copy beside the host.</param>
    /// <returns>The folder.</returns>
    internal static string SdkDirectory(string? directory) => SdkFamily.Directory(directory, "Osi");

    /// <summary>
    ///  Assembles the 65A serial monitor.
    /// </summary>
    /// <param name="path">The source.</param>
    /// <returns>The 256-byte assembly at <c>$FE00</c>.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult Assemble65A(string path) => Assemble(path, "Mos6502", PromOrigin, page: null);

    /// <summary>
    ///  Assembles the H/D/M boot PROM.
    /// </summary>
    /// <param name="path">The source.</param>
    /// <returns>The 256-byte assembly at <c>$FF00</c>.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleBoot(string path) => Assemble(path, "Mos6502", SecondPromOrigin, page: null);

    /// <summary>
    ///  Assembles the 68A serial monitor at a page.
    /// </summary>
    /// <param name="path">The source.</param>
    /// <param name="page"><c>$FE</c> for the 68A 8K, <c>$FF</c> for the 68A2.</param>
    /// <returns>The 256-byte assembly at that page.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult Assemble68A(string path, int page) => Assemble(path, M6800Isa.Name, page << 8, page);

    /// <summary>
    ///  Reads a PROM's image from a folder of images, where it is there.
    /// </summary>
    /// <param name="directory">The folder, or null for none.</param>
    /// <param name="name">The image's name.</param>
    /// <returns>The image, or null when the folder doesn't have it.</returns>
    /// <exception cref="ArgumentException">The image is not 256 bytes.</exception>
    internal static byte[]? Image(string? directory, string name)
    {
        if (directory is null || !File.Exists(Path.Join(directory, name))) { return null; }
        byte[] image = File.ReadAllBytes(Path.Join(directory, name));
        return image.Length == Osi400Roms.PromSize
            ? image
            : throw new ArgumentException($"{name} must be {Osi400Roms.PromSize} bytes.");
    }

    /// <summary>
    ///  Gets an assembly's bytes.
    /// </summary>
    /// <param name="result">The assembly.</param>
    /// <returns>Its first section's bytes.</returns>
    internal static byte[] Bytes(AssemblyResult result) => result.Sections[0].Bytes.ToArray();

    private static AssemblyResult Assemble(string path, string cpu, int origin, int? page)
    {
        string full = Path.GetFullPath(path);
        Dictionary<string, long> symbols = [];
        if (page is { } value) { symbols["MONITOR_PAGE"] = value; }
        AssemblyOptions options = new(cpu, origin, Osi400Roms.PromSize)
        {
            SourceResolver = new SdkSourceResolver(SdkFiles.IsUsers(full)),
            PredefinedSymbols = symbols
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new AssemblySource(SdkFiles.ReadAllText(full), full), options, symbols: true);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
