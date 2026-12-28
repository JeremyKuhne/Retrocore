// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Numerics;

namespace Retrocore.Media.Sinclair;

/// <summary>
///  Reads and writes TZX, the Spectrum's tape image that keeps each sound's timing.
/// </summary>
/// <remarks>
///  <para>
///   A file is the signature, a version, and blocks of an ID byte and a body whose length depends on the ID (<i>TZX
///   Format</i>, revision 1.20, 3). A block whose ID this doesn't know has its length in its first four bytes, as the
///   format's extension rule says.
///  </para>
/// </remarks>
public static class TzxFormat
{
    /// <summary>
    ///  The size of the signature and the version.
    /// </summary>
    public const int HeaderSize = 10;

    /// <summary>
    ///  The ID of a block recorded as the ROM records it.
    /// </summary>
    public const byte StandardData = 0x10;

    /// <summary>
    ///  The ID of a block of data with its own timing.
    /// </summary>
    internal const byte TurboData = 0x11;

    /// <summary>
    ///  The ID of a silence.
    /// </summary>
    internal const byte Pause = 0x20;

    /// <summary>
    ///  The ID of a block of data in symbols of several pulses each.
    /// </summary>
    internal const byte GeneralizedData = 0x19;

    private const byte SetLevel = 0x2B;

    /// <summary>
    ///  Gets what every file starts with.
    /// </summary>
    public static ReadOnlySpan<byte> Signature => "ZXTape!\u001A"u8;

    /// <summary>
    ///  Gets whether a file is a TZX image.
    /// </summary>
    /// <param name="image">The file.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsTzx(ReadOnlySpan<byte> image) => image.Length >= HeaderSize && image.StartsWith(Signature);

    /// <summary>
    ///  Reads a file's blocks.
    /// </summary>
    /// <param name="image">The file.</param>
    /// <returns>The blocks, each from its ID.</returns>
    /// <exception cref="InvalidDataException">
    ///  The file isn't a TZX image, a block goes past its end, or a block is too short for what it says it has.
    /// </exception>
    public static IReadOnlyList<ReadOnlyMemory<byte>> Read(ReadOnlySpan<byte> image)
    {
        if (!IsTzx(image)) { throw new InvalidDataException("The file has no TZX signature."); }
        if (image[8] != 1)
        {
            throw new InvalidDataException($"The TZX image is version {image[8]}.{image[9]}; only version 1 can be read.");
        }

        List<ReadOnlyMemory<byte>> blocks = [];
        for (int offset = HeaderSize; offset < image.Length;)
        {
            long length = BlockLength(image[offset..]);
            if (length < 0 || length > image.Length - offset)
            {
                throw new InvalidDataException(
                    $"The TZX image's block {blocks.Count + 1}, ID ${image[offset]:X2}, goes past the end of the file.");
            }

            ReadOnlySpan<byte> block = image.Slice(offset, (int)length);
            if ((block[0] == SetLevel && block.Length < 1 + 5)
                || (block[0] == GeneralizedData && !IsGeneralizedData(block[1..])))
            {
                throw new InvalidDataException(
                    $"The TZX image's block {blocks.Count + 1}, ID ${block[0]:X2}, is damaged.");
            }

            blocks.Add(block.ToArray());
            offset += (int)length;
        }

        return blocks;
    }

    /// <summary>
    ///  Writes blocks as a file.
    /// </summary>
    /// <param name="blocks">The blocks, each from its ID.</param>
    /// <returns>The file.</returns>
    public static byte[] Write(IReadOnlyList<ReadOnlyMemory<byte>> blocks)
    {
        ArgumentNullException.ThrowIfNull(blocks);
        byte[] image = new byte[HeaderSize + blocks.Sum(block => block.Length)];
        Signature.CopyTo(image);
        image[8] = 1;
        image[9] = 20;
        int offset = HeaderSize;
        foreach (ReadOnlyMemory<byte> block in blocks)
        {
            block.Span.CopyTo(image.AsSpan(offset));
            offset += block.Length;
        }

        return image;
    }

