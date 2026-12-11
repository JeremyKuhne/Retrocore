// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Tpdd;

/// <summary>
///  A Tandy Portable Disk Drive disk as its physical sectors, each a 12-byte ID section, one more byte and 1,280 bytes
///  of data, as <c>.pdd1</c> and <c>.pdd2</c> images hold them.
/// </summary>
/// <remarks>
///  <para>
///   A TPDD (26-3808) disk has 80 sectors, 40 tracks of two; a TPDD-2 (26-3814) disk 160, 80 tracks of two, sector
///   <c>n</c> being track <c>n / 2</c>, sector <c>n % 2</c>. A <c>.pdd1</c> image (bkw777's dl2 and pdd.sh) is each
///   sector in order as its logical sector size code (one byte, the TPDD's FDC-emulation mode's code for the size of
///   the sector's logical sectors: 64, 80, 128, 256, 512, 1,024 or 1,280 bytes), its ID section and its data; a
///   <c>.pdd2</c> image is each sector as its ID section, a byte the TPDD-2 keeps after it in its sector buffer, and
///   its data. Neither has a header, so neither keeps a lock.
///  </para>
/// </remarks>
public sealed class TpddDisk : IMedium
{
    /// <summary>
    ///  The bytes of a sector's data.
    /// </summary>
    public const int SectorSize = 1280;

    /// <summary>
    ///  The bytes of a sector's ID section.
    /// </summary>
    public const int IdSize = 12;

    /// <summary>
    ///  The bytes of a sector in an image: its ID section, the extra byte and its data.
    /// </summary>
    public const int RecordSize = IdSize + 1 + SectorSize;

    /// <summary>
    ///  The snapshot kind for a TPDD disk, whose image is a <c>.pdd1</c>.
    /// </summary>
    public const string Tpdd1SnapshotKind = "pdd1";

    /// <summary>
    ///  The snapshot kind for a TPDD-2 disk, whose image is a <c>.pdd2</c>.
    /// </summary>
    public const string Tpdd2SnapshotKind = "pdd2";

    private readonly byte[] _data;
    private bool _writeProtected;

    private TpddDisk(TpddModel model, byte[] data, bool writeProtected)
    {
        Model = model;
        _data = data;
        _writeProtected = writeProtected;
    }

    /// <summary>
    ///  Gets the drive the disk is for.
    /// </summary>
    public TpddModel Model { get; }

    /// <summary>
    ///  Gets the physical sectors: 80 on a TPDD disk, 160 on a TPDD-2 disk.
    /// </summary>
    public int SectorCount => _data.Length / RecordSize;

    /// <inheritdoc/>
    public long Version { get; private set; }

