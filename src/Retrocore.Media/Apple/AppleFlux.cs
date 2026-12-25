// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using Retrocore.Media.Floppy;

namespace Retrocore.Media;

/// <summary>
///  Flux captures of Apple's own disks, read as the bits of their tracks, copy protection and all.
/// </summary>
/// <remarks>
///  <para>
///   An Apple II's 5¼-inch disk has a bit every 4 microseconds, a one for a transition, at 300 rpm [WOZ 2.1, "Optimal bit
///   timing"]. The head can be moved by quarter tracks, and an image of a drive that was reads at every place it has.
///  </para>
///  <para>
///   A 400K or 800K 3½-inch disk has one every 2 microseconds in a drive that turns slower for the outer tracks. A drive
///   that always turns at one speed, as other computers' do, reads each track's bits in another time, by how its own speed is
///   to that one.
///  </para>
/// </remarks>
public static class AppleFlux
{
    private const double CellNanoseconds = 4000;
    private const double Cell35Nanoseconds = 2000;
    private const int QuarterTracks = 160;
    private const double MinuteNanoseconds = 60e9;

    // The turns of a drive at 600 and at 300 rpm, and a little.
    private const double ShortestTurn = 95e6;
    private const double LongestTurn = 210e6;

    // An Apple II's address fields: two sides, 2 to 1. The bit is of two sides.
    private const byte AppleIIFormat = 0x24;
    private const byte TwoSided = 0x20;

    // More tracks than a 40-track drive can step to.
    private const int MostTracks = 44;

    // The whole tracks that say whose disk it is. The first is in one of the two formats that a Disk II's ROM reads.
    private const int TellingTracks = 3;

    // Programs take a few captures of a track. A hostile image could have any number.
    private const int MostCaptures = 16;

    /// <summary>
    ///  Reads an image as a disk of either size, with the image's lock.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="format">Its format, one that <see cref="FluxImage.IsFormat"/> has.</param>
    /// <param name="leftOut">Receives what the image has that the disk doesn't, a sentence each, or null.</param>
    /// <returns>The disk, one or the other, or neither when the image is of another kind.</returns>
    /// <exception cref="InvalidDataException">The image is damaged, or not in the format.</exception>
    internal static (WozDisk? DiskII, RecordedDisk35? Disk35) Read(byte[] image, string format, List<string>? leftOut = null)
    {
        IReadOnlyList<FluxCapture> captures = FluxImage.Captures(image, format);
        bool isLocked = format == "A2R" && A2rImage.Read(image).IsWriteProtected;
        if (ReadDiskII(captures, leftOut) is { } disk)
        {
            disk.IsWriteProtected = isLocked;
            return (disk, null);
        }

        RecordedDisk35? disk35 = ReadDisk35(captures, leftOut);
        disk35?.IsWriteProtected = isLocked;
        return (null, disk35);
    }

    /// <summary>
    ///  Finds whether a file is a flux image of a 400K or 800K 3½-inch disk, from its first tracks.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="extension">The file's extension, with its dot, or null.</param>
    /// <returns>Whether it is.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image is damaged, or not in the format its extension says.
    /// </exception>
    public static bool IsDisk35(byte[] image, string? extension) =>
        FluxImage.Find(image, extension) is { } format && IsDisk35(Places35(FluxImage.Captures(image, format)));

    /// <summary>
    ///  Reads a flux image of a 400K or 800K 3½-inch disk.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="extension">The file's extension, with its dot, or null.</param>
    /// <returns>The disk and its image's format, or null when the image is not one of flux.</returns>
    /// <exception cref="InvalidDataException">The image is damaged, or of another kind of disk.</exception>
    public static (RecordedDisk35 Disk, string Format)? LoadDisk35(byte[] image, string? extension) =>
        FluxImage.Find(image, extension) is not { } format
            ? null
            : Read(image, format).Disk35 is { } disk
                ? (disk, format)
                : throw new InvalidDataException($"No 400K or 800K disk's sectors read from the {format} image.");

