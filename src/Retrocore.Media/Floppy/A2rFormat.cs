// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  Reads an Applesauce A2R flux image (<see cref="A2rImage"/>) of a soft-sectored disk as the sectors a Western
///  Digital controller reads from it (<see cref="FluxDecoder"/>), in FM, MFM or both.
/// </summary>
/// <remarks>
///  <para>
///   Each track's captures are decoded in FM at 4 and 2 microsecond cells and MFM at 2 and 1, which cover 5¼- and
///   8-inch disks in both densities and high-density disks in MFM. A track's sectors are its revolutions' together:
///   a sector is one copy a revolution read, matched to the others by its ID and its place on the track; the first
///   copy whose data CRC matched is taken, and when none did, the copy most revolutions agree on, the first read on a
///   tie, which reads with a CRC error. An ID field that never read with a good CRC, or that no data field followed,
///   is left out and counted (<see cref="A2rTrack"/>).
///  </para>
///  <para>
///   A drive stepped in quarter tracks gives each whole track's captures at a location that is a multiple of four;
///   captures between tracks are skipped. Other drives give the track times two plus the side ("RWCP Chunk",
///   Location). A disk is read, not written back: no image keeps flux, so a changed disk saves in another format.
///  </para>
/// </remarks>
public static class A2rFormat
{
    // A revolution in nanoseconds at 300 rpm, or 360 for an 8-inch drive, when nothing else gives one.
    private const double NominalRevolution = 200_000_000;
    private const double EightInchRevolution = 166_666_667;

    // Reads of a mark closer than this, in nanoseconds, are one read.
    private const double SameMark = 1_000_000;

    // How close two copies of a sector are on the track, in revolutions.
    private const double SamePlace = 0.02;

    private static readonly (double Cell, bool DoubleDensity)[] s_passes = [(4000, false), (2000, false), (2000, true), (1000, true)];

    /// <summary>
    ///  Reads an image as a disk.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image is not A2R 2 or 3.</exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image) => Decode(image).Disk;

    /// <summary>
    ///  Reads an image as a disk, with what each track held.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The disk and its tracks.</returns>
    /// <exception cref="InvalidDataException">The image is not A2R 2 or 3.</exception>
    public static (FloppyDisk Disk, IReadOnlyList<A2rTrack> Tracks) Decode(ReadOnlySpan<byte> image)
    {
        A2rImage a2r = A2rImage.Read(image);
        FloppyDisk disk = new();
        List<A2rTrack> tracks = [];
        foreach (IGrouping<(int Cylinder, int Side), A2rCapture> track in a2r.Captures
            .Where(capture => !a2r.QuarterTracks || capture.Location % 4 == 0)
            .GroupBy(capture => a2r.QuarterTracks ? (capture.Location / 4, 0) : (capture.Location >> 1, capture.Location & 1))
            .OrderBy(group => group.Key))
        {
            List<A2rSectorCopies> sectors = Merge(a2r, track);
            if (sectors.Count == 0 || track.Key.Cylinder >= FloppyDisk.MaximumCylinders) { continue; }

            int crcErrors = 0, idErrors = 0, missing = 0, added = 0;
            List<double> lost = [];
            foreach (A2rSectorCopies copies in sectors.OrderBy(copies => copies.Place))
            {
                if (copies.Best() is not { } best)
                {
                    // A misread ID where another revolution read the sector is no loss, and copies misread differently
                    // at one place are one field.
                    if (sectors.Any(other => other.Best() is not null && Distance(other.Place, copies.Place) < SamePlace)
                        || lost.Any(place => Distance(place, copies.Place) < SamePlace))
                    {
                        continue;
                    }

                    lost.Add(copies.Place);
                    if (sectors.All(other => Distance(other.Place, copies.Place) >= SamePlace || other.All(copy => copy.IdCrcError)))
                    {
                        idErrors++;
                    }
                    else
                    {
                        missing++;
                    }

                    continue;
                }

                FloppySector sector = new(best.Track, best.Side, best.Sector, best.Data, best.DoubleDensity, best.DataAddressMark)
                {
                    CrcError = best.DataCrcError,
                };

                if (!DmkFormat.Fits([.. disk.Track(track.Key.Cylinder, track.Key.Side), sector])) { break; }
                disk.Add(track.Key.Cylinder, track.Key.Side, sector);
                added++;
                if (best.DataCrcError) { crcErrors++; }
            }

            tracks.Add(new(track.Key.Cylinder, track.Key.Side, added, crcErrors, idErrors, missing));
        }

        disk.IsWriteProtected = a2r.IsWriteProtected;
        return (disk, tracks);
    }

