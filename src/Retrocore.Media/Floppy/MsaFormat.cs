// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Floppy;

/// <summary>
///  Reads and writes an Atari ST disk as an MSA file, as the Magic Shadow Archiver made them: a header with the disk's
///  geometry, and each track's sectors, whose runs of a byte are packed.
/// </summary>
/// <remarks>
///  <para>
///   The header is five words, high byte first: <c>$0E0F</c>, the sectors to a track, the sides less one, the first
///   track and the last. Each track follows, side 0 before side 1 if there are two: a word with the length of its data,
///   and the data. Data as long as the track is the track itself. Shorter data is packed: <c>$E5</c>, a byte and a
///   word stand for that byte as many times as the word says, and any other byte is itself, so a <c>$E5</c> of the
///   track's is always packed. The archiver packs runs of four bytes and more, and leaves a track that would grow as it
///   is.
///  </para>
///  <para>
///   The format has no official document. This is as Damien Burke described it in 1997 with the MSA to ST converter,
///   to which the registration of <c>application/vnd.msa-disk-image</c> refers.
///  </para>
/// </remarks>
public static class MsaFormat
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "MSA";

    private const int Signature = 0x0E0F;
    private const int HeaderLength = 10;
    private const byte Marker = 0xE5;
    private const int PackedRun = 4;

    /// <summary>
    ///  Gets whether an image starts as an MSA file does.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Whether it does.</returns>
    public static bool IsMsa(ReadOnlySpan<byte> image) => image.Length >= HeaderLength && Word(image, 0) == Signature;

    /// <summary>
    ///  Reads an image. If it has only some of a disk's tracks, the others are unformatted.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image isn't an MSA file, or is cut short or damaged.</exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image)
    {
        if (!IsMsa(image)) { throw new InvalidDataException("An MSA image starts with $0E0F."); }
        (int sectors, int sides, int first, int last) =
            (Word(image, 2), Word(image, 4) + 1, Word(image, 6), Word(image, 8));

        if (sectors is < 1 or > StGeometry.MostSectors || sides > 2 || first > last || last >= StGeometry.MostCylinders)
        {
            throw new InvalidDataException(
                $"The MSA image's header has {sectors} sectors to a track, {sides} sides and "
                    + $"tracks {first} to {last}.");
        }

        StGeometry geometry = new(last + 1, sides, sectors);
        FloppyDisk disk = new();
        byte[] track = new byte[geometry.TrackLength];
        ReadOnlySpan<byte> rest = image[HeaderLength..];
        for (int cylinder = first; cylinder <= last; cylinder++)
        {
            for (int side = 0; side < sides; side++)
            {
                int length = rest.Length < 2 ? int.MaxValue : Word(rest, 0);
                if (length > rest.Length - 2 || !Unpack(rest.Slice(2, length), track))
                {
                    throw new InvalidDataException($"The MSA image's track {cylinder}, side {side}, is damaged.");
                }

                geometry.AddTrack(disk, cylinder, side, track);
                rest = rest[(2 + length)..];
            }
        }

        return disk;
    }

    /// <summary>
    ///  Writes a disk as an image of all its tracks, listing what it cannot hold.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The image and its losses.</returns>
    public static EncodedImage Encode(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        StGeometry geometry = StGeometry.Of(disk);
        FloppyLosses losses = new();
        byte[] sectors = geometry.Write(disk, losses);
        List<byte> image = [];
        Add(image, Signature);
        Add(image, geometry.SectorsPerTrack);
        Add(image, geometry.Sides - 1);
        Add(image, 0);
        Add(image, geometry.Cylinders - 1);
        for (int offset = 0; offset < sectors.Length; offset += geometry.TrackLength)
        {
            ReadOnlySpan<byte> track = sectors.AsSpan(offset, geometry.TrackLength);
            List<byte> packed = Pack(track);
            if (packed.Count < track.Length)
            {
                Add(image, packed.Count);
                image.AddRange(packed);
            }
            else
            {
                Add(image, track.Length);
                image.AddRange(track);
            }
        }

        return new([.. image], losses.ToList());
    }

    private static int Word(ReadOnlySpan<byte> image, int offset) =>
        BinaryPrimitives.ReadUInt16BigEndian(image[offset..]);

    private static void Add(List<byte> image, int word)
    {
        image.Add((byte)(word >> 8));
        image.Add((byte)word);
    }

    private static List<byte> Pack(ReadOnlySpan<byte> track)
    {
        List<byte> packed = [];
        while (!track.IsEmpty)
        {
            byte value = track[0];
            int run = track.IndexOfAnyExcept(value);
            if (run < 0) { run = track.Length; }
            if (run >= PackedRun || value == Marker)
            {
                packed.Add(Marker);
                packed.Add(value);
                Add(packed, run);
            }
            else
            {
                packed.AddRange(track[..run]);
            }

            track = track[run..];
        }

        return packed;
    }

    // Unpacks a track's data, which must fill it exactly.
    private static bool Unpack(ReadOnlySpan<byte> data, Span<byte> track)
    {
        if (data.Length == track.Length)
        {
            data.CopyTo(track);
            return true;
        }

        while (!data.IsEmpty)
        {
            int used = 1;
            int run = 1;
            byte value = data[0];
            if (value == Marker)
            {
                if (data.Length < 4) { return false; }
                value = data[1];
                run = Word(data, 2);
                used = 4;
            }

            if (run > track.Length) { return false; }
            track[..run].Fill(value);
            track = track[run..];
            data = data[used..];
        }

        return track.IsEmpty;
    }
}
