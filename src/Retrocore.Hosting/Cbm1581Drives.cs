// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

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
    ///  Makes the exception for a 1581 with no ROM, as the SDK has no source of its DOS.
    /// </summary>
    /// <param name="variable">
    ///  The machine's variable that names a folder of dumps, such as <c>RETROCORE_C64_ROMS</c>.
    /// </param>
    /// <returns>The exception.</returns>
    internal static MissingRomsException Missing(string variable) => new(
        $"A 1581 needs its DOS, {Cbm1581Roms.FileName()} of MAME's c1581 set: name its folder in driveRomDirectory, or put it "
            + $"with the machine's dumps, in romDirectory or {variable}.");
}
