// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Machines.Sol;

/// <summary>
///  An 8-inch hard-sectored diskette for Processor Technology's Helios II controller: 77 tracks × 16 logical sectors
///  with variable-length data blocks up to 4,095 bytes spanning sector boundaries, missing-clock <c>$FE</c> sync marks,
///  and hardware CRC-16/CCITT (<c>$1021</c>, preset <c>$FFFF</c>) (<em>Helios II Disk Memory System Manual</em>,
///  730009, 2nd printing, Mar 1978, §7.4–§7.5 pp. 7-6..9, §7.10.2 K p. 7-36, §7.11.1 pp. 7-46..47).
/// </summary>
public sealed class HeliosDisk : IMedium
{
    /// <summary>
    ///  The snapshot kind persisted in the recovery journal and save codecs.
    /// </summary>
    public const string SnapshotKind = "helios-raw";

    /// <summary>
    ///  Number of tracks per diskette surface (<c>0</c>–<c>76</c>, §7.4.1 p. 7-6).
    /// </summary>
    public const int Tracks = 77;

    /// <summary>
    ///  Number of logical hard sectors used per track (every other hole of the 32-hole diskette, §7.4.1 p. 7-6).
    /// </summary>
    public const int SectorsPerTrack = 16;

    /// <summary>
    ///  Number of identifier bytes in a sector header excluding its 2-byte CRC and sync byte (§7.4.2 p. 7-8).
    /// </summary>
    public const int HeaderBytes = 13;

    /// <summary>
    ///  Maximum byte count transferable in one data block (12-bit transfer counter, §7.11.1 p. 7-47).
    /// </summary>
    public const int MaximumDataBytes = 4095;

    /// <summary>
    ///  Data value written for every sync byte (<c>RMC</c> suppresses the second clock pulse, Fig. 7-3 p. 7-7).
    /// </summary>
    public const byte SyncByte = 0xFE;

    /// <summary>
    ///  Nominal byte capacity of one logical sector interval at 250 kbit/s and 360 RPM (~325.5 bytes).
    /// </summary>
    public const int BytesPerSector = 325;

    /// <summary>
    ///  Fixed overhead bytes in one block: 16-byte header preamble, 13-byte header, 2-byte header CRC, header sync,
    ///  16-byte data preamble, 2-byte data CRC, and trailing data sync (§7.4.2 p. 7-8).
    /// </summary>
    public const int BlockOverheadBytes = 51;

    /// <summary>
    ///  Header preamble bytes written as zeros before the header sync byte (§7.4.2 p. 7-8).
    /// </summary>
    internal const int HeaderPreambleZeros = 15;

    /// <summary>
    ///  Data preamble bytes written as zeros before the crossover point (§7.4.2 p. 7-8).
    /// </summary>
    internal const int DataPreamblePreCrossoverZeros = 11;

    /// <summary>
    ///  Data preamble bytes written as zeros after the crossover point (§7.4.2 p. 7-8).
    /// </summary>
    internal const int DataPreamblePostCrossoverZeros = 4;

    /// <summary>
    ///  CRC-16/CCITT generator polynomial (<c>x^16 + x^12 + x^5 + 1</c>).
    /// </summary>
    internal const ushort CrcPolynomial = 0x1021;

    /// <summary>
    ///  CRC-16/CCITT initial preset value.
    /// </summary>
    internal const ushort CrcPreset = 0xFFFF;

    // Primitive erased-track header and data payloads (§7.10.2 K, p. 7-36).
    private static readonly byte[] s_erasedHeader =
        [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF];

    private static readonly byte[] s_erasedData = [0xFF];
    private static readonly ushort s_erasedHeaderCrc = ComputeCrc(s_erasedHeader);
    private static readonly ushort s_erasedDataCrc = ComputeCrc(s_erasedData);

    private readonly HeliosSectorSlot[,] _slots = new HeliosSectorSlot[Tracks, SectorsPerTrack];
    private bool _writeProtected;

    private HeliosDisk(string label)
    {
        Label = label;
        for (int track = 0; track < Tracks; track++)
        {
            for (int sector = 0; sector < SectorsPerTrack; sector++)
            {
                _slots[track, sector] = new();
            }
        }
    }

    /// <summary>
    ///  Gets the optional volume label from the <c>LABEL</c> line of a <c>HELIOS raw</c> image.
    /// </summary>
    public string Label { get; }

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
    ///  Computes the Helios II hardware CRC-16/CCITT (<c>$1021</c>, preset <c>$FFFF</c>, MSB first) over
    ///  <paramref name="bytes"/>.
    /// </summary>
    /// <param name="bytes">The bytes to check.</param>
    /// <returns>The 16-bit CRC stored big-endian after the field.</returns>
    public static ushort ComputeCrc(ReadOnlySpan<byte> bytes)
    {
        ushort crc = CrcPreset;
        for (int index = 0; index < bytes.Length; index++)
        {
            crc ^= (ushort)(bytes[index] << 8);
            for (int bit = 0; bit < 8; bit++)
            {
                crc = (crc & 0x8000) != 0 ? (ushort)((crc << 1) ^ CrcPolynomial) : (ushort)(crc << 1);
            }
        }

        return crc;
    }

