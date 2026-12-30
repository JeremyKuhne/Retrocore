// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Media.Floppy;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's sources of Microsoft's CP/M BIOS for the Z-80 SoftCard, versions 2.20 and 2.20B: against their
///  digests, against the disks when they are present, and booted, with a small program in the place of the CCP and BDOS.
/// </summary>
[TestClass]
public sealed class SoftCardSourceTests
{
    // The CCP and the BDOS, between the loader and the BIOS on the disk.
    private const int SystemOrigin = 0x9400;
    private const int SystemSize = 0x1600;

    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  Each build is pinned by digest, so no disk is needed.
    /// </summary>
    /// <param name="part">The part, a <see cref="SoftCardCpmPart"/>.</param>
    /// <param name="version220B">Whether to build version 2.20B.</param>
    /// <param name="expectedHash">The SHA-256 of the part's sectors on the disk.</param>
    [TestMethod]
    [DataRow(nameof(SoftCardCpmPart.BootSector), false, "EF5E7DB195D711AA72D9951341E9F0AEE6589E292BA0BFDFB16531E7C447ECD5")]
    [DataRow(nameof(SoftCardCpmPart.BootSector), true, "EF5E7DB195D711AA72D9951341E9F0AEE6589E292BA0BFDFB16531E7C447ECD5")]
    [DataRow(nameof(SoftCardCpmPart.Loader), false, "EF9A2C4846D57524F986701610C50F1E79D56B283F388830F237284FDDB9D680")]
    [DataRow(nameof(SoftCardCpmPart.Loader), true, "A0ED38655DACFEC5011EFBD72700B4B4FD1BCE254070D99C4BCA35AF94B2DC71")]
    [DataRow(nameof(SoftCardCpmPart.Bios), false, "B8124633D7B848EBCE8B7A8A141C2344DBC5B6BF164A9BCDD5D82C7D23D95A66")]
    [DataRow(nameof(SoftCardCpmPart.Bios), true, "5F1FAC6391C942A84BF18224F2886DB425F6691401079E831B792B627203B8BE")]
    public void BuildMatchesItsDigest(string part, bool version220B, string expectedHash)
    {
        AssemblyResult result = SdkModules.AssembleSoftCardCpm(Enum.Parse<SoftCardCpmPart>(part), version220B, s_inputs);

        result.Diagnostics.Should().BeEmpty();
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(expectedHash);
    }

    /// <summary>
    ///  The loader and the BIOS refuse a version the digests don't check, with a message of their own.
    /// </summary>
    /// <param name="file">The root, in the SoftCard folder.</param>
    [TestMethod]
    [DataRow("CpmLoader.asm")]
    [DataRow("CpmBios.asm")]
    public void UncheckedVersionIsRefused(string file)
    {
        string path = Path.GetFullPath(Path.Join(s_inputs, "Apple2", "SoftCard", file));
        AssemblyOptions options = new(ProcessorVariant.Mos6502, 0, 0x10000)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = new Dictionary<string, long> { ["VERSION_220B"] = 2 }
        };

        AssemblyResult result = new Assembler.Assembler().Assemble(new AssemblySource(File.ReadAllText(path), path), options);

