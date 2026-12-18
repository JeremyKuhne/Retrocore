// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  Hand-authored media format vectors and the boundaries that a writer/reader round trip alone cannot establish.
/// </summary>
[TestClass]
public sealed class FormatOracleTests
{
    private const string TwoImgHash = "C19C77D73DAA2719C45FF35E1D5F520FDDC914284DAEA82214C7E81FCCC2D9D2";
    private const string ProDosCatalogHash = "6CD7125517347418ADFE670A46B01408A065E7282D69CD1BC43837CB4C9A7CF2";
    private const uint WozInputCrc = 0xC191CFE0;
    private const uint WozOutputCrc = 0xA72A1EE4;
    private const uint WozFluxCrc = 0x69E41A96;
    private const string WozFluxHash = "02B460006A2C3375C7F5027B85C97E957EA1C93BEB0D959B5D830D6B6F86F704";
    private const string D64Hash = "F813112BD895730C5B9A3F6C1F1F751835CD203FC52BF667DB70E8AD550DF239";

    // The 1541's nibble codes, kept here so mounted GCR is decoded without GcrLayout's reader or writer.
    private static readonly int[] s_gcrCodes =
    [
        0x0A, 0x0B, 0x12, 0x13, 0x0E, 0x0F, 0x16, 0x17,
        0x09, 0x19, 0x1A, 0x1B, 0x0D, 0x1D, 0x1E, 0x15
    ];

    /// <summary>
    ///  The independently laid-out 2MG keeps its header, flags, comment, creator data, gaps and tail through a save.
    /// </summary>
    [TestMethod]
    public void TwoImgHeaderFlagsAndExtrasSurvive()
    {
        byte[] blocks = TwoImgBlocks();
        byte[] file = TwoImgVector(blocks);
        Hash(file).Should().Be(TwoImgHash);
        TwoImgContainer.IsTwoImg(file).Should().BeTrue();
        TwoImgContainer.DataLength(file).Should().Be(1024);
        TwoImgContainer container = TwoImgContainer.Read(file, out ReadOnlySpan<byte> data, out bool locked);
        data.ToArray().Should().Equal(blocks);
        locked.Should().BeTrue();
        container.HasExtras.Should().BeTrue();
        container.Wrap(blocks, locked).Should().Equal(file);

        JsonObject metadata = ImageMetadata.Read(".2mg", file);
        (metadata["creator"]?.GetValue<string>()).Should().Be("ORCL");
        (metadata["comment"]?.GetValue<string>()).Should().Be("Oracle side 1");

        MemoryBlockDevice disk = MemoryBlockDevice.Load(file);
        disk.BlockCount.Should().Be(2);
        disk.IsWriteProtected.Should().BeTrue();
        disk.IsDirty.Should().BeFalse();
        byte[] read = new byte[512];
        disk.ReadBlock(0, read);
        read.Should().Equal(blocks[..512]);
        disk.ReadBlock(1, read);
        read.Should().Equal(blocks[512..]);
        disk.Snapshot().Image.ToArray().Should().Equal(file);

        BlockImageCodec codec = BlockImageCodec.For("2mg") ?? throw new InvalidOperationException();
        EncodedImage unchanged = codec.Encode(disk.Snapshot());
        unchanged.Bytes.Should().Equal(file);
        unchanged.IsLossless.Should().BeTrue();
        unchanged.Notes.Should().BeEmpty();

        disk.LockInImage = true;
        disk.IsWriteProtected = false;
        disk.IsDirty.Should().BeTrue();
        byte[] changed = (byte[])file.Clone();
        BinaryPrimitives.WriteUInt32LittleEndian(changed.AsSpan(16), 0x000001A5);
        disk.Snapshot().Image.ToArray().Should().Equal(changed);
        Array.Fill(read, (byte)0x33);
        disk.WriteBlock(1, read);
        read.CopyTo(changed, 96 + 512);
        codec.Encode(disk.Snapshot()).Bytes.Should().Equal(changed);

        BlockImageCodec bare = BlockImageCodec.For("po") ?? throw new InvalidOperationException();
        EncodedImage raw = bare.Encode(disk.Snapshot());
        raw.Bytes.Should().Equal(changed.AsSpan(96, 1024).ToArray());
        raw.IsLossless.Should().BeTrue();
        raw.Notes.Should().Equal("PO does not keep the 2MG's comment and creator data.");

        byte[] reserved = (byte[])file.Clone();
        BinaryPrimitives.WriteUInt32LittleEndian(reserved.AsSpan(16), 0x800003A5);
        MemoryBlockDevice.Load(reserved).Snapshot().Image.ToArray().Should().Equal(reserved);
    }

