// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting;

/// <summary>
///  Finds the names of the parts of a machine's installed ROM: from the user's source, the SDK's, or a symbol file.
/// </summary>
/// <param name="debug">The session's modules.</param>
/// <param name="set">The symbol files of the machine's family.</param>
/// <param name="directory">The folder of the family's ROM sources.</param>
/// <param name="area">The memory area the ROM is in.</param>
/// <param name="processor">The CPU whose instructions the ROM has.</param>
/// <param name="first">
///  The ROM, or its first bank, with its first address; empty when it isn't known. A variant of a part is found by its
///  digest, as a machine can have another model's ROM.
/// </param>
/// <param name="second">
///  Another ROM at the same addresses, such as a firmware card's or a second bank, with its first address; or empty.
/// </param>
internal sealed class RomParts(
    DebugInfo debug,
    RomSymbolSet set,
    string directory,
    Enum area,
    string processor,
    (ReadOnlyMemory<byte> Rom, int Origin) first,
    (ReadOnlyMemory<byte> Rom, int Origin) second)
{
    /// <summary>
    ///  Gets the build of a part, from the user's source or the SDK's. An error in the user's own is told, and leaves the
    ///  part to the SDK's source or its symbols.
    /// </summary>
    /// <param name="path">The SDK's source.</param>
    /// <param name="assemble">Assembles a source.</param>
    /// <returns>Gives the assembly, or null when there is no source.</returns>
    internal Func<AssemblyResult?> Build(string path, Func<string, AssemblyResult?> assemble) => () =>
    {
        string chosen = set.Sources(directory).Contains(path) ? SdkFiles.Chosen(path) : path;
        if (!SdkFiles.IsUsers(chosen)) { return Sdks(); }
        try
        {
            AssemblyResult result = assemble(chosen) ?? throw new InvalidDataException("It has no version.");
            Tell($"Using your source for {Path.GetFileName(chosen)}: {chosen}. {Compared(result)}");
            return result;
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            Tell($"Your source {chosen} doesn't assemble, so it is not used: {exception.Message.Split('\n')[0]}");
            return Sdks();
        }

        AssemblyResult? Sdks() => SdkFiles.Exists(path) ? assemble(path) : null;
    };

    /// <summary>
    ///  Adds the symbols of a part that has no source, for each installed ROM that has one of its files.
    /// </summary>
    /// <param name="part">The part's name, the first of its symbol files' names.</param>
    /// <returns>The first symbol file's assembly, or null when no installed ROM has one.</returns>
    internal AssemblyResult? AddSymbols(string part)
    {
        AssemblyResult? names = null;
        foreach (string variant in set.Variants)
        {
            string path = Path.Join(directory, set.Folder, $"{part}.{variant}.asm");
            Add(path, first, second);
            Add(path, second, first);
        }

        return names;

        void Add(string path, (ReadOnlyMemory<byte> Rom, int Origin) installed, (ReadOnlyMemory<byte> Rom, int Origin) other)
        {
            SymbolModule? symbols = SymbolModule.Read(
                path,
                area,
                installed.Rom.Span,
                installed.Origin,
                processor,
                other.Rom.Span,
                other.Origin);

            if (symbols is null) { return; }
            debug.Add(symbols);
            names ??= symbols.Result;
        }
    }

    /// <summary>
    ///  Gets how many of a build's bytes are the same as the installed ROM's, or the other one's, whichever it is closer
    ///  to.
    /// </summary>
    /// <param name="result">The build.</param>
    /// <returns>The bytes that are the same and those that differ; none when the ROM isn't known.</returns>
    internal (int Same, int Different) Agreement(AssemblyResult result)
    {
        (int same, int different) = Agreement(result, first.Rom.Span, first.Origin);
        (int sameOther, int differentOther) = Agreement(result, second.Rom.Span, second.Origin);
        return sameOther > same ? (sameOther, differentOther) : (same, different);
    }

    /// <summary>
    ///  Gets how many of a build's bytes are the same as a ROM's, of those at the ROM's addresses.
    /// </summary>
    /// <param name="result">The build.</param>
    /// <param name="rom">The ROM.</param>
    /// <param name="origin">Its first address.</param>
    /// <returns>The bytes that are the same and those that differ.</returns>
    internal static (int Same, int Different) Agreement(AssemblyResult result, ReadOnlySpan<byte> rom, int origin)
    {
        int same = 0, different = 0;
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            // Where the ROM has it, which isn't the address it is for in a second bank, or in code that is copied. Space the
            // source only reserves or leaves out is no part of the ROM, such as AppleSoft's 100 bytes over the Monitor.
            int place = result.Sections[entry.Section].Origin + entry.Offset;
            if (entry.Size == 0
                || entry.Operation is ".RES" or ".ORG"
                || place < origin
                || place + entry.Size > origin + rom.Length)
            {
                continue;
            }

            ReadOnlySpan<byte> bytes = result.Sections[entry.Section].Bytes.Span.Slice(entry.Offset, entry.Size);
            bool agrees = rom.Slice(place - origin, entry.Size).SequenceEqual(bytes);
            same += agrees ? entry.Size : 0;
            different += agrees ? 0 : entry.Size;
        }

        return (same, different);
    }

    // How a source's build compares with the ROM that is installed.
    private string Compared(AssemblyResult result)
    {
        if (first.Rom.IsEmpty) { return ""; }
        (int same, int different) = Agreement(result);
        if (same != 0 && different == 0) { return "It builds exactly this ROM."; }
        string count = $"{different} of its {same + different} bytes differ from this ROM";
        return same < different
            ? $"{count}, so the machine may have another ROM there, or none."
            : $"{count}; its lines show where the two agree.";
    }

    private void Tell(string notice)
    {
        lock (debug.Notices) { debug.Notices.Add(notice); }
    }
}
