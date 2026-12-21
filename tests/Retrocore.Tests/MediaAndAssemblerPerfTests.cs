// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

extern alias Generator;

using Retrocore.Assembler;
using Retrocore.Media;
using Retrocore.Media.Acorn;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using GeneratorAssembly = Generator::Retrocore.Assembler;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  Exactness and allocation regression checks for table-driven GCR/CRC disk codecs and single-split / span-lookup
///  assembly preprocessing and name resolution.
/// </summary>
[TestClass]
public sealed class MediaAndAssemblerPerfTests
{
    /// <summary>
    ///  <see cref="SonyGcrTrack.ReadSectors"/> pools its bit-stream buffer so reading a 12-sector Sony GCR track back
    ///  into a <see cref="DiskCopyImage"/> allocates zero managed bytes after warm-up and preserves all sector data and
    ///  tags, including across the index wrap.
    /// </summary>
    [TestMethod]
    public void SonyGcrTrackReadSectorsPoolsBufferAndRoundTripsAcrossWrap()
    {
        byte[] data = new byte[409_600];
        byte[] tags = new byte[9_600];
        for (int index = 0; index < data.Length; index++) { data[index] = (byte)((index * 37) ^ 0x5C); }
        for (int index = 0; index < tags.Length; index++) { tags[index] = (byte)((index * 19) ^ 0xA3); }

        DiskCopyImage source = DiskCopyImage.Create("PerfTest", data, tags, formatByte: 2);
        int bits = 6_200 * DiskCopyImage.SectorsOnTrack(track: 0);
        byte[] built = SonyGcrTrack.Build(source, track: 0, side: 0, bits);
        byte[] rotated = RotateBitStream(built, bits, 3_333);

        DiskCopyImage target = DiskCopyImage.Create("Blank", new byte[409_600], new byte[9_600], formatByte: 2);
        void ReadTrackZero() => SonyGcrTrack.ReadSectors(rotated, bits, target, track: 0, side: 0);

        ReadTrackZero();
        Allocations.During(ReadTrackZero, pooled: true).Should().Be(0);

        for (int sector = 0; sector < 12; sector++)
        {
            target.SectorData(0, 0, sector).ToArray().Should().Equal(source.SectorData(0, 0, sector).ToArray());
            target.SectorTags(0, 0, sector).ToArray().Should().Equal(source.SectorTags(0, 0, sector).ToArray());
        }
    }