    /// <inheritdoc/>
    public bool IsDirty { get; private set; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The images keep no lock, so changing it is not a change to save.
    ///  </para>
    /// </remarks>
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
    ///  Gets the number of physical sectors on a model's disks.
    /// </summary>
    /// <param name="model">The drive.</param>
    /// <returns>80 for the TPDD, 160 for the TPDD-2.</returns>
    public static int SectorsFor(TpddModel model) => model == TpddModel.Tpdd2 ? 160 : 80;

    /// <summary>
    ///  Creates a disk formatted as the drive's operation mode formats one, empty and ready for files.
    /// </summary>
    /// <param name="model">The drive.</param>
    /// <returns>The disk.</returns>
    public static TpddDisk Create(TpddModel model)
    {
        TpddDisk disk = new(model, new byte[SectorsFor(model) * RecordSize], writeProtected: false);
        disk.FormatForFiles();
        disk.IsDirty = false;
        disk.Version = 0;
        return disk;
    }

    /// <summary>
    ///  Reads a <c>.pdd1</c> or <c>.pdd2</c> image, which its size tells apart.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="writeProtected">Whether to protect the disk from writes.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image is not 80 or 160 sectors.</exception>
    public static TpddDisk Load(ReadOnlySpan<byte> image, bool writeProtected = false)
    {
        TpddModel model = image.Length switch
        {
            80 * RecordSize => TpddModel.Tpdd1,
            160 * RecordSize => TpddModel.Tpdd2,
            _ => throw new InvalidDataException(
                $"A TPDD image is {80 * RecordSize} bytes (.pdd1) or {160 * RecordSize} (.pdd2), not {image.Length}.")
        };

        return new(model, image.ToArray(), writeProtected);
    }

    /// <summary>
    ///  Gets a sector's ID section.
    /// </summary>
    /// <param name="sector">The physical sector, from 0.</param>
    /// <returns>Its 12 bytes, which change as the disk does.</returns>
    public ReadOnlySpan<byte> Id(int sector) => _data.AsSpan(IdOffset(sector), IdSize);

    /// <summary>
    ///  Gets a sector's data.
    /// </summary>
    /// <param name="sector">The physical sector, from 0.</param>
    /// <returns>Its 1,280 bytes, which change as the disk does.</returns>
    public ReadOnlySpan<byte> Data(int sector) => _data.AsSpan(DataOffset(sector), SectorSize);

    /// <summary>
    ///  Gets the byte an image keeps with a sector besides its ID section and data: on a TPDD disk its logical sector
    ///  size code, on a TPDD-2 disk the byte after its ID section in the drive's buffer.
    /// </summary>
    /// <param name="sector">The physical sector, from 0.</param>
    /// <returns>The byte.</returns>
    public byte Extra(int sector) => _data[ExtraOffset(sector)];

    /// <summary>
    ///  Gets the size of a TPDD disk sector's logical sectors, from its logical sector size code.
    /// </summary>
    /// <param name="sector">The physical sector, from 0.</param>
    /// <returns>64, 80, 128, 256, 512, 1,024 or 1,280 bytes; 1,280 for a code past 6.</returns>
    public int LogicalSize(int sector) => LogicalSizeOf(Extra(sector));

    /// <summary>
    ///  Gets the size a logical sector size code gives.
    /// </summary>
    /// <param name="code">The code, 0 to 6.</param>
    /// <returns>The size in bytes; 1,280 for a code past 6.</returns>
    public static int LogicalSizeOf(int code) => code switch
    {
        0 => 64,
        1 => 80,
        2 => 128,
        3 => 256,
        4 => 512,
        5 => 1024,
        _ => SectorSize
    };

    /// <summary>
    ///  Writes part of a sector's ID section.
    /// </summary>
    /// <param name="sector">The physical sector, from 0.</param>
    /// <param name="offset">The offset in the ID section.</param>
    /// <param name="source">The bytes.</param>
    public void WriteId(int sector, int offset, ReadOnlySpan<byte> source)
    {
        CheckRange(offset, source.Length, IdSize);
        Write(IdOffset(sector) + offset, source);
    }

    /// <summary>
    ///  Writes part of a sector's data.
    /// </summary>
    /// <param name="sector">The physical sector, from 0.</param>
    /// <param name="offset">The offset in the data.</param>
    /// <param name="source">The bytes.</param>
    public void WriteData(int sector, int offset, ReadOnlySpan<byte> source)
    {
        CheckRange(offset, source.Length, SectorSize);
        Write(DataOffset(sector) + offset, source);
    }

    /// <summary>
    ///  Writes the byte an image keeps with a sector besides its ID section and data (<see cref="Extra"/>).
    /// </summary>
    /// <param name="sector">The physical sector, from 0.</param>
    /// <param name="value">The byte.</param>
    public void WriteExtra(int sector, byte value) => Write(ExtraOffset(sector), [value]);

    /// <summary>
    ///  Formats every sector as the TPDD's FDC-emulation mode does: the data and ID sections zero, and each sector's
    ///  logical sector size code set. This makes a disk with no directory, a data disk.
    /// </summary>
    /// <param name="code">The logical sector size code, 0 to 6.</param>
    public void FormatSectors(int code)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)code, 6u, nameof(code));
        ThrowIfProtected();
        Array.Clear(_data);
        for (int sector = 0; sector < SectorCount; sector++) { _data[ExtraOffset(sector)] = (byte)code; }
        Changed();
    }

    /// <summary>
    ///  Formats the disk as the drive's operation mode does, empty and ready for files: every sector zero but the
    ///  directory's space management table, which marks the directory's sectors used.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   As pdd.sh's dumps of disks real drives formatted show (dlplus's <c>req_format</c> notes): on a TPDD disk,
    ///   sector 0 has logical sector size code 0 and the others 1, and the table's first byte is <c>$80</c>; on a
    ///   TPDD-2 disk, every sector's ID section starts <c>$16</c>, sectors 0 and 1 (the two banks' directories) follow
    ///   with <c>$FF</c>, and the table, in both, starts <c>$C0</c>.
    ///  </para>
    /// </remarks>
    public void FormatForFiles()
    {
        ThrowIfProtected();
        Array.Clear(_data);
        if (Model == TpddModel.Tpdd1)
        {
            for (int sector = 1; sector < SectorCount; sector++) { _data[ExtraOffset(sector)] = 1; }
            _data[DataOffset(0) + TpddDirectory.SpaceMapOffset] = 0x80;
        }
        else
        {
            for (int sector = 0; sector < SectorCount; sector++) { _data[IdOffset(sector)] = 0x16; }
            for (int sector = 0; sector < 2; sector++)
            {
                _data[IdOffset(sector) + 1] = 0xFF;
                _data[DataOffset(sector) + TpddDirectory.SpaceMapOffset] = 0xC0;
            }
        }

        Changed();
    }

    /// <summary>
    ///  Writes the disk as its image: a <c>.pdd1</c> for a TPDD disk, a <c>.pdd2</c> for a TPDD-2 disk.
    /// </summary>
    /// <returns>The image.</returns>
    public byte[] ToImage() => (byte[])_data.Clone();

    /// <inheritdoc/>
    public MediumSnapshot Snapshot() =>
        new(Model == TpddModel.Tpdd2 ? Tpdd2SnapshotKind : Tpdd1SnapshotKind, Version, IsWriteProtected, ToImage());

    /// <inheritdoc/>
    public void MarkSaved() => IsDirty = false;

    /// <inheritdoc/>
    public void MarkChanged() => IsDirty = true;

    private static void CheckRange(int offset, int length, int size)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(offset);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(offset, size - length);
    }

    private void Write(int offset, ReadOnlySpan<byte> source)
    {
        ThrowIfProtected();
        source.CopyTo(_data.AsSpan(offset));
        Changed();
    }

    private void Changed()
    {
        IsDirty = true;
        Version++;
    }

    private void ThrowIfProtected()
    {
        if (_writeProtected) { throw new InvalidOperationException("The disk is write-protected."); }
    }

    private int RecordOffset(int sector)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual((uint)sector, (uint)SectorCount, nameof(sector));
        return sector * RecordSize;
    }

    // A .pdd1 record is the code, the ID and the data; a .pdd2 record the ID, the extra byte and the data.
    private int IdOffset(int sector) => RecordOffset(sector) + (Model == TpddModel.Tpdd1 ? 1 : 0);

    private int ExtraOffset(int sector) => RecordOffset(sector) + (Model == TpddModel.Tpdd1 ? 0 : IdSize);

    private int DataOffset(int sector) => RecordOffset(sector) + IdSize + 1;
}