    // Every capture's sectors, each decoding pass's, as copies of the track's sectors: a copy joins the sector with its
    // ID at its place on the track, measured from the index, once its capture's start is aligned with the first
    // capture's.
    private static List<A2rSectorCopies> Merge(A2rImage a2r, IEnumerable<A2rCapture> captures)
    {
        List<A2rSectorCopies> sectors = [];
        foreach (A2rCapture capture in captures)
        {
            double tick = capture.TickPicoseconds / 1000.0;

            // A solved track is one revolution that loops on itself, so it is read twice over, and a field across the
            // loop's seam is read whole.
            bool solved = capture.Type == A2rCaptureType.Solved;
            int[] intervals = solved ? [.. capture.Intervals, .. capture.Intervals] : capture.Intervals;
            List<FluxSector> found = [];
            foreach ((double cell, bool doubleDensity) in s_passes)
            {
                found.AddRange(FluxDecoder.Decode(intervals, tick, cell, doubleDensity));
            }

            double revolution = solved && capture.RevolutionTicks is { } loop ? loop * tick : Revolution(a2r, capture, found, tick);
            if (solved)
            {
                // Each sector once: the read whose ID mark ends in the revolution from half a loop on.
                found = [.. found.Where(sector => sector.Time >= revolution / 2 && sector.Time < revolution * 1.5)];
            }

            if (found.Count == 0) { continue; }
            double offset = sectors.Count == 0 ? Index(a2r, capture, revolution, tick) : Offset(sectors, found, revolution);
            foreach (FluxSector sector in found)
            {
                double place = Wrap((sector.Time / revolution) - offset);
                A2rSectorCopies? copies = sectors.FirstOrDefault(copies => copies.Matches(sector) && Distance(copies.Place, place) < SamePlace);
                if (copies is null)
                {
                    copies = new(place);
                    sectors.Add(copies);
                }

                copies.Add(sector);
            }
        }

        return sectors;
    }

    // How far a capture's start is from the index, in revolutions: the median difference between where this capture
    // read each sector whose ID is at one place on the track so far and that place, each revolution's read counting,
    // so a capture that did not start at the index still lines up.
    private static double Offset(List<A2rSectorCopies> sectors, List<FluxSector> found, double revolution)
    {
        List<double> differences = [];
        foreach (A2rSectorCopies copies in sectors)
        {
            if (sectors.Count(other => other.SameId(copies)) != 1) { continue; }
            foreach (FluxSector match in found.Where(copies.Matches))
            {
                differences.Add(Wrap((match.Time / revolution) - copies.Place));
            }
        }

        if (differences.Count == 0) { return 0; }

        // Differences near 0 and 1 are the same; measure them around the first.
        double first = differences[0];
        List<double> around = [.. differences.Select(difference => first + Signed(difference - first)).Order()];
        return Wrap(around[around.Count / 2]);
    }

    // A capture's revolution in nanoseconds: the median time between reads of the same ID with a good ID CRC, which the
    // flux itself measures (reads under a millisecond apart are one mark that two decoding passes found); else the loop
    // point version 2 gives; else the spacing of two index pulses; else the drive's speed. An index time alone is not a
    // revolution: it is measured from the capture's start, which need not be at the index ("RWCP Chunk", Index
    // Signals).
    private static double Revolution(A2rImage a2r, A2rCapture capture, List<FluxSector> found, double tick)
    {
        List<double> spans = [];
        foreach (IGrouping<(byte, byte, byte, byte, bool), FluxSector> id in found
            .Where(sector => !sector.IdCrcError)
            .GroupBy(sector => (sector.Track, sector.Side, sector.Sector, sector.SizeCode, sector.DoubleDensity)))
        {
            double[] times = [.. id.Select(sector => sector.Time).Order()];
            for (int at = 1; at < times.Length; at++)
            {
                double span = times[at] - times[at - 1];
                if (span >= SameMark) { spans.Add(span); }
            }
        }

        if (spans.Count != 0)
        {
            spans.Sort();
            return spans[spans.Count / 2];
        }

        if (capture.RevolutionTicks is { } given) { return given * tick; }
        uint[] index = capture.IndexTicks;
        if (a2r.HardSectors == 0 && index.Length >= 2 && index[1] > index[0])
        {
            return ((double)index[1] - index[0]) * tick;
        }

        return Nominal(a2r);
    }

    // Where the index is in the first capture of a track, in revolutions, so the track's sectors are in order from it:
    // version 3's first index time, which is measured from the capture's start; 0 for version 2's captures, which
    // start at the index, for a capture with no index time, and for a hard-sectored disk, whose index times this
    // reader does not use.
    private static double Index(A2rImage a2r, A2rCapture capture, double revolution, double tick) =>
        a2r.HardSectors == 0 && capture.IndexTicks.Length != 0 ? Wrap(capture.IndexTicks[0] * tick / revolution) : 0;

    private static double Nominal(A2rImage a2r) => a2r.DriveType == 6 ? EightInchRevolution : NominalRevolution;

    private static double Wrap(double place) => place - Math.Floor(place);

    private static double Signed(double difference) => difference - Math.Round(difference);

    private static double Distance(double first, double second) => Math.Abs(Signed(first - second));
}