// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Media.Atari;

/// <summary>
///  Reads flux captures of an Atari 8-bit disk as its sectors, with where each is on its track and how it reads, as an ATX image
///  has them.
/// </summary>
/// <remarks>
///  <para>
///   Atari's drives record FM and MFM as others do, but their processor gives the controller each byte of the data with its bits
///   inverted, so that is how it is on the disk. The CRC is of the bytes there.
///  </para>
/// </remarks>
public static class AtariFlux
{
    private const int Sectors = 18;
    private const int EnhancedSectors = 26;
    private const int SectorSize = 128;
    private const int DoubleSize = 256;

    // The tracks that say whose disk it is, and the sectors that must read there.
    private const int TellingTracks = 3;
    private const int FewestTelling = 9;
    private const int MostHigher = 4;

    // Where in memory a disk that starts can load.
    private const byte LowestLoadPage = 0x02;
    private const byte RomPage = 0xC0;

    /// <summary>
    ///  Reads an image that is known to be of an Atari's disk, as one for its drive.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="format">Its format, one that <see cref="FluxImage.IsFormat"/> has.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image is damaged, or not of an Atari's disk.</exception>
    public static AtariDisk Load(byte[] image, string format) => Read(image, format, isAtari: true)
        ?? throw new InvalidDataException($"The {format} image is not of an Atari 8-bit disk, as no sectors of one read.");

    /// <summary>
    ///  Reads an image as a disk.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="format">Its format, one that <see cref="FluxImage.IsFormat"/> has.</param>
    /// <param name="isAtari">
    ///  Whether the disk is known to be an Atari's. Its formats are others' too, a Color Computer's in double density and some CP/M
    ///  disks' in single, so without this only one with a DOS that reads is taken, or in 128-byte sectors one that starts.
    /// </param>
    /// <param name="leftOut">Receives what the image has that the disk doesn't, a sentence each, or null.</param>
    /// <returns>The disk, or null when the image is of another kind.</returns>
    /// <exception cref="InvalidDataException">The image is damaged, or not in the format.</exception>
    internal static AtariDisk? Read(byte[] image, string format, bool isAtari = false, List<string>? leftOut = null)
    {
        double turn = format == ScpImage.Name && ScpImage.Read(image).IsFast ? FluxDisk.Revolution360 : FluxDisk.Revolution300;
        bool isLocked = format == "A2R" && A2rImage.Read(image).IsWriteProtected;
        return Read(FluxImage.Captures(image, format), turn, isLocked, isAtari, leftOut);
    }

    /// <summary>
    ///  Reads captures as a disk.
    /// </summary>
    /// <param name="captures">The captures, any number of each track.</param>
    /// <param name="turn">
    ///  The time of a revolution in nanoseconds, for a capture that nothing else gives it for.
    /// </param>
    /// <param name="isLocked">Whether the disk is write-protected.</param>
    /// <param name="isAtari">Whether the disk is known to be an Atari's, or else must show it.</param>
    /// <param name="leftOut">Receives what the captures have that the disk doesn't, or null.</param>
    /// <returns>The disk, or null when the captures are of another kind of disk.</returns>
    internal static AtariDisk? Read(
        IReadOnlyList<FluxCapture> captures,
        double turn = FluxDisk.Revolution300,
        bool isLocked = false,
        bool isAtari = false,
        List<string>? leftOut = null)
    {
        FluxCapture[] front =
        [
            .. captures.Where(capture => capture.Side == 0 && (capture.QuarterTrack ?? 0) % 4 == 0).OrderBy(capture => capture.Cylinder)
        ];

        HashSet<int> telling = [.. front.Select(capture => capture.Cylinder).Distinct().Take(TellingTracks)];
        (IReadOnlyList<(int, int, List<FluxSectorCopies> Sectors)> first, _) =
            FluxDisk.Copies(front.Where(capture => telling.Contains(capture.Cylinder)), turn);

        if (!first.Any(track => IsTelling(track.Sectors))) { return null; }

        FloppyDisk disk = new();
        List<int> lost = [];
        List<int> skipped = [];
        foreach ((int cylinder, _, List<FluxSectorCopies> copies) in FluxDisk.Copies(front, turn).Tracks)
        {
            if (cylinder >= FloppyDisk.MaximumCylinders) { continue; }
            foreach (FloppySector sector in Track(cylinder, copies, skipped))
            {
                if (!DmkFormat.Fits([.. disk.Track(cylinder, 0), sector]))
                {
                    lost.Add(cylinder);
                    break;
                }

                disk.Add(cylinder, 0, sector);
            }
        }

        AtariDisk atari = AtariDisk.OfTracks(disk, isLocked);
        if (!isAtari && AtariDosDisk.Read(atari) is null && !Starts(atari)) { return null; }
        if (captures.Any(capture => capture.Side != 0))
        {
            leftOut?.Add("Side 1 of the disk, which an Atari's drive does not read.");
        }

        if (lost.Count != 0)
        {
            leftOut?.Add($"Sectors of tracks {string.Join(", ", lost)}, which have more than a track can hold.");
        }

        if (skipped.Count != 0)
        {
            leftOut?.Add($"ID fields that name another track, or that one turn alone has and reads badly, on tracks {string.Join(", ", skipped.Distinct())}.");
        }

        return atari;
    }