    /// <summary>
    ///  DOS and nibble 2MGs expose metadata but cannot mount as block media; ProDOS order, fallback fields and
    ///  invalid extents are distinct boundaries.
    /// </summary>
    [TestMethod]
    public void TwoImgOrderAndExtentPolicy()
    {
        foreach (int order in new[] { 0, 2, 3 })
        {
            byte[] file = TwoImgVector(TwoImgBlocks(), order);
            JsonObject metadata = ImageMetadata.Read(".2mg", file);
            (metadata["creator"]?.GetValue<string>()).Should().Be("ORCL");
            (metadata["comment"]?.GetValue<string>()).Should().Be("Oracle side 1");
            FluentActions.Invoking(() => MemoryBlockDevice.Load(file)).Should().Throw<InvalidDataException>()
                .WithMessage("A 2MG block image must hold its blocks in ProDOS order.");

            FluentActions.Invoking(() => Disk35Disk.Load(file)).Should().Throw<InvalidDataException>()
                .WithMessage("A 2MG block image must hold its blocks in ProDOS order.");
        }

        byte[] sectors = new byte[35 * 16 * 256];
        int vtoc = 17 * 16 * 256;
        sectors[vtoc + 1] = 17;
        sectors[vtoc + 2] = 15;
        sectors[vtoc + 6] = 77;
        sectors[vtoc + 0x27] = 122;
        sectors[vtoc + 0x34] = 35;
        sectors[vtoc + 0x35] = 16;
        sectors[vtoc + 0x37] = 1;
        byte[] dos = TwoImgVector(sectors, order: 0);
        JsonObject catalog = ImageMetadata.Read(".2mg", dos);
        (catalog["fileSystem"]?.GetValue<string>()).Should().Be("DOS 3.3");
        (catalog["volume"]?.GetValue<string>()).Should().Be("77");
        FluentActions.Invoking(() => MemoryBlockDevice.Load(dos)).Should().Throw<InvalidDataException>();

        byte[] disk35 = TwoImgVector(new byte[800 * 512]);
        Disk35Disk floppy = Disk35Disk.Load(disk35);
        floppy.Format.Should().Be(Disk35Format.Gcr400);
        floppy.BlockCount.Should().Be(800);
        floppy.Snapshot().Image.ToArray().Should().Equal(disk35);

        byte[] fallback = TwoImgVector(TwoImgBlocks());
        fallback.AsSpan(28, 4).Clear();
        TwoImgContainer.DataLength(fallback).Should().Be(1024);
        MemoryBlockDevice.Load(fallback).Snapshot().Image.ToArray().Should().Equal(fallback);
        fallback.AsSpan(24, 4).Clear();
        BinaryPrimitives.WriteUInt16LittleEndian(fallback.AsSpan(8), 96);
        MemoryBlockDevice.Load(fallback).Snapshot().Image.ToArray().Should().Equal(fallback);

        BinaryPrimitives.WriteUInt32LittleEndian(fallback.AsSpan(20), 0x00800640);
        FluentActions.Invoking(() => MemoryBlockDevice.Load(fallback)).Should().Throw<InvalidDataException>()
            .WithMessage("The 2MG image's data runs past the end of the file.");
    }