    /// <summary>
    ///  Verifies <paramref name="bytes"/> against a recorded big-endian CRC-16 value.
    /// </summary>
    /// <param name="bytes">The field bytes without the 2-byte CRC.</param>
    /// <param name="expected">The recorded 16-bit CRC.</param>
    /// <returns><see langword="true"/> when the computed CRC matches <paramref name="expected"/>.</returns>
    public static bool VerifyCrc(ReadOnlySpan<byte> bytes, ushort expected) => ComputeCrc(bytes) == expected;

    /// <summary>
    ///  Returns the number of 1/16-revolution sector intervals spanned by a block with <paramref name="dataLength"/>
    ///  payload bytes (<c>1</c> to <c>13</c>, §7.4.1 p. 7-6).
    /// </summary>
    /// <param name="dataLength">The data payload length in bytes.</param>
    /// <returns>The number of logical sector slots occupied by the block.</returns>
    public static int SectorSpan(int dataLength) =>
        Math.Clamp((BlockOverheadBytes + Math.Max(0, dataLength) + BytesPerSector - 1) / BytesPerSector, 1, SectorsPerTrack);

    /// <summary>
    ///  Creates a blank 77-track diskette in the Helios II primitive erased format (16 blocks per track with 13-byte
    ///  <c>$FF</c> headers and 1-byte <c>$FF</c> data blocks, §7.10.2 K p. 7-36).
    /// </summary>
    /// <param name="label">Optional diskette label.</param>
    /// <returns>A clean, writable blank diskette.</returns>
    public static HeliosDisk FormatBlank(string label = "")
    {
        HeliosDisk disk = new(label);
        for (int track = 0; track < Tracks; track++)
        {
            disk.ApplyPrimitiveFormat(track);
        }

        return disk;
    }

    /// <summary>
    ///  Creates an empty unformatted diskette container (no headers or data recorded) for codec loading.
    /// </summary>
    /// <param name="label">Optional diskette label.</param>
    /// <returns>An empty diskette instance.</returns>
    internal static HeliosDisk CreateEmpty(string label = "") => new(label);

    /// <summary>
    ///  Loads a <see cref="HeliosDisk"/> from a <c>HELIOS raw</c> image (or a <c>.zip</c> containing one <c>.raw</c>
    ///  entry).
    /// </summary>
    /// <param name="image">The raw or zipped image bytes.</param>
    /// <returns>The decoded diskette, initially clean.</returns>
    public static HeliosDisk Load(ReadOnlySpan<byte> image) => HeliosDiskCodec.Load(image).Disk;

    /// <summary>
    ///  Creates a deep copy of this diskette preserving every recorded header, data block, CRC, and label.
    /// </summary>
    /// <returns>An independent copy.</returns>
    public HeliosDisk Clone()
    {
        HeliosDisk copy = new(Label) { _writeProtected = _writeProtected };
        for (int track = 0; track < Tracks; track++)
        {
            for (int sector = 0; sector < SectorsPerTrack; sector++)
            {
                copy._slots[track, sector] = _slots[track, sector].Clone();
            }
        }

        return copy;
    }

    /// <summary>
    ///  Gets the sector slot at (<paramref name="track"/>, <paramref name="sector"/>).
    /// </summary>
    /// <param name="track">The physical track (<c>0</c>–<c>76</c>).</param>
    /// <param name="sector">The logical sector (<c>0</c>–<c>15</c>).</param>
    /// <returns>The slot object.</returns>
    internal HeliosSectorSlot Slot(int track, int sector)
    {
        ValidateTrackSector(track, sector);
        return _slots[track, sector];
    }

    /// <summary>
    ///  Writes a 13-byte header and its CRC to (<paramref name="track"/>, <paramref name="sector"/>).
    /// </summary>
    /// <param name="track">The physical track (<c>0</c>–<c>76</c>).</param>
    /// <param name="sector">The logical sector (<c>0</c>–<c>15</c>).</param>
    /// <param name="header">The 13 header bytes.</param>
    /// <param name="crc">Optional explicit CRC; computed via <see cref="ComputeCrc"/> when omitted.</param>
    public void WriteHeader(int track, int sector, ReadOnlySpan<byte> header, ushort? crc = null)
    {
        ValidateWritable();
        ValidateTrackSector(track, sector);
        if (header.Length != HeaderBytes)
        {
            throw new ArgumentException($"A Helios II header must be {HeaderBytes} bytes.", nameof(header));
        }

        HeliosSectorSlot slot = _slots[track, sector];
        header.CopyTo(slot.Header);
        slot.HeaderCrc = crc ?? ComputeCrc(header);
        slot.HasHeader = true;
        MarkChanged();
    }

