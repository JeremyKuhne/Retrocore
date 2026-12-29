// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Atari;

/// <summary>
///  An Atari 8-bit floppy disk as its sectors: 128-byte single or enhanced density, or 256-byte double density with
///  the three boot sectors of 128 bytes, as <c>.atr</c> and <c>.xfd</c> images hold them.
/// </summary>
/// <remarks>
///  <para>
///   An ATR file is a 16-byte header (<c>$96 $02</c>, the image's size in 16-byte paragraphs, the sector size, the
///   size's high byte at offset 6, and at offset 15 the flags, whose bit 0 is the lock, APE's read-only flag, which
///   atari800 takes as any bit set there) and then the sectors in order from sector 1. In double density the first
///   three sectors are 128 bytes, or 256 bytes padded in some older images; either reads. An XFD file is
///   single-density sectors with no header, so keeps no lock. The image is saved as an ATR with the three boot sectors
///   at 128 bytes and its lock in the flags.
///  </para>
///  <para>
///   An ATX image (<see cref="AtxFormat"/>) also has each track as a controller finds it, so a copy-protected disk's bad,
///   weak, missing and repeated sectors, and where each is: its disk keeps them in <see cref="Tracks"/>. The numbered
///   sectors are then the first good copy of each. An ATX isn't saved, only kept in a snapshot: the disk saves as an
///   ATR or XFD, with what that loses said.
///  </para>
/// </remarks>
public sealed class AtariDisk : IImageLock
{
    /// <summary>
    ///  The snapshot kind: the disk as an ATR image, or an ATX for one with <see cref="Tracks"/>.
    /// </summary>
    public const string SnapshotKind = "atari-disk";

    /// <summary>
    ///  How many bytes an ATR has before its sectors.
    /// </summary>
    internal const int HeaderSize = 16;

    // The tracks of a disk, and the sectors on one of 128-byte FM or 256-byte sectors, and of 128-byte MFM ones.
    private const int TracksPerDisk = 40;
    private const int SectorsPerTrack = 18;
    private const int EnhancedSectorsPerTrack = 26;

    // The header's flags, and the flag that locks the disk.
    private const int FlagsOffset = 15;
    private const byte LockedFlag = 0x01;

    private byte[] _data;
    private bool _writeProtected;

    // The sectors on each of the disk's tracks, when it has them.
    private int _sectorsPerTrack = SectorsPerTrack;

    private AtariDisk(int sectorSize, int sectorCount, byte[] data, bool writeProtected)
    {
        SectorSize = sectorSize;
        SectorCount = sectorCount;
        _data = data;
        _writeProtected = writeProtected;
    }

    /// <summary>
    ///  Gets the sector size: 128, or 256 for double density.
    /// </summary>
    public int SectorSize { get; private set; }

    /// <summary>
    ///  Gets the number of sectors: 720 single density, 1,040 enhanced density.
    /// </summary>
    public int SectorCount { get; private set; }

    /// <summary>
    ///  Gets the disk's tracks as a controller finds them, for one read from an ATX image or flux captures, or null. They change only
    ///  through <see cref="WriteSector"/> and <see cref="ReplaceTrack"/>, and formatting the disk leaves it none.
    /// </summary>
    public FloppyDisk? Tracks { get; private set; }

    /// <inheritdoc/>
    public long Version { get; private set; }

