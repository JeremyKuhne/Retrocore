// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.IO.Compression;
using System.Text;

namespace Retrocore.Media.Chd;

/// <summary>
///  What the hunks of a CHD are compressed with, each named by four characters.
/// </summary>
internal static class ChdCodec
{
    /// <summary>
    ///  Deflate, with no header: <c>zlib</c>.
    /// </summary>
    internal const uint Deflate = 0x7A6C6962;

    private const uint Lzma = 0x6C7A6D61;
    private const uint Huffman = 0x68756666;
    private const uint Flac = 0x666C6163;
    private const uint Zstandard = 0x7A737464;

    /// <summary>
    ///  Decompresses a hunk.
    /// </summary>
    /// <param name="codec">What it is compressed with.</param>
    /// <param name="source">The compressed bytes.</param>
    /// <param name="hunk">Where the hunk goes, which is all filled.</param>
    /// <exception cref="InvalidDataException">The bytes are damaged, or the codec is none of these.</exception>
    internal static void Decode(uint codec, ReadOnlySpan<byte> source, Span<byte> hunk)
    {
        switch (codec)
        {
            case Deflate:
                Inflate(source, hunk);
                break;
            case Lzma:
                ChdLzma.Decompress(source, hunk);
                break;
            case Huffman:
                ChdHuffman.Decompress(source, hunk);
                break;
            case Flac:
                ChdFlac.Decompress(source, hunk);
                break;
            case Zstandard:
                Unpack(source, hunk);
                break;
            default:
                throw new InvalidDataException($"Its compression, {Tag(codec)}, is not one that is read.");
        }
    }

    private static void Inflate(ReadOnlySpan<byte> source, Span<byte> hunk)
    {
        using DeflateStream stream = new(new MemoryStream(source.ToArray()), CompressionMode.Decompress);
        if (stream.ReadAtLeast(hunk, hunk.Length, throwOnEndOfStream: false) != hunk.Length)
        {
            throw new InvalidDataException("The deflate data is cut short.");
        }
    }

    private static void Unpack(ReadOnlySpan<byte> source, Span<byte> hunk)
    {
#if NET11_0_OR_GREATER
        if (!ZstandardDecoder.TryDecompress(source, hunk, out int written) || written != hunk.Length)
        {
            throw new InvalidDataException("The Zstandard data is damaged.");
        }
#else
        throw new InvalidDataException("Zstandard compression needs .NET 11.");
#endif
    }

    /// <summary>
    ///  Gets the four characters that a codec, or an entry of the metadata, is known by.
    /// </summary>
    /// <param name="tag">The number that they make.</param>
    /// <returns>The characters.</returns>
    internal static string Tag(uint tag)
    {
        Span<byte> letters = stackalloc byte[4];
        BinaryPrimitives.WriteUInt32BigEndian(letters, tag);
        return Encoding.Latin1.GetString(letters);
    }
}
