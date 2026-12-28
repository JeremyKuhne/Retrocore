// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Trs80Model100;
using Retrocore.Media.Tpdd;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The Portable Disk Drive on the Model 100's RS-232 port, driven by TS-DOS.
/// </summary>
/// <remarks>
///  <para>
///   TS-DOS is the user's, so the tests are inconclusive without it; the ROM is the dump in the <c>trs80m100-roms</c>
///   folder of the external test data, or the SDK's build. TS-DOS 4.10's loader is <c>TS-DOS.100</c>, and it
///   and the disks are in <c>trs80m100-tpdd</c> (<see cref="TestMedia"/>). TS-DOS goes in as its users put it in, by <c>RUN "COM:98N1E"</c> and the
///   loader sent down the line, with the drive unplugged; then the drive is plugged in with a disk or folder, and
///   TS-DOS's menus are driven by their keys and read off the screen.
///  </para>
/// </remarks>
[TestClass]
public sealed class Trs80Model100TpddTests
{
    private const char F1 = (char)128;
    private const char F4 = (char)131;

    /// <summary>
    ///  TS-DOS lists a TPDD disk's files and its free space, the disk's free sectors of 1,280 bytes.
    /// </summary>
    [TestMethod]
    public void TsDosListsTheDisk()
    {
        Trs80Model100Machine machine = InstallTsDos();
        machine.Bus.Serial.DiskDrive.Insert(TpddDisk.Load(File.ReadAllBytes(Fixture("disks", "TS-DOS_200_2.02.pdd1"))), "TS-DOS");
        RunTsDos(machine);
        string disk = Press(machine, F4);
        disk.Should().Contain("DOS200.CO SAMPLE.BA TSLOAD.CO", disk);
        disk.Should().Contain($"Free:{67 * 1280}", disk);
        machine.Bus.Serial.DiskDrive.Activity.Should().NotBe(Retrocore.Machines.Devices.DeviceActivity.Writing);
    }

    /// <summary>
    ///  TS-DOS saves a RAM file to a blank disk: the drive writes it as a file, whose bytes are the RAM file's.
    /// </summary>
    [TestMethod]
    public void TsDosSavesToADisk()
    {
        Trs80Model100Machine machine = InstallTsDos();
        MakeTextFile(machine);
        TpddDisk blank = TpddDisk.Create(TpddModel.Tpdd1);
        machine.Bus.Serial.DiskDrive.Insert(blank, "blank");
        RunTsDos(machine);
        Press(machine, F1);
        string saved = Press(machine, '\r');

        TpddDirectory directory = new(blank);
        directory.List(0).Select(e => e.Text).Should().Equal(["TEST  .DO"], "TS-DOS writes 6.2 names padded: {0}", saved);
        directory.Read(0, TpddNames.FromText("TEST  .DO"), out byte[] data);
        Encoding.ASCII.GetString(data).Should().Be("HELLO, DISK\r\n");
        blank.IsDirty.Should().BeTrue();

        string disk = Press(machine, F4);
        disk.Should().Contain("TEST  .DO", disk);
    }

    /// <summary>
    ///  A TPDD-2's disk lists through its bank 0, which TS-DOS shows on its top line.
    /// </summary>
    [TestMethod]
    public void TsDosListsATpdd2Disk()
    {
        Trs80Model100Machine machine = InstallTsDos();
        machine.Bus.Serial.DiskDrive.Insert(TpddDisk.Load(File.ReadAllBytes(Fixture("disks", "TS-DOS_200_3.02.pdd2"))), "TS-DOS 2");
        RunTsDos(machine);
        string disk = Press(machine, F4);
        disk.Should().Contain("DOS200.CO SAMPLE.BA TSLOAD.CO", disk);
        disk.Should().Contain("#0", disk);
    }

