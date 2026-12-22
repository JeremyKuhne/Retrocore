// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Apple3;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Verifies that the emulated SOS, under each version of Business BASIC, uses the files and directories that
///  <see cref="ProDosVolume"/> writes on its disk, and that what SOS leaves reads back.
/// </summary>
/// <remarks>
///  <para>
///   The disks are built from the SDK's sources, and the boot ROM is the dump (<c>RETROCORE_APPLE3_ROMS</c>) or the
///   SDK's build, so the tests need nothing outside the repository.
///  </para>
/// </remarks>
[TestClass]
public sealed class SosFileChangeTests
{
    /// <summary>
    ///  BASIC runs the programs a disk was given, reads its text file, and changes its files in turn; a program it
    ///  saves is the file that the library would write.
    /// </summary>
    /// <param name="version">BASIC's version, as its source's <c>VERSION</c> has it.</param>
    [TestMethod]
    [DataRow(123)]
    [DataRow(100)]
    [DataRow(110)]
    [DataRow(120)]
    [DataRow(130)]
    public void SosUsesWhatIsWritten(int version)
    {
        const string Hello = """
            10 OPEN#1,"WORK/NOTE":INPUT#1;A$:CLOSE#1
            20 OPEN#1,"WORK/COPY":PRINT#1;A$:CLOSE#1
            30 DELETE "WORK/UNWANTED"
            40 RENAME "WORK/OLD","WORK/OLDER"
            50 CREATE "WORK/INNER",CATALOG
            60 DELETE "WORK/EMPTY"
            70 LOCK "WORK/COPY"
            80 RUN "WORK/PROGRAM"

            """;

        // Over two blocks, so its file has an index block.
        string text = string.Concat(Enumerable.Range(1, 40).Select(line => $"{line} REM THE PROGRAM'S LINE {line}, WHICH FILLS ITS BLOCKS\n"))
            + "100 HOME:CATALOG \"WORK\"\n110 PRINT \"RAN \";6*7\n";

        (SosVolumeBuilder builder, _) = Apple3BusinessBasicTests.BootDisk(version);
        WozDisk built = SectorDiskConverter.Convert(builder.Build(proDosOrder: false), proDosOrder: false);
        built.IsWriteProtected = false;
        IDirectoryVolume volume = Open(built.Export());
        IDirectoryVolume Next(byte[] image) => volume = Open(image);
        Next(volume.Write("HELLO", Program(Hello), new("BASIC")));
        int free = Free();
        Next(volume.MakeDirectory("WORK"));
        Next(volume.MakeDirectory("WORK/EMPTY"));
        Next(volume.Write("WORK/NOTE", "KEPT AS A FILE\r"u8, new("TEXT")));
        Next(volume.Write("WORK/OLD", "OLD\r"u8, new("TEXT")));
        Next(volume.Write("WORK/UNWANTED", new byte[3000]));
        byte[] image = volume.Write("WORK/PROGRAM", Program(text), new("BASIC"));

        Apple3Machine machine = Apple3MachineTests.Machine();
        Apple3DebugTarget target = new(machine);
        WozDisk disk = WozDisk.Load(image);
        disk.IsWriteProtected = false;
        machine.Drives[0].Insert(disk, "sos", "WOZ");
        Until(() => Row("RAN 42") && Prompts(), "The programs' end");
        string[] catalog = machine.ReadTextScreen();

        foreach (char key in "120 PRINT \"ADDED\"\rSAVE \"WORK/INNER/SAVED\"\rNEW\rRUN \"WORK/INNER/SAVED\"\r")
        {
            target.Key(key).Should().BeTrue();
        }

        Until(() => Row("ADDED") && Prompts(), "The saved program's end");

        WozDisk left = machine.Drives[0].Eject() ?? throw new AssertFailedException("The disk is gone.");
        Next(left.Export());
        volume.Problems.Should().BeEmpty();
        volume.List("WORK").Select(file => file.Name).Should().BeEquivalentTo("NOTE", "OLDER", "PROGRAM", "COPY", "INNER");
        volume.Read("WORK/COPY").Should().Equal("KEPT AS A FILE\r"u8.ToArray());
        volume.List("WORK").Single(file => file.Name == "COPY").Locked.Should().BeTrue();
        MediaFile saved = volume.List("WORK/INNER").Should().ContainSingle().Subject;
        (saved.Type, saved.Address).Should().Be(("BASIC", 0x200));

        // SAVE writes what the library does, but that 1.23 and 1.3 leave the length zero.
        byte[] expected = Program($"{text}120 PRINT \"ADDED\"\n");
        if (version >= 123) { expected.AsSpan(0, 2).Clear(); }
        volume.Read("WORK/INNER/SAVED").Should().Equal(expected);

        // CATALOG shows each file's type and name, as the volume lists them.
        foreach (MediaFile file in volume.List("WORK").Where(file => file.Name != "INNER"))
        {
            catalog.Should().Contain(row => row.Contains(file.Type) && row.Contains(file.Name), string.Join('\n', catalog));
        }

        // Everything here can be deleted, which leaves as many blocks free as before: SOS lost none.
        Next(volume.SetLocked("WORK/COPY", locked: false));
        foreach (string name in (string[])["/INNER/SAVED", "/INNER", "/OLDER", "/NOTE", "/PROGRAM", "/COPY", ""])
        {
            Next(volume.Delete($"WORK{name}"));
        }

        Free().Should().Be(free);

        int Free() => volume.Space?.Free ?? throw new AssertFailedException("The volume has no space.");
        bool Row(string start) => machine.ReadTextScreen().Any(row => row.StartsWith(start, StringComparison.Ordinal));
        bool Prompts() => machine.ReadTextScreen().LastOrDefault(row => row.Trim().Length > 0)?.Trim() is ")";
        void Until(Func<bool> done, string what)
        {
            ulong deadline = target.CycleCount + (120 * (ulong)target.ClockHertz);
            while (!done())
            {
                if (target.CycleCount >= deadline)
                {
                    Assert.Fail($"{what} was not reached:\n{string.Join('\n', machine.ReadTextScreen())}");
                }

                machine.Run((ulong)target.ClockHertz / 10);
            }
        }
    }

    // A program's file, as SAVE writes it.
    private static byte[] Program(string text) =>
        (BasicProgram.Parse(text, BasicDialect.BusinessBasic).Program ?? throw new AssertFailedException("The program does not parse.")).ToImage();

    private static IDirectoryVolume Open(byte[] image) =>
        MediaRecognizer.Read(image).SelectMany(reading => reading.Volumes).First(volume => volume.FileSystem == "SOS")
            .Should().BeAssignableTo<IDirectoryVolume>().Subject;
}
