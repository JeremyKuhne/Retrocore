// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using System.IO.Compression;
using System.Text;

namespace Retrocore.Machines.Sol;

/// <summary>
///  Loads and writes Helios II diskettes in the ASCII <c>HELIOS raw</c> flux-interval format (directly or packaged in
///  a <c>.zip</c> containing one <c>.raw</c> entry), decoding FM transitions with a pulse threshold of <c>39</c> on
///  <c>pulse &amp; 0x7F</c>, missing-second-clock <c>$FE</c> (<c>RMC</c>) sync marks, 13-byte headers, variable data
///  blocks up to 4,095 bytes, and big-endian CRC-16/CCITT (<c>$1021</c>, preset <c>$FFFF</c>).
/// </summary>
public sealed class HeliosDiskCodec : IImageCodec
{
    /// <summary>
    ///  The image format name.
    /// </summary>
    public const string Name = "RAW";

    // Threshold separating short (~2 us) and long (~4 us) FM flux intervals after masking off bit 7 capture flags.
    private const int PulseThreshold = 39;

    // Canonical encoded pulse interval lengths (~2 us for a half-cell, ~4 us for a full cell).
    private const byte ShortPulse = 0x1A;
    private const byte LongPulse = 0x35;

    // Number of pulses forming the missing-second-clock $FE sync mark: S, L, S x 11, L (Fig. 7-3, p. 7-7).
    private const int SyncPulseCount = 14;

    // Maximum search window (in pulses) from a sector mark to header sync, header end to post-header sync, and
    // post-header sync to data sync.
    private const int HeaderSyncSearchPulses = 350;
    private const int PostHeaderSyncSearchPulses = 64;
    private const int DataSyncSearchPulses = 450;

    // Minimum postamble padding bytes written after a block's trailing sync byte to reach the next sector boundary.
    private const int MinimumPostambleZeros = 4;

    // Nominal sector time in microseconds for INDEX header records (360 RPM / 16 sectors = 10,417 us).
    private const int NominalSectorMicroseconds = 10000;

    // Precomputed uppercase 2-hex-digit + space ASCII bytes for fast, allocation-free raw encoding.
    private static readonly byte[] s_hexBytes = BuildHexTable();

    private readonly bool _reconstructedFromFlux;

    /// <summary>
    ///  Creates a <see cref="HeliosDiskCodec"/>.
    /// </summary>
    /// <param name="reconstructedFromFlux">
    ///  <see langword="true"/> when the disk was decoded from a raw flux capture whose original pulse timing and
    ///  undecoded regions cannot be preserved on re-encode.
    /// </param>
    public HeliosDiskCodec(bool reconstructedFromFlux = false)
    {
        _reconstructedFromFlux = reconstructedFromFlux;
    }

    /// <summary>
    ///  Gets whether the disk was decoded from a raw flux capture whose original pulse timing cannot be preserved on
    ///  re-encode.
    /// </summary>
    public bool IsReconstructedFromFlux => _reconstructedFromFlux;

    /// <inheritdoc/>
    public string Format => Name;

    /// <summary>
    ///  Checks whether <paramref name="image"/> begins with the <c>HELIOS raw</c> ASCII signature.
    /// </summary>
    /// <param name="image">The image bytes.</param>
    /// <returns><see langword="true"/> if <paramref name="image"/> starts with <c>HELIOS raw</c>.</returns>
    public static bool IsHeliosRaw(ReadOnlySpan<byte> image) => image.StartsWith("HELIOS raw"u8);

