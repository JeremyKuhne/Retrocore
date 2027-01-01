// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting;

/// <summary>
///  Finds the source to show for a whole ROM, or a bank of one: the user's, the SDK's, or a listing made from its symbol
///  file.
/// </summary>
internal static class SdkRomPart
{
    /// <summary>
    ///  Gets the assembly whose lines and names are for a ROM, from a source that builds one.
    /// </summary>
    /// <inheritdoc cref="Find{T}"/>
    internal static AssemblyResult? Find(
        DebugInfo debug,
        RomSymbolSet set,
        string folder,
        string source,
        Func<string, AssemblyResult> assemble,
        Enum area,
        ReadOnlySpan<byte> rom,
        int origin = 0,
        string processor = "Z80") => Find(debug, set, folder, source, [0], (path, _) => assemble(path), area, rom, origin, processor);

    /// <summary>
    ///  Gets the assembly whose lines and names are for a ROM, and the one that a debugger finds the ROM's routines by, which
    ///  is from the SDK's folder and not from the user's source in its place: that can have other names, or another ROM's
    ///  addresses.
    /// </summary>
    /// <returns>
    ///  What <see cref="Find{T}"/> gives, and the SDK's source's assembly or the symbol file's listing, which is null when
    ///  neither is for this ROM.
    /// </returns>
    /// <inheritdoc cref="Find{T}"/>
    internal static (AssemblyResult? Lines, AssemblyResult? Names) FindWithNames<T>(
        DebugInfo debug,
        RomSymbolSet set,
        string folder,
        string source,
        IReadOnlyList<T> versions,
        Func<string, T, AssemblyResult> assemble,
        Enum area,
        ReadOnlySpan<byte> rom,
        int origin = 0,
        string processor = "Z80")
    {
        AssemblyResult? lines = Find(debug, set, folder, source, versions, assemble, area, rom, origin, processor);
        if (!SdkFiles.IsUsers(SdkFiles.Chosen(Path.Join(folder, source)))) { return (lines, lines); }
        RomSymbolSet own = set with { Sources = static _ => [] };
        return (lines, Find(new(), own, folder, source, versions, assemble, area, rom, origin, processor));
    }

    /// <summary>
    ///  Gets the assembly whose lines and names are for a ROM, from a source that builds several versions of it.
    /// </summary>
    /// <typeparam name="T">What tells the versions apart.</typeparam>
    /// <param name="debug">The session's modules, whose notices say how a source of the user's is used.</param>
    /// <param name="set">The symbol files of the machine's family.</param>
    /// <param name="folder">The folder of the family's ROM sources.</param>
    /// <param name="source">The source, from that folder; its name without the extension is the part's.</param>
    /// <param name="versions">
    ///  The versions that the ROM can be, the likeliest first. Each is built until one is the ROM. A user's source that builds
    ///  none of them exactly is built as the one with the most of its bytes.
    /// </param>
    /// <param name="assemble">Assembles a version of a source.</param>
    /// <param name="area">The memory area the ROM is in.</param>
    /// <param name="rom">The installed ROM.</param>
    /// <param name="origin">The address of its first byte.</param>
    /// <param name="processor">The CPU whose instructions the ROM has.</param>
    /// <returns>
    ///  The user's source's assembly, whichever ROM it builds; else the SDK's, if it builds this one; else the symbol
    ///  file's listing, if one is for this ROM; else null.
    /// </returns>
    internal static AssemblyResult? Find<T>(
        DebugInfo debug,
        RomSymbolSet set,
        string folder,
        string source,
        IReadOnlyList<T> versions,
        Func<string, T, AssemblyResult> assemble,
        Enum area,
        ReadOnlySpan<byte> rom,
        int origin = 0,
        string processor = "Z80")
    {
        byte[] installed = rom.ToArray();
        bool isUsers = false, isInstalled = false;
        RomParts parts = new(debug, set, folder, area, processor, (installed, origin), second: default);
        AssemblyResult? built = parts.Build(Path.Join(folder, source), Assemble)();
        if (built is not null && (isUsers || isInstalled)) { return built; }
        return RomListing.Find(set, folder, Path.GetFileNameWithoutExtension(source), rom, origin, processor);

        AssemblyResult Assemble(string path)
        {
            isUsers = false;
            AssemblyResult? nearest = null;
            int most = -1;
            foreach (T version in versions)
            {
                AssemblyResult result = assemble(path, version);
                int same = Same(result.Sections[0].Bytes.Span, installed);
                if (same > most) { (nearest, most) = (result, same); }
                isInstalled = result.Sections[0].Bytes.Span.SequenceEqual(installed);
                if (isInstalled) { break; }
            }

            isUsers = SdkFiles.IsUsers(path);
            return nearest ?? throw new InvalidDataException($"{path} has no versions.");
        }

        static int Same(ReadOnlySpan<byte> bytes, ReadOnlySpan<byte> others)
        {
            int count = 0;
            for (int index = 0; index < Math.Min(bytes.Length, others.Length); index++)
            {
                if (bytes[index] == others[index]) { count++; }
            }

            return count;
        }
    }
}
