// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Hosting;

// The traps as calls that breakpoints and log messages name.
internal static partial class MacTraps
{
    private const int LongestText = 64;

    /// <summary>
    ///  Describes a call with its main parameters, such as <c>Open "System"</c> or <c>GetResource 'CODE' 1</c>.
    /// </summary>
    /// <param name="call">The call.</param>
    /// <param name="a0">Register A0, which has the parameter block's address for a file or device call.</param>
    /// <param name="d0">Register D0, which has the size for a new block of the heap.</param>
    /// <param name="stack">The stack pointer, at the last parameter of a Toolbox call.</param>
    /// <param name="peek">Reads a byte of the program's memory.</param>
    /// <returns>The description.</returns>
    /// <remarks>
    ///  <para>
    ///   The parameter blocks are <em>Inside Macintosh</em>, Volume II's: the name's address at 18, the reference
    ///   number at 24, the call's code at 26 for a driver, a new name's address at 28 and the byte count at 36.
    ///   <c>GetFileInfo</c> has an index into a directory at 28, which finds the file in place of a name when positive.
    ///  </para>
    /// </remarks>
    public static string Describe(SystemCall call, uint a0, uint d0, uint stack, Func<uint, byte> peek)
    {
        // A word that returns to its routine's caller has that routine's return address on its parameters.
        uint last = call.Number >= FirstToolboxWord && (call.Number & Bit10) != 0 ? stack + 4 : stack;
        string? parameters = call.Name switch
        {
            "Open" or "OpenRF" or "HOpen" or "HOpenRF" => File(),
            "Create" or "Delete" or "HCreate" or "HDelete" => File(),
            "GetFileInfo" or "HGetFileInfo" when Word(a0 + 28) > 0 => $"entry {Word(a0 + 28)}",
            "GetFileInfo" or "SetFileInfo" or "HGetFileInfo" or "HSetFileInfo" => File(),
            "SetFilLock" or "RstFilLock" or "HSetFLock" or "HRstFLock" => File(),
            "Rename" or "HRename" => $"{File()} to {Text(Long(a0 + 28))}",
            "Read" or "Write" => $"ref {Word(a0 + 24)}, {Long(a0 + 36)} bytes",
            "Close" or "FlushFile" or "KillIO" => $"ref {Word(a0 + 24)}",
            "GetEOF" or "SetEOF" or "GetFPos" or "SetFPos" => $"ref {Word(a0 + 24)}",
            "Control" or "Status" => $"ref {Word(a0 + 24)}, code {Word(a0 + 26)}",
            "NewPtr" or "NewHandle" => $"{d0} bytes",
            "GetResource" or "Get1Resource" or "RGetResource" => $"{Type(last + 2)} {Word(last)}",
            "GetNamedResource" or "Get1NamedResource" => $"{Type(last + 4)} {Text(Long(last))}",
            "OpenResFile" => Text(Long(last)),
            "LoadSeg" => $"{Word(last)}",
            _ => null
        };

        return parameters is null ? call.Name : $"{call.Name} {parameters}";

        string File() => Text(Long(a0 + 18));
        byte Byte(uint address) => peek(address & 0xFF_FFFF);
        uint Long(uint address) => ((uint)(ushort)Word(address) << 16) | (ushort)Word(address + 2);

        // The driver's reference numbers are negative.
        short Word(uint address)
        {
            ReadOnlySpan<byte> bytes = [Byte(address), Byte(address + 1)];
            return BinaryPrimitives.ReadInt16BigEndian(bytes);
        }

        // A string starts with its length, a byte.
        string Text(uint address)
        {
            if (address == 0) { return "no name"; }
            int length = Byte(address);
            return $"\"{Characters(address + 1, Math.Min(length, LongestText))}{(length > LongestText ? "..." : "")}\"";
        }

        string Type(uint address) => $"'{Characters(address, 4)}'";

        string Characters(uint address, int length) => string.Create(length, address, (characters, start) =>
        {
            for (int index = 0; index < characters.Length; index++)
            {
                char character = (char)Byte(start + (uint)index);
                characters[index] = character is < ' ' or > '~' ? '?' : character;
            }
        });
    }

    // The word whose name a trap word's call has: the word without the flags that leave the call the same, or null when
    // it isn't a trap word.
    private static int? Call(int word)
    {
        if (word is < 0 or > 0xFFFF || !IsTrap((ushort)word)) { return null; }
        if (word >= FirstToolboxWord) { return word & ~Bit10; }
        int call = 0xA000 | (word & OperatingSystemNumbers);
        string name = s_names.GetValueOrDefault(call) ?? "";
        if (name == "PostEvent") { return call | (word & KeepsA0); }
        return s_variants.ContainsKey(name) ? call | (word & Bit9) : call;
    }

    private static Dictionary<int, string> ReadCalls()
    {
        Dictionary<int, string> calls = s_names.ToDictionary();
        foreach ((int word, string name) in s_names)
        {
            if (s_variants.TryGetValue(name, out string? variant)) { calls.Add(word | Bit9, variant); }
            if (name == "PostEvent") { calls.Add(word | KeepsA0, "PPostEvent"); }
        }

        return calls;
    }
}
