// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting;

/// <summary>
///  Finds what a machine family has for its ROMs: the folder of their sources, and the names of one that is
///  installed.
/// </summary>
internal static class SdkFamily
{
    /// <summary>
    ///  Gets a family's folder of ROM sources, whether it has the sources or their symbol files alone.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, the family's folder, or null for the host's copy.</param>
    /// <param name="family">The name of the family's folder.</param>
    /// <returns>The directory's folder of that name, or the directory itself when it has none.</returns>
    internal static string Directory(string? directory, string family)
    {
        string root = directory ?? SdkModules.RomDirectory;
        string folder = Path.Join(root, family);
        return SdkFiles.DirectoryExists(folder) ? folder : root;
    }

    /// <summary>
    ///  Gets the version of a source of the user's own that builds exactly a ROM, which can be one that Retrocore doesn't
    ///  know.
    /// </summary>
    /// <param name="source">The SDK's source, in place of which the user can have one.</param>
    /// <param name="versions">The versions it can build.</param>
    /// <param name="assemble">Assembles a version of a source.</param>
    /// <param name="rom">The ROM.</param>
    /// <param name="origin">The address of its first byte.</param>
    /// <returns>The version, or null when there is no such source.</returns>
    internal static int? UsersVersion(
        string source,
        int[] versions,
        Func<string, int, AssemblyResult> assemble,
        ReadOnlySpan<byte> rom,
        int origin)
    {
        string chosen = SdkFiles.Chosen(source);
        if (rom.IsEmpty || !SdkFiles.IsUsers(chosen)) { return null; }
        foreach (int version in versions)
        {
            try
            {
                AssemblyResult result = assemble(chosen, version);
                if (InputFirmware.Bytes(result, origin, rom.Length).SequenceEqual(rom)) { return version; }
            }
            catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
            {
                // It can still build another.
            }
        }

        return null;
    }

    /// <summary>
    ///  Gets the assembly that builds exactly an installed ROM, whose names tell where that ROM's routines are. A source
    ///  of the user's own can build another.
    /// </summary>
    /// <param name="shown">The assembly the ROM's lines are from, by <see cref="SdkRomPart"/>, or null.</param>
    /// <param name="set">The symbol files of the machine's family.</param>
    /// <param name="source">The SDK's source, whose name without the extension is the part's.</param>
    /// <param name="assemble">Assembles a source.</param>
    /// <param name="rom">The installed ROM.</param>
    /// <param name="origin">The address of its first byte.</param>
    /// <param name="processor">The CPU whose instructions the ROM has.</param>
    /// <returns>
    ///  The assembly: the one shown, the SDK's or the symbol file's listing; or null when none is this ROM's.
    /// </returns>
    internal static AssemblyResult? Installed(
        AssemblyResult? shown,
        RomSymbolSet set,
        string source,
        Func<string, AssemblyResult> assemble,
        ReadOnlySpan<byte> rom,
        int origin,
        string processor)
    {
        if (Builds(shown, rom)) { return shown; }
        AssemblyResult? sdk = SdkFiles.Exists(source) ? assemble(source) : null;
        return Builds(sdk, rom)
            ? sdk
            : RomListing.Find(set, Path.GetDirectoryName(source) ?? "", Path.GetFileNameWithoutExtension(source), rom, origin, processor);

        bool Builds(AssemblyResult? result, ReadOnlySpan<byte> rom) =>
            result is not null && InputFirmware.Bytes(result, origin, rom.Length).SequenceEqual(rom);
    }
}