    /// <summary>
    ///  Table-driven <see cref="WozCrc.Compute"/>, <see cref="DmkFormat"/>, <see cref="AcornTapeBuilder.Crc"/>,
    ///  <see cref="TelediskFormat"/>, <see cref="GcrLayout"/>, and <see cref="SectorDiskReader"/> match standard
    ///  independent check vectors, round-trip across index wraps, and detect single-bit CRC and GCR corruptions.
    /// </summary>
    [TestMethod]
    public void TableDrivenCrcAndGcrDecodersMatchKnownVectorsAndRejectCorruption()
    {
        WozCrc.Compute([]).Should().Be(0u);
        WozCrc.Compute("123456789"u8).Should().Be(0xCBF43926u);
        static void ComputeWozVector() => _ = WozCrc.Compute("123456789"u8);
        Allocations.During(ComputeWozVector).Should().Be(0);

        // Independent CRC-16 check vectors for "123456789":
        // CRC-CCITT (0x1021, init 0xFFFF) = 0x29B1; XMODEM / Acorn CFS (0x1021, init 0x0000) = 0x31C3;
        // Teledisk CRC-16 (0xA097, init 0x0000) = 0x0FB3.
        DmkFormat.Crc(0xFFFF, "123456789"u8).Should().Be(0x29B1);
        AcornTapeBuilder.Crc("123456789"u8).Should().Be(0x31C3);
        TelediskFormat.Crc("123456789"u8).Should().Be(0x0FB3);
        TelediskFormat.Crc("123456789"u8).Should().Be(BitwiseCrc16("123456789"u8, 0xA097, 0x0000));

        // DMK single-density and double-density CRC-CCITT round-trip and single-bit payload corruption detection.
        FloppyDisk floppy = new();
        byte[] ddPayload = new byte[256];
        byte[] sdPayload = new byte[128];
        for (int i = 0; i < ddPayload.Length; i++) { ddPayload[i] = (byte)(i ^ 0xAA); }
        for (int i = 0; i < sdPayload.Length; i++) { sdPayload[i] = (byte)(i * 3); }
        floppy.Add(0, 0, new FloppySector(0, 0, 1, ddPayload, doubleDensity: true, dataAddressMark: 0xFB));
        floppy.Add(0, 0, new FloppySector(0, 0, 2, sdPayload, doubleDensity: false, dataAddressMark: 0xFA));
        floppy.Add(
            0,
            0,
            new FloppySector(0, 0, 3, ddPayload, doubleDensity: true, dataAddressMark: 0xFB)
            {
                CrcError = true
            });

        byte[] dmkBytes = DmkFormat.Write(floppy);
        FloppyDisk roundTripped = DmkFormat.Read(dmkBytes);
        IReadOnlyList<FloppySector> dmkTrack = roundTripped.Track(0, 0);
        dmkTrack.Should().HaveCount(3);
        dmkTrack[0].CrcError.Should().BeFalse();
        dmkTrack[0].Data.ToArray().Should().Equal(ddPayload);
        dmkTrack[1].CrcError.Should().BeFalse();
        dmkTrack[1].Data.ToArray().Should().Equal(sdPayload);
        dmkTrack[2].CrcError.Should().BeTrue();

        // Flip one bit inside sector 1's serialized payload (past the 44-byte ID + gap + sync prefix) and confirm CRC detection.
        int idPointer = (dmkBytes[16] | (dmkBytes[17] << 8)) & 0x3FFF;
        dmkBytes[16 + idPointer + 60] ^= 0x04;
        DmkFormat.Read(dmkBytes).Track(0, 0)[0].CrcError.Should().BeTrue();

        // Commodore GCR 5-bit inverse LUT round-trip across index wrap and invalid 5-bit code (00000) rejection.
        byte[] cbmSource = new byte[21 * GcrLayout.SectorSize];
        for (int i = 0; i < cbmSource.Length; i++) { cbmSource[i] = (byte)((i * 13) + 7); }
        (byte[] cbmBits, int cbmBitCount) = GcrLayout.WriteTrack(1, cbmSource, (0x41, 0x42));
        byte[] cbmRotated = RotateBitStream(cbmBits, cbmBitCount, cbmBitCount - 250);
        byte[] cbmRead = new byte[cbmSource.Length];
        GcrLayout.ReadTrack(cbmRotated, cbmBitCount, 1, cbmRead).Should().OnlyContain(found => found);
        cbmRead.Should().Equal(cbmSource);

        // Zero out 12 consecutive bytes (creating invalid 00000 5-bit GCR runs inside a sector payload) and confirm rejection.
        Array.Clear(cbmRotated, 200, 12);
        GcrLayout.ReadTrack(cbmRotated, cbmBitCount, 1, cbmRead).Should().Contain(expected: false);

        // Apple II 16-sector WOZ conversion and SectorDiskReader clean vs damaged track paths.
        byte[] dsk = new byte[35 * 4096];
        for (int i = 0; i < dsk.Length; i++) { dsk[i] = (byte)((i * 29) ^ (i >> 8)); }
        WozDisk woz = SectorDiskConverter.Convert(dsk, proDosOrder: false);
        SectorImage readBack = SectorDiskReader.Decode(woz, proDosOrder: false);
        readBack.Unreadable.Should().BeEmpty();
        readBack.Losses.Should().BeEmpty();
        readBack.Bytes.Should().Equal(dsk);

        // Corrupt a run of bits on track 0 so one sector fails GCR/checksum decoding and hits the damaged-track diagnostic path.
        DiskTrack track0 = woz.Track(0) ?? throw new InvalidOperationException("Expected track 0.");
        for (int bit = 400; bit < 480; bit++) { track0.WriteBit(bit, value: false); }
        SectorImage damaged = SectorDiskReader.Decode(woz, proDosOrder: false);
        damaged.Unreadable.Should().ContainSingle(line => line.StartsWith("Track 0 has ", StringComparison.Ordinal));
    }