    /// <summary>
    ///  Gets whether writes have changed the disk since it was loaded or last saved.
    /// </summary>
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
            if (LockInImage) { IsDirty = true; }
        }
    }

    /// <inheritdoc/>
    public bool LockInImage { get; set; }

    /// <summary>
    ///  Creates a blank, formatted disk: all sectors zero.
    /// </summary>
    /// <param name="sectorCount">The sectors: 720 for single or double density, 1,040 for enhanced density.</param>
    /// <param name="sectorSize">128, or 256 for double density.</param>
    /// <returns>The disk.</returns>
    public static AtariDisk Create(int sectorCount = 720, int sectorSize = 128)
    {
        if (sectorSize is not (128 or 256)) { throw new ArgumentOutOfRangeException(nameof(sectorSize)); }
        ArgumentOutOfRangeException.ThrowIfLessThan(sectorCount, 3);
        return new(sectorSize, sectorCount, new byte[DataSize(sectorSize, sectorCount)], writeProtected: false);
    }

    /// <summary>
    ///  Reads an ATR, ATX or XFD image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="writeProtected">
    ///  Whether to protect the disk from writes, besides any lock its image stores: an ATR whose flags lock it loads
    ///  locked either way.
    /// </param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image isn't an ATR or an ATX, or whole 128-byte sectors.</exception>
    public static AtariDisk Load(ReadOnlySpan<byte> image, bool writeProtected = false)
    {
        if (IsAtx(image))
        {
            return OfTracks(AtxFormat.Read(image), writeProtected);
        }

        if (IsAtr(image))
        {
            writeProtected |= (image[FlagsOffset] & LockedFlag) != 0;

            int sectorSize = BinaryPrimitives.ReadUInt16LittleEndian(image[4..]);
            if (sectorSize is not (128 or 256))
            {
                throw new InvalidDataException($"ATR sectors of {sectorSize} bytes aren't supported.");
            }

            int bytes = BodyLength(image);
            ReadOnlySpan<byte> body = image[HeaderSize..];
            if (bytes > body.Length) { bytes = body.Length; }
            body = body[..bytes];
            if (sectorSize == 128)
            {
                if (body.Length < 384)
                {
                    throw new InvalidDataException("The ATR holds fewer than the three boot sectors.");
                }

                if (body.Length % 128 != 0) { throw new InvalidDataException("The ATR's sectors aren't whole."); }

                return new(128, body.Length / 128, body.ToArray(), writeProtected);
            }

            // Double density: the boot sectors are 128 bytes, or 256 padded.
            if (IsPaddedBody(body.Length))
            {
                int count = body.Length / 256;
                byte[] data = new byte[DataSize(256, count)];
                for (int sector = 0; sector < 3; sector++)
                {
                    body.Slice(sector * 256, 128).CopyTo(data.AsSpan(sector * 128));
                }

                body[768..].CopyTo(data.AsSpan(384));
                return new(256, count, data, writeProtected);
            }

            if (body.Length < 384)
            {
                throw new InvalidDataException("The ATR holds fewer than the three boot sectors.");
            }

            if ((body.Length - 384) % 256 != 0) { throw new InvalidDataException("The ATR's sectors aren't whole."); }

            return new(256, 3 + ((body.Length - 384) / 256), body.ToArray(), writeProtected);
        }

        if (image.Length == 0 || image.Length % 128 != 0)
        {
            throw new InvalidDataException("An XFD image is whole 128-byte sectors.");
        }

        return new(128, image.Length / 128, image.ToArray(), writeProtected);
    }

    /// <summary>
    ///  Makes a disk of tracks as a controller finds them.
    /// </summary>
    /// <param name="tracks">The tracks, which the disk keeps.</param>
    /// <param name="writeProtected">Whether to protect the disk from writes.</param>
    /// <returns>The disk.</returns>
    internal static AtariDisk OfTracks(FloppyDisk tracks, bool writeProtected)
    {
        AtariDisk disk = new(128, 0, [], writeProtected);
        disk.Tracks = tracks;
        disk.ReadTracks(tracks);
        return disk;
    }

    /// <summary>
    ///  Gets whether an image starts with an ATR header.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Whether it is an ATR.</returns>
    public static bool IsAtr(ReadOnlySpan<byte> image) => image.Length >= HeaderSize && image[0] == 0x96 && image[1] == 0x02;

    /// <summary>
    ///  Gets whether a double-density ATR has 256 bytes for each of the three boot sectors, of which 128 are theirs.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsPadded(ReadOnlySpan<byte> image) =>
        IsPaddedBody(Math.Min(image.Length - HeaderSize, BodyLength(image)));

    /// <summary>
    ///  Gets where a sector is among an image's sectors.
    /// </summary>
    /// <param name="sector">The sector, from 1.</param>
    /// <param name="sectorSize">The disk's sector size.</param>
    /// <param name="padded">Whether the boot sectors take as much as the others.</param>
    /// <returns>The offset of its first byte.</returns>
    internal static int OffsetOf(int sector, int sectorSize, bool padded) => padded || sectorSize == 128
        ? (sector - 1) * sectorSize
        : sector <= 3 ? (sector - 1) * 128 : 384 + ((sector - 4) * 256);

    // An ATR's bytes of sectors, by its header.
    private static int BodyLength(ReadOnlySpan<byte> image) =>
        (BinaryPrimitives.ReadUInt16LittleEndian(image[2..]) | (image[6] << 16)) * 16;

    /// <summary>
    ///  Gets whether an image is an ATR that ends before its header says that its sectors do.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsCutShort(ReadOnlySpan<byte> image) => IsAtr(image) && BodyLength(image) > image.Length - HeaderSize;

    private static bool IsPaddedBody(int length) => length >= 768 && length % 256 == 0;

    /// <summary>
    ///  Gets whether an image starts with an ATX header.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Whether it is an ATX.</returns>
    public static bool IsAtx(ReadOnlySpan<byte> image) => AtxFormat.IsAtx(image);

    /// <summary>
    ///  Gets a sector as it is on the disk's <see cref="Tracks"/>: the first copy that reads well with the usual data
    ///  mark, else the first that reads well, else the first with data, else the first a write could find, else one
    ///  whose ID field is bad.
    /// </summary>
    /// <param name="sector">The sector, from 1.</param>
    /// <returns>The sector, or null for one that isn't on them, or for a disk without them.</returns>
    public FloppySector? PhysicalSector(int sector) => Tracks is { } tracks ? PhysicalSector(tracks, sector) : null;

    /// <summary>
    ///  Gets a sector's size: 128 for the three boot sectors, else <see cref="SectorSize"/>.
    /// </summary>
    /// <param name="sector">The sector, from 1.</param>
    /// <returns>The size in bytes.</returns>
    public int SizeOf(int sector) => sector <= 3 ? 128 : SectorSize;

    /// <summary>
    ///  Reads a sector.
    /// </summary>
    /// <param name="sector">The sector, from 1.</param>
    /// <param name="destination">At least <see cref="SizeOf"/> bytes.</param>
    public void ReadSector(int sector, Span<byte> destination)
    {
        (int offset, int size) = Locate(sector);
        _data.AsSpan(offset, size).CopyTo(destination);
    }

    /// <summary>
    ///  Writes a sector.
    /// </summary>
    /// <param name="sector">The sector, from 1.</param>
    /// <param name="source">The sector's bytes, <see cref="SizeOf"/> of them.</param>
    /// <exception cref="InvalidOperationException">
    ///  The disk is write-protected, or the sector has no good ID field on its <see cref="Tracks"/>.
    /// </exception>
    public void WriteSector(int sector, ReadOnlySpan<byte> source)
    {
        if (_writeProtected) { throw new InvalidOperationException("The disk is write-protected."); }
        (int offset, int size) = Locate(sector);
        if (Tracks is { } tracks)
        {
            if (PhysicalSector(tracks, sector) is not { IdCrcError: false } physical)
            {
                throw new InvalidOperationException($"Sector {sector} has no good ID field on the disk's tracks.");
            }

            byte[] data = physical.Data.ToArray();
            source[..Math.Min(size, data.Length)].CopyTo(data);
            tracks.Write(physical, data, 0xFB);
        }

        source[..size].CopyTo(_data.AsSpan(offset, size));
        IsDirty = true;
        Version++;
    }

    /// <summary>
    ///  Clears every sector, as formatting does.
    /// </summary>
    public void Format()
    {
        if (_writeProtected) { throw new InvalidOperationException("The disk is write-protected."); }
        Array.Clear(_data);
        Tracks = null;
        IsDirty = true;
        Version++;
    }

    /// <summary>
    ///  Replaces one of the disk's <see cref="Tracks"/>, as a drive that wrote to it does. Once every track is as an
    ///  Atari formats it, the disk no longer has them, and holds only its numbered sectors.
    /// </summary>
    /// <param name="track">The track, from 0.</param>
    /// <param name="sectors">The track's sectors in rotational order.</param>
    /// <exception cref="InvalidOperationException">
    ///  The disk is write-protected, or has no <see cref="Tracks"/>.
    /// </exception>
    public void ReplaceTrack(int track, IEnumerable<FloppySector> sectors)
    {
        if (_writeProtected) { throw new InvalidOperationException("The disk is write-protected."); }
        if (Tracks is not { } tracks)
        {
            throw new InvalidOperationException("The disk has only its numbered sectors.");
        }

        tracks.Format(track, 0, sectors);
        ReadTracks(tracks);
        if (IsPlain(tracks)) { Tracks = null; }
        IsDirty = true;
        Version++;
    }

    /// <summary>
    ///  Formats the disk in another density: it takes the new sectors, all cleared.
    /// </summary>
    /// <param name="sectorCount">The sectors: 720 for single or double density, 1,040 for enhanced density.</param>
    /// <param name="sectorSize">128, or 256 for double density.</param>
    /// <exception cref="InvalidOperationException">The disk is write-protected.</exception>
    public void Format(int sectorCount, int sectorSize)
    {
        if (_writeProtected) { throw new InvalidOperationException("The disk is write-protected."); }
        if (sectorSize is not (128 or 256)) { throw new ArgumentOutOfRangeException(nameof(sectorSize)); }
        ArgumentOutOfRangeException.ThrowIfLessThan(sectorCount, 3);
        _data = new byte[DataSize(sectorSize, sectorCount)];
        Tracks = null;
        SectorSize = sectorSize;
        SectorCount = sectorCount;
        IsDirty = true;
        Version++;
    }

    /// <summary>
    ///  Writes the disk as an ATR image, with its lock in the header's flags.
    /// </summary>
    /// <returns>The image.</returns>
    public byte[] ToAtr()
    {
        byte[] image = new byte[HeaderSize + _data.Length];
        image[0] = 0x96;
        image[1] = 0x02;
        int paragraphs = _data.Length / 16;
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(2), (ushort)paragraphs);
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(4), (ushort)SectorSize);
        image[6] = (byte)(paragraphs >> 16);
        image[FlagsOffset] = _writeProtected ? LockedFlag : (byte)0;
        _data.CopyTo(image, HeaderSize);
        return image;
    }

    /// <summary>
    ///  Writes the disk as an XFD image: the sectors with no header, for single and enhanced density only.
    /// </summary>
    /// <returns>The image.</returns>
    /// <exception cref="InvalidOperationException">The disk is double density.</exception>
    public byte[] ToXfd() => SectorSize == 128
        ? (byte[])_data.Clone()
        : throw new InvalidOperationException("An XFD image holds only 128-byte sectors.");

    /// <inheritdoc/>
    public MediumSnapshot Snapshot()
    {
        byte[] image = Tracks is { } tracks ? AtxFormat.Write(tracks, SectorSize) : ToAtr();
        return new(SnapshotKind, Version, _writeProtected, image);
    }

    /// <summary>
    ///  Lists what of the disk's <see cref="Tracks"/> its numbered sectors don't hold.
    /// </summary>
    /// <returns>A sentence for each kind of loss.</returns>
    internal IReadOnlyList<string> TrackLosses()
    {
        if (Tracks is not { } tracks)
        {
            return [];
        }

        IEnumerable<FloppySector> sectors = tracks.Tracks().SelectMany(track => track.Sectors);
        int bad = sectors.Count(sector => !sector.HasData || sector.IdCrcError || sector.CrcError || sector.WeakOffset is not null);
        int deleted = sectors.Count(sector => sector.DataAddressMark != 0xFB);
        int repeated = tracks.Tracks().Sum(track => track.Sectors.Count - track.Sectors.DistinctBy(sector => sector.Sector).Count());
        int absent = Enumerable.Range(1, SectorCount).Count(sector => PhysicalSector(tracks, sector)?.HasData != true);
        int longer = sectors.Count(sector => sector.Data.Length > SectorSize);
        int unnumbered = sectors.Count(sector => sector.Sector < 1 || sector.Sector > _sectorsPerTrack);
        List<string> losses = ["Where each sector is on its track, which copy protection can depend on."];
        if (bad != 0) { losses.Add($"The errors of sectors that don't read well ({bad})."); }
        if (deleted != 0) { losses.Add($"The marks of deleted sectors ({deleted})."); }
        if (repeated != 0)
        {
            losses.Add($"The other copies of sectors that are on a track more than once ({repeated}).");
        }

        if (absent != 0) { losses.Add($"The sectors that are missing, which are written as zeros ({absent})."); }
        if (longer != 0)
        {
            losses.Add($"The length of long sectors, and their data past {SectorSize} bytes ({longer}).");
        }

        if (unnumbered != 0)
        {
            losses.Add($"The sectors whose numbers aren't 1 to {_sectorsPerTrack} ({unnumbered}).");
        }

        return losses;
    }

    /// <summary>
    ///  Records that the disk was saved to an image that holds it.
    /// </summary>
    public void MarkSaved() => IsDirty = false;

    /// <summary>
    ///  Records that the disk differs from its image, as after a save that could not hold all of it.
    /// </summary>
    public void MarkChanged() => IsDirty = true;

    // The numbered sectors, and the density, as the tracks have them.
    private void ReadTracks(FloppyDisk tracks)
    {
        // The first track with sectors tells the density, as it does a drive.
        IReadOnlyList<FloppySector> first = tracks.Tracks().Select(track => track.Sectors).FirstOrDefault() ?? [];
        bool mfm = first.Count != 0 && first[0].DoubleDensity;
        SectorSize = mfm && first.Count(sector => sector.Data.Length == 256) * 2 > first.Count ? 256 : 128;
        _sectorsPerTrack = mfm && SectorSize == 128 ? EnhancedSectorsPerTrack : SectorsPerTrack;
        SectorCount = _sectorsPerTrack * Math.Max(TracksPerDisk, tracks.Cylinders);
        _data = new byte[DataSize(SectorSize, SectorCount)];
        for (int sector = 1; sector <= SectorCount; sector++)
        {
            if (PhysicalSector(tracks, sector) is not { } physical) { continue; }
            (int offset, int size) = Locate(sector);
            physical.Data[..Math.Min(size, physical.Data.Length)].CopyTo(_data.AsSpan(offset, size));
        }
    }

    private FloppySector? PhysicalSector(FloppyDisk tracks, int sector)
    {
        int number = ((sector - 1) % _sectorsPerTrack) + 1;
        return tracks.Track((sector - 1) / _sectorsPerTrack, 0).Where(candidate => candidate.Sector == number).MinBy(Rank);

        static int Rank(FloppySector candidate) => candidate switch
        {
            { IdCrcError: true } => 4,
            { HasData: false } => 3,
            { CrcError: true } or { WeakOffset: not null } => 2,
            { DataAddressMark: not 0xFB } => 1,
            _ => 0,
        };
    }

    // Whether every track is as an Atari formats it, each sector there once and reading well, in one density.
    private bool IsPlain(FloppyDisk tracks)
    {
        if (tracks.Cylinders != TracksPerDisk) { return false; }
        bool mfm = _sectorsPerTrack == EnhancedSectorsPerTrack || SectorSize == 256;
        for (int track = 0; track < TracksPerDisk; track++)
        {
            IReadOnlyList<FloppySector> sectors = tracks.Track(track, 0);
            if (sectors.Count != _sectorsPerTrack || sectors.DistinctBy(sector => sector.Sector).Count() != sectors.Count)
            {
                return false;
            }

            foreach (FloppySector sector in sectors)
            {
                bool usual = sector.Angle is null
                    && sector.HasData
                    && !sector.IdCrcError
                    && !sector.CrcError
                    && sector.WeakOffset is null
                    && sector.DataAddressMark == 0xFB
                    && sector.DoubleDensity == mfm
                    && sector.Data.Length == SectorSize
                    && sector.Track == track
                    && sector.Sector >= 1
                    && sector.Sector <= _sectorsPerTrack;

                if (!usual) { return false; }
            }
        }

        return true;
    }

    private static int DataSize(int sectorSize, int sectorCount) =>
        sectorSize == 128 ? sectorCount * 128 : 384 + ((sectorCount - 3) * 256);

    private (int Offset, int Size) Locate(int sector)
    {
        if (sector < 1 || sector > SectorCount) { throw new ArgumentOutOfRangeException(nameof(sector)); }
        return (OffsetOf(sector, SectorSize, padded: false), SizeOf(sector));
    }
}