    /// <summary>
    ///  Reads a flux image of a disk that a Macintosh takes: a 400K or 800K one, or a 720K or 1.4 MB one, in MFM.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="extension">The file's extension, with its dot, or null.</param>
    /// <returns>
    ///  The disk, a <see cref="RecordedDisk35"/> or for MFM a <see cref="Disk35Disk"/>, and its image's format, or null when the
    ///  image is not one of flux.
    /// </returns>
    /// <exception cref="InvalidDataException">
    ///  The image is damaged, or of another kind of disk, or not all of a 720K or 1.4 MB disk reads from it.
    /// </exception>
    public static (IMedium Disk, string Format)? LoadMacintosh(byte[] image, string? extension)
    {
        if (FluxImage.Find(image, extension) is not { } format) { return null; }
        if (Read(image, format).Disk35 is { } recorded) { return (recorded, format); }
        FloppyDisk floppy = FluxImage.Decode(image, format).Disk;
        StGeometry geometry = new(StGeometry.UsualCylinders, Sides: 2, StGeometry.Of(floppy).SectorsPerTrack);
        int[] missing =
        [
            .. geometry.Missing(floppy),
            .. from track in floppy.Tracks()
               where track.Cylinder < geometry.Cylinders
               from sector in track.Sectors
               where sector.CrcError && sector.Sector >= 1 && sector.Sector <= geometry.SectorsPerTrack
               select (int)sector.Sector
        ];

        if (missing.Length == geometry.Length / StGeometry.SectorSize
            || geometry.SectorsPerTrack is not (StGeometry.HighDensitySectors or StGeometry.HighDensitySectors / 2))
        {
            throw new InvalidDataException($"No Macintosh disk's sectors read from the {format} image.");
        }

        if (missing.Length != 0)
        {
            throw new InvalidDataException($"Not all of the disk reads from the {format} image: {missing.Length} of its sectors don't.");
        }

        Disk35Disk disk = Disk35Disk.Load(geometry.Write(floppy, new()));
        disk.IsWriteProtected = floppy.IsWriteProtected;
        return (disk, format);
    }

    private static bool IsDisk35(IEnumerable<IGrouping<(int Cylinder, int Side), FluxCapture>> places) =>
        places.Take(TellingTracks).Any(place => Track(place, place.Key) is { Sectors: > 0 });

    private static List<IGrouping<(int Cylinder, int Side), FluxCapture>> Places35(IEnumerable<FluxCapture> captures) =>
    [
        .. captures
            .Where(capture => (capture.QuarterTrack ?? 0) % 4 == 0 && capture.Cylinder < DiskCopyImage.Tracks)
            .GroupBy(capture => (capture.Cylinder, capture.Side))
            .OrderBy(place => place.Key)
    ];

    /// <summary>
    ///  Reads captures as a disk.
    /// </summary>
    /// <param name="captures">The captures, any number of each track.</param>
    /// <param name="leftOut">Receives what the captures have that the disk doesn't, or null.</param>
    /// <returns>The disk, unlocked, or null when the captures are of another kind of disk.</returns>
    internal static WozDisk? ReadDiskII(IEnumerable<FluxCapture> captures, List<string>? leftOut = null)
    {
        List<IGrouping<int, FluxCapture>> places =
        [
            .. captures
                .Where(capture => capture.Side == 0)
                .GroupBy(capture => capture.QuarterTrack ?? capture.Cylinder * 4)
                .Where(place => place.Key < QuarterTracks * 2)
                .OrderBy(place => place.Key)
        ];

        // A drive of 80 tracks has each of the disk's 40 at every other one, whose sectors give half its number. Track 0 has the same
        // number either way, so when no other has sectors, as on a protected disk, the tracks there are tell. The odd ones come last,
        // as a drive of 80 tracks can hear the disk's tracks on either side there.
        int step = 0;
        int[] looked = [0, 0];
        bool isWide = places.Count != 0 && places[^1].Key >= MostTracks * 4;
        foreach (IGrouping<int, FluxCapture> place in places.Where(place => place.Key % 4 == 0).OrderBy(place => place.Key % 8))
        {
            if (step == 0 && looked[place.Key % 8 / 4]++ >= TellingTracks) { continue; }
            bool isEach = Track(place, place.Key / 4) is { Sectors: > 0 };
            if (!isEach && (place.Key % 8 != 0 || Track(place, place.Key / 8) is not { Sectors: > 0 })) { continue; }
            bool isTelling = place.Key != 0 && place.Key % 8 == 0;
            step = isEach && (isTelling || !isWide) ? 1 : 2;
            if (isTelling) { break; }
        }

        if (step == 0) { return null; }
        places.RemoveAll(place => place.Key % step != 0 || place.Key / step >= QuarterTracks);
        Dictionary<int, (DiskTrack Bits, int Sectors)> tracks = [];
        Read(places.Where(place => place.Key / step % 4 == 0));

        // Data between two tracks is only its own when neither has sectors, as the head reads some of both there.
        HashSet<int> whole = [.. tracks.Where(track => track.Value.Sectors != 0).Select(track => track.Key)];
        places.RemoveAll(place => place.Key / step % 4 != 0 && Beside(place.Key / step).Any(whole.Contains));
        Read(places.Where(place => place.Key / step % 4 != 0));

        if (leftOut is not null)
        {
            if (captures.Any(capture => capture.Side != 0))
            {
                leftOut.Add("Side 1 of the disk, which an Apple II's drive does not read.");
            }

            IEnumerable<int> lost = places.Select(place => place.Key / step).Where(place => !tracks.ContainsKey(place));
            Lose(leftOut, side: 0, lost.Where(place => place % 4 == 0).Select(place => place / 4));
        }

        WozDisk disk = WozDisk.CreateBlank();
        foreach ((int quarter, (DiskTrack bits, _)) in tracks.OrderBy(track => track.Key))
        {
            disk.SetTrack(quarter, bits.Bits, bits.BitCount);
        }

        // The head reads a track from a quarter track to either side, where the image has nothing else.
        HashSet<int> captured = [.. places.Select(place => place.Key / step)];
        foreach (int quarter in tracks.Keys.OrderBy(quarter => quarter % 4 == 0 ? 0 : 1))
        {
            foreach (int beside in (int[])[quarter - 1, quarter + 1])
            {
                if (beside is >= 0 and < QuarterTracks && !captured.Contains(beside) && disk.Track(beside) is null)
                {
                    disk.MapTrack(beside, quarter);
                }
            }
        }

        disk.MarkSaved();
        return disk;

        void Read(IEnumerable<IGrouping<int, FluxCapture>> some)
        {
            foreach ((int quarter, (DiskTrack Bits, int Sectors)? read) in some
                .AsParallel()
                .Select(place => (place.Key / step, Track(place, place.Key / step / 4)))
                .ToArray())
            {
                if (read is { } track) { tracks.Add(quarter, track); }
            }
        }
    }

