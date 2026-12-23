// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Security.Cryptography;
using Retrocore.Assembler;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's sources of BOOT and the BIOS of IMSAI's CP/M 1.31 build what is on the system tracks of its disks.
/// </summary>
/// <remarks>
///  <para>
///   Digests pin the builds. They are compared with IMSAI's own disk when <c>RETROCORE_IMSAI_DISKS</c>'s folder has it.
///  </para>
/// </remarks>
[TestClass]
public sealed class ImsaiCpmSourceTests
{
    // The names that IMSAI's listing of BOOT defines, with their values. The parts of the disk command, which it has from
    // $40 on, are offsets in DiskCommand.
    private const string BootSymbols = """
        BBASE=0 BBASE2=80 BBUFAD=5 BCMD=0 BIOS=3D00 BOOT1=47 BOOTR=3D00 BSECT=4 BSTAT=1 BTRK=2 CONOUT=3D0C
        DADSP=7B DISK=FD ENTRYJMP=5 ENTRYPOINT=3106 ETSCT=1B FF=C FIFSTRING=40 FSCT=1 FSTDMA=2700 FSTRDMA=2780 FTRK=0
        IOBYTE=3 LSTDMA=4000 LTRK=1 MEMT=4000 MESSAGE=3D33 MSLOOP=CE NSCTPT=1A NSECTB4SYSTEM=1 NXM=3D2D NXTTRK=7F
        OK=6A PIC8=F7 PINIT=80 POFF=82 PRINTER=F6 R0=13 R1=15 R1A=38 R2=50 SCTSIZ=80 SIOBD=0 SIOC=8 SIOLUP=93 SIOS1=3
        SIOS2=5 SIOSTRING=E8 SKEW=5 SPTR=0 STACK=100 SYSBOTTOM=2800 WAIT=57 WBOOT=3D03 WBOOT9=E1 WBOOTE=3 WBOOTJMP=0
        WBOOTR=3D30
        """;

    // The same for the BIOS.
    private const string BiosSymbols = """
        BIOS=3D00 BIOSTOR=40 BUFADR=5 CMD=0 CONIN=3DD5 CONOMSG=3EC8 CONOUT=3DE3 CONS=3DC5 CONSTAT=3DBD CPMB=2800
        CR=D CRT=4 CRTIN=3E56 CRTOUT=3E72 CRTS=5 CRTSTAT=3E61 CTRLC=3 CTRLZ=1A DISK=FD DISPATCH=3E22 ENDBIOS=3EF2
        ENTAB=3D00 EX0=3D6E EX1=3D75 EX2=3D8E FF=C FIFSTRING=40 HNBL1=3EEC HOME=3D96 HOUT=3EDA HOUTNIBL=3EE3 IOBYTE=3
        LF=A LIST=3DF1 LOGDISK=4 LPTOUT=3E84 LSCRTIN=3E66 MEMT=4000 MESSAGE=3D33 NDISKS=2 NULLI=3E88 NULLO=3E72
        NULLSTAT=3E88 NXM=3E8B NXMMSG=3ED3 PINIT=80 POFF=82 PRINTER=F6 PRINTERS=F6 PUNCH=3E01 PUNO=3E72 RDRIN=3E88
        RDRSTAT=3E88 READ=3D57 READER=3E12 READERSTAT=3DD3 RLCDISPATCH=3E21 RUBOUT=7F SD1=3DB4 SECT=4 SELDSK=3DAF
        SETDMA=3DA6 SETSEC=3DA1 SETTRK=3D9C SPTR=0 STAT=1 TAB=9 TRK=2 TTY=2 TTYIN=3E31 TTYOUT=3E41 TTYS=3
        TTYSTAT=3E3C TTYWT1=3E50 UNDERLINE=5F W1=3D68 WBOOT=3EA9 WBOOTE=3 WRITE=3D61
        """;

    /// <summary>
    ///  Each source builds its program byte for byte.
    /// </summary>
    [TestMethod]
    public void SourcesMatchThePrograms()
    {
        Digest(ImsaiSdkModules.AssembleCpmBoot()).Should().Be("B9D3BBC23B779F429F2EA247949DCE98DCF10CAA2C59546A959778317BD93C51");
        Digest(ImsaiSdkModules.AssembleCpmBios()).Should().Be("8753B27EF5B8D8C8A05E5A10D774EB6EE164F133A97C3949F0CB7B49FCE62ADF");
    }

    /// <summary>
    ///  With IMSAI's disk, its first two sectors are BOOT, and its second track has the BIOS; inconclusive without it.
    /// </summary>
    [TestMethod]
    public void SourcesCompareWithTheDisk()
    {
        // The system is two tracks of 26 sectors of 128 bytes, in order: BOOT's two sectors, and then $2800 and up.
        byte[] disk = ImsaiTestFiles.DiskOrSkip("imsai-cpm13.dsk");
        Span<byte> boot = stackalloc byte[256];
        ImsaiSdkModules.AssembleCpmBoot().Sections[0].Bytes.Span.CopyTo(boot);
        disk.AsSpan(0, boot.Length).SequenceEqual(boot).Should().BeTrue();

        ReadOnlySpan<byte> bios = ImsaiSdkModules.AssembleCpmBios().Sections[0].Bytes.Span;
        disk.AsSpan(boot.Length + 0x3D00 - 0x2800, bios.Length).SequenceEqual(bios).Should().BeTrue();
    }

    /// <summary>
    ///  Each name in IMSAI's listings still reaches its value.
    /// </summary>
    [TestMethod]
    public void NamesKeepTheirValues()
    {
        NamesKeepTheirValues(ImsaiSdkModules.AssembleCpmBoot(), BootSymbols, 58);
        NamesKeepTheirValues(ImsaiSdkModules.AssembleCpmBios(), BiosSymbols, 79);
    }

    private static void NamesKeepTheirValues(AssemblyResult program, string symbols, int count)
    {
        string[] all = symbols.Split((char[])[' ', '\r', '\n'], StringSplitOptions.RemoveEmptyEntries);
        all.Should().HaveCount(count);
        foreach (string symbol in all)
        {
            string[] parts = symbol.Split('=');
            program.SymbolsWithHistoricalNames.Should().ContainKey(parts[0]);
            program.SymbolsWithHistoricalNames[parts[0]].Should()
                .Be(long.Parse(parts[1], NumberStyles.HexNumber, CultureInfo.InvariantCulture), parts[0]);
        }
    }

    private static string Digest(AssemblyResult program) =>
        Convert.ToHexString(SHA256.HashData(program.Sections[0].Bytes.Span));
}