    /// <summary>
    ///  A complete hand-laid ProDOS catalog just above 140K is detected only when the 2MG header says ProDOS order.
    /// </summary>
    [TestMethod]
    public void TwoImgProDosCatalogAbove140KUsesOrderOne()
    {
        const int bitmapBlock = 6;
        const int dataBlock = 7;
        byte[] blocks = new byte[281 * 512];
        int header = 2 * 512;
        // ProDOS 8 Technical Reference B.1/B.2.2: directory 2-5, bitmap 6, and 1 for a free block from the high bit.
        for (int block = 2; block <= 5; block++)
        {
            BinaryPrimitives.WriteUInt16LittleEndian(blocks.AsSpan(block * 512), (ushort)(block == 2 ? 0 : block - 1));
            BinaryPrimitives.WriteUInt16LittleEndian(blocks.AsSpan(block * 512 + 2), (ushort)(block == 5 ? 0 : block + 1));
        }

        blocks[header + 4] = 0xF6;
        "ORACLE"u8.CopyTo(blocks.AsSpan(header + 5));
        blocks[header + 0x22] = 0xC3;
        blocks[header + 0x23] = 0x27;
        blocks[header + 0x24] = 0x0D;
        ReadOnlySpan<byte> reserved =
        [
            0x75, blocks[header + 0x20], blocks[header + 0x21], 0, 0xC3,
            blocks[header + 0x23], blocks[header + 0x24], 0
        ];

        reserved.CopyTo(blocks.AsSpan(header + 0x14));
        BinaryPrimitives.WriteUInt16LittleEndian(blocks.AsSpan(header + 0x25), 1);
        BinaryPrimitives.WriteUInt16LittleEndian(blocks.AsSpan(header + 0x27), bitmapBlock);
        BinaryPrimitives.WriteUInt16LittleEndian(blocks.AsSpan(header + 0x29), 281);
        int entry = header + 4 + 0x27;
        blocks[entry] = 0x14;
        "DATA"u8.CopyTo(blocks.AsSpan(entry + 1));
        blocks[entry + 0x10] = 6;
        BinaryPrimitives.WriteUInt16LittleEndian(blocks.AsSpan(entry + 0x11), dataBlock);
        BinaryPrimitives.WriteUInt16LittleEndian(blocks.AsSpan(entry + 0x13), 1);
        blocks[entry + 0x15] = 4;
        blocks[entry + 0x1E] = 0xE3;
        BinaryPrimitives.WriteUInt16LittleEndian(blocks.AsSpan(entry + 0x25), 2);
        "DATA"u8.CopyTo(blocks.AsSpan(dataBlock * 512));
        for (int block = 8; block < 281; block++)
        {
            blocks[bitmapBlock * 512 + block / 8] |= (byte)(0x80 >> (block % 8));
        }

        SosVolume volume = SosVolume.ReadBlocks(blocks);
        volume.Name.Should().Be("ORACLE");
        volume.Files.Should().ContainSingle().Which.Name.Should().Be("DATA");
        volume.ReadFile("DATA").Should().Equal("DATA"u8.ToArray());
        byte[] file = TwoImgVector(blocks, order: 1);
        blocks.Length.Should().Be(140 * 1024 + 512);
        Hash(file).Should().Be(ProDosCatalogHash);
        blocks.AsSpan(header + 0x14, 8).ToArray().Should().Equal(0x75, 0, 0, 0, 0xC3, 0x27, 0x0D, 0);
        blocks[header + 0x15].Should().Be(blocks[header + 0x20]);
        blocks[header + 0x16].Should().Be(blocks[header + 0x21]);
        BinaryPrimitives.ReadUInt16LittleEndian(blocks.AsSpan(header + 0x25)).Should().Be(1);
        BinaryPrimitives.ReadUInt16LittleEndian(blocks.AsSpan(header + 0x27)).Should().Be(bitmapBlock);
        BinaryPrimitives.ReadUInt16LittleEndian(blocks.AsSpan(header + 0x29)).Should().Be(281);
        byte[] bitmap = blocks.AsSpan(bitmapBlock * 512, 512).ToArray();
        for (int block = 0; block < 281; block++)
        {
            ((bitmap[block / 8] & (0x80 >> (block % 8))) != 0).Should().Be(block >= 8);
        }

        bitmap[35].Should().Be(0x80);
        bitmap[36].Should().Be(0);
        JsonObject proDos = ImageMetadata.Read(".2mg", file);
        (proDos["fileSystem"]?.GetValue<string>()).Should().Be("ProDOS");
        (proDos["volume"]?.GetValue<string>()).Should().Be("ORACLE");
        MemoryBlockDevice.Load(file).BlockCount.Should().Be(281);

        byte[] dosOrder = TwoImgVector(blocks, order: 0);
        JsonObject dos = ImageMetadata.Read(".2mg", dosOrder);
        dos["fileSystem"].Should().BeNull();
        dos["volume"].Should().BeNull();
        FluentActions.Invoking(() => MemoryBlockDevice.Load(dosOrder)).Should().Throw<InvalidDataException>()
            .WithMessage("A 2MG block image must hold its blocks in ProDOS order.");
    }

    /// <summary>
    ///  An unchanged WOZ2 with reordered chunks, INFO fields and track padding has a deterministic canonical export;
    ///  aliases and unknown chunks remain, and the CRC is independently pinned.
    /// </summary>
    [TestMethod]
    public void WozNoncanonicalInputHasDeterministicUnchangedOutput()
    {
        WozCrc.Compute("123456789"u8).Should().Be(0xCBF43926);
        byte[] input = WozVector(canonical: false);
        byte[] expected = WozVector(canonical: true);
        BinaryPrimitives.ReadUInt32LittleEndian(input.AsSpan(8)).Should().Be(WozInputCrc);
        BinaryPrimitives.ReadUInt32LittleEndian(expected.AsSpan(8)).Should().Be(WozOutputCrc);
        WozCrc.Compute(input.AsSpan(12)).Should().Be(WozInputCrc);
        WozCrc.Compute(expected.AsSpan(12)).Should().Be(WozOutputCrc);

        LoadedDisk loaded = DiskIIImage.Load(input, "woz", writable: true);
        WozDisk disk = loaded.Disk;
        disk.SourceVersion.Should().Be(2);
        disk.OptimalBitTiming.Should().Be(28);
        disk.IsWriteProtected.Should().BeFalse();
        disk.IsDirty.Should().BeFalse();
        DiskTrack track = disk.Track(0) ?? throw new InvalidOperationException();
        disk.Track(1).Should().BeSameAs(track);
        disk.Track(159).Should().BeSameAs(track);
        disk.Track(2).Should().BeNull();
        track.BitCount.Should().Be(9);
        track.Bits.ToArray().Should().Equal(0xA5, 0x80);
        track.ReadBit(8).Should().BeTrue();
        FluentActions.Invoking(() => track.ReadBit(9)).Should().Throw<ArgumentOutOfRangeException>();

        IImageCodec codec = loaded.Codec ?? throw new InvalidOperationException();
        EncodedImage encoded = codec.Encode(disk.Snapshot());
        encoded.Bytes.Should().Equal(expected);
        encoded.IsLossless.Should().BeTrue();
        encoded.Notes.Should().BeEmpty();
        disk.Export().Should().Equal(expected);
        WozDisk.Load(expected, writable: true).Export().Should().Equal(expected);
        expected.AsSpan(2048, 21).ToArray().Should().Equal(input.AsSpan(2048, 21).ToArray());
        expected.AsSpan(2069, 11).ToArray().Should().Equal(input.AsSpan(2069, 11).ToArray());

        disk.WriteBit(0, 0, transition: false);
        disk.IsDirty.Should().BeTrue();
        (disk.Track(1)?.ReadBit(0)).Should().BeFalse();
        byte[] changed = disk.Export();
        changed[1536].Should().Be(0x25);
        BinaryPrimitives.ReadUInt32LittleEndian(changed.AsSpan(8)).Should().Be(WozCrc.Compute(changed.AsSpan(12)));
    }