    // Says which tracks are not in the disk.
    private static void Lose(List<string> leftOut, int side, IEnumerable<int> tracks)
    {
        int[] lost = [.. tracks];
        if (lost.Length == 0) { return; }
        leftOut.Add($"Side {side} of tracks {string.Join(", ", lost)}, which read differently each turn, as one that was never written does.");
    }

    // The whole tracks on either side of a place, or the nearer one of a quarter track.
    private static int[] Beside(int quarter) => (quarter % 4) switch
    {
        1 => [quarter - 1],
        2 => [quarter - 2, quarter + 2],
        3 => [quarter + 1],
        _ => []
    };

    /// <summary>
    ///  Reads captures as a 400K or 800K 3½-inch disk.
    /// </summary>
    /// <param name="captures">The captures, any number of each track.</param>
    /// <param name="leftOut">Receives what the captures have that the disk doesn't, or null.</param>
    /// <returns>
    ///  The disk, unlocked, as a MOOF image would have it, or a WOZ when it is an Apple II's; or null when the captures are of
    ///  another kind of disk.
    /// </returns>
    internal static RecordedDisk35? ReadDisk35(IEnumerable<FluxCapture> captures, List<string>? leftOut = null)
    {
        List<IGrouping<(int Cylinder, int Side), FluxCapture>> places = Places35(captures);
        if (!IsDisk35(places)) { return null; }
        ((int Cylinder, int Side) Place, (DiskTrack Bits, int Sectors)? Track)[] tracks =
        [
            .. places
                .AsParallel()
                .AsOrdered()
                .Select(place => (place.Key, Track(place, place.Key)))
        ];

        // A disk of one side has nothing on the other, or what an earlier one left there. Its sectors say that they are of one.
        bool hasBoth = tracks.Any(track => track is { Place.Side: 1, Track.Sectors: > 0 })
            && tracks.FirstOrDefault(track => track is { Place.Side: 0, Track.Sectors: > 0 }) is var first
            && (Format(first.Track?.Bits, first.Place.Cylinder) & TwoSided) != 0;

        RecordedDisk35 disk = RecordedDisk35.Blank(hasBoth ? Disk35Format.Gcr800 : Disk35Format.Gcr400, isMoof: true);
        foreach (((int cylinder, int side), (DiskTrack Bits, int Sectors)? track) in tracks)
        {
            if (side < disk.Sides && track is { Bits: { } bits })
            {
                disk.SetTrack(cylinder, side, bits.Bits, bits.BitCount);
            }
        }

        if (leftOut is not null)
        {
            if (disk.Sides == 1 && tracks.Any(track => track is { Place.Side: 1, Track: not null }))
            {
                leftOut.Add("Side 1 of the disk, as it has no sectors or side 0 says that the disk has one side.");
            }

            for (int side = 0; side < disk.Sides; side++)
            {
                Lose(leftOut, side, tracks.Where(track => track.Place.Side == side && track.Track is null).Select(track => track.Place.Cylinder));
            }
        }

        if (RecordedSectors35.Read(disk).FormatByte == AppleIIFormat) { disk = disk.As(isMoof: false); }
        disk.MarkSaved();
        return disk;
    }

