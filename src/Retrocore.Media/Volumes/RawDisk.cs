// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A disk as its sectors alone, whatever file system it has, or none.
/// </summary>
/// <remarks>
///  <para>
///   A floppy disk's sectors have the track, side and number that their controller finds them by, so a disk with sectors
///   of several sizes, with one missing or with two of one number shows as it is. An Apple's are numbered as DOS numbers
///   them, a Commodore's and an Atari's as their drives do. A disk that a machine only sees as a row of blocks has those.
///   What a format keeps around the sectors, such as the gaps between them or a Macintosh sector's tags, is not here,
///   except the tags of a Lisa's hard disk, which are a part of each of its blocks.
///  </para>
///  <para>
///   It is a volume with no files, so that what shows and edits a volume's sectors does so with these.
///  </para>
/// </remarks>
public sealed class RawDisk : ISectorVolume
{
    // The width of a row of blocks, which is not a track's.
    private const int BlocksInRow = 16;

    /// <summary>
    ///  What is said of a disk with no sectors.
    /// </summary>
    public const string NotFormatted = "The disk has no sectors that read. It may not be formatted.";

    private readonly Func<int, byte[]> _read;
    private readonly Func<int, byte[], byte[]>? _write;

    /// <summary>
    ///  Creates a disk.
    /// </summary>
    /// <param name="format">The image's format.</param>
    /// <param name="unit">What one of its sectors is called: a sector, a block or a page.</param>
    /// <param name="sectors">Its sectors, a track's together, or all blocks of one size.</param>
    /// <param name="read">Reads one, by its place in them.</param>
    /// <param name="write">Makes the image with one changed, or null when the format is only read.</param>
    internal RawDisk(
        string format,
        string unit,
        IReadOnlyList<RawSector> sectors,
        Func<int, byte[]> read,
        Func<int, byte[], byte[]>? write)
    {
        Format = format;
        Unit = unit;
        Sectors = sectors;
        _read = read;
        _write = write;
    }

    /// <summary>
    ///  Gets the image's format.
    /// </summary>
    public string Format { get; }

    /// <summary>
    ///  Gets what one of its sectors is called.
    /// </summary>
    public string Unit { get; }

    /// <summary>
    ///  Gets its sectors, in the order of their tracks, sides and numbers.
    /// </summary>
    public IReadOnlyList<RawSector> Sectors { get; }

    /// <summary>
    ///  Gets whether Retrocore writes its sectors. It only reads some formats, such as a Teledisk or a flux image.
    /// </summary>
    public bool CanWrite => _write is not null;

    /// <summary>
    ///  Gets the bytes that all of its sectors hold.
    /// </summary>
    public long Capacity => Sectors.Sum(sector => (long)sector.Size);

    /// <summary>
    ///  Gets the bytes that the disk would hold if every track of it were formatted as its fullest is.
    /// </summary>
    public long FullCapacity
    {
        get => field == 0 ? Capacity : field;
        init;
    }

    /// <summary>
    ///  Gets whether the disk has more than <see cref="Sectors"/>, or should: a sector's ID without its data, a sector that
    ///  is missing from a track that has fewer than the others, a track with none among them, two sectors with one number
    ///  and other data, or a sector or track that the format has no place for.
    /// </summary>
    internal bool LeavesOut { get; init; }

    /// <inheritdoc/>
    public string FileSystem => "Sectors";

    /// <inheritdoc/>
    public string Name => "";

    /// <inheritdoc/>
    public VolumeSpace? Space => null;

    /// <inheritdoc/>
    public IReadOnlyList<string> Problems => [];

