// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Machines.Altair;
using Retrocore.Media.Altair;

namespace Retrocore.Tests;

/// <summary>
///  The Altair's disk systems from the boot on, compared with SIMH: each of MITS's Disk BASICs saves a program and
///  loads it back, Altair DOS edits a file, CP/M copies a file and erases another, and BASIC works two drives.
/// </summary>
/// <remarks>
///  <para>
///   The expected text and the digests of the disks afterwards are from the same sessions on SIMH's <c>altairz80</c>
///   (open-simh <c>87eb7d5</c>) as an 8080 with 64 KB, so the disks must end up byte for byte as SIMH leaves them. The
///   images are from deramp.com, in the folder <see cref="AltairDiskTests"/> reads; a session without its image is
///   inconclusive.
///  </para>
/// </remarks>
[TestClass]
public sealed class AltairDiskSessionTests
{
    /// <summary>
    ///  Each Disk BASIC answers its start-up questions, lists the disk's files, saves a program, loads it back and runs
    ///  it, as on SIMH.
    /// </summary>
    /// <param name="image">The disk image's file name.</param>
    /// <param name="version">The version BASIC shows.</param>
    /// <param name="free">The bytes free it shows.</param>
    /// <param name="files">The last line of its files, with the one saved.</param>
    /// <param name="digest">The SHA-256 of the disk afterwards on SIMH.</param>
    [TestMethod]
    [DataRow(
        "disk-basic-4.0.dsk",
        "ALTAIR BASIC REV. 4.0",
        "45316 BYTES FREE",
        "PIP       SQUARES",
        "3790D4AE58495E5BF29AFC76057DF46E5EEF29B0885C0DA41FDB992E2C04D739")]
    [DataRow(
        "disk-basic-4.1.dsk",
        "ALTAIR BASIC REV. 4.1",
        "44969 BYTES FREE",
        "UTILITY   LUNAR     CHEKFILE  OTHELLO   $$CHEX$$  SQUARES",
        "C3079D54933A4E4D6E62447C99889ED2EF1E12E02584EA728858381294107D3D")]
    [DataRow(
        "disk-basic-5.0.dsk",
        "ALTAIR BASIC 5.0 [14JUL78]",
        "42880 BYTES FREE",
        "PIP       BOMBER    3DTTT     SQUARES",
        "2856B82B3432076416932E3705D56C5E342155148866C6C841D5FFEABA9933FF")]
    [DataRow(
        "disk-basic-300-5-c.dsk",
        "VERSION 300-5-C [01NOV78]",
        "43267 BYTES FREE",
        "PIP       STARTREK  *INSTR*   ISAM-TWO  SORT      ISAM-T16  SQUARES",
        "E96A1DCEB41EC27072E1F857B3A8561CFB79F0F3D4AB1A754ACDB1ABC0C59A12")]
    [DataRow(
        "disk-basic-300-5-f.dsk",
        "VERSION 300-5-F [18MAY79]",
        "42489 BYTES FREE",
        "PIP       STARTREK  *INSTR*   ISAM-TWO  ISAM-T16  SQUARES",
        "5379D0B311545C1B2435DE6DEB6A1C1BDFB2085A63EB64E18C9E68D6CD1BE6D4")]
    public void DiskBasicSavesAndLoadsAsOnSimh(string image, string version, string free, string files, string digest)
    {
        AltairMachine machine = Booted(image);
        Enter(machine, "");

        // Every version but 4.0 asks which line printer there is, and takes O.
        if (image != "disk-basic-4.0.dsk") { Enter(machine, "O"); }
        Enter(machine, "", "", "");
        Screen(machine).Should().Contain(version).And.Contain(free);

        Enter(machine, "MOUNT 0", "FILES", "10 FOR I=1 TO 5", "20 PRINT I;I*I", "30 NEXT", "SAVE \"SQUARES\"", "NEW");
        Enter(machine, "LOAD \"SQUARES\"", "RUN");
        Screen(machine).Should().EndWith("LOAD \"SQUARES\"\nOK\nRUN\n 1  1\n 2  4\n 3  9\n 4  16\n 5  25\nOK");
        Enter(machine, "FILES", "UNLOAD 0");
        Screen(machine).Should().EndWith($"{files}\nOK\nUNLOAD 0\nOK");
        Digest(machine, 0).Should().Be(digest);
    }