    /// <summary>
    ///  A folder serves its files to TS-DOS: one loads into RAM, and a RAM file saved is in the folder at once.
    /// </summary>
    [TestMethod]
    public void TsDosUsesAFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-tpdd-m100").FullName;
        try
        {
            File.WriteAllText(Path.Join(folder, "HOST.DO"), "FROM THE HOST\r\n");
            Trs80Model100Machine machine = InstallTsDos();
            MakeTextFile(machine);
            machine.Bus.Serial.DiskDrive.Insert(new TpddFolder(folder));
            RunTsDos(machine);
            Press(machine, F1);
            Press(machine, '\r');
            File.ReadAllText(Path.Join(folder, "TEST.DO")).Should().Be("HELLO, DISK\r\n");

            // The RAM's view shows no HOST.DO until it is loaded from the folder's.
            string disk = Press(machine, F4);
            disk.Should().Contain("HOST  .DO", disk);
            string before = Press(machine, F4);
            before.Should().Contain("TEST  .DO", before).And.NotContain("HOST", before);
            disk = Press(machine, F4);
            disk.Should().Contain("HOST  .DO", disk);
            Press(machine, F1);
            string loaded = Press(machine, '\r');
            string ram = Press(machine, F4);
            ram.Should().Contain("HOST  .DO", loaded + ram).And.Contain("TEST  .DO", ram);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  TS-DOS lists a disk whose files Retrocore wrote and loads one, on both drives, and its own save beside them is one
    ///  that Retrocore reads.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="extension">Its image's extension.</param>
    [TestMethod]
    [DataRow("tpdd", ".pdd1")]
    [DataRow("tpdd2", ".pdd2")]
    public void TsDosUsesADiskMadeHere(string kind, string extension)
    {
        Trs80Model100Machine machine = InstallTsDos();
        MakeTextFile(machine);
        string text = string.Concat(Enumerable.Range(0, 60).Select(line => $"LINE {line} OF THE FILE FROM HERE\r\n"));
        byte[] image = NewImage.Create(NewImage.Kinds.Single(each => each.Id == kind), extension);
        image = Volume(image).Write("OLD.DO", new byte[3000]);
        image = Volume(image).Write("HERE.DO", Encoding.ASCII.GetBytes(text));
        image = Volume(image).Delete("OLD.DO");
        TpddDisk disk = TpddDisk.Load(image);
        machine.Bus.Serial.DiskDrive.Insert(disk, "work");
        RunTsDos(machine);
        string listed = Press(machine, F4);
        listed.Should().Contain("HERE  .DO", listed);
        Press(machine, F1);
        string loaded = Press(machine, '\r');
        machine.RunSeconds(10);
        string ram = Press(machine, F4);
        ram.Should().Contain("HERE  .DO", loaded + ram).And.Contain("TEST  .DO", ram);
        byte[] memory = [.. Enumerable.Range(0x8000, 0x8000).Select(address => machine.Bus.Peek((ushort)address))];
        memory.AsSpan().IndexOf(Encoding.ASCII.GetBytes(text)).Should().BePositive("the whole file is in memory");

        // The first of the files in memory, which its cursor is on, is the machine's own.
        disk.IsDirty.Should().BeFalse();
        Press(machine, F1);
        string screen = Press(machine, '\r');
        machine.RunSeconds(10);
        IEditableVolume saved = Volume(disk.ToImage());
        saved.List().Select(file => file.Path).Should().Equal(["HERE  .DO", "TEST  .DO"], screen);
        VolumeCheck.Check(saved).Should().BeEmpty();
        saved.Read("HERE.DO").Should().Equal(Encoding.ASCII.GetBytes(text));
        saved.Read("TEST.DO").Should().Equal("HELLO, DISK\r\n"u8.ToArray());
    }

    private static IEditableVolume Volume(byte[] image) => (IEditableVolume)MediaRecognizer.Read(image)[0].Volumes[0];

    private static string Screen(Trs80Model100Machine machine) => string.Join('\n', machine.ScreenText());

    private static string Press(Trs80Model100Machine machine, char key)
    {
        Trs80Model100RomTests.Type(machine, key.ToString());
        machine.RunSeconds(4);
        return Screen(machine);
    }

    private static string Fixture(params string[] parts)
    {
        string path = TestMedia.PathOf(["trs80m100-tpdd", .. parts]);
        if (!File.Exists(path)) { Assert.Inconclusive($"The TPDD fixture ({path}) is missing."); }
        return path;
    }

    // Boots the Model 100 and puts TS-DOS 4.10 in its high memory, as its loader does sent down the line, leaving
    // BASIC's program the one that runs it and no file in RAM.
    private static Trs80Model100Machine InstallTsDos()
    {
        byte[] loader = File.ReadAllBytes(Fixture("clients", "ts-dos", "TS-DOS.100"));
        Trs80Model100Machine machine = Trs80Model100RomTests.Boot("m100.bin");
        Trs80Model100RomTests.Type(machine, "\rrun \"com:98n1e\"\r");
        machine.Bus.Serial.Sender.Send([.. loader, 0x1A]);
        for (int i = 0; i < 600 && !Screen(machine).Contains("Please type", StringComparison.Ordinal); i++)
        {
            machine.RunSeconds(1);
        }

        Screen(machine).Should().Contain("Please type", Screen(machine));
        machine.RunSeconds(2);
        Trs80Model100RomTests.Type(machine, "kill \"x.do\"\r");
        machine.RunSeconds(1);
        return machine;
    }

    private static void MakeTextFile(Trs80Model100Machine machine)
    {
        Trs80Model100RomTests.Type(machine, "open \"test.do\" for output as 1:print #1,\"HELLO, DISK\":close\r");
        machine.RunSeconds(1);
    }

    private static void RunTsDos(Trs80Model100Machine machine)
    {
        Trs80Model100RomTests.Type(machine, "run\r");
        machine.RunSeconds(3);
        Screen(machine).Should().Contain("TS-DOS", Screen(machine));
    }
}
