// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Commodore;

/// <summary>
///  Reads a NIB image of a 1541's disk (<c>.nib</c>, or packed as an <see cref="NbzFormat"/>), the bytes that the
///  drive's head read from each track in more than one turn of the disk. An Apple II's <c>.nib</c> is another format.
/// </summary>
/// <remarks>
///  <para>
///   The file is a 256-byte header and 8,192 bytes for each track. The header starts <c>MNIB-1541-RAW</c> and a version,
///   and from <c>$10</c> has two bytes for each track: twice its number, so that an odd one is a half-track, and its
///   density, whose low two bits are the speed zone and whose bit 6 marks a track that has no sync.
///  </para>
///  <para>
///   Nothing in the file says how long a track is. It is as long as the distance at which its bytes repeat, near what a
///   turn of 200 ms holds at its speed. A sync has no whole number of bytes, so two turns' bytes can be out of step
///   after one, and the longest stretch in step decides, among the distances at which the most sectors' headers meet
///   themselves.
///  </para>
/// </remarks>
internal static class NibFormat
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    internal const string Name = "1541 NIB";

    /// <summary>
    ///  The length of the largest image: one with every half-track.
    /// </summary>
    internal const int MaximumLength = HeaderSize + (CommodoreDisk.Positions * TrackSize);

    private const int HeaderSize = 256;
    private const int TrackSize = 8192;
    private const int Entries = 0x10;
    private const byte NoSync = 0x40;

    // The turns are in step for at least this many bytes, a header block and most of a data block's start.
    private const int FewestInStep = 64;

    // What a byte that differs takes from a stretch in step, so that a few misread ones do not end it.
    private const int Miss = 4;

    // A header block's first byte, which is $08 in group code, and the bytes that hold its mark, checksum, sector and track.
    private const byte HeaderMark = 0x52;
    private const int HeaderStart = 5;

    // How far, in bytes, a header can be from itself a turn later and still count as meeting it, as syncs of other lengths
    // put the turns out of step.
    private const int OutOfStep = 4;

    // More headers than two turns of any track have.
    private const int MostHeaders = 64;

    /// <summary>
    ///  Gets what the file starts with.
    /// </summary>
    internal static ReadOnlySpan<byte> Signature => "MNIB-1541-RAW"u8;

    /// <summary>
    ///  Gets whether a file is a NIB image of a 1541's disk.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>True when it is.</returns>
    internal static bool IsNib(ReadOnlySpan<byte> image) => image.StartsWith(Signature);

    /// <summary>
    ///  Gets the format of a file that is a NIB image, packed or not.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns><see cref="Name"/>, <see cref="NbzFormat.Name"/>, or null for any other file.</returns>
    internal static string? FormatOf(ReadOnlySpan<byte> image) => IsNib(image) ? Name : NbzFormat.IsNbz(image) ? NbzFormat.Name : null;

    /// <summary>
    ///  Reads a disk.
    /// </summary>
    /// <param name="image">The file's bytes, packed or not.</param>
    /// <param name="notes">A sentence for each track with syncs whose length the image does not show.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The file is not a NIB image, or is damaged.</exception>
    internal static CommodoreDisk Read(ReadOnlySpan<byte> image, out IReadOnlyList<string> notes)
    {
        if (!IsNib(image)) { image = NbzFormat.Read(image); }
        int tracks = (image.Length - HeaderSize) / TrackSize;
        if (tracks is < 1 or > CommodoreDisk.Positions || (image.Length - HeaderSize) % TrackSize != 0)
        {
            throw new InvalidDataException("The NIB image of a 1541's disk is not whole.");
        }

        CommodoreDisk disk = new();
        List<string> unclear = [];
        for (int index = 0; index < tracks; index++)
        {
            int position = image[Entries + (index * 2)] - 2;
            byte density = image[Entries + (index * 2) + 1];
            if (position is < 0 or >= CommodoreDisk.Positions || disk.BitCount(position) != 0)
            {
                throw new InvalidDataException($"The NIB image's track {index + 1} has no place on a 1541's disk.");
            }

            // A track that was never written reads as zeros, or as noise with no sync.
            ReadOnlySpan<byte> read = image.Slice(HeaderSize + (index * TrackSize), TrackSize);
            if (!read.ContainsAnyExcept((byte)0)) { continue; }

            int zone = density & 3;
            int nominal = GcrLayout.TrackBits(zone) / 8;
            if ((density & NoSync) != 0)
            {
                disk.SetTrack(position, read[..nominal], nominal * 8, zone);
                continue;
            }

            (int start, int length) = Turn(read, nominal);
            if (length == 0)
            {
                length = nominal;
                string half = position % 2 == 0 ? "" : ".5";
                unclear.Add($"Track {(position / 2) + 1}{half} does not repeat in the image, so it is given the usual length.");
            }

            disk.SetTrack(position, read.Slice(start, length), length * 8, zone);
        }

        disk.MarkSaved();
        notes = unclear;
        return disk;
    }

    // Finds one turn of a track: where its bytes and those a turn later are longest in step. The length is 0 when they
    // never are.
    private static (int Start, int Length) Turn(ReadOnlySpan<byte> read, int nominal)
    {
        // A drive's speed is seldom far from the usual, and a header can be misread.
        int[] agreement = Agreement(read);
        (int Start, int Length) turn = Turn(read, nominal, nominal / 25, agreement);
        if (turn.Length == 0) { turn = Turn(read, nominal, nominal / 8, agreement); }
        return turn.Length != 0 ? turn : Turn(read, nominal, nominal / 25, new int[TrackSize]);
    }

    private static (int Start, int Length) Turn(ReadOnlySpan<byte> read, int nominal, int range, int[] agreement)
    {
        int agreed = 0;
        int best = FewestInStep - 1;
        (int Start, int Length) turn = (0, 0);

        // The nearest to the usual length first, which is the one to take of those that are as good.
        for (int away = 0; away <= range; away++)
        {
            Try(read, nominal + away);
            if (away != 0) { Try(read, nominal - away); }
        }

        return turn;

        void Try(ReadOnlySpan<byte> read, int length)
        {
            if (length >= read.Length || agreement[length] < agreed) { return; }
            int least = agreement[length] == agreed ? best : FewestInStep - 1;
            int score = 0;
            int start = 0;
            for (int index = 0; index + length < read.Length; index++)
            {
                if (read[index] != read[index + length])
                {
                    score = Math.Max(score - Miss, 0);
                    continue;
                }

                if (score++ == 0) { start = index; }
                if (score <= least) { continue; }
                least = score;
                best = score;
                agreed = agreement[length];
                turn = (start, length);
            }

            // Nothing is more in step than all of it, though a shorter turn leaves more of it to be, as on a track that is the
            // same byte throughout.
            if (turn == (0, length) && best == read.Length - length) { best = int.MaxValue; }
        }
    }

    // Counts, for each length that a turn could have, the headers that meet themselves a turn later, less those that do
    // not. Sectors with the same data are in step a sector out too, but their headers differ.
    private static int[] Agreement(ReadOnlySpan<byte> read)
    {
        List<int> headers = [];
        for (int index = 1; index + HeaderStart <= read.Length; index++)
        {
            if (read[index - 1] == 0xFF && read[index] == HeaderMark) { headers.Add(index); }
        }

        // A track with so many has no sectors, and says nothing of its length this way.
        if (headers.Count > MostHeaders) { return new int[TrackSize]; }

        int[] agreement = new int[TrackSize];
        for (int first = 0; first < headers.Count; first++)
        {
            // Every header that meets itself counts one for the turn. One that does not counts one against it, unless a turn
            // this long can put its second copy past the end of what was read.
            int longest = TrackSize - headers[first] - HeaderStart - OutOfStep;
            for (int length = 0; length < longest; length++) { agreement[length]--; }

            for (int second = first + 1; second < headers.Count; second++)
            {
                ReadOnlySpan<byte> header = read.Slice(headers[first], HeaderStart);
                if (!header.SequenceEqual(read.Slice(headers[second], HeaderStart))) { continue; }
                int apart = headers[second] - headers[first];
                for (int length = Math.Max(apart - OutOfStep, 0); length <= Math.Min(apart + OutOfStep, TrackSize - 1); length++)
                {
                    agreement[length] += length < longest ? 2 : 1;
                }
            }
        }

        return agreement;
    }
}