    // What the address fields on a track of side 0 give as the disk's format, or two sides' when it is missing.
    private static byte Format(DiskTrack? bits, int track)
    {
        if (bits is null) { return TwoSided; }
        List<GcrSectorPlace> found = [];
        _ = SonyGcrTrack.FindSectors(bits.Bits, bits.BitCount, Sectors(), track, side: 0, found);
        return found is [{ } first, ..] ? first.Format : TwoSided;
    }

    private static DiskCopyImage Sectors() =>
        DiskCopyImage.Create("", new byte[Disk35Disk.BlocksOf(Disk35Format.Gcr800) * DiskCopyImage.SectorSize], [], AppleIIFormat);

    // The best turn of a 3½-inch disk's track, whose drive turns at a speed of the track's own, or always at one.
    private static (DiskTrack Bits, int Sectors)? Track(IEnumerable<FluxCapture> captures, (int Cylinder, int Side) place)
    {
        double nominal = MinuteNanoseconds / SonyGcrTrack.SpeedOn(place.Cylinder);
        DiskCopyImage sectors = Sectors();
        return Best(
            captures,
            Cell35Nanoseconds / nominal,
            [nominal, FluxDisk.Revolution300],
            DiskCopyImage.SectorsOnTrack(place.Cylinder),
            bits => BitOperations.PopCount(
                SonyGcrTrack.FindSectors(bits.Bits, bits.BitCount, sectors, place.Cylinder, place.Side, places: null)));
    }

    // The best turn of a Disk II's track, in a drive of its own speed or of 360 rpm, as a high-density one has.
    private static (DiskTrack Bits, int Sectors)? Track(IEnumerable<FluxCapture> captures, int number) => Best(
        captures,
        CellNanoseconds / FluxDisk.Revolution300,
        [FluxDisk.Revolution360, FluxDisk.Revolution300],
        full: 16,
        bits => SectorDiskReader.Count(bits, number));

    // The turn of a track's captures that the most sectors read from, or null when none has sectors or repeats, as those of a track
    // that was never written don't. A track has as many cells however long the drive took to turn, so their length goes with it. When
    // the capture doesn't say, the shortest usual turn that has as many sectors is right: too long a one has some twice, and repeats
    // where two are alike.
    private static (DiskTrack Bits, int Sectors)? Best(
        IEnumerable<FluxCapture> captures,
        double cell,
        double[] usualTurns,
        int full,
        Func<DiskTrack, int> count)
    {
        (DiskTrack Bits, int Sectors, bool Repeats)? best = null;
        foreach (FluxCapture capture in captures.Take(MostCaptures))
        {
            double given = capture.IndexTicks.Count > 1 ? capture.IndexTicks[1] - capture.IndexTicks[0] : capture.RevolutionTicks ?? 0;
            given *= capture.TickNanoseconds;
            foreach (double turn in given is >= ShortestTurn and <= LongestTurn ? [given] : usualTurns)
            {
                bool isFirst = true;
                foreach ((byte[] cells, bool repeats) in FluxRevolution.Read(capture, cell * turn, turn))
                {
                    DiskTrack bits = Pack(cells);
                    int sectors = count(bits);
                    if (!repeats && sectors == 0) { continue; }
                    int better = best is { } other ? (sectors, repeats).CompareTo((other.Sectors, other.Repeats)) : 1;

                    // Without sectors to tell, it is the last of the usual turns, a 300 rpm drive's.
                    if (better > 0 || (better == 0 && sectors == 0 && isFirst && turn == usualTurns[^1]))
                    {
                        best = (bits, sectors, repeats);
                    }

                    isFirst = false;
                    if (repeats && sectors == full) { return (bits, sectors); }
                }
            }
        }

        return best is { } found ? (found.Bits, found.Sectors) : null;
    }

    private static DiskTrack Pack(byte[] cells)
    {
        byte[] bits = new byte[(cells.Length + 7) / 8];
        for (int at = 0; at < cells.Length; at++) { bits[at >> 3] |= (byte)(cells[at] << (7 - (at & 7))); }
        return new(bits, cells.Length);
    }
}
