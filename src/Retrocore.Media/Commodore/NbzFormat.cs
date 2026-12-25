// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Commodore;

/// <summary>
///  Unpacks a compressed NIB image (<c>.nbz</c>), a whole <see cref="NibFormat"/> image packed with the Basic
///  Compression Library's LZ77 coder.
/// </summary>
/// <remarks>
///  <para>
///   The first byte is the marker, a value that the image has few of. Any other byte stands for itself. A marker and a
///   zero stand for the marker's value, and a marker, a length and a distance for that many bytes copied from that far
///   back. Each number is written seven bits to a byte, the highest first, with bit 7 set in all but its last byte.
///  </para>
///  <para>
///   The coding is as Marcus Geelnard's Basic Compression Library 1.2 describes and implements it
///   (THIRD-PARTY-NOTICES).
///  </para>
/// </remarks>
internal static class NbzFormat
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    internal const string Name = "NBZ";

    /// <summary>
    ///  Gets whether a file is a compressed NIB image: whether it unpacks to a NIB's signature.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>True when it is.</returns>
    internal static bool IsNbz(ReadOnlySpan<byte> image) =>
        Unpack(image, NibFormat.Signature.Length) is { } start && start.AsSpan().StartsWith(NibFormat.Signature);

    /// <summary>
    ///  Unpacks an image.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The NIB image.</returns>
    /// <exception cref="InvalidDataException">The file is damaged, or is not a compressed NIB image.</exception>
    /// <remarks>
    ///  <para>
    ///   One that is too large is unpacked to a byte more than the largest NIB, which <see cref="NibFormat"/> refuses.
    ///  </para>
    /// </remarks>
    internal static byte[] Read(ReadOnlySpan<byte> image) =>
        Unpack(image, NibFormat.MaximumLength + 1) is { } nib && NibFormat.IsNib(nib)
            ? nib
            : throw new InvalidDataException("The file is not a NIB or NBZ image of a 1541's disk, or is damaged.");

    // Unpacks up to so many bytes, or returns null for a file that is not packed like this.
    private static byte[]? Unpack(ReadOnlySpan<byte> image, int limit)
    {
        if (image.IsEmpty) { return null; }
        byte marker = image[0];
        List<byte> unpacked = [];
        for (int position = 1; position < image.Length && unpacked.Count < limit;)
        {
            byte value = image[position++];
            if (value != marker)
            {
                unpacked.Add(value);
                continue;
            }

            if (position == image.Length) { return null; }
            if (image[position] == 0)
            {
                position++;
                unpacked.Add(marker);
                continue;
            }

            if (Number(image, ref position) is not { } length
                || Number(image, ref position) is not { } distance
                || distance == 0
                || distance > unpacked.Count)
            {
                return null;
            }

            // The copy can run into what it writes, which repeats it.
            for (int copied = 0; copied < length && unpacked.Count < limit; copied++)
            {
                unpacked.Add(unpacked[^distance]);
            }
        }

        return [.. unpacked];
    }

    private static int? Number(ReadOnlySpan<byte> image, ref int position)
    {
        int number = 0;
        while (position < image.Length)
        {
            byte next = image[position++];
            if (number > int.MaxValue >> 7) { return null; }
            number = (number << 7) | (next & 0x7F);
            if ((next & 0x80) == 0) { return number; }
        }

        return null;
    }
}