    /// <summary>
    ///  Disk BASIC 5.0 saves a program on drive 1 and, once loaded back, on drive 0, so the controller goes from one drive
    ///  to the other, as on SIMH.
    /// </summary>
    [TestMethod]
    public void DiskBasicWorksTwoDrivesAsOnSimh()
    {
        byte[] second = AltairDiskTests.Fixture("disk-basic-4.1.dsk");
        AltairMachine machine = Booted("disk-basic-5.0.dsk");
        AltairDiskDrive drive = Drives(machine)[1];
        drive.Insert(AltairDisk.Load(second), "disk-basic-4.1.dsk", AltairDiskCodec.Name);
        Enter(machine, "", "O", "1", "2", "");
        Enter(machine, "MOUNT 0,1", "FILES 1", "10 PRINT \"HELLO\"", "SAVE \"GREET\",1", "NEW");
        Enter(machine, "LOAD \"GREET\",1", "RUN");
        Screen(machine).Should().EndWith("RUN\nHELLO\nOK");
        Enter(machine, "SAVE \"GREET\",0", "FILES", "FILES 1", "UNLOAD 0,1");
        EndsWith(
            machine,
            "FILES",
            "PIP       BOMBER    3DTTT     GREET",
            "OK",
            "FILES 1",
            "PIP       STARTREK  ANIMAL    INSTR     NUMBER 0  LOANS 0   BIRTH 0",
            "UTILITY   LUNAR     CHEKFILE  OTHELLO   $$CHEX$$  GREET",
            "OK",
            "UNLOAD 0,1",
            "OK");

        Digest(machine, 0).Should().Be("B56C46CD94321BB3BBE719E195B0BE537750E2A352B0CB85105ED523E0D32251");
        Digest(machine, 1).Should().Be("65DB8E83EEBCDDC73CEB7449855A5B1063562A8BAB7D3F4F9F95BA282130384A");
    }

    /// <summary>
    ///  Altair DOS answers its start-up questions, mounts its disk, runs its editor from it, writes a file and lists it,
    ///  as on SIMH. With its input interrupts on, which SIMH did not run, it leaves the same disk.
    /// </summary>
    /// <param name="image">The disk image's file name.</param>
    /// <param name="interrupts">The answer to its INTERRUPTS? question.</param>
    /// <param name="files">The line of its files with the one written.</param>
    /// <param name="digest">The SHA-256 of the disk afterwards on SIMH.</param>
    [TestMethod]
    [DataRow(
        "altair-dos.dsk",
        "N",
        "#LINK           #ASM            #PRIME          #LIBMRG         &TEST",
        "2F25A6B58B762A67F115F07D12E267D3E68562689F404D6DF4A73DFFDAE65CCB")]
    [DataRow(
        "altair-dos.dsk",
        "Y",
        "#LINK           #ASM            #PRIME          #LIBMRG         &TEST",
        "2F25A6B58B762A67F115F07D12E267D3E68562689F404D6DF4A73DFFDAE65CCB")]
    [DataRow(
        "altair-dos-1.0-fortran.dsk",
        "N",
        "+FORLIB         #RELCNV         #OLDLINK        #ASM            &TEST",
        "2B23893EAD986572985B459CE8B78124EF9787870501BE0C7292B8B58FD80003")]
    public void AltairDosEditsAFileAsOnSimh(string image, string interrupts, string files, string digest)
    {
        AltairMachine machine = Booted(image);
        Enter(machine, "", interrupts, "0", "2", "0");
        EndsWith(
            machine,
            "057101 BYTES AVAILABLE",
            "DOS MONITOR VER 1.0",
            "COPYRIGHT 1977 BY MITS INC",
            ".");

        Enter(machine, "MNT 0", "EDIT TEST 0", "THIS IS A TEST", "LINE TWO", "", "P");
        Screen(machine).Should().EndWith("*P\n\n000100  THIS IS A TEST\n000110  LINE TWO\n*");
        Enter(machine, "E", "DIR 0");
        Screen(machine).Should().Contain(files);
        Enter(machine, "DSM 0");
        Screen(machine).Should().EndWith(".DSM 0\n\n.");
        Digest(machine, 0).Should().Be(digest);
    }