    /// <summary>
    ///  Opens the disk in an image.
    /// </summary>
    /// <param name="image">The image's bytes, which are not changed.</param>
    /// <param name="extension">The image's extension, with or without its dot, or null.</param>
    /// <param name="reading">
    ///  How the image reads, one that <see cref="MediaRecognizer"/> gave, or null for the likeliest.
    /// </param>
    /// <returns>The disk, which has no sectors when none reads, as on an unformatted one.</returns>
    /// <exception cref="InvalidDataException">The image is of a tape, or does not read.</exception>
    public static RawDisk Open(byte[] image, string? extension = null, MediaReading? reading = null)
    {
        ArgumentNullException.ThrowIfNull(image);
        reading ??= MediaRecognizer.Read(image, extension)[0];
        return RawDisks.Read(image, (extension ?? "").TrimStart('.').ToUpperInvariant(), reading.Format);
    }

    /// <summary>
    ///  Finds a sector.
    /// </summary>
    /// <param name="address">Its <see cref="RawSector.Address"/>.</param>
    /// <returns>Its place in <see cref="Sectors"/>, or -1 when there is none.</returns>
    public int Find(string address)
    {
        ArgumentNullException.ThrowIfNull(address);
        for (int index = 0; index < Sectors.Count; index++)
        {
            if (Sectors[index].Address == address) { return index; }
        }

        return -1;
    }

    /// <summary>
    ///  Gets a sector's name, such as <c>track 1, side 0, sector 5</c>.
    /// </summary>
    /// <param name="index">Its place in <see cref="Sectors"/>.</param>
    /// <returns>The name.</returns>
    public string NameOf(int index) => Sectors[index].Name(Unit);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   No file system says what has a sector, so each is <see cref="SectorKind.Blank"/> or
    ///   <see cref="SectorKind.Written"/>, by its bytes.
    ///  </para>
    /// </remarks>
    /// <exception cref="InvalidDataException">The disk has no sectors.</exception>
    public SectorMap Map()
    {
        if (Sectors.Count == 0) { throw new InvalidDataException(NotFormatted); }
        SectorUse[] uses = [.. Enumerable.Range(0, Sectors.Count).Select(Use)];
        if (Sectors[0].Track is null)
        {
            return new(Unit, HasTracks: false, BlocksInRow, Sectors[0].Number, Sectors[0].Size, uses);
        }

        int[] tracks = [.. Sectors.GroupBy(sector => (sector.Track, sector.Side)).Select(track => track.Count())];
        return new(Unit, HasTracks: true, tracks.Max(), First: 0, Sectors[0].Size, uses)
        {
            TrackLengths = tracks,
            Names = [.. Sectors.Select(sector => sector.Name(Unit))]
        };

        SectorUse Use(int index) => new(KindOf(index), []) { Damage = Sectors[index].Problem };
    }

    /// <inheritdoc/>
    public byte[] ReadSector(int index)
    {
        SectorFiles.CheckSector(index, Sectors.Count);
        return Sectors[index].HasData
            ? _read(index)
            : throw new InvalidDataException($"{NameOf(index)} did not read from the disk.");
    }

    /// <inheritdoc/>
    public byte[] WriteSector(int index, ReadOnlySpan<byte> contents)
    {
        SectorFiles.CheckSector(index, Sectors.Count);
        SectorFiles.CheckSize(contents.Length, Sectors[index].Size);
        if (_write is null)
        {
            throw new InvalidDataException($"Retrocore only reads {Format} images of this kind. Convert it to another format to change it.");
        }

        return _write(index, contents.ToArray());
    }

    /// <inheritdoc/>
    public IReadOnlyList<MediaFile> List(string directory = "") => string.IsNullOrEmpty(directory) ? [] : throw NoFile(directory);

    /// <inheritdoc/>
    public byte[] Read(string path) => throw NoFile(path);

    /// <inheritdoc/>
    public HostFile Export(string path) => throw NoFile(path);

    private static FileNotFoundException NoFile(string path) => new($"The disk's sectors have no file '{path}'.", path);

    private SectorKind KindOf(int index)
    {
        if (!Sectors[index].HasData) { return SectorKind.Blank; }
        ReadOnlySpan<byte> bytes = _read(index);
        return bytes.ContainsAnyExcept(bytes[0]) ? SectorKind.Written : SectorKind.Blank;
    }
}
