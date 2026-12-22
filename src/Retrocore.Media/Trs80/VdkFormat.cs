// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Media.Trs80;

/// <summary>
///  Reads and writes VDK images, the Dragon's <c>.vdk</c> files: a header, then each track's sectors in order, side 0
///  then side 1.
/// </summary>
/// <remarks>
///  <para>
///   PC-Dragon's format, as the Dragon Archive describes it ("Tape\Disk Preservation"): the header is <c>dk</c>, its
///   length in two bytes, low byte first, the format's version and the oldest it is compatible with, the program that
///   made the file and its version, the tracks, the sides, flags, and a byte with the compression in bits 0-2 and the
///   length of the disk's name in bits 3-7; the name follows it, and zeros may. The tracks are DragonDOS's: 18 sectors
///   of 256 bytes, numbered from 1, in double density.
///  </para>
///  <para>
///   A disk saves back with the header it was read with, its tracks and sides grown to the disk's. What the format
///   cannot hold is listed as lost, as <see cref="JvcFormat"/> lists it.
///  </para>
/// </remarks>
public static class VdkFormat
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "VDK";

    /// <summary>
    ///  DragonDOS's tracks on a standard drive.
    /// </summary>
    public const int Tracks = 40;

    private const int FixedLength = 12;
    private const int LengthOffset = 2;
    private const int TracksOffset = 8;
    private const int SidesOffset = 9;
    private const int NameAndCompressionOffset = 11;
    private const int TrackLength = JvcFormat.SectorsPerTrack * JvcFormat.SectorSize;

    // Version 1.0, compatible with 1.0, from an unnamed tool (3), 40 tracks on one side, no flags and no name.
    private static readonly byte[] s_header = [(byte)'d', (byte)'k', FixedLength, 0, 0x10, 0x10, 3, 0, Tracks, 1, 0, 0];

    /// <summary>
    ///  Gets whether a file starts with the header of an image this reads and holds exactly the tracks it gives.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>Whether it is a VDK image.</returns>
    public static bool IsVdk(ReadOnlySpan<byte> image) =>
        image.Length >= FixedLength
            && image[..LengthOffset].SequenceEqual("dk"u8)
            && HeaderLength(image) is >= FixedLength and int length
            && image[TracksOffset] != 0
            && image[SidesOffset] is 1 or 2
            && (image[NameAndCompressionOffset] & 0x07) == 0
            && image.Length == length + (image[TracksOffset] * image[SidesOffset] * TrackLength);

    /// <summary>
    ///  Gets an image's header.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The header.</returns>
    /// <exception cref="InvalidDataException">The file is not a VDK image.</exception>
    public static ReadOnlySpan<byte> Header(ReadOnlySpan<byte> image) => IsVdk(image)
        ? image[..HeaderLength(image)]
        : throw new InvalidDataException(
            "The file is not a VDK image: its header is missing, compressed, or gives other tracks than follow it.");

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The file is not a VDK image.</exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image)
    {
        int length = Header(image).Length;
        return JvcFormat.Read([JvcFormat.SectorsPerTrack, image[SidesOffset], .. image[length..]]);
    }

    /// <summary>
    ///  Writes a disk as VDK, listing what the format cannot hold.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="header">The header of the image the disk was read from, or empty for a new one.</param>
    /// <returns>The image and its losses.</returns>
    /// <exception cref="ArgumentException">The header is not a VDK image's.</exception>
    public static EncodedImage Encode(FloppyDisk disk, ReadOnlySpan<byte> header = default)
    {
        ArgumentNullException.ThrowIfNull(disk);
        byte[] written = header.IsEmpty ? [.. s_header] : header.ToArray();
        if (!IsHeader(written)) { throw new ArgumentException("The header is not a VDK image's.", nameof(header)); }

        int tracks = Math.Max(header.IsEmpty ? 1 : written[TracksOffset], disk.Cylinders);
        int sides = Math.Max(written[SidesOffset], disk.Sides);
        written[TracksOffset] = (byte)tracks;
        written[SidesOffset] = (byte)sides;
        FloppyLosses losses = new();
        byte[] body = JvcFormat.Sectors(disk, tracks, sides, JvcFormat.SectorsPerTrack, JvcFormat.SectorSize, firstSector: 1, Name, losses);
        return new([.. written, .. body], losses.ToList());
    }

    /// <summary>
    ///  Gets the sides a header gives.
    /// </summary>
    /// <param name="header">The header.</param>
    /// <returns>The sides, 1 or 2.</returns>
    public static int Sides(ReadOnlySpan<byte> header) => header[SidesOffset];

    /// <summary>
    ///  Gets whether an image's header names the disk.
    /// </summary>
    /// <param name="image">A VDK image, or its header.</param>
    /// <returns>Whether it does.</returns>
    internal static bool HasName(ReadOnlySpan<byte> image) => image[NameAndCompressionOffset] >> 3 != 0;

    /// <summary>
    ///  Gets whether bytes are a VDK header alone.
    /// </summary>
    /// <param name="header">The bytes.</param>
    /// <returns>Whether they are.</returns>
    internal static bool IsHeader(ReadOnlySpan<byte> header) =>
        header.Length >= FixedLength
            && header[..LengthOffset].SequenceEqual("dk"u8)
            && HeaderLength(header) == header.Length
            && header[SidesOffset] is 1 or 2;

    private static int HeaderLength(ReadOnlySpan<byte> image) => image[LengthOffset] | (image[LengthOffset + 1] << 8);
}
