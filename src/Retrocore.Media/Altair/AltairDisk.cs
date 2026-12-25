// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Altair;

/// <summary>
///  A hard-sectored disk for the Altair, of 137-byte sectors: an 8-inch one for the 88-DCDD, 77 tracks of 32 sectors, or a
///  5.25-inch one for the 88-MDS, 35 of 16 (<see cref="AltairDiskLayout"/>), as SIMH's <c>altairz80</c> and the Altair
///  archives keep them.
/// </summary>
/// <remarks>
///  <para>
///   The image is the sectors in order, track by track, each track's in the order the disk's holes number them: 337,568
///   bytes, or a Minidisk's 76,720. Many images in the archives are 96 bytes longer, or a Minidisk's 80, a remnant of the
///   tools that made them; the extra bytes are kept as they are, so an image saves back byte for byte.
///  </para>
///  <para>
///   A sector's 137 bytes are what the controller reads, whatever the software wrote there: Altair DOS, Disk BASIC
///   and CP/M each lay their own header, data and checksum in them.
///  </para>
/// </remarks>
public sealed class AltairDisk : IMedium
{
    /// <summary>
    ///  The snapshot kind: the raw image.
    /// </summary>
    public const string SnapshotKind = "altair-dsk";

    /// <summary>
    ///  The tracks on an 8-inch disk.
    /// </summary>
    public const int Tracks = 77;

    /// <summary>
    ///  The sectors on an 8-inch disk's track.
    /// </summary>
    public const int SectorsPerTrack = 32;

    /// <summary>
    ///  The bytes in a sector.
    /// </summary>
    public const int SectorBytes = 137;

    /// <summary>
    ///  The bytes of an 8-inch image's sectors.
    /// </summary>
    public const int ImageBytes = Tracks * SectorsPerTrack * SectorBytes;

    /// <summary>
    ///  The bytes that follow the sectors in many 8-inch images.
    /// </summary>
    public const int TrailerBytes = 96;

    private readonly byte[] _image;
    private bool _writeProtected;

    private AltairDisk(byte[] image, AltairDiskLayout layout)
    {
        _image = image;
        Layout = layout;
    }

    /// <summary>
    ///  Gets the disk's tracks and sectors, which say which controller it is for.
    /// </summary>
    public AltairDiskLayout Layout { get; }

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
    ///  Gets whether the image has bytes after its sectors.
    /// </summary>
    public bool HasTrailer => _image.Length > Layout.ImageBytes;

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The image's bytes.</param>
    /// <returns>The disk, unchanged since it was read.</returns>
    /// <exception cref="InvalidDataException">The image is no Altair disk's size.</exception>
    public static AltairDisk Load(ReadOnlySpan<byte> image)
    {
        AltairDiskLayout eightInch = AltairDiskLayout.EightInch;
        AltairDiskLayout minidisk = AltairDiskLayout.Minidisk;
        AltairDiskLayout layout = AltairDiskLayout.Find(image.Length) ?? throw new InvalidDataException(
            $"An Altair disk image is {eightInch.ImageBytes:N0} bytes for an 8-inch disk or {minidisk.ImageBytes:N0} for a "
                + $"Minidisk, or {eightInch.ImageBytes + eightInch.TrailerBytes:N0} or "
                + $"{minidisk.ImageBytes + minidisk.TrailerBytes:N0} with a trailer, not {image.Length:N0}.");

        return new AltairDisk(image.ToArray(), layout);
    }

    /// <summary>
    ///  Makes a blank disk: every byte zero, as a disk no one has formatted.
    /// </summary>
    /// <param name="layout">Its layout, or null for an 8-inch disk.</param>
    /// <returns>The disk.</returns>
    public static AltairDisk Blank(AltairDiskLayout? layout = null)
    {
        layout ??= AltairDiskLayout.EightInch;
        return new(new byte[layout.ImageBytes], layout);
    }

    /// <summary>
    ///  Reads a sector's bytes.
    /// </summary>
    /// <param name="track">The track, from 0.</param>
    /// <param name="sector">The sector, from 0.</param>
    /// <param name="bytes">Receives its 137 bytes.</param>
    public void ReadSector(int track, int sector, Span<byte> bytes) =>
        _image.AsSpan(Offset(track, sector), SectorBytes).CopyTo(bytes);

    /// <summary>
    ///  Writes a sector's bytes. Writing the bytes it already has changes nothing.
    /// </summary>
    /// <param name="track">The track, from 0.</param>
    /// <param name="sector">The sector, from 0.</param>
    /// <param name="bytes">Its 137 bytes.</param>
    public void WriteSector(int track, int sector, ReadOnlySpan<byte> bytes)
    {
        if (bytes.Length != SectorBytes) { throw new ArgumentException("A sector is 137 bytes.", nameof(bytes)); }
        Span<byte> target = _image.AsSpan(Offset(track, sector), SectorBytes);
        if (target.SequenceEqual(bytes)) { return; }
        bytes.CopyTo(target);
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

    private int Offset(int track, int sector)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(track);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(track, Layout.Tracks);
        ArgumentOutOfRangeException.ThrowIfNegative(sector);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(sector, Layout.SectorsPerTrack);
        return ((track * Layout.SectorsPerTrack) + sector) * SectorBytes;
    }
}
