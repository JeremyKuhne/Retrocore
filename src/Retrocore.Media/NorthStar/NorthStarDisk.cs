// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.NorthStar;

/// <summary>
///  A 5.25-inch hard-sectored disk for North Star's single density controller: 35 tracks of 10 sectors of 256 bytes, as
///  the <c>.nsi</c> images of the North Star archives keep it.
/// </summary>
/// <remarks>
///  <para>
///   The image is the sectors' data in order, track by track, 89,600 bytes. The disk has more: by the <i>MICRO-DISK
///   System MDS-A</i> manual (North Star, 1977, p. 13), a sector is 16 bytes of zeros, the sync character $FB, its 256
///   bytes and a check character. The controller writes the first zeros itself and the software the rest, so a sector
///   can also hold something else: a wrong check character, or no sync character. The disk keeps such a sector as it was
///   written, but its image, and so a saved disk, has only the 256 bytes.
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
    ///  The bytes of data in a sector.
    /// </summary>
    public const int SectorBytes = 256;

    /// <summary>
    ///  The bytes of the image.
    /// </summary>
    public const int ImageBytes = Tracks * SectorsPerTrack * SectorBytes;

    /// <summary>
    ///  The character that marks the start of a sector's data.
    /// </summary>
    public const byte Sync = 0xFB;

    /// <summary>
    ///  The bytes software can write in a sector before the next sector hole: 20 ms is 2,500 bits, and the first is
    ///  the twenty-first of them.
    /// </summary>
    public const int RecordedBytes = 310;

    // The zeros the manual has the software write after the controller's own.
    private const int LeadingZeros = 15;

    private readonly byte[] _image;

    // The sectors whose recording is not zeros, sync, data and the right check character, by number on the disk.
    private readonly Dictionary<int, byte[]> _irregular = [];
    private bool _writeProtected;

    private NorthStarDisk(byte[] image) => _image = image;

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
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The image's bytes.</param>
    /// <returns>The disk, unchanged since it was read.</returns>
    /// <exception cref="InvalidDataException">The image is not 89,600 bytes.</exception>
    public static NorthStarDisk Load(ReadOnlySpan<byte> image) => image.Length switch
    {
        ImageBytes => new(image.ToArray()),
        2 * ImageBytes or 4 * ImageBytes => throw new InvalidDataException(
            $"The image is {image.Length:N0} bytes, a double density North Star disk, which the single density controller does not read."),
        _ => throw new InvalidDataException(
            $"A North Star single density disk image is {ImageBytes:N0} bytes (35 tracks of 10 256-byte sectors), not {image.Length:N0}.")
    };

    /// <summary>
    ///  Makes a disk whose sectors are all zeros.
    /// </summary>
    /// <returns>The disk.</returns>
    public static NorthStarDisk Blank() => new(new byte[ImageBytes]);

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
    ///  Reads what is recorded in a sector, from the first byte software writes.
    /// </summary>
    /// <param name="track">The track, 0-34.</param>
    /// <param name="sector">The sector, 0-9.</param>
    /// <param name="recording">Receives the <see cref="RecordedBytes"/> bytes.</param>
    public void ReadRecording(int track, int sector, Span<byte> recording)
    {
        int number = Number(track, sector);
        if (_irregular.TryGetValue(number, out byte[]? irregular))
        {
            irregular.CopyTo(recording);
            return;
        }

        recording[..RecordedBytes].Clear();
        ReadOnlySpan<byte> data = Data(number);
        recording[LeadingZeros] = Sync;
        data.CopyTo(recording[(LeadingZeros + 1)..]);
        recording[LeadingZeros + 1 + SectorBytes] = Check(data);
    }

    /// <summary>
    ///  Records a sector. Recording the data it already has changes nothing.
    /// </summary>
    /// <param name="track">The track, 0-34.</param>
    /// <param name="sector">The sector, 0-9.</param>
    /// <param name="recording">The <see cref="RecordedBytes"/> bytes from the first that software writes.</param>
    public void WriteRecording(int track, int sector, ReadOnlySpan<byte> recording)
    {
        if (recording.Length != RecordedBytes)
        {
            throw new ArgumentException($"A recording is {RecordedBytes} bytes.", nameof(recording));
        }

        int number = Number(track, sector);
        Span<byte> image = Data(number);
        int start = recording.IndexOfAnyExcept((byte)0);
        bool whole = start >= 0 && recording[start] == Sync && start + 1 + SectorBytes < RecordedBytes;
        ReadOnlySpan<byte> data = whole ? recording.Slice(start + 1, SectorBytes) : default;
        bool regular = whole && Check(data) == recording[start + 1 + SectorBytes];
        if (regular)
        {
            if (!_irregular.Remove(number) && data.SequenceEqual(image)) { return; }
        }
        else
        {
            _irregular[number] = recording.ToArray();
        }

        if (whole) { data.CopyTo(image); }
        IsDirty = true;
        Version++;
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

    private Span<byte> Data(int number) => _image.AsSpan(number * SectorBytes, SectorBytes);

    private static int Number(int track, int sector)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(track);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(track, Tracks);
        ArgumentOutOfRangeException.ThrowIfNegative(sector);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(sector, SectorsPerTrack);
        return (track * SectorsPerTrack) + sector;
    }
}