    /// <summary>
    ///  Checks whether <paramref name="image"/> is a ZIP archive containing a single <c>.raw</c> entry whose contents
    ///  begin with the <c>HELIOS raw</c> ASCII signature.
    /// </summary>
    /// <param name="image">The candidate archive bytes.</param>
    /// <returns><see langword="true"/> when it holds a <c>HELIOS raw</c> entry.</returns>
    public static bool IsZippedHeliosRaw(ReadOnlySpan<byte> image)
    {
        if (image.Length < 4 || image[0] != 0x50 || image[1] != 0x4B || image[2] != 0x03 || image[3] != 0x04)
        {
            return false;
        }

        try
        {
            using MemoryStream stream = new(image.ToArray(), writable: false);
            using ZipArchive archive = new(stream, ZipArchiveMode.Read);
            if (FindRawEntry(archive) is not { } entry)
            {
                return false;
            }

            using Stream entryStream = entry.Open();
            Span<byte> prefix = stackalloc byte[10];
            int total = 0;
            while (total < prefix.Length)
            {
                int read = entryStream.Read(prefix[total..]);
                if (read == 0)
                {
                    return false;
                }

                total += read;
            }

            return IsHeliosRaw(prefix);
        }
        catch (InvalidDataException)
        {
            return false;
        }
    }

