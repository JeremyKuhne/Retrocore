// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.NorthStar;

/// <summary>
///  A 5.25-inch hard-sectored disk for North Star's single and double density controllers: 35 tracks of 10 sectors of
///  256 bytes (single density, 89,600 bytes) or 512 bytes (double density, 179,200 bytes), as the <c>.nsi</c> images of
///  the North Star archives keep it.
/// </summary>
/// <remarks>
///  <para>
///   The image is the sectors' data in order, track by track. The disk has more: by the <i>MICRO-DISK System MDS-A</i>
///   manual (North Star, 1977, p. 13) and the <i>MICRO-DISK System MDS-A-D Double Density</i> manual (North Star, 1978,
///   p. 33), a single density sector is 16 bytes of zeros, the sync character $FB, its 256 bytes and a check character,
///   and a double density sector is 32 bytes of zeros, two $FB sync characters, its 512 bytes and a check character.
///   The controller writes the first byte of zeros itself and the software the rest, so a sector can also hold
///   something else: a wrong check character, or no sync character. The disk keeps such a sector as it was written, and
///   tracks each sector's density in memory when mixed single- and double-density sectors are written; however, the raw
///   <c>.nsi</c> image format stores only sector data (89,600 bytes for single density, or 179,200 bytes once any
///   sector is double density, with single-density sectors zero-padded in their upper 256 bytes) and no per-sector
///   density metadata, so reloading a saved 179,200-byte <c>.nsi</c> treats every sector as double density.
///  </para>
/// </remarks>
public sealed class NorthStarDisk : IMedium
{
    /// <summary>
    ///  The snapshot kind: the raw image.
    /// </summary>
    public const string SnapshotKind = "north-star-nsi";

    /// <summary>
    ///  The tracks on the disk.
    /// </summary>
    public const int Tracks = 35;

    /// <summary>
    ///  The sectors on a track.
    /// </summary>
    public const int SectorsPerTrack = 10;

    /// <summary>
    ///  The bytes of data in a single density sector.
    /// </summary>
    public const int SectorBytes = 256;

    /// <summary>
    ///  The bytes of data in a double density sector.
    /// </summary>
    public const int DoubleDensitySectorBytes = 512;

    /// <summary>
    ///  The bytes of a single density image.
    /// </summary>
    public const int ImageBytes = Tracks * SectorsPerTrack * SectorBytes;

    /// <summary>
    ///  The bytes of a single-sided double density image.
    /// </summary>
    public const int DoubleDensityImageBytes = Tracks * SectorsPerTrack * DoubleDensitySectorBytes;

    /// <summary>
    ///  The character that marks the start of a sector's data.
    /// </summary>
    public const byte Sync = 0xFB;

    /// <summary>
    ///  The bytes software can write in a single density sector before the next sector hole: 20 ms is 2,500 bits, and
    ///  the first is the twenty-first of them.
    /// </summary>
    public const int RecordedBytes = 310;

    /// <summary>
    ///  The bytes software can write in a double density sector before the next sector hole: 20 ms is 5,000 bits, after
    ///  the 24-bit window and the controller's own byte of zeros.
    /// </summary>
    public const int DoubleDensityRecordedBytes = 621;

    private const int TotalSectors = Tracks * SectorsPerTrack;

    // The zeros the manuals have the software write after the controller's own byte.
    private const int LeadingZeros = 15;
    private const int DoubleDensityLeadingZeros = 31;

    private byte[] _image;
    private readonly bool[] _doubleDensity = new bool[TotalSectors];

    // The sectors whose recording is not zeros, sync, data and the right check character, by number on the disk.
    private readonly Dictionary<int, byte[]> _irregular = [];
    private bool _writeProtected;

    private NorthStarDisk(byte[] image, bool doubleDensity)
    {
        _image = image;
        if (doubleDensity) { Array.Fill(_doubleDensity, value: true); }
    }

    /// <summary>
    ///  Gets whether the disk's image is double density (179,200 bytes rather than 89,600).
    /// </summary>
    public bool IsDoubleDensity => _image.Length == DoubleDensityImageBytes;

    /// <inheritdoc/>
    public long Version { get; private set; }

    /// <inheritdoc/>
    public bool IsDirty { get; private set; }

    /// <inheritdoc/>
    public bool IsWriteProtected
    {
        get => _writeProtected;
        set
        {
            if (value == _writeProtected) { return; }
            _writeProtected = value;
            Version++;
        }
    }

