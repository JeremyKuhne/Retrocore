// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting;

/// <summary>
///  A part of an installed ROM whose source builds the whole of it: its names come from the user's source, the SDK's when
///  that builds the same bytes, or a symbol file.
/// </summary>
/// <param name="Set">The symbol files of the machine's family.</param>
/// <param name="Directory">The folder of the family's ROM sources.</param>
/// <param name="Source">The part's source, from that folder.</param>
/// <param name="Name">The part's name, the first of its symbol files' names.</param>
/// <param name="Rom">The part's bytes, as its source has them.</param>
/// <param name="Origin">The address of the first byte.</param>
/// <param name="Processor">The CPU whose instructions the part has.</param>
internal sealed record RomPart(
    RomSymbolSet Set,
    string Directory,
    string Source,
    string Name,
    ReadOnlyMemory<byte> Rom,
    int Origin,
    string Processor)
{
    /// <summary>
    ///  Gets whether a build is the installed ROM, or null for one that must have the same bytes.
    /// </summary>
    internal Func<AssemblyResult, bool>? IsBuildOf { get; init; }

    /// <summary>
    ///  Gets the banks that the source builds one after another and that have symbol files of their own, or null for a part
    ///  that has one. A bank's name is what its symbol files' names start with.
    /// </summary>
    internal (string Name, int First, int Size, int Origin)[]? Banks { get; init; }

    /// <summary>
    ///  Gets the names that the debugger looks up in the ROM's assembly, where it has them.
    /// </summary>
    internal string[] Needed { get; init; } = [];

    /// <summary>
    ///  Gets what adds a source's assembly to the session's modules, or null for one module of the memory area.
    /// </summary>
    internal Action<AssemblyResult>? AddSource { get; init; }

    /// <summary>
    ///  Adds the part to a session's modules.
    /// </summary>
    /// <param name="debug">The session's modules.</param>
    /// <param name="area">The memory area the ROM is in.</param>
    /// <param name="versions">Each assembles one version of the ROM from a source, the likeliest first.</param>
    /// <returns>
    ///  The assembly that has the installed ROM's addresses: the source's, or the first bank's listing. For a user's source
    ///  that lacks a name in <see cref="Needed"/>, it is the SDK's or the listing. Null for a ROM that nothing here is for.
    /// </returns>
    /// <exception cref="InvalidDataException">The SDK's source or a symbol file has errors.</exception>
    internal AssemblyResult? Add(DebugInfo debug, Enum area, params ReadOnlySpan<Func<string, AssemblyResult>> versions)
    {
        RomParts parts = new(debug, Set, Directory, area, Processor, (Rom, Origin), second: default);
        Func<string, AssemblyResult>[] builds = [.. versions];
        string source = Path.Join(Directory, Source);
        bool isBuild = false, isUsers = false;
        AssemblyResult? built = parts.Build(source, Closest)();
        if (built is not null && (isBuild || isUsers))
        {
            // The lines of a user's source for another ROM show where the two agree, but its addresses are its own.
            if (AddSource is not null) { AddSource(built); } else { debug.Add(new SourceMapModule(built, area)); }
            if (isBuild && (!isUsers || Needed.Length == 0)) { return built; }

            // A user's source for this ROM can have names of its own, and then the ones that are needed are the SDK's.
            AssemblyResult? users = isBuild ? built : null;
            isBuild = false;
            AssemblyResult? sdks = SdkFiles.Exists(source) ? Closest(source) : null;
            AssemblyResult? names = isBuild ? sdks : Listings()?[0];
            return users is null || (names is not null && Needed.Any(name => names.Symbols.ContainsKey(name) && !users.Symbols.ContainsKey(name)))
                ? names
                : users;
        }

        if (Listings() is not { } listings) { return null; }
        foreach (AssemblyResult listing in listings) { debug.Add(new SourceMapModule(listing, area)); }
        return listings[0];

        // A ROM with a bank that no file is for is another one.
        List<AssemblyResult>? Listings()
        {
            List<AssemblyResult> found = [];
            foreach ((string name, int first, int size, int origin) in Banks ?? [(Name, 0, Rom.Length, Origin)])
            {
                if (RomListing.Find(Set, Directory, name, Rom.Span.Slice(first, size), origin, Processor) is not { } listing)
                {
                    return null;
                }

                found.Add(listing);
            }

            return found;
        }

        // The version that is the installed ROM, or the nearest to it. Null when none of the SDK's assembles.
        AssemblyResult? Closest(string path)
        {
            (AssemblyResult Result, int Same)? best = null;
            foreach (Func<string, AssemblyResult> assemble in builds)
            {
                AssemblyResult result = assemble(path);
                if (!result.Success)
                {
                    if (!SdkFiles.IsUsers(path)) { continue; }
                    throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
                }

                if (IsBuildOf?.Invoke(result) ?? result.Sections[0].Bytes.Span.SequenceEqual(Rom.Span))
                {
                    isBuild = true;
                    isUsers |= SdkFiles.IsUsers(path);
                    return result;
                }

                int same = parts.Agreement(result).Same;
                if (best is null || same > best.Value.Same) { best = (result, same); }
            }

            isUsers |= SdkFiles.IsUsers(path);
            return best?.Result;
        }
    }
}
