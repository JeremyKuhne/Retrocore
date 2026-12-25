// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Buffers.Text;

namespace Retrocore.Media;

/// <summary>
///  A ProDOS file's type and auxiliary type as a Macintosh's type and creator, by the mappings of the AppleTalk Filing
///  Protocol 2.0 in Inside AppleTalk's chapter 13. Only a file whose creator is <c>pdos</c>
///  has ProDOS's types here.
/// </summary>
internal static class ProDosFinderInfo
{
    private const int Size = 16;
    private const int Directory = 15;

    /// <summary>
    ///  Writes the Finder's bytes for a ProDOS file: the creator <c>pdos</c>, and the type <c>p</c> with the ProDOS types.
    /// </summary>
    /// <param name="type">The ProDOS type.</param>
    /// <param name="aux">The auxiliary type.</param>
    /// <returns>The 16 bytes.</returns>
    /// <remarks>
    ///  <para>
    ///   A file server gives text, programs and files of no type names of their own, such as <c>PSYS</c>, which leave the
    ///   auxiliary type out. All have the general form here, which has it.
    ///  </para>
    /// </remarks>
    public static byte[] Write(int type, int aux)
    {
        byte[] finder = new byte[Size];
        finder[0] = (byte)'p';
        finder[1] = (byte)type;
        BinaryPrimitives.WriteUInt16BigEndian(finder.AsSpan(2), (ushort)aux);
        "pdos"u8.CopyTo(finder.AsSpan(4));
        return finder;
    }

    /// <summary>
    ///  Reads the ProDOS types of a file with the creator <c>pdos</c>.
    /// </summary>
    /// <param name="finder">The Finder's bytes.</param>
    /// <returns>
    ///  The type, with the auxiliary type or null where it does not say one; or null when the creator is another, or the
    ///  type says none of a ProDOS file's.
    /// </returns>
    public static (int Type, int? Aux)? Read(ReadOnlySpan<byte> finder)
    {
        if (finder.Length < 8 || !finder[4..8].SequenceEqual("pdos"u8)) { return null; }
        ReadOnlySpan<byte> type = finder[..4];
        if (type.SequenceEqual("TEXT"u8)) { return (0x04, 0); }
        if (type.SequenceEqual("PSYS"u8)) { return (0xFF, null); }
        if (type.SequenceEqual("PS16"u8)) { return (0xB3, null); }
        if (type.SequenceEqual("BINA"u8)) { return (0x00, null); }
        if (type[0] == 'p')
        {
            // A directory's type is not a file's.
            return type[1] == Directory ? null : (type[1], BinaryPrimitives.ReadUInt16BigEndian(type[2..]));
        }

        // The type in hex, and two spaces.
        return type[2..].SequenceEqual("  "u8)
            && Utf8Parser.TryParse(type[..2], out byte code, out int length, 'X')
            && length == 2
            && code != Directory
                ? (code, null)
                : null;
    }
}
