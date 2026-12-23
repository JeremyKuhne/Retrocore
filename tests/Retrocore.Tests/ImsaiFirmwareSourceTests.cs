// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using System.Globalization;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native source for the firmware of the IMSAI's floppy system, <c>Fifware.asm</c>.
/// </summary>
/// <remarks>
///  <para>
///   A digest pins the build, so no EPROM is needed. The second EPROM has a dump, which the build is compared with when
///   <c>RETROCORE_IMSAI_ROMS</c>'s folder has it. None of the first is known: its bytes were compared with the listing in
///   IMSAI's manual. <see cref="ImsaiFloppyTests"/> runs the firmware.
///  </para>
/// </remarks>
[TestClass]
public sealed class ImsaiFirmwareSourceTests
{
    private const string Digest = "33A41B07046405E4B50CC0CD43B296424854B5BE387F2058679AE81329FC82F5";
    private const int EpromSize = 0x400;

    private static readonly Lazy<AssemblyResult> s_firmware = new(() => ImsaiSdkModules.AssembleFirmware());

    // The names the listing defines, but for RAM, which it doesn't use.
    private const string ListingSymbols = """
        ACT1=0154 ACT2=010F ACT3=0134 ACT4=0142 ACT5=0147 ACT6=01CA ACT7=01C0 ACT8=01F9 ACT9=0227 ACTA=025F
        ACTB=0252 ACTD=0200 ACTN=00E8 ACTP=023B ACTQ=01DF AERX=0283 BUFA=0823 CRC1=03B4 CRCC=03A7 CRCL=0029
        CRCU=0048 DATB=08B6 DEFP=0061 DMOV=0391 DRAD=02BD DRA1=02DB DRD1=0340 DRD2=033E DRD3=0329 DRD4=033A
        DRD5=0304 DRD6=02FA DRDY=02E3 DRV0=082C DRV1=082D DRV2=082E DRV3=082F FADD=039A FRM1=05F7 FRM2=0630
        FRM3=067D FRM4=0670 FRMT=05EF FUNC=0825 HDFL=082B HDRC=054E INTE=0826 INTF=0827 INTR=0038 JMPT=026A
        LDHD=036A LTRK=0821 MLDL=038A PADD=0128 PBAS=0800 PTRK=0820 RAL1=03E2 RAL2=03FA RAL4=0407 RAL5=041A
        RAL6=0422 RAL7=040F RALL=03D7 RBYT=011C RDAL=02A0 READ=056B RED1=05D9 RED2=059A RED3=05B4 RED4=05CF
        RTRC=0828 RTRY=05E2 SCL1=00D3 SCL2=00A9 SCLP=00A2 SCLPH=0081 SDRV=0831 SECT=0822 STAK=0900 STAR0=004F
        START=0049 STATS=0043 STIN=034B STO1=0362 STOU=034F STPT=0829 SYN1=046F SYN2=043C SYN3=04B4 SYN4=0469
        SYNC=0438 SYSCM=0042 SYSLN=001F SYST0=008D SYSTA=0081 SYSTR=0087 TDRV=0830 TMLD=0383 TSTH=02AB
        WDSC=0529 WRIT=04D9 WRT2=051A
        """;

    /// <summary>
    ///  The source builds the two EPROMs byte for byte.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheEproms()
    {
        ReadOnlySpan<byte> bytes = s_firmware.Value.Sections[0].Bytes.Span;
        bytes.Length.Should().Be(2 * EpromSize);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be(Digest);
    }

    /// <summary>
    ///  With the second EPROM's dump, the build compares byte for byte, naming the first byte that differs; inconclusive
    ///  without it.
    /// </summary>
    [TestMethod]
    public void SourceComparesWithTheDump()
    {
        string? path = ImsaiTestFiles.Rom("fif-rev3-0400.bin");
        if (path is null)
        {
            Assert.Inconclusive("Set RETROCORE_IMSAI_ROMS to the folder with fif-rev3-0400.bin.");
        }

        byte[] eprom = File.ReadAllBytes(path);
        int first = s_firmware.Value.Sections[0].Bytes.Span[EpromSize..].CommonPrefixLength(eprom);
        first.Should().Be(eprom.Length, $"the first difference is at ${EpromSize + first:X4}");
    }

    /// <summary>
    ///  Each name in the listing still reaches the listing's value.
    /// </summary>
    [TestMethod]
    public void ListingNamesKeepTheirValues()
    {
        IReadOnlyDictionary<string, long> names = s_firmware.Value.SymbolsWithHistoricalNames;
        string[] entries = ListingSymbols.Split((char[])[' ', '\r', '\n'], StringSplitOptions.RemoveEmptyEntries);
        entries.Length.Should().Be(102);
        foreach (string entry in entries)
        {
            string[] parts = entry.Split('=');
            names.Should().ContainKey(parts[0]);
            names[parts[0]].Should().Be(long.Parse(parts[1], NumberStyles.HexNumber, CultureInfo.InvariantCulture), parts[0]);
        }
    }
}