    /// <summary>
    ///  Reads a single density image.
    /// </summary>
    /// <param name="image">The image's bytes.</param>
    /// <returns>The disk, unchanged since it was read.</returns>
    /// <exception cref="InvalidDataException">The image is not 89,600 bytes.</exception>
    public static NorthStarDisk Load(ReadOnlySpan<byte> image) => image.Length switch
    {
        ImageBytes => new(image.ToArray(), doubleDensity: false),
        DoubleDensityImageBytes or 2 * DoubleDensityImageBytes => throw new InvalidDataException(
            $"The image is {image.Length:N0} bytes, a double density North Star disk, which the single density controller does not read."),
        _ => throw new InvalidDataException(
            $"A North Star single density disk image is {ImageBytes:N0} bytes (35 tracks of 10 256-byte sectors), not {image.Length:N0}.")
    };

    /// <summary>
    ///  Reads a single density (89,600-byte) or single-sided double density (179,200-byte) image.
    /// </summary>
    /// <param name="image">The image's bytes.</param>
    /// <returns>The disk, unchanged since it was read.</returns>
    /// <exception cref="InvalidDataException">The image is neither 89,600 nor 179,200 bytes.</exception>
    public static NorthStarDisk LoadAny(ReadOnlySpan<byte> image) => image.Length switch
    {
        ImageBytes => new(image.ToArray(), doubleDensity: false),
        DoubleDensityImageBytes => new(image.ToArray(), doubleDensity: true),
        2 * DoubleDensityImageBytes => throw new InvalidDataException(
            $"The image is {image.Length:N0} bytes, a double-sided North Star disk, "
                + "which the single-sided SA-400 drives do not read."),
        _ => throw new InvalidDataException(
            $"A North Star disk image is {ImageBytes:N0} bytes (single density) or "
                + $"{DoubleDensityImageBytes:N0} bytes (double density), not {image.Length:N0}.")
    };

    /// <summary>
    ///  Makes a single density disk whose sectors are all zeros.
    /// </summary>
    /// <returns>The disk.</returns>
    public static NorthStarDisk Blank() => new(new byte[ImageBytes], doubleDensity: false);

    /// <summary>
    ///  Makes a double density disk whose sectors are all zeros.
    /// </summary>
    /// <returns>The disk.</returns>
    public static NorthStarDisk BlankDoubleDensity() => new(new byte[DoubleDensityImageBytes], doubleDensity: true);

    /// <summary>
    ///  Works out a sector's check character: from zero, each byte is exclusive-ORed in and the result cycled left.
    /// </summary>
    /// <param name="data">The sector's data.</param>
    /// <returns>The character.</returns>
    public static byte Check(ReadOnlySpan<byte> data)
    {
        byte check = 0;
        foreach (byte value in data) { check = byte.RotateLeft((byte)(check ^ value), 1); }
        return check;
    }

    /// <summary>
    ///  Gets whether a sector is recorded in double density.
    /// </summary>
    /// <param name="track">The track, 0-34.</param>
    /// <param name="sector">The sector, 0-9.</param>
    /// <returns>True when the sector is double density; false when single density.</returns>
    public bool IsSectorDoubleDensity(int track, int sector) => _doubleDensity[Number(track, sector)];

    /// <summary>
    ///  Reads what is recorded in a sector, from the first byte software writes.
    /// </summary>
    /// <param name="track">The track, 0-34.</param>
    /// <param name="sector">The sector, 0-9.</param>
    /// <param name="recording">
    ///  Receives the <see cref="RecordedBytes"/> (single density) or <see cref="DoubleDensityRecordedBytes"/> (double
    ///  density) bytes.
    /// </param>
    public void ReadRecording(int track, int sector, Span<byte> recording)
    {
        int number = Number(track, sector);
        bool doubleDensity = _doubleDensity[number];
        int length = doubleDensity ? DoubleDensityRecordedBytes : RecordedBytes;
        if (recording.Length < length)
        {
            throw new ArgumentException($"The sector's recording is {length} bytes.", nameof(recording));
        }

        if (_irregular.TryGetValue(number, out byte[]? irregular))
        {
            irregular.CopyTo(recording);
            return;
        }

        recording[..length].Clear();
        if (doubleDensity)
        {
            ReadOnlySpan<byte> data = DoubleDensityData(number);
            recording[DoubleDensityLeadingZeros] = Sync;
            recording[DoubleDensityLeadingZeros + 1] = Sync;
            data.CopyTo(recording[(DoubleDensityLeadingZeros + 2)..]);
            recording[DoubleDensityLeadingZeros + 2 + DoubleDensitySectorBytes] = Check(data);
            return;
        }

        ReadOnlySpan<byte> single = SingleDensityData(number);
        recording[LeadingZeros] = Sync;
        single.CopyTo(recording[(LeadingZeros + 1)..]);
        recording[LeadingZeros + 1 + SectorBytes] = Check(single);
    }