    // Most of a track's sectors, by their numbers and sizes, are as an Atari formats them. In FM, those with higher numbers are an
    // 8-inch disk's, or a TRS-80 Model II's on its first track.
    private static bool IsTelling(List<FluxSectorCopies> sectors)
    {
        FluxSector[] good = [.. sectors.Select(copies => copies[0]).Where(sector => !sector.IdCrcError)];
        int usual = good.Count(sector => (sector.DoubleDensity, SectorSize << (sector.SizeCode & 3)) switch
        {
            (false, SectorSize) => sector.Sector is >= 1 and <= Sectors,
            (true, SectorSize) => sector.Sector is >= 1 and <= EnhancedSectors,
            (true, DoubleSize) => sector.Sector is >= 1 and <= Sectors,
            _ => false
        });

        int higher = good.Count(sector => !sector.DoubleDensity && sector.Sector is > Sectors and <= EnhancedSectors);
        return usual >= FewestTelling && usual * 2 > good.Length && higher < MostHigher;
    }

    // The first sector is as the operating system starts a disk by: flags of 0, how many sectors to read, and where to in memory.
    private static bool Starts(AtariDisk disk)
    {
        if (disk.SectorSize != SectorSize) { return false; }
        byte[] first = new byte[SectorSize];
        disk.ReadSector(1, first);
        return first is [0, not 0, _, >= LowestLoadPage and < RomPage, ..];
    }

    // A track's sectors in their order from the index.
    private static IEnumerable<FloppySector> Track(int cylinder, List<FluxSectorCopies> sectors, List<int> skipped)
    {
        foreach (FluxSectorCopies copies in sectors.OrderBy(copies => copies.Place))
        {
            FluxSector? known = copies.FirstOrDefault(copy => !copy.IdCrcError);
            if (known is null)
            {
                // An ID field that never reads well is on the disk when turns agree on it. Of its readings the first of the best is kept.
                FluxSectorCopies kept = sectors
                    .Where(other => FluxDisk.IsSamePlace(other.Place, copies.Place))
                    .MaxBy(other => (other.Any(copy => !copy.IdCrcError), other.Count)) ?? copies;

                if (kept != copies) { continue; }
                if (copies.Count < 2)
                {
                    skipped.Add(cylinder);
                    continue;
                }
            }

            // The controller looks for its own track's.
            FluxSector id = known ?? copies[0];
            if (id.Track != cylinder)
            {
                skipped.Add(cylinder);
                continue;
            }

            FluxSector? best = copies.Best();
            byte[] data = best?.Data is { } read ? [.. read.Select(value => (byte)~value)] : new byte[SectorSize << (id.SizeCode & 3)];
            yield return new((byte)cylinder, id.Side, id.Sector, data, id.DoubleDensity, best?.DataAddressMark ?? 0xFB)
            {
                Angle = copies.Place,
                IdCrcError = known is null,
                HasData = best is not null,
                CrcError = best?.DataCrcError ?? false,
                WeakOffset = best is { DataCrcError: true } ? Weak(copies) : null
            };
        }
    }

    // The first byte that a turn reads otherwise than another.
    private static int? Weak(FluxSectorCopies copies)
    {
        byte[][] read = [.. copies.Where(copy => !copy.IdCrcError).Select(copy => copy.Data).OfType<byte[]>()];
        int same = read.Min(data => data.AsSpan().CommonPrefixLength(read[0]));
        return same < read[0].Length ? same : null;
    }
}
