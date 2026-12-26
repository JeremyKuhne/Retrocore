// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Commodore.Serial;

namespace Retrocore.Hosting;

/// <summary>
///  What the 64's and the 128's debug targets share of the 1581: its name, its ROM and which images it takes.
/// </summary>
internal static class Cbm1581Drives
{
    /// <summary>
    ///  The model's name, in <c>diskModel</c> and in the drives a session keeps.
    /// </summary>
    internal const string Model = "1581";

    // The ROM's place in the drive's memory.
    private const int Origin = 0x8000;
    private const int Size = 0x8000;

    /// <summary>
    ///  Gets the drive that a launch's image goes in: a 1581 for a <c>.d81</c>, which no other drive takes, and otherwise
    ///  the launch's.
    /// </summary>
    /// <param name="path">The image's path, or null for none.</param>
    /// <param name="model">The launch's <c>diskModel</c>.</param>
    /// <returns>The drive's model.</returns>
    internal static string ModelFor(string? path, string model) =>
        string.Equals(Path.GetExtension(path), ".d81", StringComparison.OrdinalIgnoreCase) ? Model : model;

    /// <summary>
    ///  Loads the ROM, MAME's <c>c1581</c> chip 318045-02, from a folder, its <c>c1581</c> folder or one beside it.
    /// </summary>
    /// <param name="directory">The folder, or null.</param>
    /// <returns>The ROM, or null when none of them has it.</returns>
    internal static Cbm1581Roms? Load(string? directory)
    {
        if (string.IsNullOrWhiteSpace(directory)) { return null; }
        string[] folders = [directory, Path.Join(directory, "c1581"), Path.Join(directory, "..", "c1581")];
        return folders.FirstOrDefault(folder => File.Exists(Path.Join(folder, Cbm1581Roms.FileName()))) is { } found
            ? Cbm1581Roms.LoadFromDirectory(found)
            : null;
    }

    /// <summary>
    ///  Builds the ROM, 318045, from the SDK's source, <c>Dos1581.asm</c>, byte-identical to the chip.
    /// </summary>
    /// <param name="revision">318045's revision: 1 or 2, 2 being the later.</param>
    /// <param name="directory">The drives' sources' directory, or null for the copy beside the host.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 1 or 2.</exception>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static Cbm1581Roms BuildRoms(int revision = 2, string? directory = null)
    {
        if (revision is not (1 or 2))
        {
            throw new ArgumentOutOfRangeException(nameof(revision), revision, "The 1581's DOS revision is 1 or 2.");
        }

        AssemblyResult result = C64SdkModules.Assemble(
            Path.Join(directory ?? Cbm1541SdkModules.RomDirectory, "Dos1581.asm"),
            Origin,
            Size,
            new() { ["REVISION"] = revision });

        return result.Sections is [AssemblySection section] && section.Origin == Origin && section.Size == Size
            ? new(section.Bytes.ToArray())
            : throw new InvalidDataException("The 1581 DOS's source must fill $8000-$FFFF.");
    }
}
