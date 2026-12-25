// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Altair;
using System.Globalization;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's sources of the Altair's Minidisk (MDBL), early disk (DBL 3.3) and hard disk (HDBL) boot PROMs, against the
///  PROMs' bytes and their disassemblies' names, and HDBL's monitor at work. <see cref="AltairDiskTests"/> has DBL's and
///  MBL's, and <see cref="AltairMinidiskTests"/> boots through MDBL.
/// </summary>
/// <remarks>
///  <para>
///   The dumps, <c>mdbl.bin</c>, <c>dbl33.bin</c> and <c>hdbl.bin</c>, are deramp.com's MDBL.HEX, DBL33.HEX and HDBL.HEX as
///   binary files, HDBL's with 0 for the 28 bytes the file lacks, beside DBL's. Tests that need them are inconclusive
///   without them.
///  </para>
/// </remarks>
[TestClass]
public sealed class AltairPromSourceTests
{
    // The names of each PROM's disassembly with their values, but for those that its source's comment says it leaves out.
    private const string MdblListing = """
        DMAADR=0000 RUNLOC=4C00 RETRYS=0010 SPT=0010 SWTCHS=00FF SIODAT=0001 PIODAT=0005 ACCTRL=0010 ACDATA=0011 ACINIT=0011 STACK=4D71
        P4CB0=0022 P4DB0=0023 ACRST=0003 MDSTAT=0008 MDENBL=0008 MDSECT=0009 MDCTRL=0009 MDDATA=000A MVHEAD=0002
        DRVRDY=0008 TRACK0=0040 DDISBL=0080 STEPIN=0001 STPOUT=0002 TMRSET=0004 MLOOP=FF08 RCODE=FF13 WAITEN=FF2F
        SEEK00=FF40 CHK00=FF4B NXTRAC=FF55 NXTSEC=FF57 RDSECT=FF59 FNDSEC=FF63 DWAIT=FF6F MOVLUP=FF84 RDDONE=FF9B
        WAITHD=FFB8 LDDONE=FFC6 BADSEC=FFCD MEMERR=FFD6 ERHANG=FFE5 CMP16=FFF0 SECBUF=FFF6 SSIZE=0008
        """;

    private const string Dbl33Listing = """
        LOADADR=0000 RAMLOC=4C00 ROMLOC=FF00 RETRIES=0010 SIODATA=0001 ACRCTL=0006 ACRDATA=0007 DSTATUS=0008
        DSELECT=0008 DSECTOR=0009 DCMD=0009 DDATA=000A sMOVEOK=0002 sHDSTAT=0004 sTRACK0=0040 cDSLCT=0080 cSTEPI=0001
        cSTEPO=0002 cHDLOAD=0004 moveLp=4BE1 casLoop=4BEF jmpStk=4BFE ramImg=4C00 home=4C0E chkTrk0=4C19 loadTrk=4C23
        waitHd=4C25 nextSec=4C2C readSec=4C2E waitSec=4C38 rdLoop=4C44 secDone=4C5A movLoop=4C61 movDone=4C78
        stepNxt=4CA0 done=4CAE readErr=4CB5 secErr=4CBB oWrtErr=4CBE memErr=4CC1 errHang=4CC9 cmpDEHL=4CCE dskBuf=4CD4
        STACK=4D62
        """;

    private const string HdblListing = """
        LDADDR=0000 STACK=C000 CTLRDY=00A0 ERRFLG=00A1 CTLACK=00A2 CMDHI=00A3 RESACK=00A3 CDSRDY=00A4 DDATA=00A5
        CMDLO=00A7 CSEEK=0000 CRDSEC=0030 CRDBUF=0050 ERMASK=007F HDSPT=0018 OSOFF=0028 CR=000D LF=000A HDTBL1=FC00
        DOLCMD=FC06 GPARMS=FC15 OFFLP=FC1D EATLP=FC32 PAGELP=FC41 BYTELP=FC46 XEQUTE=FC5A GTPAGE=FC5B DIV1=FC63
        DIV2=FC6C RDSECT=FC89 RDYWAT=FC9F WATRDY=FCA9 HDINIT=FCC3 HDTBL2=FD00 MAIN=FD06 DOMCMD=FD24 NXTADR=FD2B
        BADINP=FD4C GTADDR=FD54 GTBYTE=FD5D HX2BIN=FD74 H2BDON=FD8C PRBYTE=FD8F PRNIBL=FD98 NIBDON=FDA1 INIT=FDA6
        PRINTF=FDB1 PFLOOP=FDB2 PCRLF=FDBE GETCHR=FDC8 PSPACE=FDD3 PRINTA=FDD5 PAWAIT=FDD6 RSTSTR=FDE1 LODSTR=FDEC
        LERSTR=FDF5
        """;

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Altair");