    /// <summary>
    ///  The highest TMAP index and a full 512-byte track are valid; absent entries and invalid lengths are distinct.
    /// </summary>
    [TestMethod]
    public void WozTrackBoundaries()
    {
        byte[] file = WozVector(canonical: true);
        file[88] = file[89] = file[247] = 159;
        file.AsSpan(312, 8).Clear();
        BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(1528), 3);
        BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(1530), 1);
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(1532), 9);
        FixWozCrc(file);
        WozDisk disk = WozDisk.Load(file, writable: true);
        DiskTrack highest = disk.Track(0) ?? throw new InvalidOperationException();
        disk.Track(159).Should().BeSameAs(highest);
        highest.BitCount.Should().Be(9);

        file = WozVector(canonical: true);
        file[88] = 255;
        FixWozCrc(file);
        disk = WozDisk.Load(file, writable: true);
        disk.Track(0).Should().BeNull();
        (disk.Track(1)?.BitCount).Should().Be(9);

        file = WozVector(canonical: false);
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(316), 4096);
        FixWozCrc(file);
        DiskTrack track = WozDisk.Load(file, writable: true).Track(0) ?? throw new InvalidOperationException();
        track.BitCount.Should().Be(4096);
        track.Bits.Length.Should().Be(512);
        track.Bits[2].Should().Be(0x7E);
        track.ReadBit(4095).Should().BeFalse();
        FluentActions.Invoking(() => track.ReadBit(4096)).Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  A valid WOZ 2.1 FLUX chunk starts at its own aligned block and both INFO fields identify it; it is refused
    ///  rather than mistaken for a bitstream track.
    /// </summary>
    [TestMethod]
    public void Woz21BlockAlignedFluxChunkIsExplicitlyUnsupported()
    {
        byte[] file = WozFluxVector();
        Hash(file).Should().Be(WozFluxHash);
        file.Length.Should().Be(2216);
        file[20].Should().Be(3);
        file.AsSpan(25, 6).ToArray().Should().Equal("ORACLE"u8.ToArray());
        file.AsSpan(31, 26).ToArray().Should().OnlyContain(value => value == 0x20);
        file[58].Should().Be(0);
        BinaryPrimitives.ReadUInt16LittleEndian(file.AsSpan(66)).Should().Be(4);
        BinaryPrimitives.ReadUInt16LittleEndian(file.AsSpan(68)).Should().Be(1);
        BinaryPrimitives.ReadUInt32LittleEndian(file.AsSpan(8)).Should().Be(WozFluxCrc);
        WozCrc.Compute(file.AsSpan(12)).Should().Be(WozFluxCrc);
        file.AsSpan(88, 160).ToArray().Should().OnlyContain(value => value == 255);

        int chunk = 4 * 512;
        (chunk % 512).Should().Be(0);
        file.AsSpan(chunk, 4).ToArray().Should().Equal("FLUX"u8.ToArray());
        BinaryPrimitives.ReadUInt32LittleEndian(file.AsSpan(chunk + 4)).Should().Be(160);
        file[chunk + 8].Should().Be(0);
        file[chunk + 9].Should().Be(255);
        file[chunk + 167].Should().Be(255);
        file.AsSpan(chunk + 9, 159).ToArray().Should().OnlyContain(value => value == 255);
        file.Length.Should().Be(chunk + 8 + 160);
        BinaryPrimitives.ReadUInt16LittleEndian(file.AsSpan(256)).Should().Be(3);
        BinaryPrimitives.ReadUInt16LittleEndian(file.AsSpan(258)).Should().Be(1);
        BinaryPrimitives.ReadUInt32LittleEndian(file.AsSpan(260)).Should().Be(4);
        file.AsSpan(1536, 4).ToArray().Should().Equal(32, 64, 255, 10);

        FluentActions.Invoking(() => WozDisk.Load(file, writable: true)).Should().Throw<NotSupportedException>()
            .WithMessage("WOZ 2.1 FLUX tracks are not bitstream tracks and are not supported.");
    }

    /// <summary>
    ///  Malformed WOZ extents, chunks and CRCs fail; zero CRC remains accepted.
    /// </summary>
    [TestMethod]
    public void WozMalformedBoundariesAreExplicit()
    {
        Refuses(Changed(file => file[88] = 160), "WOZ TMAP track index exceeds 159.");
        Refuses(Changed(file => BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(316), 0)), "Invalid WOZ track length or extent.");
        Refuses(Changed(file => BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(316), 4097)), "Invalid WOZ track length or extent.");
        Refuses(Changed(file => BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(316), uint.MaxValue)), "WOZ track length exceeds supported memory.");
        Refuses(Changed(file => BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(312), 2)), "WOZ2 track points outside TRKS data.");
        Refuses(Changed(file => BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(312), 4)), "WOZ2 track points outside TRKS data.");
        Refuses(Changed(file => BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(2073), 4)), "WOZ chunk exceeds the file.");

        byte[] duplicate = new byte[2088];
        WozVector(canonical: true).CopyTo(duplicate, 0);
        "META"u8.CopyTo(duplicate.AsSpan(2080));
        FixWozCrc(duplicate);
        Refuses(duplicate, "Duplicate WOZ chunk.");

        byte[] trailing = [.. WozVector(canonical: true), 0];
        FixWozCrc(trailing);
        Refuses(trailing, "Truncated WOZ chunk header.");

        byte[] badCrc = WozVector(canonical: true);
        badCrc[^1] ^= 1;
        Refuses(badCrc, "WOZ CRC-32 mismatch.");
        byte[] zeroCrc = WozVector(canonical: true);
        zeroCrc.AsSpan(8, 4).Clear();
        WozDisk.Load(zeroCrc, writable: true).Export().Should().Equal(WozVector(canonical: true));

        static byte[] Changed(Action<byte[]> change)
        {
            byte[] file = WozVector(canonical: true);
            change(file);
            FixWozCrc(file);
            return file;
        }

        static void Refuses(byte[] file, string message) =>
            FluentActions.Invoking(() => WozDisk.Load(file)).Should().Throw<InvalidDataException>().WithMessage(message);
    }

    /// <summary>
    ///  A single FLUX field is inconsistent metadata; an actual FLUX chunk or both fields remain unsupported, and a
    ///  version-3 bitstream without markers remains readable.
    /// </summary>
    [TestMethod]
    public void WozMalformedFluxMarkersAreExplicit()
    {
        byte[] chunk = WozVector(canonical: true);
        "FLUX"u8.CopyTo(chunk.AsSpan(2069));
        FixWozCrc(chunk);
        FluentActions.Invoking(() => WozDisk.Load(chunk)).Should().Throw<NotSupportedException>()
            .WithMessage("WOZ 2.1 FLUX tracks are not bitstream tracks and are not supported.");

        foreach (int field in new[] { 66, 68 })
        {
            byte[] info = WozVector(canonical: true);
            info[20] = 3;
            BinaryPrimitives.WriteUInt16LittleEndian(info.AsSpan(field), 1);
            FixWozCrc(info);
            FluentActions.Invoking(() => WozDisk.Load(info)).Should().Throw<InvalidDataException>()
                .WithMessage("WOZ 2.1 FLUX metadata is inconsistent: both Flux Block and Largest Flux Track must be set.");

            byte[] mixed = WozFluxVector();
            mixed.AsSpan(field == 66 ? 68 : 66, 2).Clear();
            FixWozCrc(mixed);
            FluentActions.Invoking(() => WozDisk.Load(mixed)).Should().Throw<InvalidDataException>()
                .WithMessage("WOZ 2.1 FLUX metadata is inconsistent: both Flux Block and Largest Flux Track must be set.");
        }

        byte[] both = WozVector(canonical: true);
        both[20] = 3;
        BinaryPrimitives.WriteUInt16LittleEndian(both.AsSpan(66), 4);
        BinaryPrimitives.WriteUInt16LittleEndian(both.AsSpan(68), 1);
        FixWozCrc(both);
        FluentActions.Invoking(() => WozDisk.Load(both)).Should().Throw<NotSupportedException>()
            .WithMessage("WOZ 2.1 FLUX tracks are not bitstream tracks and are not supported.");

        byte[] chunkOnly = WozFluxVector();
        chunkOnly.AsSpan(66, 4).Clear();
        FixWozCrc(chunkOnly);
        FluentActions.Invoking(() => WozDisk.Load(chunkOnly)).Should().Throw<NotSupportedException>()
            .WithMessage("WOZ 2.1 FLUX tracks are not bitstream tracks and are not supported.");

        byte[] bitstream = WozVector(canonical: true);
        bitstream[20] = 3;
        FixWozCrc(bitstream);
        WozDisk.Load(bitstream, writable: true).SourceVersion.Should().Be(3);
    }

    /// <summary>
    ///  The WOZ1 record layout upgrades to a pinned WOZ2 output without using the WOZ2 descriptor layout on input.
    /// </summary>
    [TestMethod]
    public void Woz1RecordHasPinnedUpgrade()
    {
        byte[] file = new byte[256 + 6656];
        "WOZ1"u8.CopyTo(file);
        file[4] = 255;
        file[5] = 10;
        file[6] = 13;
        file[7] = 10;
        WozChunk(file, 12, "INFO"u8, 60);
        file[20] = 1;
        file[21] = 1;
        file[24] = 1;
        "ORACLE"u8.CopyTo(file.AsSpan(25));
        WozChunk(file, 80, "TMAP"u8, 160);
        file.AsSpan(88, 160).Fill(255);
        file[88] = 0;
        WozChunk(file, 248, "TRKS"u8, 6656);
        file[256] = 0xAA;
        BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(256 + 6646), 1);
        BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(256 + 6648), 7);
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(8), 0x9152C7E9);
        WozCrc.Compute(file.AsSpan(12)).Should().Be(0x9152C7E9);

        LoadedDisk loaded = DiskIIImage.Load(file, "woz", writable: true);
        loaded.Disk.SourceVersion.Should().Be(1);
        DiskTrack track = loaded.Disk.Track(0) ?? throw new InvalidOperationException();
        track.BitCount.Should().Be(7);
        track.Bits.ToArray().Should().Equal(0xAA);
        IImageCodec codec = loaded.Codec ?? throw new InvalidOperationException();
        EncodedImage encoded = codec.Encode(loaded.Disk.Snapshot());
        encoded.IsLossless.Should().BeTrue();
        encoded.Notes.Should().Equal("The WOZ1 image is written as WOZ2.");
        encoded.Bytes.Length.Should().Be(2048);
        encoded.Bytes.AsSpan(0, 4).ToArray().Should().Equal("WOZ2"u8.ToArray());
        Hash(encoded.Bytes).Should().Be("0C714195109EB56A186A3A8DE92D472A2F0D446FE1F6C3F31FCF4576BAAE553D");
    }

    /// <summary>
    ///  Good D64 error-map codes are accepted and discarded on save; every sector remains in its known position.
    /// </summary>
    [TestMethod]
    public void D64GoodErrorMapsAreNotWrittenBack()
    {
        byte[] sectors = D64Vector();
        Hash(sectors).Should().Be(D64Hash);
        sectors.Length.Should().Be(174848);
        sectors.AsSpan(0, 2).ToArray().Should().Equal(0, 0);
        sectors[255].Should().Be(230);
        sectors.AsSpan(0x165A2, 2).ToArray().Should().Equal(0x41, 0x42);
        sectors.AsSpan(682 * 256, 2).ToArray().Should().Equal(0xAA, 0x02);
        sectors[^1].Should().Be(48);
        Enumerable.Range(0, 683).Select(sector => BinaryPrimitives.ReadUInt16LittleEndian(sectors.AsSpan(sector * 256)))
            .Distinct().Count().Should().Be(683);

        foreach (int mode in new[] { 0, 1, 2 })
        {
            byte[] file = new byte[175531];
            sectors.CopyTo(file, 0);
            for (int sector = 0; sector < 683; sector++)
            {
                file[174848 + sector] = (byte)(mode == 2 ? sector % 2 : mode);
            }

            D64Format.IsD64(file).Should().BeTrue();
            (CommodoreDisk disk, CommodoreDiskCodec codec) = CommodoreDiskCodec.Load(file);
            codec.Format.Should().Be("D64");
            disk.IsDirty.Should().BeFalse();
            (byte[] written, IReadOnlyList<string> unreadable) = D64Format.Write(disk);
            unreadable.Should().BeEmpty();
            written.Should().Equal(sectors);
            EncodedImage encoded = codec.Encode(disk.Snapshot());
            encoded.Bytes.Should().Equal(sectors);
            encoded.IsLossless.Should().BeTrue();
            encoded.Notes.Should().BeEmpty();
        }
    }

    /// <summary>
    ///  Every mounted GCR header names its track and sector, and its data starts with the unique D64 sector marker;
    ///  this reads raw cells without using the D64 exporter.
    /// </summary>
    [TestMethod]
    public void D64MountedGcrAddressesMatchUniqueMarkers()
    {
        CommodoreDisk disk = D64Format.Read(D64Vector());
        int imageIndex = 0;
        for (int track = 1; track <= 35; track++)
        {
            int count = track switch { <= 17 => 21, <= 24 => 19, <= 30 => 18, _ => 17 };
            int gap = track switch { <= 17 => 11, <= 24 => 19, <= 30 => 15, _ => 12 };
            int stride = 2810 + (gap * 10);
            if (track == 18) { imageIndex.Should().Be(357); }
            if (track == 25) { imageIndex.Should().Be(490); }
            if (track == 31) { imageIndex.Should().Be(598); }
            ReadOnlySpan<byte> bits = disk.Track((track - 1) * 2);
            bits.Length.Should().BeGreaterThan(0);
            for (int sector = 0; sector < count; sector++)
            {
                int start = sector * stride;
                GcrByte(bits, start + 40).Should().Be(0x08);
                GcrByte(bits, start + 50).Should().Be((byte)(sector ^ track ^ 0x42 ^ 0x41));
                GcrByte(bits, start + 60).Should().Be((byte)sector);
                GcrByte(bits, start + 70).Should().Be((byte)track);
                GcrByte(bits, start + 80).Should().Be(0x42);
                GcrByte(bits, start + 90).Should().Be(0x41);
                GcrByte(bits, start + 230).Should().Be(0x07);
                GcrByte(bits, start + 240).Should().Be((byte)imageIndex);
                GcrByte(bits, start + 250).Should().Be((byte)(imageIndex >> 8));
                imageIndex++;
            }
        }

        imageIndex.Should().Be(683);
    }

    /// <summary>
    ///  The first and last D64 sectors and a middle track identify damaged error codes without repairing them.
    /// </summary>
    /// <param name="sector">The sector index in the error map.</param>
    /// <param name="code">The unsupported error code.</param>
    /// <param name="track">The first damaged track.</param>
    /// <param name="number">The sector on that track.</param>
    [TestMethod]
    [DataRow(0, 2, 1, 0)]
    [DataRow(360, 5, 18, 3)]
    [DataRow(682, 255, 35, 16)]
    public void D64DamagedErrorMapsNameTheFirstSector(int sector, int code, int track, int number)
    {
        byte[] file = new byte[175531];
        D64Vector().CopyTo(file, 0);
        Array.Fill(file, (byte)1, 174848, 683);
        file[174848 + sector] = (byte)code;
        FluentActions.Invoking(() => D64Format.Read(file)).Should().Throw<InvalidDataException>()
            .WithMessage($"The D64 image's error table marks 1 sector damaged, the first track {track}, sector {number} (code ${code:X2}).*");

        if (sector == 360)
        {
            file[175530] = 0xFF;
            FluentActions.Invoking(() => D64Format.Read(file)).Should().Throw<InvalidDataException>()
                .WithMessage("The D64 image's error table marks 2 sectors damaged, the first track 18, sector 3 (code $05).*");
        }
    }

    /// <summary>
    ///  D64 accepts only 35-track sector data and its complete error map, not partial maps or extended tracks.
    /// </summary>
    /// <param name="length">A file size that is not a supported D64.</param>
    [TestMethod]
    [DataRow(174847)]
    [DataRow(174849)]
    [DataRow(175530)]
    [DataRow(175532)]
    [DataRow(179200)]
    [DataRow(196608)]
    [DataRow(197376)]
    public void D64RejectsPartialMapsAndExtendedTracks(int length)
    {
        byte[] file = new byte[length];
        D64Format.IsD64(file).Should().BeFalse();
        FluentActions.Invoking(() => D64Format.Read(file)).Should().Throw<InvalidDataException>()
            .WithMessage("A D64 image is 174848 bytes, or 175531 with error codes.");

        FluentActions.Invoking(() => CommodoreDiskCodec.Load(file)).Should().Throw<InvalidDataException>()
            .WithMessage("The file is neither a G64 or G71 image nor a D64, D67 or D71 image's size.");
    }

    /// <summary>
    ///  Fixture pins are Git blob IDs, not raw SHA-1, and a changed local file is rejected rather than skipped.
    /// </summary>
    [TestMethod]
    public void GitBlobFixtureProvenanceRejectsChangedBytes()
    {
        string path = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(path, "hello\n"u8.ToArray());
            ExternalTestData.ReadGitBlob(path, "ce013625030ba8dba906f756967f9e9ca394464a")
                .Should().Equal("hello\n"u8.ToArray());

            FluentActions.Invoking(() => ExternalTestData.ReadGitBlob(path, "e69de29bb2d1d6434b8b29ae775ad8c2e48c5391"))
                .Should().Throw<InvalidDataException>().WithMessage("*Pinned Git blob hash mismatch*");

            File.WriteAllBytes(path, []);
            ExternalTestData.ReadGitBlob(path, "e69de29bb2d1d6434b8b29ae775ad8c2e48c5391").Should().BeEmpty();
        }
        finally
        {
            File.Delete(path);
        }
    }

    private static byte[] TwoImgBlocks()
    {
        byte[] blocks = new byte[1024];
        blocks.AsSpan(0, 512).Fill(0x11);
        blocks.AsSpan(512, 512).Fill(0x22);
        blocks[0] = 0x10;
        blocks[511] = 0x1F;
        blocks[512] = 0x20;
        blocks[1023] = 0x2F;
        return blocks;
    }

    // 2IMG header, 80 bytes of header/extension, a 16-byte gap, then two distinct blocks, a comment and creator data.
    private static byte[] TwoImgVector(byte[] blocks, int order = 1)
    {
        int end = 96 + blocks.Length;
        byte[] file = new byte[end + 24];
        Convert.FromHexString(
            "32494D474F52434C5000010001000000"
                + "A5010080020000006000000000040000"
                + "600400000F0000007004000005000000"
                + "00000000000000000000000000000000").CopyTo(file, 0);

        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(12), (uint)order);
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(20), (uint)(blocks.Length / 512));
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(28), (uint)blocks.Length);
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(32), (uint)end);
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(40), (uint)(end + 16));
        for (int index = 0; index < 16; index++)
        {
            file[64 + index] = (byte)(0xA0 + index);
            file[80 + index] = (byte)(0xC0 + index);
        }

        blocks.CopyTo(file, 96);
        "Oracle side 1\r\n"u8.CopyTo(file.AsSpan(end));
        file[end + 15] = 0xEE;
        ReadOnlySpan<byte> creator = [0, 0x7F, 0x80, 0xFE, 0xFF];
        creator.CopyTo(file.AsSpan(end + 16));
        file[end + 21] = 0xDE;
        file[end + 22] = 0xAD;
        file[end + 23] = 0xBE;
        return file;
    }

    // The same 9-bit track at descriptor 7 and quarter tracks 0, 1 and 159; only the chunk order, INFO fields and
    // unreferenced track padding differ between input and canonical output.
    private static byte[] WozVector(bool canonical)
    {
        byte[] file = new byte[2080];
        "WOZ2"u8.CopyTo(file);
        file[4] = 255;
        file[5] = 10;
        file[6] = 13;
        file[7] = 10;
        byte[] info = new byte[60];
        info[0] = 2;
        info[1] = 1;
        info[4] = 1;
        "ORACLE"u8.CopyTo(info.AsSpan(5));
        info[37] = 1;
        info[38] = 1;
        info[39] = 28;
        info[40] = 5;
        info[41] = 1;
        info[42] = 64;
        BinaryPrimitives.WriteUInt16LittleEndian(info.AsSpan(44), (ushort)(canonical ? 1 : 3));
        if (!canonical)
        {
            for (int index = 46; index < 60; index++) { info[index] = (byte)(0xA0 + index); }
        }

        byte[] map = new byte[160];
        map.AsSpan().Fill(255);
        map[0] = map[1] = map[159] = 7;
        WozChunk(file, canonical ? 12 : 180, "INFO"u8, 60);
        info.CopyTo(file, canonical ? 20 : 188);
        WozChunk(file, canonical ? 80 : 12, "TMAP"u8, 160);
        map.CopyTo(file, canonical ? 88 : 20);
        WozChunk(file, 248, "TRKS"u8, 1792);
        BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(312), 3);
        BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(314), 1);
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(316), 9);
        file[1536] = 0xA5;
        file[1537] = 0x80;
        if (!canonical) { file[1538] = 0x7E; }
        WozChunk(file, 2048, "META"u8, 13);
        "title\tOracle\n"u8.CopyTo(file.AsSpan(2056));
        WozChunk(file, 2069, "XTRA"u8, 3);
        file[2077] = 0xA1;
        file[2079] = 0xFE;
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(8), canonical ? WozOutputCrc : WozInputCrc);
        return file;
    }

    private static void WozChunk(byte[] file, int offset, ReadOnlySpan<byte> id, uint length)
    {
        id.CopyTo(file.AsSpan(offset));
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(offset + 4), length);
    }

    private static byte[] WozFluxVector()
    {
        byte[] file = new byte[2048 + 8 + 160];
        "WOZ2"u8.CopyTo(file);
        file[4] = 255;
        file[5] = 10;
        file[6] = 13;
        file[7] = 10;
        WozChunk(file, 12, "INFO"u8, 60);
        file[20] = 3;
        file[21] = 1;
        file[24] = 1;
        file.AsSpan(25, 32).Fill(0x20);
        "ORACLE"u8.CopyTo(file.AsSpan(25));
        file[57] = 1;
        file[58] = 0;
        file[59] = 32;
        BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(66), 4);
        BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(68), 1);
        WozChunk(file, 80, "TMAP"u8, 160);
        file.AsSpan(88, 160).Fill(255);
        WozChunk(file, 248, "TRKS"u8, 1792);
        BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(256), 3);
        BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(258), 1);
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(260), 4);
        file[1536] = 32;
        file[1537] = 64;
        file[1538] = 255;
        file[1539] = 10;
        WozChunk(file, 2048, "FLUX"u8, 160);
        file.AsSpan(2056, 160).Fill(255);
        file[2056] = 0;
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(8), WozFluxCrc);
        return file;
    }

    private static void FixWozCrc(byte[] file) =>
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(8), WozCrc.Compute(file.AsSpan(12)));

    private static byte[] D64Vector()
    {
        byte[] file = new byte[174848];
        for (int sector = 0; sector < 683; sector++)
        {
            for (int index = 0; index < 256; index++)
            {
                file[sector * 256 + index] = (byte)(sector * 17 + index * 29 + 3);
            }

            BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(sector * 256), (ushort)sector);
        }

        file[0x165A2] = 0x41;
        file[0x165A3] = 0x42;
        return file;
    }

    private static byte GcrByte(ReadOnlySpan<byte> bits, int position)
    {
        int code = 0;
        for (int index = 0; index < 10; index++)
        {
            int cell = position + index;
            code = (code << 1) | ((bits[cell >> 3] >> (7 - (cell & 7))) & 1);
        }

        int high = Array.IndexOf(s_gcrCodes, code >> 5);
        int low = Array.IndexOf(s_gcrCodes, code & 0x1F);
        return high < 0 || low < 0
            ? throw new InvalidDataException($"Invalid GCR code ${code:X3} at cell {position}.")
            : (byte)((high << 4) | low);
    }

    private static string Hash(ReadOnlySpan<byte> bytes) => Convert.ToHexString(SHA256.HashData(bytes));
}
