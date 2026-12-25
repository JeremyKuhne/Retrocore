// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  Makes a soft-sectored disk of flux captures: the sectors that a Western Digital controller reads from them
///  (<see cref="FluxDecoder"/>), in FM, MFM or both.
/// </summary>
/// <remarks>
///  <para>
///   Each track's captures are decoded in FM at 4 and 2 microsecond cells and MFM at 2 and 1, which cover 5¼- and
///   8-inch disks in both densities and high-density disks in MFM. A drive that turns at 360 rpm, as a 1.2 MB one
///   does, reads the cells of a disk recorded at 300 in 5/6 of their time, so its captures are decoded at those too.
///   Of the passes in one density, the one that reads the most ID fields with good CRCs is kept. A track's sectors are
///   its revolutions' together: a sector is one copy a revolution read, matched to the others by its ID and its place
///   on the track; the first copy whose data CRC matched is taken, and when none did, the copy most revolutions agree
///   on, the first read on a tie, which reads with a CRC error. An ID field that never read with a good CRC, or that
///   no data field followed, is left out and counted (<see cref="FluxTrack"/>), but for one in a density that no
///   sector of the track reads in when others read in the other: that is the other's data looking like a mark.
///  </para>
///  <para>
///   A drive of 80 tracks steps twice for each track of a 40-track disk, so the disk's track 1 is where it reads its
///   own track 2. A disk whose ID fields say so is read as one of 40 tracks, from every other track of the drive.
///  </para>
/// </remarks>
internal static class FluxDisk
{
    /// <summary>
    ///  A revolution at 300 rpm, in nanoseconds.
    /// </summary>
    internal const double Revolution300 = 200_000_000;

    /// <summary>
    ///  A revolution at 360 rpm, in nanoseconds, as an 8-inch drive turns.
    /// </summary>
    internal const double Revolution360 = 166_666_667;

    // Reads of a mark closer than this, in nanoseconds, are one read.
    private const double SameMark = 1_000_000;

    // How close two copies of a sector are on the track, in revolutions.
    private const double SamePlace = 0.02;

    // A revolution shorter than this is a 360 rpm drive's.
    private const double FastRevolution = 183_000_000;

    // The fewest tracks that show that a drive stepped twice for each of the disk's.
    private const int FewestDoubleSteps = 3;

    // With cells of 2 microseconds in FM and 1 in MFM, most intervals are shorter than this, and with cells twice as long
    // only noise is. The passes for the short cells need more of them than noise makes, and those for the long ones fewer than
    // short cells make.
    private const double ShortInterval = 3000;
    private const double MostNoise = 0.02;
    private const double LeastOfShortCells = 0.3;

    private static readonly (double Cell, bool DoubleDensity)[] s_passes = [(4000, false), (2000, false), (2000, true), (1000, true)];

    // Also for a 300 rpm disk in a 360 rpm drive.
    private static readonly (double Cell, bool DoubleDensity)[] s_fastPasses = [.. s_passes, (4000 / 1.2, false), (2000 / 1.2, true)];

    /// <summary>
    ///  Decodes captures.
    /// </summary>
    /// <param name="captures">The captures, any number of each track.</param>
    /// <param name="nominalRevolution">
    ///  The time of a revolution in nanoseconds, for a capture that nothing else gives it for.
    /// </param>
    /// <returns>
    ///  The disk, what each track held, and whether the disk's tracks are every other one of the captures'.
    /// </returns>
    internal static (FloppyDisk Disk, IReadOnlyList<FluxTrack> Tracks, bool IsDoubleStepped) Decode(IEnumerable<FluxCapture> captures, double nominalRevolution)
    {
        FloppyDisk disk = new();
        List<FluxTrack> tracks = [];
        (IReadOnlyList<(int, int, List<FluxSectorCopies>)> read, bool doubleStepped) = Copies(captures, nominalRevolution);
        foreach ((int cylinder, int side, List<FluxSectorCopies> sectors) in read)
        {
            if (sectors.Count == 0 || cylinder >= FloppyDisk.MaximumCylinders) { continue; }

            // Data in one density can look like a mark in the other, FM's being a single byte.
            HashSet<bool> densities = [.. sectors.Where(copies => copies.Best() is not null).Select(copies => copies[0].DoubleDensity)];
            if (densities.Count != 0) { sectors.RemoveAll(copies => !densities.Contains(copies[0].DoubleDensity)); }

            int crcErrors = 0, idErrors = 0, missing = 0, added = 0;
            List<double> lost = [];
            foreach (FluxSectorCopies copies in sectors.OrderBy(copies => copies.Place))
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

                if (!DmkFormat.Fits([.. disk.Track(cylinder, side), sector])) { break; }
                disk.Add(cylinder, side, sector);
                added++;
                if (best.DataCrcError) { crcErrors++; }
            }

            tracks.Add(new(cylinder, side, added, crcErrors, idErrors, missing));
        }