    /// <summary>
    ///  Records a sector in single density (<see cref="RecordedBytes"/> bytes) or double density
    ///  (<see cref="DoubleDensityRecordedBytes"/> bytes). Recording the data it already has changes nothing.
    /// </summary>
    /// <param name="track">The track, 0-34.</param>
    /// <param name="sector">The sector, 0-9.</param>
    /// <param name="recording">The bytes from the first that software writes.</param>
    public void WriteRecording(int track, int sector, ReadOnlySpan<byte> recording)
    {
        if (recording.Length is not (RecordedBytes or DoubleDensityRecordedBytes))
        {
            throw new ArgumentException(
                $"A recording is {RecordedBytes} or {DoubleDensityRecordedBytes} bytes.",
                nameof(recording));
        }

        int number = Number(track, sector);
        if (recording.Length == DoubleDensityRecordedBytes)
        {
            WriteDoubleDensity(number, recording);
            return;
        }

        WriteSingleDensity(number, recording);
    }

    /// <summary>
    ///  Gets the image, as it would be saved.
    /// </summary>
    /// <returns>A copy of its bytes.</returns>
    public byte[] ToImage() => [.. _image];

    /// <inheritdoc/>
    public MediumSnapshot Snapshot() => new(SnapshotKind, Version, _writeProtected, ToImage());

    /// <inheritdoc/>
    public void MarkSaved() => IsDirty = false;

    /// <inheritdoc/>
    public void MarkChanged() => IsDirty = true;

    private void WriteSingleDensity(int number, ReadOnlySpan<byte> recording)
    {
        int start = recording.IndexOfAnyExcept((byte)0);
        bool whole = start >= 0 && recording[start] == Sync && start + 1 + SectorBytes < RecordedBytes;
        ReadOnlySpan<byte> data = whole ? recording.Slice(start + 1, SectorBytes) : default;
        bool regular = whole && Check(data) == recording[start + 1 + SectorBytes];
        if (regular)
        {
            bool removed = _irregular.Remove(number);
            if (!_doubleDensity[number] && !removed && data.SequenceEqual(SingleDensityData(number)))
            {
                return;
            }
        }
        else
        {
            _irregular[number] = recording.ToArray();
        }

        _doubleDensity[number] = false;
        if (whole)
        {
            if (IsDoubleDensity)
            {
                Span<byte> slot = DoubleDensityData(number);
                data.CopyTo(slot);
                slot[SectorBytes..].Clear();
            }
            else
            {
                data.CopyTo(SingleDensityData(number));
            }
        }

        IsDirty = true;
        Version++;
    }

    private void WriteDoubleDensity(int number, ReadOnlySpan<byte> recording)
    {
        int start = recording.IndexOfAnyExcept((byte)0);
        bool whole = start >= 0
            && start + 2 + DoubleDensitySectorBytes < DoubleDensityRecordedBytes
            && recording[start] == Sync
            && recording[start + 1] == Sync;

        ReadOnlySpan<byte> data = whole ? recording.Slice(start + 2, DoubleDensitySectorBytes) : default;
        bool regular = whole && Check(data) == recording[start + 2 + DoubleDensitySectorBytes];
        if (regular)
        {
            bool removed = _irregular.Remove(number);
            if (_doubleDensity[number] && !removed && data.SequenceEqual(DoubleDensityData(number)))
            {
                return;
            }
        }
        else
        {
            _irregular[number] = recording.ToArray();
        }

        PromoteToDoubleDensityImage();
        _doubleDensity[number] = true;
        if (whole) { data.CopyTo(DoubleDensityData(number)); }
        IsDirty = true;
        Version++;
    }

    private void PromoteToDoubleDensityImage()
    {
        if (IsDoubleDensity) { return; }
        byte[] expanded = new byte[DoubleDensityImageBytes];
        for (int sector = 0; sector < TotalSectors; sector++)
        {
            _image.AsSpan(sector * SectorBytes, SectorBytes)
                .CopyTo(expanded.AsSpan(sector * DoubleDensitySectorBytes, SectorBytes));
        }

        _image = expanded;
    }

    private Span<byte> SingleDensityData(int number) => IsDoubleDensity
        ? _image.AsSpan(number * DoubleDensitySectorBytes, SectorBytes)
        : _image.AsSpan(number * SectorBytes, SectorBytes);

    private Span<byte> DoubleDensityData(int number) =>
        _image.AsSpan(number * DoubleDensitySectorBytes, DoubleDensitySectorBytes);

    private static int Number(int track, int sector)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(track);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(track, Tracks);
        ArgumentOutOfRangeException.ThrowIfNegative(sector);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(sector, SectorsPerTrack);
        return (track * SectorsPerTrack) + sector;
    }
}