    /// <summary>
    ///  Each source assembles to its PROM's bytes.
    /// </summary>
    /// <param name="id">The PROM.</param>
    /// <param name="digest">The PROM's SHA-256.</param>
    [TestMethod]
    [DataRow("mdbl", "544CB8F35CE94B31FBFA114DEDB7095710B8F81B2EB97BA7DC88E3D2DF5A1C21")]
    [DataRow("dbl33", "A0A125996F1B00D3D8D88134C103F3848ED1E41D6919B4F77B50E24643632717")]
    [DataRow("hdbl", "98D92233B8DA26670CA5A8BC51D5F88C4BA564EB3A6312F024EFFBE8AA95672C")]
    public void SourcesMatchThePromDigests(string id, string digest) =>
        Convert.ToHexString(SHA256.HashData(Built(id))).Should().Be(digest);

    /// <summary>
    ///  With the dumps present, each source is byte for byte its PROM.
    /// </summary>
    /// <param name="id">The PROM.</param>
    [TestMethod]
    [DataRow("mdbl")]
    [DataRow("dbl33")]
    [DataRow("hdbl")]
    public void SourcesMatchTheDumps(string id)
    {
        byte[] dump = AltairDiskTests.Fixture(Prom(id).Dump, Environment.GetEnvironmentVariable(AltairDebugTarget.RomVariable));
        byte[] built = Built(id);
        built.AsSpan().CommonPrefixLength(dump).Should().Be(dump.Length, "the source should assemble to the PROM");
        built.Length.Should().Be(dump.Length);
    }

    /// <summary>
    ///  Each name in the PROMs' disassemblies reaches its value in the sources. MDBL's gives its loader's labels where the
    ///  PROM holds them, $B313 above where they run, which is what the source gives, and DBL 3.3's gives those of the code
    ///  that stays in the PROM as if it moved too, $B327 below it.
    /// </summary>
    /// <param name="id">The PROM.</param>
    /// <param name="listing">Its disassembly's names and values.</param>
    [TestMethod]
    [DataRow("mdbl", MdblListing)]
    [DataRow("dbl33", Dbl33Listing)]
    [DataRow("hdbl", HdblListing)]
    public void ListingNamesKeepTheirValues(string id, string listing)
    {
        IReadOnlyDictionary<string, long> names = Prom(id).Assemble(Path.Join(Inputs, Prom(id).Source)).SymbolsWithHistoricalNames;
        foreach (string entry in listing.Split((char[])[' ', '\r', '\n'], StringSplitOptions.RemoveEmptyEntries))
        {
            string[] parts = entry.Split('=');
            long value = long.Parse(parts[1], NumberStyles.HexNumber, CultureInfo.InvariantCulture);
            long expected = id switch
            {
                "mdbl" when value > 0xFF13 => value - 0xB313,
                "dbl33" when value is >= 0x4B00 and < 0x4C00 => value + 0xB327,
                _ => value
            };

            names.Should().ContainKey(parts[0]);
            names[parts[0]].Should().Be(expected, parts[0]);
        }
    }

    /// <summary>
    ///  HDBL starts at its monitor, which changes memory (M), shows it, and runs a program (J).
    /// </summary>
    [TestMethod]
    public void HdblsMonitorChangesMemoryAndRunsIt()
    {
        using AltairDebugTarget target = AltairDebugTarget.Launch(new()
        {
            ["startProm"] = "hdbl",
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs
        });

        target.ProgramCounter.Should().Be(0xFD00);
        target.Machine.Bus.Area(0xFC00).Should().Be(AltairMemoryArea.Hdbl);
        target.Machine.Bus.Area(0xFDFF).Should().Be(AltairMemoryArea.Hdbl);
        Type("M01003E5A");
        Screen().Should().EndWith(".M 0100\n0100 00 3E\n0101 00 5A\n0102 00");

        // The Q is no digit, which ends it.
        Type("Q");
        Screen().Should().EndWith("?\n.");
        Type("M0100 ");
        Screen().Should().EndWith("0100 3E\n0101 5A");
        Type("Q");

        // There is no hard disk to boot, and its absent ports read as errors.
        Type("L");
        target.Machine.Run(AltairTiming.ClockHertz);
        Screen().Should().EndWith("LOAD ERROR:7F\n\n.");
        Type("J0100");
        target.Machine.Processor.Registers.A.Should().Be(0x5A, "the program loads A");

        void Type(string keys)
        {
            foreach (char key in keys)
            {
                target.Machine.Terminal.Type((byte)key);
                target.Machine.Run(AltairTiming.ClockHertz / 20);
            }
        }

        string Screen() => AltairDiskTests.Screen(target.Machine).TrimEnd();
    }

    private static AltairProm Prom(string id) => AltairProm.ById(id) ?? throw new InvalidOperationException($"There is no {id}.");

    private static byte[] Built(string id) => [.. Prom(id).Assemble(Path.Join(Inputs, Prom(id).Source)).Sections[0].Bytes.Span];
}
