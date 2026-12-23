// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using System.Globalization;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native sources for the VIO-C's ROMs: its firmware, <c>Viorom.asm</c>, and its character
///  generator, <c>VioCharacters.asm</c>.
/// </summary>
/// <remarks>
///  <para>
///   Digests pin the builds. The firmware is compared with IMSAI's program when <c>RETROCORE_IMSAI_ROMS</c>'s folder has
///   it. The character generator has no dump: its source transcribes the manual's pictures of the characters.
///  </para>
/// </remarks>
[TestClass]
public sealed class ImsaiVioSourceTests
{
    private const string FirmwareDigest = "FEF11F30FB1851CB15BBF2FF5B69BC0FDA41F7939524829FB7EE59971D5F805B";
    private const string CharactersDigest = "F97BBAC0070111917AE3E5DC6356357983E74EAD2BA5EB09D67FAB8271303022";
    private const int FirmwareStart = 0xF800;

    private static readonly Lazy<AssemblyResult> s_firmware = new(() => ImsaiSdkModules.AssembleVioFirmware());
    private static readonly Lazy<byte[]> s_characters =
        new(() => ImsaiSdkModules.AssembleVioCharacters().Sections[0].Bytes.ToArray());

    // The symbol table that comes with IMSAI's source, VIOFM1.SYM.
    private const string ListingSymbols = """
        ADDCURS=FB3D ADDRS=FE80 ALIGN=FEDA ALL3=FEE6 ALL4=FEE0 ASBI=FF74 ASBI1=FF83 BCKL1=F989 BCKLNE=F985 BIAS=FFA7
        BLANKL=F9BF BLANKL1=F9CE BLANKL3=F9C2 BLNKS=F99F BLNKS1=F9A6 BLNKS2=F9B1 BMP1=F8DF BMP10=F8DC BMPC=FB26
        BMPCUR=F8E7 BMPCUR1=F8F9 BYTE1=FEFA BYTESET=FEF6 CALL1=FC47 CALPOS=FB0C CALPOS1=FB19 CALPOS2=FB21 CASIN=FEC2
        CASIN2=FE93 CASINCK=FED0 CASINIT=FE8E CASOUT=FEA2 CASWD=FF07 CCHAR=F793 CCUR=F792 CHAR1=F8D6 CHARLN=F9EE
        CHARLN1=F9FF CHARLN2=FA0F CHAROUT=F87E CHARSN=FA5D CHIN=FF10 CHIN1=FF21 CHKSUM=FED3 CLINE=F79F CLRT1=FAAD
        CLRTBS=FAA7 CMDTBL=FFC0 CMP16=FDCF CMPB1=FDA5 CMPBLK=FD93 CMPBLK1=FD96 COLS=FA91 CONTROL=F929 CRET=F98B
        CRLF=FF50 CTRLC=F794 CTRPORT=F7FF CTRTBL=FB92 CURCOL=F781 CURLIN=F780 CURPTR=F78F DATA=FCEF DELETE=F9DD
        DISP=FC6D DISP1=FC92 DISP2=FC7C DLINE=FA29 DLINE1=FA31 EN1=FA45 ENLINE=FA36 ENTR=FC4B ERR1=FE0C ERR2=FE07
        ESCAP=FCA9 ESCAP1=F960 ESCAPE=F94D ESCCDE=F786 ESCCNT=F785 ESCRET=F879 ESCTBL=FBC0 EXEC=FDE8 FILL=FD34
        FNDCMD=FC28 FNDCTRL=F945 FNDESC=F97D FNDTB=FAC4 FNDTB1=FACC FNDTB2=FADC FNDTDN=FADA GEN=FEAE GEN1=FEB5
        GRAPHIC=FA77 HEADER=FE04 HIGH128=FA71 HOME=F9B8 IBYTE=FD04 IHEX=FF5B IHEX1=FF6A INIT=F815 INIT1=F81F
        INPORT=FD66 INSC3=FB7A INSC4=FB85 INSCHR=FB63 INSCURS=FA95 INSMDE=F998 INSRT=F784 INTEL=FCD5 INVIDIO=F782
        IORET=FD87 JUMP=FC46 LASTC=F7A6 LFEED=F8F6 LINES=FA8D LOAD=FDE9 LOOKUP=FA11 LOW128=FA7B LP2=FE5A LPAGE=F7A1
        MEM1=FD46 MEM2=FD44 MEMERR=FD5D MEMP=FCC3 MEMTEST=FD40 MONT=FBE2 MOVE=FD2D MOVE1=FD30 MSG=FFB3 MSGNC=FFB6
        MVCDN=FB87 MVCUP=FDDD NCHARS=F7A2 NM1=FE74 NMCHM=FA4D NOUSER=F939 NUCMD=FC1E NUESC=F96F OHEX=FF9A OHEXB=FCAD
        OHEXHL=FCB6 OUTPORT=FD67 PARM2=FF3A PARM3=FF4A PARM4=FDD7 PNTMEM=FF8D PRMPT=FBFC PROT=FCBF PROT1=FCCC
        PROTC=F9D7 PRTECT=F992 PRTMD=F791 PRUPRF=F7A4 RAMFND=FD8C RAMPTR=F78D RDATA=FE30 RDHEAD=FE66 RDRCRD=FE21
        RDRCRD1=FE24 RDRCRDS=FE12 REFRESH=F000 SCRL=FA81 SCROLL=F900 SCROLL1=F912 SCROLL2=F926 SCROLL3=F90D
        SEARCH=FDB1 SEARCH1=FDBE SETCMD=F83A SETD2=FABB SETTAB=FAB6 SIGNON=FC29 SIZE=FD20 SRCPNT=FF85 SRCPNT1=FF89
        SYSRAM=F780 TAB=F795 TAB1=FAF1 TAB2=FB01 TAB3=FAE6 TABB=FAE2 TBLUP1=FA23 UNPRT=FCC0 UPLINE=F984 UPLOW=FA85
        USERCMD=F78B USERCTR=F787 USERESC=F789 USERF=F7A5 VDIMDE=F783 VIDIO=FA89 VIOFM=F800 VIOTEST=F809 XADD=FB59
        XADD3=FB53
        """;

