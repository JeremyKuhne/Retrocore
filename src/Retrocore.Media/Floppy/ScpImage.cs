// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Floppy;

/// <summary>
///  A SuperCard Pro (SCP) flux image, which Greaseweazle and other drive controllers write too: the times between a
///  drive's flux transitions as it read each track, one or more revolutions of each.
/// </summary>
/// <remarks>
///  <para>
///   Jim Drew's "SuperCard Pro Image File Specification" (v2.5, February 11, 2024,
///   cbmstuff.com/downloads/scp/scp_image_specs.txt) defines it. A 16-byte header, from the signature <c>SCP</c>, is
///   followed by a table of 168 little-endian offsets of tracks, 0 for one that the image lacks. An entry is for
///   cylinder <c>n / 2</c>, side <c>n % 2</c>; on a single-sided disk of 40 tracks the odd ones are the half tracks
///   between ("Important note about single sided 40 track disk image files").
///  </para>
///  <para>
///   A track is <c>TRK</c>, its number, and for each revolution its duration in units of 25 nanoseconds, its count of
///   transitions and the offset of its data from the track's own start ("Track Data Header (TDH) Info"). The data is
///   16-bit big-endian times in ticks of 25 nanoseconds, or a multiple of that the header gives; a 0 adds 65536 to the
///   next. The revolutions are one read of the disk without a break, so they are joined here, and a field that crosses
///   the index is whole.
///  </para>
///  <para>
///   The checksum is only reported (<see cref="IsDamaged"/>), as the tracks are found without it. Extended images, of hard disks and
///   tapes, are refused.
///  </para>
/// </remarks>
public sealed class ScpImage
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "SCP";

    private const int TableOffset = 0x10;
    private const int TableEntries = 168;
    private const int HeaderLength = TableOffset + (TableEntries * 4);
    private const int BaseTickNanoseconds = 25;

    // The flags ("Byte 0x08").
    private const byte FromIndex = 0x01;
    private const byte Fast = 0x04;
    private const byte ReadWrite = 0x10;
    private const byte Extended = 0x40;

    private readonly byte[] _image;

    private ScpImage(byte[] image) => _image = image;

    /// <summary>
    ///  Gets the disk's type, its maker in the high four bits and its kind in the low ("Disk type bit definitions").
    /// </summary>
    public byte DiskType => _image[4];

    /// <summary>
    ///  Gets the revolutions of each track.
    /// </summary>
    public int Revolutions => _image[5];

    /// <summary>
    ///  Gets whether each track was read from the index pulse, rather than from anywhere on it.
    /// </summary>
    public bool StartsAtIndex => (_image[8] & FromIndex) != 0;

    /// <summary>
    ///  Gets whether the drive turned at 360 rpm, rather than 300.
    /// </summary>
    public bool IsFast => (_image[8] & Fast) != 0;

    /// <summary>
    ///  Gets the heads that the image has: 0 for both, 1 for side 0 alone and 2 for side 1.
    /// </summary>
    public int Heads => _image[10];

    /// <summary>
    ///  Gets the length of a tick in nanoseconds.
    /// </summary>
    public int TickNanoseconds => BaseTickNanoseconds * (_image[11] + 1);

    /// <summary>
    ///  Gets whether the table's odd entries are half tracks of one side, rather than side 1.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   They are when the image says that it has only side 0, or when it was made before byte <c>$0A</c> could say so
    ///   and its type is of a single-sided disk of 40 tracks. A type of 0 is a Commodore disk's, but also what a program
    ///   leaves that sets none, so it is not taken for one here.
    ///  </para>
    /// </remarks>
    public bool HasHalfTracks => Heads == 1 || (Heads == 0 && DiskType is 0x10 or 0x12 or 0x20 or 0x21 or 0x40 or 0x41);

    /// <summary>
    ///  Gets whether the image has a checksum and it does not match, so that something in it has changed.
    /// </summary>
    public bool IsDamaged
    {
        get
        {
            uint stored = BinaryPrimitives.ReadUInt32LittleEndian(_image.AsSpan(12));
            if (stored == 0 || (_image[8] & ReadWrite) != 0) { return false; }
            uint sum = 0;
            foreach (byte value in _image.AsSpan(TableOffset)) { sum += value; }
            return sum != stored;
        }
    }

    /// <summary>
    ///  Gets whether an image is of a floppy disk in SCP: its signature, and the first track, if any, that the table gives.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>Whether it is SCP.</returns>
    public static bool IsScp(ReadOnlySpan<byte> image)
    {
        if (image.Length < HeaderLength || !image.StartsWith("SCP"u8) || (image[8] & Extended) != 0) { return false; }
        for (int entry = 0; entry < TableEntries; entry++)
        {
            uint offset = BinaryPrimitives.ReadUInt32LittleEndian(image[(TableOffset + (entry * 4))..]);
            if (offset != 0) { return offset < image.Length && image[(int)offset..].StartsWith("TRK"u8); }
        }

        return true;
    }

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The file's bytes, which the image keeps.</param>
    /// <returns>The image.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image is not SCP, is not of a floppy disk, or is damaged or cut short.
    /// </exception>
    public static ScpImage Read(byte[] image)
    {
        ArgumentNullException.ThrowIfNull(image);
        if (image.Length > 8 && image.AsSpan().StartsWith("SCP"u8) && (image[8] & Extended) != 0)
        {
            throw new InvalidDataException("The SCP image is of a hard disk or a tape, not a floppy disk.");
        }

        if (!IsScp(image)) { throw new InvalidDataException("The image is not SCP."); }
        if (image[9] is not (0 or 16))
        {
            throw new InvalidDataException($"The SCP image has times of {image[9]} bits, not 16.");
        }

        if (image[5] == 0) { throw new InvalidDataException("The SCP image has no revolutions, so it is damaged."); }
        ScpImage scp = new(image);
        long flux = 0;
        for (int entry = 0; entry < TableEntries; entry++) { flux += scp.Check(entry); }

        // Tracks that share their data would make a small image take more memory than there is.
        if (flux > image.Length)
        {
            throw new InvalidDataException("The SCP image's tracks have more data than it holds, so it is damaged.");
        }

        return scp;
    }

    /// <summary>
    ///  Lists the captures of the disk's tracks.
    /// </summary>
    /// <param name="between">Whether to list the half tracks between them too.</param>
    /// <returns>The captures, in the table's order.</returns>
    internal IEnumerable<FluxCapture> Captures(bool between = false)
    {
        for (int entry = 0; entry < TableEntries; entry++)
        {
            if (Offset(entry) == 0 || (HasHalfTracks && !between && entry % 2 != 0)) { continue; }
            int track = entry;
            List<double> index = [];

            // Without the index the durations are of made-up pulses, at the drive's nominal speed, so nothing is given.
            if (StartsAtIndex)
            {
                // The capture starts at a pulse, and each revolution's duration is the time to the next.
                double at = 0;
                index.Add(at);
                for (int revolution = 0; revolution < Revolutions; revolution++)
                {
                    at += (double)Field(entry, revolution, 0) * BaseTickNanoseconds / TickNanoseconds;
                    index.Add(at);
                }
            }

            yield return new(entry / 2, HasHalfTracks ? 0 : entry % 2, TickNanoseconds, () => Intervals(track))
            {
                QuarterTrack = HasHalfTracks ? entry * 2 : null,
                RevolutionTicks = index is [_, > 0, ..] ? index[1] : null,
                IndexTicks = index,
                IsLoop = Revolutions == 1,
            };
        }
    }

    // A track's times, its revolutions' together.
    private int[] Intervals(int entry)
    {
        List<int> intervals = [];
        int ticks = 0;
        for (int revolution = 0; revolution < Revolutions; revolution++)
        {
            ReadOnlySpan<byte> data = _image.AsSpan(
                (int)(Offset(entry) + Field(entry, revolution, 2)),
                (int)Field(entry, revolution, 1) * 2);

            intervals.EnsureCapacity(intervals.Count + (data.Length / 2));
            for (int at = 0; at < data.Length; at += 2)
            {
                // "Special note when a bit cell time is 0x0000".
                int value = BinaryPrimitives.ReadUInt16BigEndian(data[at..]);
                ticks = (int)Math.Min((long)ticks + (value == 0 ? 0x10000 : value), int.MaxValue);
                if (value == 0) { continue; }
                intervals.Add(ticks);
                ticks = 0;
            }
        }

        return [.. intervals];
    }

    private uint Offset(int entry) => BinaryPrimitives.ReadUInt32LittleEndian(_image.AsSpan(TableOffset + (entry * 4)));

    // A revolution's duration, count of transitions, or offset of its data.
    private uint Field(int entry, int revolution, int field) =>
        BinaryPrimitives.ReadUInt32LittleEndian(_image.AsSpan((int)Offset(entry) + 4 + (revolution * 12) + (field * 4)));

    // Checks that a track is in the image, and gets the length of its flux.
    private long Check(int entry)
    {
        long offset = Offset(entry);
        if (offset == 0) { return 0; }
        if (offset + 4 + (Revolutions * 12L) > _image.Length || !_image.AsSpan((int)offset).StartsWith("TRK"u8))
        {
            throw new InvalidDataException($"The SCP image has no track where its table puts entry {entry}, so it is damaged or cut short.");
        }

        long flux = 0;
        for (int revolution = 0; revolution < Revolutions; revolution++)
        {
            long length = Field(entry, revolution, 1) * 2L;
            flux += length;
            if (offset + Field(entry, revolution, 2) + length > _image.Length)
            {
                throw new InvalidDataException($"The SCP image's track at entry {entry} runs past its end, so it is cut short.");
            }
        }

        return flux;
    }
}
