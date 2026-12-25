// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Media.Commodore;

/// <summary>
///  Reads flux captures of a Commodore 5¼-inch disk, a 2040's, 4040's, 1541's or 1571's, as the cells of its tracks.
/// </summary>
/// <remarks>
///  <para>
///   A track is written in one of four speed zones, whose cells are 4, 3.75, 3.5 or 3.25 µs. DOS has each track in its own; a protected
///   one can be in another. So a track is read in its usual zone, and when no sectors are found there, in the zone that the times
///   between its transitions fit best.
///  </para>
/// </remarks>
internal static class CommodoreFlux
{
    private const double Turn = FluxDisk.Revolution300;
    private const int Zones = 4;

    // The drive steps half tracks.
    private const int QuarterTracks = CommodoreDisk.Positions * 2;

    // Transitions enough to tell a zone by.
    private const int TellingTransitions = 20_000;

    // A track of the highest zone has 21 sectors.
    private const int MostSectors = 21;

    /// <summary>
    ///  Reads an image as a disk.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="format">Its format, one that <see cref="FluxImage.IsFormat"/> has.</param>
    /// <param name="leftOut">Receives what the image has that the disk doesn't, a sentence each, or null.</param>
    /// <returns>The disk, or null when the image is of another kind.</returns>
    /// <exception cref="InvalidDataException">The image is damaged, or not in the format.</exception>
    internal static CommodoreDisk? Read(byte[] image, string format, List<string>? leftOut = null)
    {
        CommodoreDisk? disk = Read(
            FluxImage.Captures(image, format),
            mayHaveHalves: format == ScpImage.Name && ScpImage.Read(image) is { Heads: 0, DiskType: 0 },
            leftOut);

        disk?.IsWriteProtected = format == "A2R" && A2rImage.Read(image).IsWriteProtected;
        disk?.MarkSaved();
        return disk;
    }

    /// <summary>
    ///  Reads captures as a disk.
    /// </summary>
    /// <param name="captures">The captures, any number of each track.</param>
    /// <param name="mayHaveHalves">
    ///  Whether what is given as side 1 can be the half tracks, as in an SCP image of the type of a 1541's disk that says nothing of
    ///  its heads.
    /// </param>
    /// <param name="leftOut">Receives what the captures have that the disk doesn't, or null.</param>
    /// <returns>The disk, or null when the captures are of another kind of disk.</returns>
    internal static CommodoreDisk? Read(IReadOnlyList<FluxCapture> captures, bool mayHaveHalves = false, List<string>? leftOut = null)
    {
        FluxCapture[] fronts = [.. captures.Where(capture => capture.Side == 0)];
        FluxCapture[] backs = [.. captures.Where(capture => capture.Side == 1)];
        if (FluxSide<(DiskTrack, int)>.Read(fronts, Front, QuarterTracks) is not { } front)
        {
            return null;
        }

        // A 1571's second side names its tracks from 36. A disk turned over in a 1541 goes the other way there, so nothing reads.
        FluxSide<(DiskTrack, int)>? back = null;
        if (backs.GroupBy(capture => capture.Cylinder).Any(IsBack))
        {
            back = FluxSide<(DiskTrack, int)>.Read(backs, Back, QuarterTracks, front.Step);
        }
        else if (backs.Length != 0 && mayHaveHalves && front.Step == 1)
        {
            FluxCapture[] all = [.. fronts, .. backs.Select(Half)];
            front = FluxSide<(DiskTrack, int)>.Read(all, Front, QuarterTracks, front.Step) ?? front;
            if (!front.Tracks.Keys.Any(quarter => quarter % 4 != 0))
            {
                leftOut?.Add("Captures that are of half tracks or of side 1, the image not saying which, and that have nothing to read as either.");
            }
        }
        else if (backs.Length != 0)
        {
            leftOut?.Add("Side 1 of the disk, which has no sectors that a 1571 reads. A disk that is turned over to use is captured so too.");
        }

        CommodoreDisk disk = new();
        Fill(disk, front, number: 0, leftOut);
        if (back is not null) { Fill(disk.AttachBack(), back, number: 1, leftOut); }
        disk.MarkSaved();
        return disk;

        static ((DiskTrack, int), int)? Front(IEnumerable<FluxCapture> place, int track) => Track(place, track + 1, side: 0);
        static ((DiskTrack, int), int)? Back(IEnumerable<FluxCapture> place, int track) => Track(place, track + 1, side: 1);
        static FluxCapture Half(FluxCapture capture) => capture with
        {
            Side = 0,
            QuarterTrack = (capture.Cylinder * 4) + 2
        };

        bool IsBack(IGrouping<int, FluxCapture> place)
        {
            int cylinder = place.Key / front.Step;
            return place.Key % front.Step == 0
                && cylinder < GcrLayout.Tracks
                && Back(place, cylinder) is (_, > 0);
        }
    }