    /// <summary>
    ///  Each CP/M 2.2 boots, copies a file with PIP and erases another, as on SIMH.
    /// </summary>
    /// <param name="image">The disk image's file name.</param>
    /// <param name="banner">The start of its sign-on.</param>
    /// <param name="left">The room STAT shows on the disk after the copy.</param>
    /// <param name="digest">The SHA-256 of the disk afterwards on SIMH.</param>
    [TestMethod]
    [DataRow(
        "cpm22b-24k.dsk",
        "24K CP/M 2.2b v2.3",
        "20k",
        "7F14098B630DED7ABE1272E38774C2248D381B065E6A619A472FF85AC9166A24")]
    [DataRow(
        "cpm22b-56k.dsk",
        "56K CP/M 2.2b v2.3",
        "20k",
        "752D3DA5D1D8D780CDDB014D221240CB1B739924BC783B1A2CCD7BC88735F554")]
    [DataRow(
        "burcon-cpm-48k.dsk",
        "48K CP/M\nVersion 2.2mits (07/28/80)\nCopyright 1980 by Burcon Inc.",
        "28k",
        "0A5097A4BA5F5B68CCD1744F25976539C202F19EE58B4815D89AA154B4454720")]
    [DataRow(
        "burcon-cpm-56k.dsk",
        "56K CP/M\nVersion 2.2mits (07/28/80)\nCopyright 1980 by Burcon Inc.",
        "28k",
        "F1DF861817F236DF7D9444EC9D2D385C907451088BCCE115BCC0E27EA9D6546F")]
    public void CpmCopiesAndErasesAsOnSimh(string image, string banner, string left, string digest)
    {
        AltairMachine machine = Booted(image);
        Screen(machine).Should().Contain(banner).And.EndWith("A>");
        Enter(machine, "PIP TEST.COM=STAT.COM", "STAT TEST.COM");
        EndsWith(
            machine,
            "A>STAT TEST.COM",
            "",
            " Recs  Bytes  Ext Acc",
            "   42     6k    1 R/W A:TEST.COM",
            $"Bytes Remaining On A: {left}",
            "",
            "A>");

        Enter(machine, "ERA DUMP.COM", "DIR DUMP.COM");
        Screen(machine).Should().EndWith("A>DIR DUMP.COM\nNo file\nA>");
        Digest(machine, 0).Should().Be(digest);
    }

    private static AltairMachine Booted(string image)
    {
        AltairMachine machine = AltairDiskTests.Booted(AltairDiskTests.Fixture(image), image);
        Settle(machine);
        return machine;
    }

    private static IReadOnlyList<AltairDiskDrive> Drives(AltairMachine machine) =>
        (machine.Bus.Disk ?? throw new InvalidOperationException("The 88-DCDD is missing.")).Drives;

    /// <summary>
    ///  Types lines as a fast typist would, a key each 50 ms, since Altair DOS loses keys that come at once, and runs until
    ///  each has had its effect.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="lines">The lines.</param>
    internal static void Enter(AltairMachine machine, params ReadOnlySpan<string> lines)
    {
        foreach (string line in lines)
        {
            foreach (char key in line + "\r")
            {
                machine.Terminal.Type((byte)key);
                machine.Run(AltairTiming.ClockHertz / 20);
            }

            Settle(machine);
        }
    }

    /// <summary>
    ///  Runs until the screen and the disk have been quiet for a second.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="minutes">The most minutes it may take.</param>
    internal static void Settle(AltairMachine machine, int minutes = 1)
    {
        string before = Screen(machine);
        for (int quiet = 0, total = 0; quiet < 4; total++)
        {
            total.Should().BeLessThan(240 * minutes, "a command should end in time");
            machine.Run(AltairTiming.ClockHertz / 4);
            string now = Screen(machine);
            quiet = now == before && machine.Bus.Disk?.IsBusy != true ? quiet + 1 : 0;
            before = now;
        }
    }

    /// <summary>
    ///  Checks the screen's last lines.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="lines">The lines.</param>
    internal static void EndsWith(AltairMachine machine, params string[] lines) =>
        Screen(machine).Should().EndWith(string.Join("\n", lines));

    private static string Screen(AltairMachine machine) => AltairDiskTests.Screen(machine).TrimEnd();

    /// <summary>
    ///  Gets the SHA-256 of a drive's disk.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="drive">The drive's number.</param>
    /// <returns>The digest of its image, in hexadecimal.</returns>
    internal static string Digest(AltairMachine machine, int drive)
    {
        AltairDisk disk = Drives(machine)[drive].Disk ?? throw new InvalidOperationException("The disk is missing.");
        return Convert.ToHexString(SHA256.HashData(disk.ToImage()));
    }
}