    // Whether a generalized data block has the tables and data it says, no symbol
    // outside the tables, and pulses in each that it repeats.
    private static bool IsGeneralizedData(ReadOnlySpan<byte> body)
    {
        const int Tables = 0x12;
        if (body.Length < Tables) { return false; }
        long runs = BinaryPrimitives.ReadUInt32LittleEndian(body[6..]);
        long count = BinaryPrimitives.ReadUInt32LittleEndian(body[0x0C..]);
        if (runs > int.MaxValue || count > int.MaxValue) { return false; }

        long offset = Tables;
        if (runs > 0)
        {
            int symbols = body[0x0B] == 0 ? 0x100 : body[0x0B];
            int size = (2 * body[0x0A]) + 1;
            long stream = offset + (size * symbols);
            offset = stream + (runs * 3);
            if (offset > body.Length) { return false; }
            for (int run = 0; run < runs; run++)
            {
                int symbol = body[(int)stream + (run * 3)];
                if (symbol >= symbols || !HasPulse(body.Slice(Tables + (symbol * size), size))) { return false; }
            }
        }

        if (count > 0)
        {
            int symbols = body[0x11] == 0 ? 0x100 : body[0x11];
            int size = (2 * body[0x10]) + 1;
            int bits = symbols == 1 ? 0 : BitOperations.Log2((uint)(symbols - 1)) + 1;
            if (offset + (size * symbols) + (((bits * count) + 7) / 8) > body.Length) { return false; }

            // One symbol alone takes no data, so nothing but its pulses would end a long run of it.
            if (symbols == 1) { return HasPulse(body.Slice((int)offset, size)); }

            ReadOnlySpan<byte> stream = body[(int)(offset + (size * symbols))..];
            for (long bit = 0; bit < bits * count; bit += bits)
            {
                int symbol = 0;
                for (long at = bit; at < bit + bits; at++)
                {
                    symbol = (symbol << 1) | ((stream[(int)(at >> 3)] >> (7 - (int)(at & 7))) & 1);
                }

                if (symbol >= symbols) { return false; }
            }
        }

        return true;

        static bool HasPulse(ReadOnlySpan<byte> symbol) => symbol.Length > 1 && (symbol[1] | symbol[2]) != 0;
    }

    // A block's whole length, its ID included, or -1 when the file ends before its length.
    private static long BlockLength(ReadOnlySpan<byte> block)
    {
        ReadOnlySpan<byte> body = block[1..];
        return block[0] switch
        {
            0x10 => Sized(body, 2, 2, 4),
            0x11 => Sized(body, 0x0F, 3, 0x12),
            0x12 => 1 + 4,
            0x13 => Sized(body, 0, 1, 1, 2),
            0x14 => Sized(body, 7, 3, 0x0A),
            0x15 => Sized(body, 5, 3, 8),
            0x16 or 0x17 => Sized(body, 0, 4, 0),
            0x20 or 0x23 or 0x24 => 1 + 2,
            0x21 or 0x30 => Sized(body, 0, 1, 1),
            0x22 or 0x25 or 0x27 => 1,
            0x26 => Sized(body, 0, 2, 2, 2),
            0x28 or 0x32 => Sized(body, 0, 2, 2),
            0x31 => Sized(body, 1, 1, 2),
            0x33 => Sized(body, 0, 1, 1, 3),
            0x34 => 1 + 8,
            0x35 => Sized(body, 0x10, 4, 0x14),
            0x40 => Sized(body, 1, 3, 4),
            0x5A => 1 + 9,
            _ => Sized(body, 0, 4, 4)
        };
    }

    // The length of a block that says at an offset, in some bytes, how many units follow its fixed part.
    private static long Sized(ReadOnlySpan<byte> body, int offset, int bytes, int fixedPart, int unit = 1)
    {
        if (body.Length < offset + bytes) { return -1; }
        Span<byte> value = stackalloc byte[4];
        value.Clear();
        body.Slice(offset, bytes).CopyTo(value);
        return 1 + fixedPart + ((long)BinaryPrimitives.ReadUInt32LittleEndian(value) * unit);
    }
}
