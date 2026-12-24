// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  Reads an Apple II <c>.nib</c> image, a 5.25-inch disk's tracks as the bytes that a program reads from the Disk II's
///  data latch, into a disk of bits. It is only read: a changed disk saves in another format.
/// </summary>
/// <remarks>
///  <para>
///   The format has no specification and no header. An image is 35 tracks, 6,656 bytes each, with nothing between them.
///   Each byte is a disk byte ("nibble"), which has bit 7 set, since the latch is full only then
///   (<c>docs/DiskII.md</c>).
///  </para>
///  <para>
///   Two things of the disk are not in it, and are put back here by inference. A self-sync byte is <c>$FF</c> with one or two
///   0 bits after it, which the latch drops, so it reads as any other <c>$FF</c>. A run of three or more
///   <c>$FF</c> outside the address and data fields is taken to be self-sync: ten bits each, or nine on a track with
///   the address marks of 13 sectors, whose sequencer can't read two 0s in a row. And a track is shorter than 6,656
///   bytes, so one read straight from a disk goes past where it began. Where the end repeats the beginning, with a whole
///   address field or a part of a sector's data, the track is cut to one turn. A track without the repeat keeps all its
///   bytes.
///  </para>
///  <para>
///   A byte without bit 7 did not come from a disk, and is left out. A track of nothing else is unformatted.
///  </para>
/// </remarks>
public static class NibImage
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "NIB";

    /// <summary>
    ///  The bytes of a track.
    /// </summary>
    public const int TrackLength = 6656;

    private const int Tracks = 35;

    /// <summary>
    ///  The length of an image.
    /// </summary>
    public const int Length = Tracks * TrackLength;

    // The mark, then four values in 4-and-4.
    private const int AddressField = 3 + 8;

    // The mark, then the nibbles of 6-and-2 with their checksum, or of 5-and-3.
    private const int DataField = 3 + 343;
    private const int ThirteenSectorDataField = 3 + 411;

    // The least $FFs in a row taken to be self-sync.
    private const int SyncRun = 3;

    // Fewer nibbles than any formatted track has.
    private const int ShortestTurn = 5000;

    private const byte SixteenSectorMark = 0x96;
    private const byte ThirteenSectorMark = 0xB5;
    private const byte DataMark = 0xAD;

    // What every field starts with. A third byte says which kind it is.
    private static ReadOnlySpan<byte> Mark => [0xD5, 0xAA];

    /// <summary>
    ///  Gets whether bytes are a NIB image: its size, mostly disk bytes, and a field's mark among them.
    /// </summary>
    /// <param name="image">The bytes.</param>
    /// <returns>Whether they are.</returns>
    public static bool IsNib(ReadOnlySpan<byte> image)
    {
        if (image.Length != Length || image.IndexOf(Mark) < 0) { return false; }
        int disk = 0;
        foreach (byte value in image) { disk += value >> 7; }
        return disk > Length / 2;
    }

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The disk, unlocked, as the image has no lock.</returns>
    /// <exception cref="InvalidDataException">The image is of another length, or has no disk bytes.</exception>
    public static WozDisk Read(ReadOnlySpan<byte> image)
    {
        if (image.Length != Length)
        {
            throw new InvalidDataException($"A NIB image has {Length:N0} bytes, 35 tracks of 6,656; this one has {image.Length:N0}.");
        }

        WozDisk disk = WozDisk.CreateBlank();
        bool isFormatted = false;
        for (int track = 0; track < Tracks; track++)
        {
            ReadOnlySpan<byte> nibbles = Nibbles(image.Slice(track * TrackLength, TrackLength));
            if (nibbles.IsEmpty) { continue; }
            isFormatted = true;
            bool isThirteen = HasMark(nibbles, ThirteenSectorMark) && !HasMark(nibbles, SixteenSectorMark);
            (byte[] bits, int count) = Pack(nibbles[..Turn(nibbles, isThirteen)], isThirteen);
            int quarter = track * 4;
            disk.SetTrack(quarter, bits, count);

            // The head reads a track from a quarter track to either side, as in a WOZ.
            if (quarter != 0) { disk.MapTrack(quarter - 1, quarter); }
            disk.MapTrack(quarter + 1, quarter);
        }

        if (!isFormatted) { throw new InvalidDataException("The image has no disk bytes, so it is not a NIB image."); }
        disk.MarkSaved();
        return disk;
    }

    private static byte[] Nibbles(ReadOnlySpan<byte> track)
    {
        List<byte> nibbles = [with(track.Length)];
        foreach (byte value in track)
        {
            if (value >= 0x80) { nibbles.Add(value); }
        }

        return [.. nibbles];
    }

    // How many of the nibbles are one turn of the disk. The end is the beginning again when all of it matches, with an
    // address field in it, since each of those is on a track once. Without one there, a data field's mark tells it, or a
    // sector's data that ends where it should. The rest of a gap says nothing, and can stay: it only makes the gap longer.
    private static int Turn(ReadOnlySpan<byte> nibbles, bool isThirteen)
    {
        int turn = Turn(nibbles, static (_, rest) => HasAddressField(rest));
        return turn != nibbles.Length
            ? turn
            : Turn(nibbles, (turn, rest) => HasMark(rest, DataMark) || DataAcrossEnd(turn, isThirteen) != 0);
    }

    private static int Turn(ReadOnlySpan<byte> nibbles, Func<ReadOnlySpan<byte>, ReadOnlySpan<byte>, bool> tells)
    {
        for (int turn = nibbles.Length - AddressField; turn >= ShortestTurn; turn--)
        {
            ReadOnlySpan<byte> rest = nibbles[turn..];
            if (nibbles.StartsWith(rest) && tells(nibbles[..turn], rest)) { return turn; }
        }

        return nibbles.Length;
    }

    // How many nibbles at the beginning are the rest of a data field that starts before the end of a turn, or 0 when there is
    // none that has the two bytes that end it in their place. Its mark can go across the end too.
    private static int DataAcrossEnd(ReadOnlySpan<byte> turn, bool isThirteen)
    {
        int length = isThirteen ? ThirteenSectorDataField : DataField;
        if (turn.Length < length) { return 0; }
        for (int start = turn.Length - 1; start > turn.Length - length; start--)
        {
            bool isData = At(turn, start) == Mark[0] && At(turn, start + 1) == Mark[1] && At(turn, start + 2) == DataMark;
            if (!isData) { continue; }
            int end = start + length;
            return At(turn, end) == 0xDE && At(turn, end + 1) == 0xAA ? end - turn.Length : 0;
        }

        return 0;

        static byte At(ReadOnlySpan<byte> turn, int index) => turn[index % turn.Length];
    }

    // An address field that is whole.
    private static bool HasAddressField(ReadOnlySpan<byte> nibbles) =>
        HasMark(nibbles[..^(AddressField - 3)], SixteenSectorMark) || HasMark(nibbles[..^(AddressField - 3)], ThirteenSectorMark);

    private static bool HasMark(ReadOnlySpan<byte> nibbles, byte third)
    {
        for (int index = 0; index + 3 <= nibbles.Length; index++)
        {
            if (IsMark(nibbles, index, third)) { return true; }
        }

        return false;
    }

    private static (byte[] Bits, int Count) Pack(ReadOnlySpan<byte> nibbles, bool isThirteen)
    {
        byte[] bits = new byte[nibbles.Length * 10 / 8 + 1];
        DiskBitWriter writer = new(bits);

        // The first bytes can be the rest of a field that starts at the end, which has no self-sync either.
        int rest = DataAcrossEnd(nibbles, isThirteen);
        foreach (byte value in nibbles[..rest]) { writer.Byte(value); }
        for (int index = rest; index < nibbles.Length;)
        {
            int field = Field(nibbles, index, isThirteen);
            if (field != 0)
            {
                field = Math.Min(field, nibbles.Length - index);
                foreach (byte value in nibbles.Slice(index, field)) { writer.Byte(value); }
                index += field;
                continue;
            }

            int run = nibbles[index..].IndexOfAnyExcept((byte)0xFF);
            if (run < 0) { run = nibbles.Length - index; }

            // A run at the end goes on at the beginning.
            int whole = index + run == nibbles.Length || index == 0 ? run + AcrossEnd(nibbles, index) : run;
            if (run != 0 && whole >= SyncRun)
            {
                for (int count = 0; count < run; count++)
                {
                    if (isThirteen) { writer.Sync9(); }
                    else { writer.Sync(); }
                }

                index += run;
                continue;
            }

            writer.Byte(nibbles[index++]);
        }

        int length = writer.Position;
        return (bits[..((length + 7) / 8)], length);
    }

    // The $FFs of a run on the other side of the end of the track: at the beginning, or for a run that is there, at the end.
    private static int AcrossEnd(ReadOnlySpan<byte> nibbles, int index)
    {
        int other = index == 0
            ? nibbles.Length - 1 - nibbles.LastIndexOfAnyExcept((byte)0xFF)
            : nibbles.IndexOfAnyExcept((byte)0xFF);

        return Math.Max(other, 0);
    }

    // The length of the address or data field that starts here, or 0.
    private static int Field(ReadOnlySpan<byte> nibbles, int index, bool isThirteen)
    {
        if (IsMark(nibbles, index, DataMark)) { return isThirteen ? ThirteenSectorDataField : DataField; }
        return IsMark(nibbles, index, isThirteen ? ThirteenSectorMark : SixteenSectorMark) ? AddressField : 0;
    }

    private static bool IsMark(ReadOnlySpan<byte> nibbles, int index, byte third) =>
        index + 2 < nibbles.Length && nibbles[index..].StartsWith(Mark) && nibbles[index + 2] == third;
}