    /// <summary>
    ///  Single-split preprocessing, lazy macro locals (Native and Merlin), parameterless macro fast paths,
    ///  inactive <c>.define</c> conditionals, ca65 <c>.define</c> / function span lookups, and
    ///  <c>ResolveSpanIfChanged</c> produce identical machine code and diagnostics across both the <c>.NET</c>
    ///  (<c>#if NET</c>) and <c>netstandard2.0</c> generator (<c>#else</c>) compilations.
    /// </summary>
    [TestMethod]
    public void PreprocessorAndNameResolverPreserveScopedDefineAndMacroSemantics()
    {
        const string Source = """
            .cpu Mos6502
            ROOT_CONST = $11
            .define LOAD_ZERO lda #$00
            .define IF_ENABLED .if 1
            .define END_BLOCK .endif

            .if 0
            SkippedLabel: IF_ENABLED
                .byte $FF
            END_BLOCK
            .endif

            .macro NOP_PAIR
                .if .paramcount = 0
                    nop
                    nop
                .endif
            .endmacro

            .macro STORE_WITH_LOCAL target
                .local skip
                bne skip
                sta target
            skip:
            .endmacro

            .scope Outer
                VALUE = $42
                .proc Routine
                    LOAD_ZERO
                    NOP_PAIR
                    adc #VALUE
                    adc #ROOT_CONST
                    STORE_WITH_LOCAL $80
                    rts
                .endproc
            .endscope

            .using Outer
            EntryLabel: IF_ENABLED
                LOAD_ZERO
                jsr Routine
            @loop:
                beq @loop
                lda #::Outer::VALUE
            END_BLOCK
            """;

        ReadOnlySpan<byte> expected =
        [
            0xA9, 0x00,             // LOAD_ZERO in Routine
            0xEA, 0xEA,             // NOP_PAIR (.paramcount = 0)
            0x69, 0x42,             // adc #VALUE
            0x69, 0x11,             // adc #ROOT_CONST (root scope inside nested scope with .using)
            0xD0, 0x02,             // bne skip
            0x85, 0x80,             // sta $80
            0x60,                   // rts
            0xA9, 0x00,             // EntryLabel: LOAD_ZERO
            0x20, 0x00, 0x10,       // jsr Routine ($1000)
            0xF0, 0xFE,             // @loop: beq @loop (root cheap-local scope)
            0xA9, 0x42              // lda #::Outer::VALUE
        ];

        NativeAssembler nativeAssembler = new();
        AssemblyResult nativeResult = nativeAssembler.Assemble(
            new AssemblySource(Source),
            new AssemblyOptions(ProcessorVariant.Mos6502, 0x1000, expected.Length));

        nativeResult.Diagnostics.Should().BeEmpty();
        nativeResult.Sections[0].Bytes.Span.ToArray().Should().Equal(expected.ToArray());

        AssemblyParseResult nativeParsed = NativeAssembler.Parse(new(Source, "parity.asm"));
        GeneratorAssembly.AssemblyParseResult generatorParsed = GeneratorAssembly.Assembler.Parse(new(Source, "parity.asm"));
        generatorParsed.Success.Should().BeTrue();
        generatorParsed.Diagnostics.Should().BeEmpty();
        generatorParsed.Project.Statements.Select(node => (node.Operation, node.Operand.Text, node.Label))
            .Should().Equal(nativeParsed.Project.Statements.Select(node => (node.Operation, node.Operand.Text, node.Label)));

        // Parameterless macro invoked with an unexpected argument still reports "Too many macro arguments."
        AssemblyResult tooManyArgs = nativeAssembler.Assemble(
            new AssemblySource(".cpu Mos6502\n.macro EMPTY\nnop\n.endmacro\nEMPTY 1"),
            new AssemblyOptions(ProcessorVariant.Mos6502, 0x1000, 4));

        tooManyArgs.Diagnostics.Should().ContainSingle(d => d.Message == "Too many macro arguments.");

        // Ambiguous .using symbol referenced twice on one statement reports exactly one diagnostic.
        const string AmbiguousUsing = """
            .cpu Mos6502
            .scope First
                DUP = 1
            .endscope
            .scope Second
                DUP = 2
            .endscope
            .using First, Second
            lda #DUP + DUP
            """;

        AssemblyResult ambiguous = nativeAssembler.Assemble(
            new AssemblySource(AmbiguousUsing),
            new AssemblyOptions(ProcessorVariant.Mos6502, 0x1000, 4));

        ambiguous.Diagnostics.Count(d => d.Message.Contains("both First and Second", StringComparison.Ordinal)).Should().Be(1);

        // Merlin macro without local labels expands cleanly with lazy MacroFrame.TryLocals.
        const string MerlinSource = """
                ORG $2000
            bump MAC
                INX
                INY
                <<<
            Start
                bump
                RTS
            """;

        AssemblyResult merlinResult = nativeAssembler.Assemble(
            new AssemblySource(MerlinSource),
            new AssemblyOptions(ProcessorVariant.Mos6502, 0x2000, 3) { Dialect = AssemblyDialect.Merlin });

        merlinResult.Diagnostics.Should().BeEmpty();
        merlinResult.Sections[0].Bytes.Span.ToArray().Should().Equal([0xE8, 0xC8, 0x60]);
    }

    private static byte[] RotateBitStream(ReadOnlySpan<byte> source, int bitCount, int offset)
    {
        byte[] rotated = new byte[(bitCount + 7) / 8];
        for (int bit = 0; bit < bitCount; bit++)
        {
            int from = (bit + offset) % bitCount;
            if (((source[from >> 3] >> (7 - (from & 7))) & 1) != 0)
            {
                rotated[bit >> 3] |= (byte)(0x80 >> (bit & 7));
            }
        }

        return rotated;
    }

    private static ushort BitwiseCrc16(ReadOnlySpan<byte> bytes, ushort polynomial, ushort initial)
    {
        ushort crc = initial;
        foreach (byte value in bytes)
        {
            crc ^= (ushort)(value << 8);
            for (int bit = 0; bit < 8; bit++)
            {
                crc = (crc & 0x8000) != 0 ? (ushort)((crc << 1) ^ polynomial) : (ushort)(crc << 1);
            }
        }

        return crc;
    }
}
