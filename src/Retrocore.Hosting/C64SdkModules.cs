// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Hosting;

/// <summary>
///  Assembles the SDK's sources for the 64's ROMs: BASIC, with its part of the kernal chip, the kernal, and the
///  character ROM.
/// </summary>
/// <remarks>
///  <para>
///   BASIC fills <c>$A000-$BFFF</c> and goes on at <c>$E000</c>, in the kernal chip, to <c>$E4AC</c>, or with the
///   kernal chips 901227-02 and -03 to <c>$E4B6</c>; the kernal's source goes on from there to <c>$FFFF</c>. Both
///   are built with the same <c>REVISION</c>, which picks the chip.
///  </para>
/// </remarks>
internal static class C64SdkModules
{
    /// <summary>
    ///  The address BASIC starts at.
    /// </summary>
    internal const int BasicOrigin = 0xA000;

    /// <summary>
    ///  The address the kernal chip starts at, where BASIC goes on.
    /// </summary>
    internal const int KernalChipOrigin = 0xE000;

    /// <summary>
    ///  The size of each 8K ROM chip.
    /// </summary>
    internal const int ChipSize = 0x2000;

    /// <summary>
    ///  The size of the character ROM.
    /// </summary>
    internal const int CharacterRomSize = 0x1000;

    /// <summary>
    ///  Gets the 64's sources' directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Commodore", "C64");

    /// <summary>
    ///  Gets the address after BASIC's last byte in a kernal chip.
    /// </summary>
    /// <param name="revision">The kernal chip's revision, 1-3.</param>
    /// <returns>
    ///  <c>$E4AD</c> for 901227-01, or <c>$E4B7</c> for -02 and -03, which carry BASIC's patch for <c>PRINT#</c>.
    /// </returns>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 1-3.</exception>
    internal static int BasicEnd(int revision)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(revision, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(revision, 3);
        return revision == 1 ? 0xE4AD : 0xE4B7;
    }

    /// <summary>
    ///  Assembles BASIC: <c>$A000-$BFFF</c>, then <c>$E000</c> to the end <see cref="BasicEnd"/> gives.
    /// </summary>
    /// <param name="directory">The 64's sources' directory.</param>
    /// <param name="revision">The kernal chip's revision, 1-3, whose first part the build fills.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleBasic(string directory, int revision) => Assemble(
        Path.Join(directory, "Basic.asm"),
        BasicOrigin,
        0x10000 - BasicOrigin,
        new Dictionary<string, long> { ["REVISION"] = revision },
        keepSymbols: true);

    /// <summary>
    ///  Builds BASIC's ROM bytes: the BASIC chip and BASIC's part of the kernal chip.
    /// </summary>
    /// <param name="directory">The 64's sources' directory.</param>
    /// <param name="revision">The kernal chip's revision, 1-3, whose first part the build fills.</param>
    /// <returns>The BASIC chip's bytes and BASIC's part of the kernal chip, from <c>$E000</c>.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 1-3.</exception>
    internal static (byte[] Basic, byte[] KernalPart) BuildBasic(string directory, int revision)
    {
        int end = BasicEnd(revision);
        return BuildBasic(AssembleBasic(directory, revision), end);
    }

    private static (byte[] Basic, byte[] KernalPart) BuildBasic(AssemblyResult assembled, int end)
    {
        byte[] image = new byte[0x10000 - BasicOrigin];
        foreach (AssemblySection section in assembled.Sections)
        {
            section.Bytes.Span.CopyTo(image.AsSpan(section.Origin - BasicOrigin));
        }

        return (image[..ChipSize], image[(KernalChipOrigin - BasicOrigin)..(end - BasicOrigin)]);
    }

    /// <summary>
    ///  Assembles the kernal, from where BASIC's part of the chip ends (<see cref="BasicEnd"/>) to <c>$FFFF</c>.
    /// </summary>
    /// <param name="directory">The 64's sources' directory.</param>
    /// <param name="revision">The kernal chip's revision, 1-3.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 1-3.</exception>
    internal static AssemblyResult AssembleKernal(string directory, int revision)
    {
        int origin = BasicEnd(revision);
        AssemblyResult result = Assemble(
            Path.Join(directory, "Kernal.asm"),
            origin,
            0x10000 - origin,
            new Dictionary<string, long> { ["REVISION"] = revision });

        // The source sets its own origin for each revision; it must be where BASIC's part of the chip ends, and fill
        // the chip to its end.
        return result.Sections is [{ Origin: int start, Size: int size }] && start == origin && size == 0x10000 - origin
            ? result
            : throw new InvalidDataException($"The kernal's source must start at ${origin:X4} for revision {revision}.");
    }

    /// <summary>
    ///  Builds the ROMs from the sources, byte-identical to the chips: BASIC 901226-01, the kernal 901227-01, -02 or
    ///  -03, and the characters 901225-01.
    /// </summary>
    /// <param name="revision">The kernal chip's revision, 1-3.</param>
    /// <param name="directory">The 64's sources' directory, or null for the copy beside the host.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 1-3.</exception>
    internal static C64Roms BuildRoms(int revision, string? directory = null)
    {
        string roms = directory ?? RomDirectory;
        int end = BasicEnd(revision);
        AssemblyResult[] built = ParallelRomBuild.InOrder(
            () => AssembleBasic(roms, revision),
            () => AssembleKernal(roms, revision),
            () => Assemble(Path.Join(roms, "CharacterGenerator.asm"), 0, CharacterRomSize, []));

        (byte[] basic, byte[] kernalPart) = BuildBasic(built[0], end);
        byte[] kernal = new byte[ChipSize];
        kernalPart.CopyTo(kernal, 0);
        built[1].Sections[0].Bytes.Span.CopyTo(kernal.AsSpan(end - KernalChipOrigin));
        return new(basic, kernal, built[2].Sections[0].Bytes.Span);
    }

    /// <summary>
    ///  Assembles the character ROM, 901225-01.
    /// </summary>
    /// <param name="directory">The 64's sources' directory.</param>
    /// <returns>The ROM's bytes.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] AssembleCharacters(string directory) =>
        Assemble(Path.Join(directory, "CharacterGenerator.asm"), 0, CharacterRomSize, []).Sections[0].Bytes.ToArray();

    /// <summary>
    ///  Assembles a Commodore ROM source, with the shared Microsoft modules beside it in the SDK's layout.
    /// </summary>
    /// <param name="path">The root source.</param>
    /// <param name="origin">The first address of the build.</param>
    /// <param name="size">The build's size.</param>
    /// <param name="symbols">The switches.</param>
    /// <param name="keepSymbols">Whether the off machine also needs BASIC symbols.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult Assemble(string path, int origin, int size, Dictionary<string, long> symbols, bool keepSymbols = false)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new(ProcessorVariant.Mos6502, origin, size)
        {
            // The shared Microsoft modules, from the SDK's copy beside the host or from the repository's layout.
            SourceResolver = new OverlayBaseResolver(Path.Join(Path.GetDirectoryName(full) ?? full, "..", "..", "Microsoft6502Basic"), SdkFiles.IsUsers(full)),
            PredefinedSymbols = symbols
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(
            new AssemblySource(SdkFiles.ReadAllText(full), full),
            options,
            symbols: keepSymbols);

        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