    /// <summary>
    ///  The source builds IMSAI's firmware byte for byte.
    /// </summary>
    [TestMethod]
    public void FirmwareMatchesImsais()
    {
        ReadOnlySpan<byte> bytes = s_firmware.Value.Sections[0].Bytes.Span;
        bytes.Length.Should().Be(0x800);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be(FirmwareDigest);
    }

    /// <summary>
    ///  With IMSAI's program, the build compares byte for byte, naming the first byte that differs; inconclusive without
    ///  it.
    /// </summary>
    [TestMethod]
    public void FirmwareComparesWithTheProgram()
    {
        string? path = ImsaiTestFiles.Rom("viofm1.hex");
        if (path is null) { Assert.Inconclusive("Set RETROCORE_IMSAI_ROMS to the folder with viofm1.hex."); }
        ReadOnlyMemory<byte> built = s_firmware.Value.Sections[0].Bytes;
        int compared = 0;
        foreach (string line in File.ReadLines(path).Where(line => line.StartsWith(':')))
        {
            // The length, the address, the type and the data, with a checksum after them.
            byte[] record = Convert.FromHexString(line.Trim()[1..]);
            if (record[3] != 0) { continue; }
            int address = (record[1] << 8) | record[2];
            byte[] data = record[4..^1];
            built.Slice(address - FirmwareStart, data.Length).ToArray().Should().Equal(data, $"the record at ${address:X4}");
            compared += data.Length;
        }

        compared.Should().Be(0x800);
    }

    /// <summary>
    ///  Each name in IMSAI's symbol table still reaches its value.
    /// </summary>
    [TestMethod]
    public void SymbolNamesKeepTheirValues()
    {
        IReadOnlyDictionary<string, long> names = s_firmware.Value.SymbolsWithHistoricalNames;
        string[] entries = ListingSymbols.Split((char[])[' ', '\r', '\n'], StringSplitOptions.RemoveEmptyEntries);
        entries.Length.Should().Be(195);
        foreach (string entry in entries)
        {
            string[] parts = entry.Split('=');
            names.Should().ContainKey(parts[0]);
            names[parts[0]].Should().Be(long.Parse(parts[1], NumberStyles.HexNumber, CultureInfo.InvariantCulture), parts[0]);
        }
    }

    /// <summary>
    ///  The character generator's three chips keep their bytes, and the rows of the 7 are at the addresses that the
    ///  manual's figure III-22 gives.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The figure, an example of how to program a character, draws the 7 a little differently from the picture in the
    ///   character set, which CHARGEN printed from the chips' contents.
    ///  </para>
    /// </remarks>
    [TestMethod]
    public void CharactersMatchTheManual()
    {
        byte[] chips = s_characters.Value;
        chips.Length.Should().Be(0xC00);
        Convert.ToHexString(SHA256.HashData(chips)).Should().Be(CharactersDigest);

        byte[] seven = [.. Enumerable.Range(0, 8).Select(row => chips[(row * 0x80) + 0x37]), chips[0x837], chips[0x8B7]];
        seven.Should().Equal(0x7F, 0x41, 0x5F, 0x5F, 0x6F, 0x77, 0x7B, 0x7D, 0x7F, 0x7F);
    }

    /// <summary>
    ///  The two graphic sets are what the manual says their codes' bits make: six cells for $80-$BF (its figure III-18),
    ///  and six segments for $C1-$FF (figure III-19). So each character is its bits' characters together. $C0,
    ///  whose bits would leave it blank, is left out, as it is a pair of lines.
    /// </summary>
    /// <param name="first">The set's first code.</param>
    [TestMethod]
    [DataRow(0x80)]
    [DataRow(0xC0)]
    public void GraphicsAreMadeOfTheirBits(int first)
    {
        for (int bits = 1; bits < 64; bits++)
        {
            int[] expected = new int[10];
            for (int bit = 0; bit < 6; bit++)
            {
                if ((bits & (1 << bit)) == 0) { continue; }
                int[] part = Rows(first + (1 << bit));
                for (int row = 0; row < 10; row++) { expected[row] |= part[row]; }
            }

            Rows(first + bits).Should().Equal(expected, $"character ${first + bits:X2}");
        }
    }

    // A character's rows, with a set bit for a lit dot.
    private static int[] Rows(int code) =>
    [
        .. Enumerable.Range(0, 10).Select(row =>
        {
            int half = code >> 7;
            int chip = row < 8 ? half * 0x400 : 0x800 + (half * 0x200);
            return ~s_characters.Value[chip + ((row & 7) * 0x80) + (code & 0x7F)] & 0x7F;
        })
    ];
}
