// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using BenchmarkDotNet.Attributes;
using Retrocore.Media;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;

namespace Retrocore.Perf;

/// <summary>
///  Measures GCR track decoding (<see cref="SonyGcrTrack"/>, <see cref="GcrLayout"/>,
///  <see cref="SectorDiskReader"/>), <see cref="DmkFormat"/> CRC-CCITT reading, and <see cref="WozCrc.Compute"/>.
/// </summary>
[MemoryDiagnoser]
public class MediaCodecBenchmarks
{
    private DiskCopyImage? _sonyTarget;
    private byte[] _sonyBits = [];
    private int _sonyBitCount;
    private byte[] _cbmBits = [];
    private int _cbmBitCount;
    private byte[] _cbmSectors = [];
    private byte _expectedCbmFirstByte;
    private byte[] _wozBytes = [];
    private WozDisk? _wozDisk;
    private byte[] _dmkBytes = [];
    private int _lastSonyRead = -1;
    private int _lastCbmByte = -1;
    private int _lastWozLength = -1;
    private int _lastDmkSectors = -1;
    private uint _expectedCrc;
    private uint? _lastCrc;

    /// <summary>
    ///  Builds one 12-sector Sony 3.5-inch GCR track, one 21-sector Commodore 1541 GCR track, a 35-track Apple II
    ///  WOZ disk image, and a 40-track double-density DMK floppy image.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        byte[] sonyData = new byte[409_600];
        byte[] sonyTags = new byte[9_600];
        Random random = new(800);
        random.NextBytes(sonyData);
        random.NextBytes(sonyTags);
        DiskCopyImage sonySource = DiskCopyImage.Create("Bench", sonyData, sonyTags, formatByte: 2);
        _sonyBitCount = 6_200 * DiskCopyImage.SectorsOnTrack(0);
        _sonyBits = SonyGcrTrack.Build(sonySource, track: 0, side: 0, _sonyBitCount);
        _sonyTarget = DiskCopyImage.Create("Out", new byte[409_600], new byte[9_600], formatByte: 2);

        byte[] cbmData = new byte[21 * GcrLayout.SectorSize];
        random.NextBytes(cbmData);
        _expectedCbmFirstByte = cbmData[0];
        (_cbmBits, _cbmBitCount) = GcrLayout.WriteTrack(1, cbmData, (0x41, 0x42));
        _cbmSectors = new byte[cbmData.Length];

        byte[] dsk = new byte[35 * 4096];
        random.NextBytes(dsk);
        _wozDisk = SectorDiskConverter.Convert(dsk, proDosOrder: false);
        _wozBytes = _wozDisk.Export();
        _expectedCrc = BinaryPrimitives.ReadUInt32LittleEndian(_wozBytes.AsSpan(8, 4));

        FloppyDisk floppy = new();
        byte[] sectorBytes = new byte[256];
        for (int cylinder = 0; cylinder < 40; cylinder++)
        {
            for (int sector = 1; sector <= 18; sector++)
            {
                random.NextBytes(sectorBytes);
                floppy.Add(cylinder, 0, new FloppySector((byte)cylinder, 0, (byte)sector, sectorBytes, doubleDensity: true, dataAddressMark: 0xFB));
            }
        }

        _dmkBytes = DmkFormat.Write(floppy);
    }

    /// <summary>
    ///  Verifies benchmark outputs remained valid.
    /// </summary>
    [GlobalCleanup]
    public void Cleanup()
    {
        if (_lastSonyRead is not (-1 or 12))
        {
            throw new InvalidOperationException($"Unexpected Sony sector count: {_lastSonyRead}.");
        }

        if (_lastCbmByte != -1 && _lastCbmByte != _expectedCbmFirstByte)
        {
            throw new InvalidOperationException($"Unexpected Commodore first byte: 0x{_lastCbmByte:X2}.");
        }

        if (_lastWozLength is not (-1 or (35 * 4096)))
        {
            throw new InvalidOperationException($"Unexpected WOZ image length: {_lastWozLength}.");
        }

        if (_lastDmkSectors is not (-1 or 18))
        {
            throw new InvalidOperationException($"Unexpected DMK track sector count: {_lastDmkSectors}.");
        }

        if (_lastCrc is { } crc && crc != _expectedCrc)
        {
            throw new InvalidOperationException($"Unexpected WOZ CRC: 0x{crc:X8} (expected 0x{_expectedCrc:X8}).");
        }
    }

    /// <summary>
    ///  Decodes a 12-sector Apple 3.5-inch Sony GCR track.
    /// </summary>
    /// <returns>The number of decoded sectors.</returns>
    [Benchmark]
    public int ReadSonyGcrTrack()
    {
        DiskCopyImage target = _sonyTarget ?? throw new InvalidOperationException("Benchmark setup was not run.");
        _lastSonyRead = SonyGcrTrack.ReadSectors(_sonyBits, _sonyBitCount, target, track: 0, side: 0);
        return _lastSonyRead;
    }

    /// <summary>
    ///  Decodes a 21-sector Commodore 1541 zone-3 GCR track.
    /// </summary>
    /// <returns>The first decoded byte.</returns>
    [Benchmark]
    public byte ReadCommodoreGcrTrack()
    {
        _ = GcrLayout.ReadTrack(_cbmBits, _cbmBitCount, 1, _cbmSectors);
        byte first = _cbmSectors[0];
        _lastCbmByte = first;
        return first;
    }

    /// <summary>
    ///  Decodes all 35 tracks of an Apple II 16-sector WOZ disk image via <see cref="SectorDiskReader.Read"/>.
    /// </summary>
    /// <returns>The decoded image byte length.</returns>
    [Benchmark]
    public int ReadApple2WozDisk()
    {
        WozDisk disk = _wozDisk ?? throw new InvalidOperationException("Benchmark setup was not run.");
        _lastWozLength = SectorDiskReader.Read(disk, proDosOrder: false).Length;
        return _lastWozLength;
    }

    /// <summary>
    ///  Reads and verifies CRC-CCITT across a 40-track (720-sector) double-density DMK floppy image.
    /// </summary>
    /// <returns>The sector count on track 0.</returns>
    [Benchmark]
    public int ReadDmkFloppy()
    {
        _lastDmkSectors = DmkFormat.Read(_dmkBytes).Track(0, 0).Count;
        return _lastDmkSectors;
    }

    /// <summary>
    ///  Computes the reflected CRC-32 over a ~230 KB WOZ image payload.
    /// </summary>
    /// <returns>The CRC-32 checksum.</returns>
    [Benchmark]
    public uint ComputeWozCrc()
    {
        uint crc = WozCrc.Compute(_wozBytes.AsSpan(12));
        _lastCrc = crc;
        return crc;
    }
}
