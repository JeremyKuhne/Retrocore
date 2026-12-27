// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Msx;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native source for the MSX BIOS and MSX BASIC 1.0, byte-identical to the ROMs of the Spectravideo SVI-728 and
///  the Yamaha CX5M and CX5MU.
/// </summary>
internal static class MsxSdkModules
{
    /// <summary>
    ///  Gets the source file name, which includes the others.
    /// </summary>
    internal const string Source = "Msx.asm";

    /// <summary>
    ///  Gets the file name of MSX-DOS2's source for the FS-A1ST, which includes the others.
    /// </summary>
    internal const string Dos2Source = "MsxDos2.asm";

    // The banks of the FS-A1ST's disk ROM show at $4000, and three of the four are MSX-DOS2's, the last its kernel's.
    private const int BankStart = 0x4000;
    private const int BankSize = 0x4000;
    private const int Dos2Banks = 3;
    private const int KernelBank = 2;

    // Each bank starts with 256 bytes that are nearly the same in all. The bank's own code follows, in the third the kernel's.
    private const int BankHeader = 0x100;

    // How much of the start of the kernel tells that it is in page 0.
    private const int KernelMark = 0x40;

    // The BIOS's byte whose bit 7 is set for 50 Hz.
    private const int VersionByte = 0x2B;

    /// <summary>
    ///  Gets the SDK's MSX ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Msx");

    /// <summary>
    ///  Gets the directory that holds the MSX's source: the one given if it holds it, else its <c>Msx</c> folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        return File.Exists(Path.Join(directory, Source)) ? directory : Path.Join(directory, "Msx");
    }

    /// <summary>
    ///  Assembles the BIOS and BASIC.
    /// </summary>
    /// <param name="path">The <c>Msx.asm</c> source.</param>
    /// <param name="model">The computer: <see cref="HasBios"/> tells which there is a source for.</param>
    /// <param name="pal">Whether a CX5M is the PAL one, not the CX5MU; another model has one ROM for both.</param>
    /// <returns>The 32K assembly at <c>$0000</c>, byte-identical to the computer's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult Assemble(string path, MsxModel model = MsxModel.Svi728, bool pal = false)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new("Z80", origin: 0, MsxRoms.BiosSize)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = new Dictionary<string, long> { ["MODEL"] = ModelNumber(model, pal) }
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new(File.ReadAllText(full), full), options);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Gets whether the SDK has a source for a computer's BIOS and BASIC.
    /// </summary>
    /// <param name="model">The computer.</param>
    /// <returns>Whether it has.</returns>
    internal static bool HasBios(MsxModel model) => model is MsxModel.Svi728 or MsxModel.Cx5m;

    /// <summary>
    ///  Builds the ROM of an MSX from the SDK's source.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="model">The computer, as for <see cref="Assemble"/>.</param>
    /// <param name="pal">Whether a CX5M is the PAL one.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static MsxRoms Build(string? directory, MsxModel model = MsxModel.Svi728, bool pal = false) =>
        new(Assemble(Path.Join(SourceDirectory(directory), Source), model, pal).Sections[0].Bytes.Span);

    /// <summary>
    ///  Assembles MSX-DOS2 for the FS-A1ST's disk interface.
    /// </summary>
    /// <param name="path">The <c>MsxDos2.asm</c> source.</param>
    /// <returns>The three banks in order, byte-identical to the first 48K of the disk ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleDos2(string path)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new("Z80", origin: BankStart, Dos2Banks * BankSize)
        {
            SourceResolver = new FileAssemblySourceResolver()
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new(File.ReadAllText(full), full), options);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Adds MSX-DOS2's source to a session's debug information when the disk interface's ROM has it.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="rom">The disk interface's ROM.</param>
    internal static void AddDos2(DebugInfo debug, string? directory, ReadOnlySpan<byte> rom)
    {
        const int Length = Dos2Banks * BankSize;
        string source = Path.Join(SourceDirectory(directory), Dos2Source);
        if (rom.Length <= Length || !File.Exists(source)) { return; }
        AssemblyResult result = AssembleDos2(source);
        ReadOnlySpan<byte> built = result.Sections[0].Bytes.Span;
        if (!rom[..Length].SequenceEqual(built)) { return; }
        byte[] kernel = built.Slice((KernelBank * BankSize) + BankHeader, KernelMark).ToArray();
        string?[] scopes = [null, "SecondBank", "KernelBank"];
        for (int bank = 0; bank < Dos2Banks; bank++)
        {
            int number = bank;
            string? scope = scopes[bank];
            string[] others = [.. scopes.OfType<string>().Where(other => other != scope)];
            debug.Add(new SourceMapModule(
                result,
                area: null,
                condition: Shows,
                bank: new(bank * BankSize, BankSize, scope, others)));

            // The last byte of a bank's first page is its number, and the kernel runs from a segment of RAM in page 0. The
            // code that MSX-DOS2 copies to the top of RAM is the bank's wherever its bytes are.
            bool Shows(IDebugMemory memory, uint address)
            {
                if (address >= BankStart)
                {
                    return address >= BankStart + BankSize || memory.Peek(BankStart + BankHeader - 1) == number;
                }

                if (number != KernelBank) { return false; }
                for (int index = 0; index < kernel.Length; index++)
                {
                    if (memory.Peek((uint)index) != kernel[index]) { return false; }
                }

                return true;
            }
        }
    }

    /// <summary>
    ///  Adds the source to a session's debug information when the machine runs the ROM it assembles to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="model">The computer.</param>
    /// <param name="bios">The ROM the machine runs.</param>
    internal static void Add(DebugInfo debug, string? directory, MsxModel model, ReadOnlySpan<byte> bios)
    {
        if (!HasBios(model)) { return; }
        string source = Path.Join(SourceDirectory(directory), Source);
        if (!File.Exists(source)) { return; }
        AssemblyResult result = Assemble(source, model, pal: (bios[VersionByte] & 0x80) != 0);
        if (result.Sections[0].Bytes.Span.SequenceEqual(bios))
        {
            debug.Add(new SourceMapModule(result, MsxMemoryArea.Rom));
        }
    }

    // The source's MODEL for a computer.
    private static long ModelNumber(MsxModel model, bool pal) => model switch
    {
        MsxModel.Svi728 => 0,
        MsxModel.Cx5m => pal ? 2 : 1,
        _ => throw new ArgumentOutOfRangeException(nameof(model), model, "The SDK has no source for that model's BIOS.")
    };
}
