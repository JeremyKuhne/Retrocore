// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6809;
using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  OS-9 Level One on a Color Computer 2 and Level Two on a Color Computer 3, booted with Disk BASIC's DOS command
///  from disk images in <c>coco-os9</c> of the external test data.
/// </summary>
[TestClass]
public class CocoOs9Tests
{
    private const string Prompt = "OS9:";

    /// <summary>
    ///  Level One boots and lists its disk. Its driver writes a read command before it selects the drive, so it needs
    ///  the controller's READY tied true.
    /// </summary>
    /// <param name="cpu">The processor.</param>
    [TestMethod]
    [DataRow(M6809Variant.MC6809)]
    [DataRow(M6809Variant.HD6309)]
    public void LevelOneRuns(M6809Variant cpu)
    {
        CocoMachine machine = Create(CocoModel.Coco2, cpu, Load("220CA_01.DSK"));
        CocoMachineTests.Type(machine, "dos\r");
        WaitFor(machine, Prompt);
        CocoMachineTests.Screen(machine).Should().Contain("OS-9 LEVEL ONE VR. 02.00.00");

        Command(machine, "dir").Should().Contain("DIRECTORY OF .").And.Contain("OS9BOOT").And.Contain("CMDS");
        Command(machine, "free").Should().Contain("CAPACITY: 630 SECTORS");
    }

    /// <summary>
    ///  Level Two boots, takes the date, and writes, lists and deletes a file.
    /// </summary>
    /// <param name="cpu">The processor.</param>
    [TestMethod]
    [DataRow(M6809Variant.MC6809)]
    [DataRow(M6809Variant.HD6309)]
    public void LevelTwoRuns(M6809Variant cpu)
    {
        FloppyDisk disk = Load("OS9LVL2A.DSK");
        CocoMachine machine = Create(CocoModel.Coco3, cpu, disk);
        BootLevelTwo(machine);
        CocoMachineTests.Screen(machine).Should().Contain("December 22, 1986");

        Command(machine, "echo hello >foo");
        disk.IsDirty.Should().BeTrue();
        Command(machine, "list foo").Should().Contain("\nhello ");
        Command(machine, "del foo");
        Command(machine, "list foo").Should().Contain("ERROR #216", "the file is gone");
    }

    /// <summary>
    ///  Level Two formats a blank disk in drive 1, whose identification sector then gives its geometry.
    /// </summary>
    [TestMethod]
    public void LevelTwoFormatsADisk()
    {
        CocoMachine machine = Create(CocoModel.Coco3, M6809Variant.MC6809, Load("OS9LVL2A.DSK"));
        FloppyDisk blank = new();
        machine.Bus.DiskController?.Drives[1].Insert(blank, "blank", "dsk");
        BootLevelTwo(machine);
        CocoMachineTests.Type(machine, "format /d1\r");
        WaitFor(machine, "Ready?");
        CocoMachineTests.Type(machine, "y");
        WaitFor(machine, "Disk name:");
        CocoMachineTests.Type(machine, "test\r");
        WaitFor(machine, Prompt);
        CocoMachineTests.Screen(machine).Should().Contain("good sectors: $000276");

        byte[] image = JvcFormat.Write(blank);
        image.Should().HaveCount(630 * JvcFormat.SectorSize);
        image[..3].Should().Equal([0x00, 0x02, 0x76], "DD.TOT is 630 sectors");
        Command(machine, "dir /d1").Should().Contain("Directory of /d1");
    }

    /// <summary>
    ///  A disk that Retrocore makes is the one Level Two formats, and files put there list, read and run. What Level Two
    ///  changes reads back, and its own check finds nothing wrong.
    /// </summary>
    [TestMethod]
    public void LevelTwoUsesARetrocoreDisk()
    {
        FloppyDisk system = Load("OS9LVL2A.DSK");
        IMediaVolume own = MediaRecognizer.Read(JvcFormat.Write(system), ".dsk")[0].Volumes[0];
        CocoMachine machine = Create(CocoModel.Coco3, M6809Variant.MC6809, system);
        FloppyDisk formatted = new();
        machine.Bus.DiskController?.Drives[1].Insert(formatted, "blank", "dsk");
        BootLevelTwo(machine);
        CocoMachineTests.Type(machine, "format /d1\r");
        WaitFor(machine, "Ready?");
        CocoMachineTests.Type(machine, "y");
        WaitFor(machine, "Disk name:");
        CocoMachineTests.Type(machine, "work\r");
        WaitFor(machine, Prompt);
        byte[] theirs = JvcFormat.Write(formatted);
        byte[] ours = Os9Disk.Create(tracks: 35, sides: 1, "work", new(1986, 12, 22, 12, 0, 0), id: 0);

        // The disk's number is by chance, the time is the clock's, and the driver's own options go on in sector 0.
        ours[1..0x0E].Should().Equal(theirs[1..0x0E]);
        ours[0x10..0x1D].Should().Equal(theirs[0x10..0x1D]);
        ours[0x1F..0x3F].Should().Equal(theirs[0x1F..0x3F]);
        ours[256..512].Should().Equal(theirs[256..512]);
        ours[768..].Should().Equal(theirs[768..]);

        byte[] image = Volume(ours).MakeDirectory("TOOLS");
        image = Volume(image).Write("TOOLS/note", "hello there\r"u8);
        image = Volume(image).Write("mydate", own.Read("CMDS/date"));
        for (int number = 0; number < 50; number++) { image = Volume(image).Write($"f{number}", [0x0D]); }
        image = Volume(image).Delete("f3");
        FloppyDisk disk = JvcFormat.Read(image);
        machine.Bus.DiskController?.Drives[1].Insert(disk, "work", "dsk");
        Command(machine, "list /d1/tools/note").Should().Contain("\nhello there");
        Command(machine, "/d1/mydate").Should().Contain("December 22, 1986");
        Command(machine, "echo more>/d1/tools/own");
        Command(machine, "del /d1/f7");
        Command(machine, "dcheck /d1").Should().Contain("file structure is intact").And.Contain("2 directories");

        Os9Files changed = Volume(JvcFormat.Write(disk));
        VolumeCheck.Check(changed).Should().BeEmpty();
        changed.Read("TOOLS/own").Should().Equal("more\r"u8.ToArray());

        // OS-9 itself doesn't leave how long a deleted file was.
        changed.List().Should().NotContain(file => file.Name == "f7");
        changed.Deleted().Should().BeEmpty();

        // The directory's next sectors are elsewhere. dcheck doesn't follow a disk's own directory there, which it says
        // of one that Level Two has made longer itself too, so this comes after it.
        image = JvcFormat.Write(disk);
        for (int number = 50; number < 70; number++) { image = Volume(image).Write($"f{number}", "far\r"u8); }
        machine.Bus.DiskController?.Drives[1].Insert(JvcFormat.Read(image), "longer", "dsk");
        Command(machine, "list /d1/f69").Should().Contain("\nfar");

        static Os9Files Volume(byte[] image) => (Os9Files)MediaRecognizer.Read(image, ".dsk")[0].Volumes[0];
    }