        result.Success.Should().BeFalse();
        result.Diagnostics.Should().Contain(diagnostic => diagnostic.Message.Contains("VERSION_220B is 0", StringComparison.Ordinal));
    }

    /// <summary>
    ///  With the SoftCard's CP/M disks, each part is the disk's, which names the first difference.
    /// </summary>
    /// <param name="disk">The disk image's file name.</param>
    /// <param name="version220B">Whether the disk is version 2.20B.</param>
    [TestMethod]
    [DataRow("Softcard 16-sector disk (Microsoft 1980).dsk", false)]
    [DataRow("CPM_Z80SoftCard.dsk", false)]
    [DataRow("CPM2.2(56k).dsk", true)]
    public void BuildMatchesTheDisk(string disk, bool version220B)
    {
        byte[] image = Apple2CpmTests.Image(disk);
        byte[] built = [.. image];
        WriteSystem(built, version220B, system: null);

        for (int index = 0; index < 3 * 16; index++)
        {
            int offset = SystemOffset(index);
            int first = built.AsSpan(offset, 256).CommonPrefixLength(image.AsSpan(offset, 256));
            first.Should().Be(256, $"the first difference in track {index / 16} sector {index % 16} is at byte {first}");
        }
    }

    /// <summary>
    ///  A disk whose boot sector, loader and BIOS are the sources' boots on a II Plus, without Digital Research's CCP and
    ///  BDOS: a program in their place calls the BIOS's jump table. The BIOS signs on; reads a record where CP/M's
    ///  sector order puts it; writes one and reads it back from the disk; puts the cursor where a terminal's code says;
    ///  redefines a key; and reads the program again on a warm boot, over what it left in memory.
    /// </summary>
    /// <param name="version220B">Whether to build version 2.20B.</param>
    /// <param name="signOn">The version as the sign-on shows it, in capitals as the BIOS prints on a II Plus.</param>
    [TestMethod]
    [DataRow(false, "44K VER. 2.20 ")]
    [DataRow(true, "44K VER. 2.20B ")]
    public void SourceBuiltBiosBoots(bool version220B, string signOn)
    {
        byte[] records = new byte[35 * 4096];
        "RECORD FROM TRACK 5$"u8.CopyTo(records.AsSpan(((5 * 32) + 7) * 128));
        byte[] image = new byte[records.Length];
        CpmSectorOrder.SoftCard(image, records);
        WriteSystem(image, version220B, AssembleProgram());

        Apple2Machine machine = Apple2CpmTests.Boot(image, "SoftCard CP/M from its source", Apple2Model.IIPlus);
        Apple2CpmTests.RunUntil(machine, "FIRST START", seconds: 20);
        Apple2CpmTests.RunUntil(machine, "RECORD FROM TRACK 5", seconds: 5);
        Apple2CpmTests.RunUntil(machine, "WRITTEN AND READ BACK", seconds: 10);
        Apple2CpmTests.RunUntil(machine, "APPLE ][ CP/M", seconds: 1);
        Apple2CpmTests.RunUntil(machine, signOn, seconds: 1);

        // The program has addressed row 20, column 30, and printed an X there. Control-K becomes [.
        Apple2CpmTests.RunUntil(machine, "X", seconds: 1);
        Apple2CpmTests.Type(machine, "A\u000BB");
        Apple2CpmTests.RunUntil(machine, "XA[B", seconds: 5);
        (machine.Bus.TextByte(20, 30) & 0x7F).Should().Be('X');

        // W clears the screen, spoils the program in memory and warm boots.
        Apple2CpmTests.Type(machine, "W");
        Apple2CpmTests.RunUntil(machine, "WARM START", seconds: 10);
    }

    // The program that stands in for the CCP and BDOS, at the CCP's address. It leaves the CCP's command length, at
    // +7, alone, as the BIOS of 2.20B clears it.
    private static byte[] AssembleProgram()
    {
        const string Source = """
            .cpu Z80
            Bios = $AA00
            Buffer = $1000
            WarmMark = $2000                ; $A5 after the first start
                jp Start
                .res $9408 - *, 0

            Start:
                ld a,[WarmMark]
                cp $A5
                ld hl,WarmText
                jp z,Finish
                ld a,$A5
                ld [WarmMark],a
                ld hl,FirstText
                call Print

                ; Reads track 5's record 7.
                ld c,0
                call Bios + $1B             ; SELDSK
                ld a,h
                or l
                jp z,Failed
                ld bc,Buffer
                call Bios + $24             ; SETDMA
                call ReadTrack5
                ld hl,Buffer
                call Print

                ; Writes it with other text to track 6's record 3, at once, as for the directory.
                ld hl,WrittenText
                ld de,Buffer
                ld bc,WrittenEnd - WrittenText
                ldir
                ld bc,6
                call Bios + $1E             ; SETTRK
                ld bc,3
                call Bios + $21             ; SETSEC
                ld c,1
                call Bios + $2A             ; WRITE
                or a
                jp nz,Failed

                ; Reads track 5 again, for the BIOS to forget the sector, then what was written.
                call ReadTrack5
                ld bc,6
                call Bios + $1E
                ld bc,3
                call Bios + $21
                call Bios + $27             ; READ
                or a
                jp nz,Failed
                ld hl,Buffer
                call Print

                ; Row 20, column 30, in the software screen function table's codes: ESC, =, the row and the column.
                ld hl,CursorText
            Finish:
                call Print
            Echo:
                call Bios + $09             ; CONIN
                cp 'W'
                jr z,Warm
                ld c,a
                call Bios + $0C             ; CONOUT
                jr Echo
            Warm:
                ld hl,ClearText
                call Print
                xor a
                ld [Start],a                ; the warm boot must read the program again
                ld [WarmText],a
                jp $0000

            ReadTrack5:
                ld bc,5
                call Bios + $1E
                ld bc,7
                call Bios + $21
                call Bios + $27
                or a
                ret z
            Failed:
                ld hl,FailedText
                jr Finish

            Print:                          ; prints from HL up to a $
                ld a,[hl]
                cp '$'
                ret z
                push hl
                ld c,a
                call Bios + $0C
                pop hl
                inc hl
                jr Print

            FirstText: .byte "FIRST START", 13, 10, "$"
            WarmText: .byte "WARM START$"
            WrittenText: .byte 13, 10, "WRITTEN AND READ BACK$"
            WrittenEnd:
            FailedText: .byte "FAILED$"
            CursorText: .byte 27, "=", 32 + 20, 32 + 30, "X$"
            ClearText: .byte 27, "*$"
            """;

        AssemblyResult result = new Assembler.Assembler().Assemble(
            new AssemblySource(Source, "program.asm"),
            new AssemblyOptions(ProcessorVariant.Mos6502, SystemOrigin, SystemSize));

        result.Diagnostics.Should().BeEmpty();
        return result.Sections[0].Bytes.ToArray();
    }

    // Writes the parts built from the sources to a disk's system tracks, with what is between them if given.
    private static void WriteSystem(byte[] image, bool version220B, byte[]? system)
    {
        Write(0, Build(SoftCardCpmPart.BootSector));
        Write(1, Build(SoftCardCpmPart.Loader));
        if (system is not null) { Write(11, system); }
        Write(11 + (SystemSize / 256), Build(SoftCardCpmPart.Bios));

        byte[] Build(SoftCardCpmPart part) =>
            SdkModules.AssembleSoftCardCpm(part, version220B, s_inputs).Sections[0].Bytes.ToArray();

        void Write(int sector, byte[] bytes)
        {
            for (int start = 0; start < bytes.Length; start += 256)
            {
                int length = Math.Min(256, bytes.Length - start);
                bytes.AsSpan(start, length).CopyTo(image.AsSpan(SystemOffset(sector + (start / 256))));
            }
        }
    }

    // Where a DOS-order image keeps a sector of the system, counted from track 0's first in the order the loader reads
    // them: the even sectors on the disk, then the odd ones.
    private static int SystemOffset(int index)
    {
        ReadOnlySpan<int> dosPhysical = [0, 13, 11, 9, 7, 5, 3, 1, 14, 12, 10, 8, 6, 4, 2, 15];
        int sector = index % 16;
        int physical = sector < 8 ? sector * 2 : ((sector - 8) * 2) + 1;
        return ((index / 16) * 4096) + (dosPhysical.IndexOf(physical) * 256);
    }
}