    /// <summary>
    ///  Loads a Helios II diskette from a <c>HELIOS raw</c> file or a <c>.zip</c> containing one <c>.raw</c> entry.
    /// </summary>
    /// <param name="image">The image bytes.</param>
    /// <returns>The decoded diskette and codec instance.</returns>
    /// <exception cref="InvalidDataException">The image is not a valid <c>HELIOS raw</c> diskette.</exception>
    public static (HeliosDisk Disk, HeliosDiskCodec Codec) Load(ReadOnlySpan<byte> image)
    {
        ReadOnlySpan<byte> raw = UnwrapZipIfNeeded(image);
        if (!IsHeliosRaw(raw))
        {
            throw new InvalidDataException("The image does not begin with a 'HELIOS raw' header.");
        }

        return (ParseRaw(raw), new(reconstructedFromFlux: true));
    }

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind != HeliosDisk.SnapshotKind)
        {
            throw new ArgumentException(
                $"A {Name} image holds a Helios II diskette, not a {snapshot.Kind} snapshot.",
                nameof(snapshot));
        }

        IReadOnlyList<string> losses = _reconstructedFromFlux
            ? ["re-encoding as canonical HELIOS raw pulses discards original flux timing and any undecoded regions"]
            : [];

        return new(snapshot.Image.ToArray(), losses);
    }

    /// <summary>
    ///  Encodes <paramref name="disk"/> into the ASCII <c>HELIOS raw</c> flux-interval format.
    /// </summary>
    /// <param name="disk">The diskette to encode.</param>
    /// <returns>The UTF-8/ASCII bytes of the <c>HELIOS raw</c> image.</returns>
    public static byte[] EncodeBytes(HeliosDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        using MemoryStream output = new(4 * 1024 * 1024);
        WriteHeaderLine(output, "HELIOS raw\n");
        if (!string.IsNullOrEmpty(disk.Label))
        {
            WriteHeaderLine(output, $"LABEL {disk.Label}\n");
        }

        List<byte> pulses = [];
        int[] offsets = new int[HeliosDisk.SectorsPerTrack];
        int[] lengths = new int[HeliosDisk.SectorsPerTrack];
        Span<byte> lineBuffer = stackalloc byte[48];

        for (int track = 0; track < HeliosDisk.Tracks; track++)
        {
            pulses.Clear();
            EncodeTrack(disk, track, pulses, offsets, lengths);

            WriteHeaderLine(output, $"TRACK {track} {pulses.Count}\n");
            WriteHeaderLine(output, "# Sector  time (us)  offset  length\n");
            WriteHeaderLine(output, "# ======  =========  ======  ======\n");
            for (int sector = 0; sector < HeliosDisk.SectorsPerTrack; sector++)
            {
                WriteHeaderLine(
                    output,
                    $"INDEX {sector,2}  {NominalSectorMicroseconds,9}  {offsets[sector],6}  {lengths[sector],6}\n");
            }

            output.WriteByte((byte)'\n');

            int index = 0;
            while (index < pulses.Count)
            {
                int count = Math.Min(16, pulses.Count - index);
                int pos = 0;
                for (int item = 0; item < count; item++)
                {
                    int lookup = pulses[index + item] * 3;
                    lineBuffer[pos++] = s_hexBytes[lookup];
                    lineBuffer[pos++] = s_hexBytes[lookup + 1];
                    lineBuffer[pos++] = s_hexBytes[lookup + 2];
                }

                output.Write(lineBuffer[..pos]);
                output.WriteByte((byte)'\n');
                index += count;
            }

            output.WriteByte((byte)'\n');
        }

        return output.ToArray();
    }

    private static ReadOnlySpan<byte> UnwrapZipIfNeeded(ReadOnlySpan<byte> image)
    {
        if (image.Length < 4 || image[0] != 0x50 || image[1] != 0x4B || image[2] != 0x03 || image[3] != 0x04)
        {
            return image;
        }

        using MemoryStream stream = new(image.ToArray(), writable: false);
        using ZipArchive archive = new(stream, ZipArchiveMode.Read);
        ZipArchiveEntry entry = FindRawEntry(archive)
            ?? throw new InvalidDataException("The ZIP archive does not contain a single .raw Helios II disk image.");

        using Stream entryStream = entry.Open();
        using MemoryStream copy = new();
        entryStream.CopyTo(copy);
        return copy.ToArray();
    }

    private static ZipArchiveEntry? FindRawEntry(ZipArchive archive)
    {
        ZipArchiveEntry? match = null;
        foreach (ZipArchiveEntry entry in archive.Entries)
        {
            if (!entry.Name.EndsWith(".raw", StringComparison.OrdinalIgnoreCase))
            {
                continue;
            }

            if (match is not null)
            {
                return null;
            }

            match = entry;
        }

        return match;
    }

    private static HeliosDisk ParseRaw(ReadOnlySpan<byte> raw)
    {
        string text = Encoding.ASCII.GetString(raw);
        string[] lines = text.Split('\n');
        string label = "";

        for (int lineIndex = 1; lineIndex < lines.Length; lineIndex++)
        {
            string line = lines[lineIndex].Trim();
            if (line.StartsWith("LABEL ", StringComparison.Ordinal))
            {
                label = line[6..].Trim();
                break;
            }

            if (line.StartsWith("TRACK ", StringComparison.Ordinal))
            {
                break;
            }
        }

        HeliosDisk disk = HeliosDisk.CreateEmpty(label);
        int currentTrack = -1;
        int expectedPulses = -1;
        int tracksSeen = 0;
        int[] indexOffsets = new int[HeliosDisk.SectorsPerTrack];
        bool[] hasIndex = new bool[HeliosDisk.SectorsPerTrack];
        List<byte> pulses = [];

        for (int lineIndex = 1; lineIndex < lines.Length; lineIndex++)
        {
            ReadOnlySpan<char> line = lines[lineIndex].AsSpan().Trim();
            if (line.IsEmpty || line[0] == '#')
            {
                continue;
            }

            if (line.StartsWith("LABEL ", StringComparison.Ordinal))
            {
                continue;
            }

            if (line.StartsWith("TRACK ", StringComparison.Ordinal))
            {
                if (currentTrack >= 0)
                {
                    ValidateAndDecodeTrack(disk, currentTrack, expectedPulses, pulses, indexOffsets, hasIndex);
                }

                (currentTrack, expectedPulses) = ParseTrackHeader(line);
                tracksSeen++;
                Array.Clear(indexOffsets);
                Array.Clear(hasIndex);
                pulses.Clear();
                continue;
            }

            if (line.StartsWith("INDEX ", StringComparison.Ordinal))
            {
                if (currentTrack < 0)
                {
                    throw new InvalidDataException($"INDEX directive before TRACK: '{line}'.");
                }

                ParseIndexLine(line, indexOffsets, hasIndex);
                continue;
            }

            if (currentTrack < 0)
            {
                throw new InvalidDataException($"Pulse data before TRACK: '{line}'.");
            }

            ParsePulseLine(line, pulses);
        }

        if (tracksSeen == 0)
        {
            throw new InvalidDataException("The HELIOS raw image contains no TRACK records.");
        }

        if (currentTrack >= 0)
        {
            ValidateAndDecodeTrack(disk, currentTrack, expectedPulses, pulses, indexOffsets, hasIndex);
        }

        disk.MarkSaved();
        return disk;
    }

    private static void ValidateAndDecodeTrack(
        HeliosDisk disk,
        int track,
        int expectedPulses,
        List<byte> pulses,
        int[] indexOffsets,
        bool[] hasIndex)
    {
        if (pulses.Count != expectedPulses)
        {
            throw new InvalidDataException(
                $"HELIOS raw track {track} declared {expectedPulses} pulses, but found {pulses.Count}.");
        }

        for (int sector = 0; sector < HeliosDisk.SectorsPerTrack; sector++)
        {
            if (!hasIndex[sector])
            {
                throw new InvalidDataException(
                    $"HELIOS raw track {track} is missing INDEX {sector}.");
            }

            if (indexOffsets[sector] > pulses.Count)
            {
                throw new InvalidDataException(
                    $"HELIOS raw track {track} INDEX {sector} offset {indexOffsets[sector]} exceeds pulse count {pulses.Count}.");
            }
        }

        DecodeTrack(disk, track, pulses, indexOffsets, hasIndex);
    }

    private static (int Track, int ExpectedPulses) ParseTrackHeader(ReadOnlySpan<char> line)
    {
        Span<Range> ranges = stackalloc Range[4];
        int count = line.Split(ranges, ' ', StringSplitOptions.RemoveEmptyEntries);
        if (count < 3
            || !int.TryParse(line[ranges[1]], out int track)
            || !int.TryParse(line[ranges[2]], out int expectedPulses)
            || (uint)track >= HeliosDisk.Tracks
            || expectedPulses < 0)
        {
            throw new InvalidDataException($"Invalid TRACK directive: '{line}'.");
        }

        return (track, expectedPulses);
    }

    private static void ParseIndexLine(ReadOnlySpan<char> line, int[] indexOffsets, bool[] hasIndex)
    {
        Span<Range> ranges = stackalloc Range[6];
        int count = line.Split(ranges, ' ', StringSplitOptions.RemoveEmptyEntries);
        if (count < 4
            || !int.TryParse(line[ranges[1]], out int sector)
            || !int.TryParse(line[ranges[3]], out int offset)
            || (uint)sector >= HeliosDisk.SectorsPerTrack
            || offset < 0)
        {
            throw new InvalidDataException($"Invalid INDEX directive: '{line}'.");
        }

        indexOffsets[sector] = offset;
        hasIndex[sector] = true;
    }

    private static void ParsePulseLine(ReadOnlySpan<char> line, List<byte> pulses)
    {
        int position = 0;
        while (position < line.Length)
        {
            while (position < line.Length && line[position] <= ' ')
            {
                position++;
            }

            if (position >= line.Length)
            {
                break;
            }

            int start = position;
            while (position < line.Length && line[position] > ' ')
            {
                position++;
            }

            ReadOnlySpan<char> token = line[start..position];
            if (!TryParseHexByte(token, out byte value))
            {
                throw new InvalidDataException($"Invalid pulse interval token '{token}' in HELIOS raw image.");
            }

            pulses.Add((byte)(value & 0x7F));
        }
    }

    private static bool TryParseHexByte(ReadOnlySpan<char> token, out byte value)
    {
        if (token.Length is < 1 or > 2)
        {
            value = 0;
            return false;
        }

        int result = 0;
        for (int index = 0; index < token.Length; index++)
        {
            int digit = token[index] switch
            {
                >= '0' and <= '9' => token[index] - '0',
                >= 'A' and <= 'F' => token[index] - 'A' + 10,
                >= 'a' and <= 'f' => token[index] - 'a' + 10,
                _ => -1,
            };

            if (digit < 0)
            {
                value = 0;
                return false;
            }

            result = (result << 4) | digit;
        }

        value = (byte)result;
        return true;
    }

    private static void DecodeTrack(
        HeliosDisk disk,
        int track,
        List<byte> pulses,
        int[] indexOffsets,
        bool[] hasIndex)
    {
        Span<byte> headerBuffer = stackalloc byte[HeliosDisk.HeaderBytes + 2];
        List<byte> dataBuffer = [];

        for (int sector = 0; sector < HeliosDisk.SectorsPerTrack; sector++)
        {
            if (!hasIndex[sector])
            {
                continue;
            }

            int start = indexOffsets[sector];
            int sectorEnd = sector + 1 < HeliosDisk.SectorsPerTrack && hasIndex[sector + 1]
                ? indexOffsets[sector + 1]
                : pulses.Count;

            if (start >= pulses.Count || sectorEnd > pulses.Count || start >= sectorEnd)
            {
                continue;
            }

            int headerStart = FindSync(pulses, start, Math.Min(sectorEnd, start + HeaderSyncSearchPulses));
            if (headerStart < 0)
            {
                continue;
            }

            if (!ReadBytes(pulses, headerStart, sectorEnd, headerBuffer, out int afterHeader))
            {
                continue;
            }

            HeliosSectorSlot slot = disk.Slot(track, sector);
            headerBuffer[..HeliosDisk.HeaderBytes].CopyTo(slot.Header);
            int headerHi = headerBuffer[HeliosDisk.HeaderBytes] << 8;
            slot.HeaderCrc = (ushort)(headerHi | headerBuffer[HeliosDisk.HeaderBytes + 1]);

            slot.HasHeader = true;

            int postHeader = FindSync(
                pulses,
                afterHeader,
                Math.Min(pulses.Count, afterHeader + PostHeaderSyncSearchPulses));

            if (postHeader < 0)
            {
                continue;
            }

            int dataStart = FindSync(
                pulses,
                postHeader,
                Math.Min(pulses.Count, postHeader + DataSyncSearchPulses));

            if (dataStart < 0)
            {
                continue;
            }

            int trailingSync = FindSync(pulses, dataStart, pulses.Count);
            if (trailingSync < 0)
            {
                continue;
            }

            int dataLimit = trailingSync - SyncPulseCount;
            dataBuffer.Clear();
            int pos = dataStart;
            while (pos < dataLimit)
            {
                if (!TryReadByte(pulses, ref pos, dataLimit, out byte value))
                {
                    break;
                }

                dataBuffer.Add(value);
            }

            if (dataBuffer.Count < 2)
            {
                continue;
            }

            int payloadLength = dataBuffer.Count - 2;
            if (payloadLength > HeliosDisk.MaximumDataBytes)
            {
                continue;
            }

            byte[] payload = new byte[payloadLength];
            dataBuffer.CopyTo(0, payload, 0, payloadLength);
            slot.Data = payload;
            slot.DataCrc = (ushort)((dataBuffer[payloadLength] << 8) | dataBuffer[payloadLength + 1]);
            slot.HasData = true;
        }
    }

    // Matches the $FE sync mark with suppressed second clock pulse: S, L, S x 11, L (14 pulses total).
    private static int FindSync(List<byte> pulses, int start, int end)
    {
        int limit = end - SyncPulseCount;
        for (int index = start; index <= limit; index++)
        {
            if (pulses[index] >= PulseThreshold
                || pulses[index + 1] < PulseThreshold
                || pulses[index + 13] < PulseThreshold)
            {
                continue;
            }

            bool matched = true;
            for (int offset = 2; offset <= 12; offset++)
            {
                if (pulses[index + offset] >= PulseThreshold)
                {
                    matched = false;
                    break;
                }
            }

            if (matched)
            {
                return index + SyncPulseCount;
            }
        }

        return -1;
    }

    private static bool ReadBytes(
        List<byte> pulses,
        int start,
        int limit,
        Span<byte> destination,
        out int nextPosition)
    {
        int pos = start;
        for (int index = 0; index < destination.Length; index++)
        {
            if (!TryReadByte(pulses, ref pos, limit, out destination[index]))
            {
                nextPosition = pos;
                return false;
            }
        }

        nextPosition = pos;
        return true;
    }

    private static bool TryReadByte(List<byte> pulses, ref int position, int limit, out byte value)
    {
        int result = 0;
        for (int bit = 7; bit >= 0; bit--)
        {
            if (position >= limit)
            {
                value = 0;
                return false;
            }

            if (pulses[position] >= PulseThreshold)
            {
                position++;
            }
            else
            {
                if (position + 1 >= limit)
                {
                    value = 0;
                    return false;
                }

                result |= 1 << bit;
                position += 2;
            }
        }

        value = (byte)result;
        return true;
    }

    private static void EncodeTrack(
        HeliosDisk disk,
        int track,
        List<byte> pulses,
        int[] offsets,
        int[] lengths)
    {
        for (int sector = 0; sector < HeliosDisk.SectorsPerTrack; sector++)
        {
            offsets[sector] = pulses.Count;
            HeliosSectorSlot slot = disk.Slot(track, sector);
            if (slot.HasHeader)
            {
                WriteZeros(pulses, HeliosDisk.HeaderPreambleZeros);
                WriteSync(pulses);
                WriteBytes(pulses, slot.Header);
                WriteByte(pulses, (byte)(slot.HeaderCrc >> 8));
                WriteByte(pulses, (byte)slot.HeaderCrc);
                WriteSync(pulses);

                if (slot.HasData)
                {
                    WriteZeros(pulses, HeliosDisk.DataPreamblePreCrossoverZeros);
                    WriteZeros(pulses, HeliosDisk.DataPreamblePostCrossoverZeros);
                    WriteSync(pulses);
                    WriteBytes(pulses, slot.Data);
                    WriteByte(pulses, (byte)(slot.DataCrc >> 8));
                    WriteByte(pulses, (byte)slot.DataCrc);
                    WriteSync(pulses);
                }

                WriteZeros(pulses, MinimumPostambleZeros);
            }
            else
            {
                // Empty/spanned slot boundary marker: zeros keep INDEX offsets strictly monotonic and readable.
                WriteZeros(pulses, 16);
            }

            lengths[sector] = pulses.Count - offsets[sector];
        }
    }

    private static void WriteZeros(List<byte> pulses, int byteCount)
    {
        int pulseCount = byteCount * 8;
        for (int index = 0; index < pulseCount; index++)
        {
            pulses.Add(LongPulse);
        }
    }

    private static void WriteBytes(List<byte> pulses, ReadOnlySpan<byte> bytes)
    {
        for (int index = 0; index < bytes.Length; index++)
        {
            WriteByte(pulses, bytes[index]);
        }
    }

    private static void WriteByte(List<byte> pulses, byte value)
    {
        for (int bit = 7; bit >= 0; bit--)
        {
            if ((value & (1 << bit)) != 0)
            {
                pulses.Add(ShortPulse);
                pulses.Add(ShortPulse);
            }
            else
            {
                pulses.Add(LongPulse);
            }
        }
    }

    private static void WriteSync(List<byte> pulses)
    {
        pulses.Add(ShortPulse);
        pulses.Add(LongPulse);
        for (int index = 0; index < 11; index++)
        {
            pulses.Add(ShortPulse);
        }

        pulses.Add(LongPulse);
    }

    private static void WriteHeaderLine(Stream output, string line)
    {
        foreach (char ch in line)
        {
            output.WriteByte((byte)ch);
        }
    }

    private static byte[] BuildHexTable()
    {
        const string Hex = "0123456789ABCDEF";
        byte[] table = new byte[128 * 3];
        for (int value = 0; value < 128; value++)
        {
            int offset = value * 3;
            table[offset] = (byte)Hex[value >> 4];
            table[offset + 1] = (byte)Hex[value & 0x0F];
            table[offset + 2] = (byte)' ';
        }

        return table;
    }
}
