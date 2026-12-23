// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Adam;

/// <summary>
///  An entry in the directory of a volume of the Adam's EOS.
/// </summary>
/// <param name="Place">Its place in the directory, from 1, as the volume's own is 0.</param>
/// <param name="Bytes">Its bytes.</param>
internal sealed record EosEntry(int Place, ReadOnlyMemory<byte> Bytes)
{
    /// <summary>
    ///  An entry's length.
    /// </summary>
    internal const int Size = 26;

    /// <summary>
    ///  The bytes of a name, with its type and its end.
    /// </summary>
    internal const int NameLength = 12;

    /// <summary>
    ///  The characters that a name can have before its type.
    /// </summary>
    internal const int MaximumNameLength = NameLength - 2;

    /// <summary>
    ///  What ends a name: ETX.
    /// </summary>
    internal const byte NameEnd = 0x03;

    /// <summary>
    ///  Where the attributes are.
    /// </summary>
    internal const int AttributesAt = 12;

    /// <summary>
    ///  Where the first block's number is.
    /// </summary>
    internal const int StartAt = 13;

    /// <summary>
    ///  Where the count of the blocks that the file has is.
    /// </summary>
    internal const int MaximumAt = 17;

    /// <summary>
    ///  Where the count of the blocks that the file uses is.
    /// </summary>
    internal const int UsedAt = 19;

    /// <summary>
    ///  Where the count of the bytes in the last block is.
    /// </summary>
    internal const int LastAt = 21;

    /// <summary>
    ///  Where the date is: a year, a month and a day.
    /// </summary>
    internal const int DateAt = 23;

    /// <summary>
    ///  The attribute of the entry that ends the directory, <c>BLOCKS LEFT</c>, which is no file.
    /// </summary>
    internal const byte NotFile = 0x01;

    /// <summary>
    ///  The attribute of a deleted file.
    /// </summary>
    internal const byte Deleted = 0x04;

    /// <summary>
    ///  The attribute of a system's file, which SmartBASIC's <c>CATALOG</c> leaves out.
    /// </summary>
    internal const byte SystemFile = 0x08;

    /// <summary>
    ///  The attribute of a user's file.
    /// </summary>
    internal const byte UserFile = 0x10;

    /// <summary>
    ///  The attributes that SmartBASIC's <c>LOCK</c> sets and its <c>UNLOCK</c> clears: that a file is not to be deleted,
    ///  and not to be written.
    /// </summary>
    internal const byte Locked = 0xC0;

    /// <summary>
    ///  The attribute that keeps a file from being deleted, the one of the two that <c>CATALOG</c> marks.
    /// </summary>
    internal const byte KeptFromDeletion = 0x80;

    /// <summary>
    ///  The type of a file of text, or a program as SmartBASIC saves it.
    /// </summary>
    internal const byte TextType = (byte)'A';

    /// <summary>
    ///  The type of a file with a header, as SmartWriter and SmartBASIC's <c>BSAVE</c> write.
    /// </summary>
    internal const byte HeaderType = (byte)'H';

    /// <summary>
    ///  Gets the attributes.
    /// </summary>
    internal byte Attributes => Bytes.Span[AttributesAt];

    /// <summary>
    ///  Gets the first block's number.
    /// </summary>
    internal uint Start => BinaryPrimitives.ReadUInt32LittleEndian(Bytes.Span[StartAt..]);

    /// <summary>
    ///  Gets how many blocks the file has.
    /// </summary>
    internal int Maximum => BinaryPrimitives.ReadUInt16LittleEndian(Bytes.Span[MaximumAt..]);

    /// <summary>
    ///  Gets how many of them it uses.
    /// </summary>
    internal int Used => BinaryPrimitives.ReadUInt16LittleEndian(Bytes.Span[UsedAt..]);

    /// <summary>
    ///  Gets how many bytes the last block that it uses has of the file's.
    /// </summary>
    internal int Last => BinaryPrimitives.ReadUInt16LittleEndian(Bytes.Span[LastAt..]);

    /// <summary>
    ///  Gets the file's length in bytes.
    /// </summary>
    internal long Length => Used == 0 ? 0 : ((long)(Used - 1) * EosDirectory.BlockSize) + Last;

    /// <summary>
    ///  Gets whether this ends the directory: <c>BLOCKS LEFT</c>, or an entry that was never one.
    /// </summary>
    internal bool IsEnd => (Attributes & NotFile) != 0 || !Bytes.Span.ContainsAnyExcept((byte)0);

    /// <summary>
    ///  Gets the name's bytes, with the type.
    /// </summary>
    internal ReadOnlySpan<byte> WholeName
    {
        get
        {
            ReadOnlySpan<byte> name = Bytes.Span[..NameLength];
            int end = name.IndexOf(NameEnd);
            return end < 0 ? name : name[..end];
        }
    }

    /// <summary>
    ///  Gets the name without its type, which is its last character.
    /// </summary>
    internal string Name => WholeName.IsEmpty ? "" : EosDirectory.Text(WholeName[..^1]);

    /// <summary>
    ///  Gets the type, a character: <c>A</c> for text and SmartBASIC's programs, <c>H</c> for a file with a header, and
    ///  the small letters for the ones that new files replaced. Any other is <c>$</c> and its code in hex.
    /// </summary>
    internal string Type => WholeName.IsEmpty ? "" : TypeText(WholeName[^1]);

    private static string TypeText(byte type) => char.IsAsciiLetter((char)type) ? $"{(char)type}" : $"${type:X2}";
}