        return (disk, tracks, doubleStepped);
    }

    /// <summary>
    ///  Reads each track's sectors, all their copies.
    /// </summary>
    /// <param name="captures">The captures, any number of each track.</param>
    /// <param name="nominalRevolution">
    ///  The time of a revolution in nanoseconds, for a capture that nothing else gives it for.
    /// </param>
    /// <returns>
    ///  The disk's tracks, by cylinder and side, and whether they are every other one of the captures'.
    /// </returns>
    internal static (IReadOnlyList<(int Cylinder, int Side, List<FluxSectorCopies> Sectors)> Tracks, bool IsDoubleStepped) Copies(
        IEnumerable<FluxCapture> captures,
        double nominalRevolution)
    {
        List<((int Cylinder, int Side) Place, List<FluxSectorCopies> Sectors)> read =
        [
            .. captures
                .GroupBy(capture => (capture.Cylinder, capture.Side))
                .OrderBy(group => group.Key)
                .AsParallel()
                .AsOrdered()
                .Select(track => (track.Key, Merge(track, nominalRevolution)))
        ];

        bool doubleStepped = IsDoubleStepped(read);
        int step = doubleStepped ? 2 : 1;
        return (
        [
            .. read
                .Where(track => track.Place.Cylinder % step == 0)
                .Select(track => (track.Place.Cylinder / step, track.Place.Side, track.Sectors))
        ], doubleStepped);
    }

    /// <summary>
    ///  Gets whether two places on a track, in revolutions, are one.
    /// </summary>
    /// <param name="first">The one.</param>
    /// <param name="second">The other.</param>
    /// <returns>Whether they are.</returns>
    internal static bool IsSamePlace(double first, double second) => Distance(first, second) < SamePlace;

    // Whether the disk's tracks are at every other one of the drive's: most ID fields that read there say half the
    // drive's track.
    private static bool IsDoubleStepped(List<((int Cylinder, int Side) Place, List<FluxSectorCopies> Sectors)> tracks)
    {
        int halves = 0, others = 0;
        HashSet<int> cylinders = [];
        foreach (((int cylinder, _), List<FluxSectorCopies> sectors) in tracks)
        {
            if (cylinder == 0 || cylinder % 2 != 0) { continue; }
            foreach (FluxSectorCopies copies in sectors)
            {
                if (copies.Best() is not { } sector) { continue; }
                if (sector.Track == cylinder / 2)
                {
                    halves++;
                    cylinders.Add(cylinder);
                }
                else
                {
                    others++;
                }
            }
        }

        return cylinders.Count >= FewestDoubleSteps && halves > others;
    }

    // Every capture's sectors, each decoding pass's, as copies of the track's sectors: a copy joins the sector with its
    // ID at its place on the track, measured from the index, once its capture's start is aligned with the first
    // capture's.
    private static List<FluxSectorCopies> Merge(IEnumerable<FluxCapture> captures, double nominalRevolution)
    {
        List<FluxSectorCopies> sectors = [];
        foreach (FluxCapture capture in captures)
        {
            double tick = capture.TickNanoseconds;

            // A loop is one revolution, so it is read twice over, and a field across the loop's seam is read whole.
            bool loops = capture.IsLoop;
            int[] intervals = capture.Intervals();
            if (loops) { intervals = Loop(intervals, capture.RevolutionTicks); }
            double given = GivenRevolution(capture, tick) ?? nominalRevolution;
            List<FluxSector> found = Read(intervals, tick, given < FastRevolution ? s_fastPasses : s_passes);
            double revolution = loops && capture.RevolutionTicks is { } loop ? loop * tick : Revolution(found) ?? given;
            if (loops)
            {
                // Each sector once: the read whose ID mark ends in the revolution from half a loop on.
                found = [.. found.Where(sector => sector.Time >= revolution / 2 && sector.Time < revolution * 1.5)];
            }

            if (found.Count == 0) { continue; }
            double offset = sectors.Count == 0 ? Index(capture, revolution, tick) : Offset(sectors, found, revolution);
            foreach (FluxSector sector in found)
            {
                double place = Wrap((sector.Time / revolution) - offset);
                FluxSectorCopies? copies = sectors.FirstOrDefault(copies => copies.Matches(sector) && Distance(copies.Place, place) < SamePlace);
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

    /// <summary>
    ///  Gets a revolution's intervals twice over. The time from the last transition to the revolution's end goes before the
    ///  first transition of the second, which is measured from its start.
    /// </summary>
    /// <param name="intervals">The intervals.</param>
    /// <param name="revolution">The ticks of the revolution.</param>
    /// <returns>The intervals of two.</returns>
    internal static int[] Loop(int[] intervals, double? revolution)
    {
        int[] twice = [.. intervals, .. intervals];
        double rest = revolution ?? 0;
        foreach (int interval in intervals) { rest -= interval; }
        if (intervals.Length != 0 && rest > 0)
        {
            twice[intervals.Length] = (int)Math.Min(twice[intervals.Length] + rest, int.MaxValue);
        }

        return twice;
    }

    // The sectors of the pass that reads each density best: another pass, at cells near those, can misread the same marks.
    private static List<FluxSector> Read(int[] intervals, double tick, (double Cell, bool DoubleDensity)[] passes)
    {
        double limit = ShortInterval / tick;
        int shorts = 0;
        foreach (int interval in intervals)
        {
            if (interval < limit) { shorts++; }
        }

        // Noise on part of a track is mostly short, so the passes left out get their turn when the others read nothing.
        double part = (double)shorts / Math.Max(1, intervals.Length);
        List<FluxSector> sectors = Read(passes.Where(IsLikely));
        return sectors.Any(sector => !sector.IdCrcError) ? sectors : Read(passes);

        bool IsLikely((double Cell, bool DoubleDensity) pass) =>
            pass.Cell < (pass.DoubleDensity ? 1500 : 3000) ? part > MostNoise : part < LeastOfShortCells;

        List<FluxSector> Read(IEnumerable<(double Cell, bool DoubleDensity)> tried) =>
        [
            .. from pass in tried
               group FluxDecoder.Decode(intervals, tick, pass.Cell, pass.DoubleDensity) by pass.DoubleDensity into density
               from sector in density.MaxBy(sectors => (sectors.Count(sector => !sector.IdCrcError), sectors.Count)) ?? []
               select sector
        ];
    }

    // How far a capture's start is from the index, in revolutions: the median difference between where this capture
    // read each sector whose ID is at one place on the track so far and that place, each revolution's read counting,
    // so a capture that did not start at the index still lines up.
    private static double Offset(List<FluxSectorCopies> sectors, List<FluxSector> found, double revolution)
    {
        List<double> differences = [];
        foreach (FluxSectorCopies copies in sectors)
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

    // A capture's revolution in nanoseconds, as the flux itself measures it: the median time between reads of the same ID
    // with a good ID CRC (reads under a millisecond apart are one mark), or null.
    private static double? Revolution(List<FluxSector> found)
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

        if (spans.Count == 0) { return null; }
        spans.Sort();
        return spans[spans.Count / 2];
    }

    // What the image gives as a capture's revolution, else the spacing of two index pulses, in nanoseconds. An index time
    // alone is not a revolution: it is measured from the capture's start, which need not be at the index.
    private static double? GivenRevolution(FluxCapture capture, double tick) => capture.RevolutionTicks is { } given
        ? given * tick
        : capture.IndexTicks is [double first, double second, ..] && second > first ? (second - first) * tick : null;

    // Where the index is in the first capture of a track, in revolutions, so the track's sectors are in order from it: its
    // first index time, or 0 for a capture with none, which is taken to start there: a hard-sectored disk's, or one whose
    // image does not say where it starts.
    private static double Index(FluxCapture capture, double revolution, double tick) =>
        capture.IndexTicks.Count != 0 ? Wrap(capture.IndexTicks[0] * tick / revolution) : 0;

    private static double Wrap(double place) => place - Math.Floor(place);

    private static double Signed(double difference) => difference - Math.Round(difference);

    private static double Distance(double first, double second) => Math.Abs(Signed(first - second));
}