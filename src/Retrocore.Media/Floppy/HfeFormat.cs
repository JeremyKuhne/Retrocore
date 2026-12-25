// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Floppy;

/// <summary>
///  HFE, the format of the HxC floppy emulators, which a Gotek with FlashFloppy reads too: the cells of each track, as
///  the head reads them.
/// </summary>
/// <remarks>
///  <para>
///   Its sectors are read as those of flux are (<see cref="FluxImage"/>). A disk saved back to the image it came from has the cells of
///   its changed sectors written there and all else left as it was, codes of versions 2 and 3 included. A track that was formatted
///   is laid out again, in as many cells. When that can't be done, as when tracks were added, and for a new image, all of
///   the disk is laid out, in version 1, which the format's document recommends.
///  </para>
/// </remarks>
public static class HfeFormat
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "HFE";

    private const int BlockSize = 512;
    private const int HalfBlock = BlockSize / 2;
    private const int HeaderBlocks = 1;
    private const int LargestSector = 1024;

    // The rates that a track is written at, in thousands of bits a second, and the bytes of a revolution's cells: a
    // double-density disk's at 300 rpm, an 8-inch one's at 360, and a high-density 3.5-inch one's at 300.
    private static readonly TrackSpeed s_double = new(250, 300, 12_500);
    private static readonly TrackSpeed s_eightInch = new(500, 360, 20_833);
    private static readonly TrackSpeed s_high = new(500, 300, 25_000);

    // The most bytes that a side of a track has: the list gives both sides' in 16 bits.
    private const int LongestTrack = 0x7FFF;

    // "floppyinterfacemode", which says what a drive's connector does, and "track_encoding".
    private const byte ShugartInterface = 7;
    private const byte HighDensityInterface = 1;
    private const byte IbmMfm = 0;
    private const byte IbmFm = 2;

    /// <summary>
    ///  Gets whether a file is an HFE image, of any version.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsHfe(ReadOnlySpan<byte> image) => HfeImage.IsHfe(image);

    /// <summary>
    ///  Reads an image as a disk.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image is not HFE, or is damaged.</exception>
    public static FloppyDisk Read(byte[] image)
    {
        ArgumentNullException.ThrowIfNull(image);
        return Decode(image).Disk;
    }

    /// <summary>
    ///  Reads an image as a disk, with what each track held.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The disk, its tracks, and what of the image is not in them.</returns>
    /// <exception cref="InvalidDataException">The image is not HFE, or is damaged.</exception>
    internal static (FloppyDisk Disk, IReadOnlyList<FluxTrack> Tracks, IReadOnlyList<string> Notes) Decode(byte[] image)
    {
        HfeImage read = HfeImage.Read(image);
        HfeTrack[] tracks = Tracks(read);
        (FloppyDisk disk, IReadOnlyList<FluxTrack> held, _) = Decode(read, tracks);
        disk.IsWriteProtected = read.IsWriteProtected;
        return (disk, held, tracks.Any(track => track.HasRandomCells) ? ["The image has weak bits, which read the same each time here."] : []);
    }

    /// <summary>
    ///  Writes a disk as a new image, listing what a controller would not read back.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The image and its losses.</returns>
    public static EncodedImage Encode(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        FloppyLosses losses = new();
        foreach ((int cylinder, _, IReadOnlyList<FloppySector> sectors) in disk.Tracks())
        {
            if (sectors.Any(sector => sector.Data.Length > LargestSector))
            {
                losses.Add($"Sectors of more than {LargestSector} bytes, which a controller sizes wrongly", cylinder);
            }

            if (Speed(sectors) is null)
            {
                losses.Add("Gaps that a controller can write with, on tracks fuller than a floppy disk's", cylinder);
            }
        }

        return new(Write(disk, disk.Cylinders, disk.Sides), [.. losses.ToList()]);
    }

    /// <summary>
    ///  Writes a disk back to the image it was read from, keeping all of the image but the sectors that changed.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="image">The image.</param>
    /// <returns>The new image and its losses.</returns>
    /// <exception cref="InvalidDataException">The image is not HFE, or is damaged.</exception>
    public static EncodedImage Encode(FloppyDisk disk, byte[] image)
    {
        ArgumentNullException.ThrowIfNull(disk);
        ArgumentNullException.ThrowIfNull(image);
        if (Changed(disk, image) is { } changed) { return new(changed, []); }

        // A new image has only the disk's sectors.
        HfeImage read = HfeImage.Read(image);
        HfeTrack[] tracks = Tracks(read);
        (byte[] bytes, IReadOnlyList<string> losses) = Encode(disk);
        List<string> all = [.. losses];
        if (tracks.Any(track => track.HasRandomCells))
        {
            all.Add("The image's weak bits, which read otherwise each time.");
        }

        (_, IReadOnlyList<FluxTrack> held, bool isDoubleStepped) = Decode(read, tracks);
        if (isDoubleStepped) { all.Add("The two steps that the image has for each of the disk's tracks."); }
        all.AddRange(Volumes.MediaRecognizer.LostSectors(held));
        return new(bytes, all);
    }

    /// <summary>
    ///  Writes a disk back to the image it was read from, keeping all of the image but the sectors that changed.
    /// </summary>
    /// <param name="disk">The disk with changed sectors.</param>
    /// <param name="image">The image.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="InvalidDataException">The image is damaged, or has no place for a change.</exception>
    internal static byte[] Patch(FloppyDisk disk, byte[] image) => Changed(disk, image)
        ?? throw new InvalidDataException("The HFE image's tracks have no place for the change.");

    /// <summary>
    ///  Makes an image of a double-density disk with no sectors, only an index mark and gaps.
    /// </summary>
    /// <param name="cylinders">Its cylinders.</param>
    /// <param name="sides">Its sides.</param>
    /// <returns>The image.</returns>
    internal static byte[] CreateBlank(int cylinders, int sides) => Write(new(), cylinders, sides);

    private static HfeTrack[] Tracks(HfeImage image) =>
    [
        .. Enumerable.Range(0, image.Cylinders * image.Sides)
            .AsParallel()
            .AsOrdered()
            .Select(index => image.Track(index / image.Sides, index % image.Sides))
    ];

    private static (FloppyDisk Disk, IReadOnlyList<FluxTrack> Tracks, bool IsDoubleStepped) Decode(HfeImage image, IEnumerable<HfeTrack> tracks) =>
        FluxDisk.Decode(tracks.Where(track => track.Length != 0).Select(track => track.Capture(image.CellNanoseconds)), FluxDisk.Revolution300);

    // The image with the disk's sectors in it, or null when it has no place for them.
    private static byte[]? Changed(FloppyDisk disk, byte[] image)
    {
        HfeImage read = HfeImage.Read(image);
        if (disk.Sides > read.Sides || read.HasSharedTracks()) { return null; }
        HfeTrack[] tracks = Tracks(read);
        (FloppyDisk before, _, bool isDoubleStepped) = Decode(read, tracks);

        // The disk's tracks can be every other one of the image's. Those between are left.
        int steps = isDoubleStepped ? 2 : 1;
        if (disk.Cylinders > (read.Cylinders + steps - 1) / steps) { return null; }
        byte[] changed = [.. image];
        List<(int Cylinder, int Side)> written = [];
        foreach (HfeTrack track in tracks.Where(track => track.Cylinder % steps == 0))
        {
            IReadOnlyList<FloppySector> was = before.Track(track.Cylinder / steps, track.Side);
            IReadOnlyList<FloppySector> now = disk.Track(track.Cylinder / steps, track.Side);
            if (Same(was, now)) { continue; }
            HfeTrack places = read.Track(track.Cylinder, track.Side, forWriting: true);
            bool isWritten = IsSameLayout(was, now) ? Patch(changed, places, was, now) : Lay(changed, places, was, now);
            if (!isWritten) { return null; }
            written.Add((track.Cylinder / steps, track.Side));
        }

        // What was written has to read, which cells that look like a code would keep it from. It takes all of the tracks to
        // tell that the disk's are every other one.
        HfeImage again = HfeImage.Read(changed);
        IEnumerable<HfeTrack> reread = isDoubleStepped ? Tracks(again) : written.Select(place => again.Track(place.Cylinder, place.Side));
        (FloppyDisk after, _, bool isStillDoubleStepped) = Decode(again, reread);
        if (isStillDoubleStepped != isDoubleStepped
            || written.Any(place => !Same(after.Track(place.Cylinder, place.Side), disk.Track(place.Cylinder, place.Side))))
        {
            return null;
        }

        HfeImage.Protect(changed, disk.IsWriteProtected);
        return changed;
    }

    // Writes the sectors that differ over those the track has, or returns false when one is not where it can be written.
    private static bool Patch(byte[] image, HfeTrack track, IReadOnlyList<FloppySector> was, IReadOnlyList<FloppySector> now)
    {
        List<HfeField> fields = track.Fields();
        List<(HfeField Field, FloppySector Sector)> writes = [];
        for (int index = 0; index < was.Count; index++)
        {
            FloppySector old = was[index];
            int at = fields.FindIndex(field => Same(old, field));

            if (at >= 0)
            {
                if (!Same(old, now[index])) { writes.Add((fields[at], now[index])); }
                fields.RemoveAt(at);
            }
            else if (!Same(old, now[index]))
            {
                return false;
            }
        }

        return writes.All(write => track.Write(image, write.Field, write.Sector));
    }

    // Lays out a track in as many cells as it has, or returns false when it doesn't fit, has random ones, or has sectors
    // whose rate the image's cells are not a multiple of.
    private static bool Lay(byte[] image, HfeTrack track, IReadOnlyList<FloppySector> was, IReadOnlyList<FloppySector> sectors)
    {
        if (track.Length == 0 || track.HasRandomCells) { return false; }

        // The rate that sectors have there, or else one cell of MFM in each of the image's. FM can have one in each too,
        // and MFM's are half of those, so that is laid out in twice as many, of which every other one is always 0.
        List<HfeField> fields = track.Fields();
        if (fields.Count == 0 && was.Count != 0) { return false; }
        bool isFmAlone = fields is [{ DoubleDensity: false, Step: 1 }, ..];
        if (isFmAlone && (sectors.Count == 0 || sectors.Any(sector => sector.DoubleDensity))) { return false; }
        int step = isFmAlone || fields.Count == 0 ? 1 : fields[0].DoubleDensity ? fields[0].Step : fields[0].Step / 2;
        int length = isFmAlone ? track.Length * 2 : track.Length;

        // A track with no gaps is one that no controller would format.
        if (TrackCells.Shortest(sectors, TrackFit.Tight) * step > length
            || TrackCells.Track(sectors, length, step) is not { } cells)
        {
            return false;
        }

        track.Write(image, isFmAlone ? [.. cells.Where((_, at) => at % 2 != 0)] : cells);
        return true;
    }

    private static byte[] Write(FloppyDisk disk, int cylinders, int sides)
    {
        // The list of tracks has at least one.
        cylinders = Math.Max(1, cylinders);
        TrackSpeed?[] speeds = [.. disk.Tracks().Select(track => Speed(track.Sectors))];
        bool isTooFull = speeds.Any(each => each is null);
        TrackSpeed speed = isTooFull || speeds.Contains(s_high) ? s_high : speeds.Contains(s_eightInch) ? s_eightInch : s_double;

        // A track that is fuller than any floppy disk's is longer too.
        int most = isTooFull ? disk.Tracks().Max(track => TrackCells.Shortest(track.Sectors, TrackFit.Packed)) : 0;
        int bytes = Math.Min(LongestTrack, Math.Max(speed.Bytes, (most + 7) / 8));
        int listBlocks = ((cylinders * 4) + BlockSize - 1) / BlockSize;
        int trackBlocks = (bytes + HalfBlock - 1) / HalfBlock;
        byte[] image = new byte[(HeaderBlocks + listBlocks + (cylinders * trackBlocks)) * BlockSize];
        image.AsSpan(0, (HeaderBlocks + listBlocks) * BlockSize).Fill(0xFF);
        "HXCPICFE"u8.CopyTo(image);
        image[8] = 0;
        image[9] = (byte)cylinders;
        image[10] = (byte)sides;
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(12), (ushort)speed.Rate);
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(14), (ushort)speed.Rpm);
        image[16] = speed == s_double ? ShugartInterface : HighDensityInterface;
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(18), HeaderBlocks);
        HfeImage.Protect(image, disk.IsWriteProtected);

        // The encoding of the tracks, and that of track 0 when it is another.
        image[11] = Encoding(disk, Math.Min(1, cylinders - 1), 0);
        for (int side = 0; side < sides; side++)
        {
            byte encoding = Encoding(disk, 0, side);
            if (encoding == image[11]) { continue; }
            image[0x16 + (side * 2)] = 0;
            image[0x17 + (side * 2)] = encoding;
        }

        for (int cylinder = 0; cylinder < cylinders; cylinder++)
        {
            int block = HeaderBlocks + listBlocks + (cylinder * trackBlocks);
            Span<byte> entry = image.AsSpan((HeaderBlocks * BlockSize) + (cylinder * 4));
            BinaryPrimitives.WriteUInt16LittleEndian(entry, (ushort)block);
            BinaryPrimitives.WriteUInt16LittleEndian(entry[2..], (ushort)(bytes * 2));
            for (int side = 0; side < 2; side++)
            {
                IReadOnlyList<byte> cells = TrackCells.Track(disk.Track(cylinder, side), bytes * 8, 1)
                    ?? throw new InvalidDataException($"Cylinder {cylinder} side {side} holds more than an HFE image's track can.");

                for (int at = 0; at < cells.Count; at++)
                {
                    if (cells[at] == 0) { continue; }
                    int place = at >> 3;
                    image[(block * BlockSize) + (place / HalfBlock * BlockSize) + (side * HalfBlock) + (place % HalfBlock)] |= (byte)(1 << (at & 7));
                }
            }
        }

        return image;
    }

    // The slowest that a track's sectors fit at, or null when they don't at any. An 8-inch disk's gaps are not made as
    // tight as the others' are, as a high-density 3.5-inch disk would fit too.
    private static TrackSpeed? Speed(IReadOnlyList<FloppySector> sectors)
    {
        int usual = TrackCells.Shortest(sectors, TrackFit.Usual);
        int tight = TrackCells.Shortest(sectors, TrackFit.Tight);
        if (tight <= s_double.Bytes * 8) { return s_double; }
        if (usual <= s_eightInch.Bytes * 8) { return s_eightInch; }
        return tight <= s_high.Bytes * 8 ? s_high : null;
    }

    private static byte Encoding(FloppyDisk disk, int cylinder, int side) =>
        disk.Track(cylinder, side) is [{ DoubleDensity: false }, ..] ? IbmFm : IbmMfm;

    private static bool IsSameLayout(IReadOnlyList<FloppySector> was, IReadOnlyList<FloppySector> now) =>
        was.Count == now.Count && was.Zip(now).All(pair => IsSameId(pair.First, pair.Second));

    private static bool IsSameId(FloppySector left, FloppySector right) => left.Track == right.Track
        && left.Side == right.Side
        && left.Sector == right.Sector
        && left.SizeCode == right.SizeCode
        && left.DoubleDensity == right.DoubleDensity
        && left.Data.Length == right.Data.Length;

    private static bool Same(FloppySector sector, HfeField field) => sector.Track == field.Track
        && sector.Side == field.Side
        && sector.Sector == field.Sector
        && sector.DoubleDensity == field.DoubleDensity
        && sector.DataAddressMark == field.Mark
        && sector.CrcError != field.IsGood
        && sector.Data.SequenceEqual(field.Data);

    private static bool Same(FloppySector left, FloppySector right) => IsSameId(left, right)
        && left.DataAddressMark == right.DataAddressMark
        && left.CrcError == right.CrcError
        && left.Data.SequenceEqual(right.Data);

    private static bool Same(IReadOnlyList<FloppySector> left, IReadOnlyList<FloppySector> right) =>
        left.Count == right.Count && left.Zip(right).All(pair => Same(pair.First, pair.Second));
}