    /// <summary>
    ///  Level Two opens a window on the GIME's hardware text screen, which CLEAR shows, and runs a shell in it.
    /// </summary>
    [TestMethod]
    public void LevelTwoOpensAWindow()
    {
        CocoMachine machine = Create(CocoModel.Coco3, M6809Variant.MC6809, Load("OS9LVL2A.DSK"));
        BootLevelTwo(machine);
        Command(machine, "iniz w1");
        Command(machine, "merge window.t80s>/w1");
        Command(machine, "shell i=/w1&");
        (machine.Bus.Gime?.CompatibleVideo).Should().BeTrue("the first screen is the VDG's");

        CocoMachineTests.Type(machine, "\f");
        (machine.Bus.Gime?.CompatibleVideo).Should().BeFalse("the window is on the GIME's");
        Command(machine, "dir").Should().Contain("OS9Boot");
    }

    /// <summary>
    ///  Multi-Vue's disk has 40 tracks on two sides and no header to say so: its identification sector does.
    /// </summary>
    [TestMethod]
    public void TwoSidedDiskBoots()
    {
        FloppyDisk disk = Load("227DA_01.OS9");
        disk.Sides.Should().Be(2);
        disk.Cylinders.Should().Be(40);
        CocoMachine machine = Create(CocoModel.Coco3, M6809Variant.MC6809, disk);
        CocoMachineTests.Type(machine, "dos\r");
        WaitFor(machine, "Time ?");
        CocoMachineTests.Screen(machine).Should().Contain("Welcome to Multi-Vue");
    }

    private static CocoMachine Create(CocoModel model, M6809Variant cpu, FloppyDisk disk)
    {
        CocoDiskController controller = new(CocoTestRoms.DiskBasic());
        controller.Drives[0].Insert(disk, "OS-9", "dsk");
        CocoConfiguration configuration = new()
        {
            Model = model,
            RamKilobytes = model == CocoModel.Coco3 ? 512 : 64,
            Cpu = cpu
        };

        CocoMachine machine = new(configuration, CocoTestRoms.Load(model), controller);
        machine.Run(3 * (ulong)CocoTiming.ClockHertz);
        return machine;
    }

    private static void BootLevelTwo(CocoMachine machine)
    {
        CocoMachineTests.Type(machine, "dos\r");
        WaitFor(machine, "Time ?");
        CocoMachineTests.Type(machine, "86/12/22 12:00\r");
        WaitFor(machine, Prompt);
        CocoMachineTests.Screen(machine).Should().Contain("Shell");
    }

    // Types a command at the prompt and gives the screen once the next prompt shows.
    private static string Command(CocoMachine machine, string command)
    {
        CocoMachineTests.Type(machine, $"{command}\r");
        WaitFor(machine, Prompt);
        return CocoMachineTests.Screen(machine);
    }

    // Runs until the last line with text is what OS-9 asks with, and two seconds of cycles more: OS-9 reads the
    // keyboard on its clock's interrupt, which disk transfers mask, so keys typed during one are lost.
    private static void WaitFor(CocoMachine machine, string prompt)
    {
        CocoDebugTarget target = new(machine);
        MediaRun.Until(target, Done, (ulong)(120 * CocoTiming.ClockHertz), $"OS-9's '{prompt}'", disk: MediaSpeed.Normal);
        machine.Run(2 * (ulong)CocoTiming.ClockHertz);

        bool Done()
        {
            string last = machine.Bus.TextRows().Select(row => row.Trim()).LastOrDefault(row => row.Length > 0) ?? "";
            return last == prompt;
        }
    }

    private static FloppyDisk Load(string name)
    {
        string path = Path.Join(ExternalTestData.Root, "coco-os9", name);
        if (!File.Exists(path)) { Assert.Inconclusive($"The OS-9 disk ({path}) is missing."); }
        return JvcFormat.Read(File.ReadAllBytes(path));
    }
}