    /// <summary>
    ///  Writes a variable-length data block (<c>0</c>–<c>4095</c> bytes) and its CRC to
    ///  (<paramref name="track"/>, <paramref name="sector"/>), clearing any subsequent slots spanned by the block.
    /// </summary>
    /// <param name="track">The physical track (<c>0</c>–<c>76</c>).</param>
    /// <param name="sector">The logical sector (<c>0</c>–<c>15</c>).</param>
    /// <param name="data">The payload bytes.</param>
    /// <param name="crc">Optional explicit CRC; computed via <see cref="ComputeCrc"/> when omitted.</param>
    public void WriteData(int track, int sector, ReadOnlySpan<byte> data, ushort? crc = null)
    {
        ValidateWritable();
        ValidateTrackSector(track, sector);
        if (data.Length > MaximumDataBytes)
        {
            throw new ArgumentException(
                $"A Helios II data block cannot exceed {MaximumDataBytes} bytes.",
                nameof(data));
        }

        HeliosSectorSlot slot = _slots[track, sector];
        slot.Data = data.ToArray();
        slot.DataCrc = crc ?? ComputeCrc(data);
        slot.HasData = true;

        int span = SectorSpan(data.Length);
        int end = Math.Min(SectorsPerTrack, sector + span);
        for (int spanned = sector + 1; spanned < end; spanned++)
        {
            _slots[track, spanned].Clear();
        }

        MarkChanged();
    }

    /// <summary>
    ///  Overwrites <paramref name="track"/> with the Helios II primitive erased format: 16 single-sector blocks each
    ///  holding a 13-byte <c>$FF</c> header and 1-byte <c>$FF</c> data payload with valid CRCs (§7.10.2 K p. 7-36).
    /// </summary>
    /// <param name="track">The physical track (<c>0</c>–<c>76</c>).</param>
    public void EraseTrack(int track)
    {
        ValidateWritable();
        ValidateTrackSector(track, 0);
        ApplyPrimitiveFormat(track);
        MarkChanged();
    }

    /// <summary>
    ///  Counts the total recorded headers and those with valid CRCs on this diskette.
    /// </summary>
    /// <returns>The header counts across all 77 tracks.</returns>
    public (int TotalHeaders, int ValidHeaders, int TotalData, int ValidData) IntegritySummary()
    {
        int totalHeaders = 0;
        int validHeaders = 0;
        int totalData = 0;
        int validData = 0;
        for (int track = 0; track < Tracks; track++)
        {
            for (int sector = 0; sector < SectorsPerTrack; sector++)
            {
                HeliosSectorSlot slot = _slots[track, sector];
                if (slot.HasHeader)
                {
                    totalHeaders++;
                    if (slot.IsHeaderCrcValid) { validHeaders++; }
                }

                if (slot.HasData)
                {
                    totalData++;
                    if (slot.IsDataCrcValid) { validData++; }
                }
            }
        }

        return (totalHeaders, validHeaders, totalData, validData);
    }

    /// <inheritdoc/>
    public MediumSnapshot Snapshot() => new(SnapshotKind, Version, _writeProtected, HeliosDiskCodec.EncodeBytes(this));

    /// <inheritdoc/>
    public void MarkChanged()
    {
        IsDirty = true;
        Version++;
    }

    /// <inheritdoc/>
    public void MarkSaved() => IsDirty = false;

    private void ApplyPrimitiveFormat(int track)
    {
        for (int sector = 0; sector < SectorsPerTrack; sector++)
        {
            HeliosSectorSlot slot = _slots[track, sector];
            s_erasedHeader.CopyTo(slot.Header, 0);
            slot.HeaderCrc = s_erasedHeaderCrc;
            slot.HasHeader = true;
            slot.Data = [.. s_erasedData];
            slot.DataCrc = s_erasedDataCrc;
            slot.HasData = true;
        }
    }

    private void ValidateWritable()
    {
        if (_writeProtected)
        {
            throw new InvalidOperationException("The Helios II diskette is write-protected.");
        }
    }

    private static void ValidateTrackSector(int track, int sector)
    {
        if ((uint)track >= Tracks)
        {
            throw new ArgumentOutOfRangeException(nameof(track), track, $"Track must be 0 to {Tracks - 1}.");
        }

        if ((uint)sector >= SectorsPerTrack)
        {
            throw new ArgumentOutOfRangeException(
                nameof(sector),
                sector,
                $"Sector must be 0 to {SectorsPerTrack - 1}.");
        }
    }
}