    private static void Fill(CommodoreDisk disk, FluxSide<(DiskTrack Cells, int Zone)> side, int number, List<string>? leftOut)
    {
        foreach ((int quarter, (DiskTrack cells, int zone)) in side.Tracks)
        {
            if (quarter % 2 != 0) { continue; }
            byte[] bytes = Whole(cells);
            disk.SetTrack(quarter / 2, bytes, bytes.Length * 8, zone);
        }

        int[] lost = [.. side.Lost.Select(track => track + 1)];
        if (lost.Length != 0)
        {
            leftOut?.Add($"Side {number} of tracks {string.Join(", ", lost)}, which read differently each turn, as one that was never written does.");
        }
    }

    // A track of the disk, by its number on its side from 1, with the zone it is in and the sectors that read.
    private static ((DiskTrack Cells, int Zone) Track, int Sectors)? Track(IEnumerable<FluxCapture> captures, int track, int side)
    {
        int usual = GcrLayout.Zone(track);
        (DiskTrack Bits, int Sectors, bool)? read = In(usual);
        if (read is not { Sectors: > 0 } && Fitting(captures.First()) is int zone && zone != usual)
        {
            read = In(zone) ?? read;
        }

        if (read is not { } found) { return null; }

        // The length says the zone, as the reader follows a track's cells some way from what they were taken for.
        int length = found.Bits.BitCount;
        return ((found.Bits, Enumerable.Range(0, Zones).MinBy(each => Math.Abs(GcrLayout.TrackBits(each) - length))), found.Sectors);

        (DiskTrack Bits, int Sectors, bool)? In(int zone) => FluxRevolution.Best(
            captures,
            Cell(zone) / Turn,
            [FluxDisk.Revolution360, Turn],
            GcrLayout.SectorsOn(track, CommodoreDos.Dos1),
            bits => Count(bits, track, side));
    }

    // DOS 1 has a sector more than DOS 2 on some tracks.
    private static int Count(DiskTrack bits, int track, int side)
    {
        byte[] sectors = new byte[MostSectors * GcrLayout.SectorSize];
        return GcrLayout.ReadTrack(bits.Bits, bits.BitCount, track, sectors, CommodoreDos.Dos1, side).Count(found => found);
    }

    private static double Cell(int zone) => 4000 - (250 * zone);

    // The zone that the times between a capture's transitions are nearest to whole cells of.
    private static int Fitting(FluxCapture capture)
    {
        int[] intervals = capture.Intervals();
        double[] turns = FluxRevolution.TurnOf(capture) is { } turn ? [turn] : [Turn, FluxDisk.Revolution360];
        return Enumerable.Range(0, Zones).MinBy(zone => turns.Min(turn => Misfit(zone, capture.TickNanoseconds * Turn / turn)));

        double Misfit(int zone, double scale) => intervals.Take(TellingTransitions).Sum(interval => Off(interval * scale / Cell(zone)));

        // Group code has one to three cells between transitions.
        static double Off(double cells) => cells is > 0.5 and < 3.5 ? Math.Abs(cells - Math.Round(cells)) : 0;
    }

    // A disk's track is whole bytes. A sync can be a few cells longer, and a track without one loses what is left over.
    private static byte[] Whole(DiskTrack track)
    {
        int count = track.BitCount;
        int more = (8 - (count % 8)) % 8;
        (int longest, int end) = (0, 0);
        for (int at = 0, ones = 0; at < count; at++)
        {
            ones = IsOne(at) ? ones + 1 : 0;
            if (ones > longest) { (longest, end) = (ones, at + 1); }
        }

        if (longest < 10) { return track.Bits[..(count / 8)].ToArray(); }
        byte[] whole = new byte[(count + more) / 8];
        for (int at = 0; at < count + more; at++)
        {
            bool isOne = at < end ? IsOne(at) : at < end + more || IsOne(at - more);
            if (isOne) { whole[at >> 3] |= (byte)(0x80 >> (at & 7)); }
        }

        return whole;

        bool IsOne(int at) => (track.Bits[at >> 3] & (0x80 >> (at & 7))) != 0;
    }
}
