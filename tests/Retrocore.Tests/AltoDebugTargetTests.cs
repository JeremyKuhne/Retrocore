// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Isa;
using Retrocore.Machines.Alto;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Alto's debug target: emulated instructions as the steps, the emulator's registers, and its instructions in the
///  Disassembly view, in octal.
/// </summary>
[TestClass]
public class AltoDebugTargetTests
{
    private const string Program = """
        .LOC 1000
        start:  LDA 0 count
        loop:   JSR sub
                DSZ count
                JMP loop
        halt:   JMP halt
        sub:    ISZ calls
                JMP 0,3
        count:  2
        calls:  0
        """;

    /// <summary>
    ///  Each instruction step runs one emulated instruction: the program counter follows the program, a word
    ///  address doubled, and the registers show the accumulators.
    /// </summary>
    [TestMethod]
    public void StepsEmulatedInstructions()
    {
        AltoDebugTarget target = Start(out AltoEmulatorAssembly assembly);
        AltoDebugTarget cpu = target;
        int Label(string name) => assembly.Labels[name] * 2;

        cpu.IsInstructionBoundary.Should().BeTrue();
        cpu.InInstruction.Should().BeFalse();
        cpu.ProgramCounter.Should().Be((uint)Label("start"));

        int[] expected =
        [
            Label("loop"), Label("sub"), Label("sub") + 2, Label("loop") + 2, Label("loop") + 4, Label("loop"),
            Label("sub"), Label("sub") + 2, Label("loop") + 2, Label("loop") + 6, Label("halt"), Label("halt")
        ];

        foreach (int address in expected)
        {
            StepInstruction(cpu);
            cpu.ProgramCounter.Should().Be((uint)address, "the step ends at the next instruction");
        }

        DebugFrame frame = cpu.Frame;
        frame.ProgramCounter.Should().Be((uint)Label("halt"));
        cpu.Registers.Value(frame, "PC").Should().Be(assembly.Labels["halt"], "PC shows the word address");
        cpu.Registers.Value(frame, "AC0").Should().Be(2, "LDA 0 count loaded the count");
        cpu.Registers.Value(frame, "AC3").Should().Be(assembly.Labels["loop"] + 1, "JSR left the return in AC3");
        target.Machine.Memory.Bank(0)[assembly.Labels["calls"]].Should().Be(2);
        cpu.CallStack.Frames(frame).Should().HaveCount(1);
    }

    /// <summary>
    ///  Setting the program counter moves the emulator to the word and clears SKIP; registers that hold words point at
    ///  twice their value.
    /// </summary>
    [TestMethod]
    public void SetsTheProgramCounter()
    {
        AltoDebugTarget target = Start(out AltoEmulatorAssembly assembly);
        AltoDebugTarget cpu = target;
        target.Machine.Engine.Skip = true;
        cpu.ProgramCounter.Should().Be((uint)(assembly.Labels["start"] + 1) * 2, "SKIP fetches the word after PC");

        cpu.ProgramCounter = (uint)assembly.Labels["halt"] * 2;
        target.Machine.Engine.Skip.Should().BeFalse();
        target.Machine.Engine.R[6].Should().Be((ushort)assembly.Labels["halt"]);
        StepInstruction(cpu);
        cpu.ProgramCounter.Should().Be((uint)assembly.Labels["halt"] * 2, "JMP halt");

        IsaRegister ac0 = AltoEmulatorIsa.Description.Registers.Single(register => register.Name == "AC0");
        IsaRegister carry = AltoEmulatorIsa.Description.Registers.Single(register => register.Name == "CARRY");
        cpu.PointsTo(ac0, 0x1234).Should().Be(0x2468);
        cpu.PointsTo(carry, 1).Should().BeNull();
    }

    /// <summary>
    ///  With a channel waiting in NWW and interrupts on, the emulator leaves the boundary for an interrupt's response,
    ///  not the instruction at PC; with interrupts off (NWW bit 0), it runs the instruction.
    /// </summary>
    [TestMethod]
    public void TellsInterruptsFromInstructions()
    {
        AltoDebugTarget target = Start(out _);
        target.Machine.Engine.R[4] = 0x0001;
        LeaveBoundary(target).Should().BeFalse("no instruction started");
        target.IsTakingInterrupt.Should().BeTrue();
        target.InInstruction.Should().BeFalse();

        target = Start(out _);
        target.Machine.Engine.R[4] = 0x8001;
        LeaveBoundary(target).Should().BeTrue("the instruction started");
        target.IsTakingInterrupt.Should().BeFalse();
        target.InInstruction.Should().BeTrue();
    }

    /// <summary>
    ///  An untracked slice that stops inside the interrupt response still reports it.
    /// </summary>
    [TestMethod]
    public void FreeRunPreservesTheInterruptInProgress()
    {
        AltoDebugTarget target = Start(out _);
        target.Machine.Engine.R[4] = 0x0001;
        for (int cycle = 0; cycle < 32 && target.IsInstructionBoundary; cycle++)
        {
            target.RunCycles(1);
        }

        target.IsTakingInterrupt.Should().BeTrue();
        target.InInstruction.Should().BeFalse();
    }

    /// <summary>
    ///  The Disassembly view writes the words in ASM's notation, one word an instruction, and lists back from an
    ///  address on word boundaries.
    /// </summary>
    [TestMethod]
    public void DisassemblesWords()
    {
        using DapTestClient client = new();
        client.Request("initialize", []).Bool("supportsDisassembleRequest").Should().BeTrue();
        AltoDebugTarget target = Start(out AltoEmulatorAssembly assembly);
        SessionField("_target").SetValue(client.Session, target);
        int start = assembly.Labels["start"] * 2;

        JsonObject[] rows = Disassemble(client, start, count: 5);
        string[] expected = ["LDA 0 .+7", "JSR .+4", "DSZ .+5", "JMP .-2", "JMP ."];
        rows.Select(row => row.String("instruction")).Should().Equal(expected);
        rows.Select(row => row.String("instructionBytes")).First().Should().Be("21 07", "LDA 0 .+7 is 020407B");
        rows[1].String("address").Should().EndWith($"{start + 2:X}");

        JsonObject[] before = Disassemble(client, start, count: 2, instructionOffset: -2);
        JsonObject[] earlier = Disassemble(client, start - 4, count: 2);
        before.Select(row => row.String("address")).Should().Equal(earlier.Select(row => row.String("address")));

        JsonObject odd = Disassemble(client, start + 1, count: 1)[0];
        odd.String("instruction").Should().Be(".byte 7");
    }

    /// <summary>
    ///  A reset stops at the emulator's first instruction, within an instruction step's cycles: on a disk boot,
    ///  the <c>JMP 1</c> that the microcode leaves at location 1 to wait in while the disk reads the boot record over
    ///  it (Alto Hardware Manual 3.3; the SDK's ROM0, <c>EmuBootLink</c> and <c>EmuDiskBootStart</c>).
    /// </summary>
    [TestMethod]
    public void ResetStopsAtTheFirstInstruction()
    {
        AltoMachine alto = new();
        AltoDebugTarget target = new(alto);
        target.Reset();
        target.TakeResetStop().Should().BeFalse("the microcode sets up the boot first");

        ulong start = target.CycleCount;
        while (!target.TakeResetStop())
        {
            target.StepCycle();
            (target.CycleCount - start).Should().BeLessThan((ulong)target.InstructionSteps);
        }

        target.IsInstructionBoundary.Should().BeTrue();
        target.ProgramCounter.Should().Be(2u, "location 1");
        alto.Memory.Bank(0)[1].Should().Be(1, "1 is JMP 1: the jump group, page 0, displacement 1");
        target.TakeResetStop().Should().BeFalse("the reset's stop is taken once");
    }

    /// <summary>
    ///  A launch names the machine <c>alto</c>; it takes at most two images, each a whole Diablo pack.
    /// </summary>
    [TestMethod]
    public void LaunchChecksTheImages()
    {
        DebugMachines.Require("alto").Should().Be(DebugMachines.Alto);
        Action three = () => AltoDebugTarget.Launch(new() { ["disks"] = new JsonArray("a.dsk", "b.dsk", "c.dsk") });
        three.Should().Throw<ArgumentException>().WithMessage("*two disk packs*");

        string small = Path.Join(Path.GetTempPath(), $"alto-{Guid.NewGuid():N}.dsk");
        File.WriteAllBytes(small, new byte[100]);
        try
        {
            Action wrong = () => AltoDebugTarget.Launch(new() { ["disks"] = new JsonArray(small) });
            wrong.Should().Throw<ArgumentException>().WithMessage("*100 bytes*");
        }
        finally
        {
            File.Delete(small);
        }

        using AltoDebugTarget empty = AltoDebugTarget.Launch([]);
        empty.Machine.Disk.Drives.Should().AllSatisfy(drive => drive.Pack.Should().BeNull());
        empty.MachineState().String("machine").Should().Be("alto");
    }

    /// <summary>
    ///  A launch puts each image in its drive, a null leaving one empty.
    /// </summary>
    [TestMethod]
    public void LaunchMountsThePacks()
    {
        string diags = AltoDiskTests.MediaFile("diags.dsk");
        using AltoDebugTarget target = AltoDebugTarget.Launch(new() { ["disks"] = new JsonArray(null, diags) });
        target.Machine.Disk.Drives[0].Pack.Should().BeNull();
        target.Machine.Disk.Drives[1].Pack.Should().NotBeNull();
    }

    /// <summary>
    ///  The launch's control store is the one it names, or the 2K ROM, and the hardware list says which.
    /// </summary>
    /// <param name="value">The launch's <c>controlStore</c>, or none.</param>
    /// <param name="configuration">The machine's configuration.</param>
    /// <param name="microcode">The start of the hardware list's row.</param>
    [TestMethod]
    [DataRow(null, AltoControlStoreConfiguration.TwoKRom, "2K ROM")]
    [DataRow("2kRom", AltoControlStoreConfiguration.TwoKRom, "2K ROM")]
    [DataRow("1kRom", AltoControlStoreConfiguration.OneKRam, "1K ROM")]
    [DataRow("3kRam", AltoControlStoreConfiguration.ThreeKRam, "1K ROM, from the SDK's source, and 3K RAM")]
    public void LaunchPicksTheControlStore(string? value, AltoControlStoreConfiguration configuration, string microcode)
    {
        using AltoDebugTarget target = AltoDebugTarget.Launch(value is null ? [] : new() { ["controlStore"] = value });
        target.Machine.Engine.Configuration.Should().Be(configuration);
        target.Hardware().Single(row => row.Id == "microcode").Value.Should().StartWith(microcode);
        Action unknown = () => AltoDebugTarget.Launch(new() { ["controlStore"] = "4kRom" });
        unknown.Should().Throw<ArgumentException>().WithMessage("*4kRom*");
    }

    /// <summary>
    ///  The launch's model is the Alto II, or the Alto I with 64K words and its only control store.
    /// </summary>
    [TestMethod]
    public void LaunchPicksTheModel()
    {
        using AltoDebugTarget two = AltoDebugTarget.Launch(new() { ["model"] = "alto2" });
        two.Machine.Engine.Model.Should().Be(AltoModel.AltoII);
        two.MachineState().String("model").Should().Be("Alto II");

        using AltoDebugTarget one = AltoDebugTarget.Launch(
            new() { ["model"] = "alto1", ["controlStore"] = "1kRom" });

        one.Machine.Engine.Model.Should().Be(AltoModel.AltoI);
        one.Machine.Engine.Configuration.Should().Be(AltoControlStoreConfiguration.OneKRam);
        one.Machine.Memory.BankCount.Should().Be(1);
        one.MachineState().String("model").Should().Be("Alto I");
        one.Hardware().Single(row => row.Id == "microcode").Description.Should().Contain("AltoIRom0.mu");

        Action unknown = () => AltoDebugTarget.Launch(new() { ["model"] = "alto3" });
        unknown.Should().Throw<ArgumentException>().WithMessage("*alto3*");
        Action rom1 = () => AltoDebugTarget.Launch(new() { ["model"] = "alto1", ["controlStore"] = "2kRom" });
        rom1.Should().Throw<ArgumentException>().WithMessage("*Alto I*");
    }

    /// <summary>
    ///  The launch holds the keys it names at its boot and at each reset.
    /// </summary>
    [TestMethod]
    public void LaunchHoldsTheBootKeys()
    {
        using AltoDebugTarget target = AltoDebugTarget.Launch(new() { ["bootKeys"] = "bs '" });
        target.Machine.BootKeys.Should().Equal(AltoKey.Backspace, AltoKey.Quote);
        target.Machine.Keyboard.IsDown(AltoKey.Quote).Should().BeTrue();
        target.Machine.Keyboard.Clear();
        target.Reset();
        target.Machine.Keyboard.IsDown(AltoKey.Backspace).Should().BeTrue();

        using AltoDebugTarget others = AltoDebugTarget.Launch(new() { ["bootKeys"] = "LF top Middle D" });
        others.Machine.BootKeys.Should().Equal(AltoKey.LineFeed, AltoKey.BlankTop, AltoKey.BlankMiddle, AltoKey.D);

        using AltoDebugTarget none = AltoDebugTarget.Launch(new() { ["bootKeys"] = "" });
        none.Machine.BootKeys.Should().BeEmpty();
        foreach (string wrong in (string[])["ESC", "+", "~"])
        {
            Action launch = () => AltoDebugTarget.Launch(new() { ["bootKeys"] = wrong });
            launch.Should().Throw<ArgumentException>().WithMessage($"*{wrong}*");
        }
    }

    /// <summary>
    ///  The launch fits the Ethernet board only when it asks for it, with the address it gives or a random one.
    /// </summary>
    [TestMethod]
    public void LaunchFitsTheEthernet()
    {
        using (AltoDebugTarget without = AltoDebugTarget.Launch([]))
        {
            without.Machine.Ethernet.Should().BeNull();
            without.Hardware().Single(row => row.Id == "ethernet").Value.Should().Be("None");
        }

        using (AltoDebugTarget target =
            AltoDebugTarget.Launch(new() { ["ethernet"] = "computer", ["hostAddress"] = 42 }))
        {
            AltoEthernet board = AltoTestEther.Board(target.Machine);
            board.HostAddress.Should().Be(42);
            board.Ether.Should().NotBeNull();
            target.Hardware().Single(row => row.Id == "ethernet").Value.Should().Be("Host 42 (52B)");
        }

        using (AltoDebugTarget target = AltoDebugTarget.Launch(new() { ["ethernet"] = "computer" }))
        {
            AltoTestEther.Board(target.Machine).HostAddress.Should().BeInRange(1, 254);
        }

        // A machine that is off has the board, and doesn't open the network.
        JsonObject off = new() { ["machine"] = "alto", ["ethernet"] = "computer" };
        using (AltoDebugTarget target = (AltoDebugTarget)OffMachine.Build(off))
        {
            AltoTestEther.Board(target.Machine).Ether.Should().BeNull();
            OffMachine.Off(target.Hardware(), off).Single(row => row.Id == "ethernet").Value
                .Should().Contain("random");
        }

        Action unknown = () => AltoDebugTarget.Launch(new() { ["ethernet"] = "token ring" });
        unknown.Should().Throw<ArgumentException>().WithMessage("*token ring*");
        Action address = () => AltoDebugTarget.Launch(new() { ["ethernet"] = "computer", ["hostAddress"] = 255 });
        address.Should().Throw<ArgumentException>().WithMessage("*255*");
    }

    /// <summary>
    ///  The launch's drives are the model it names, or the one its packs are for; the other model's pack is refused.
    /// </summary>
    [TestMethod]
    public void LaunchPicksTheDrives()
    {
        string folder = Path.Join(Path.GetTempPath(), $"alto-drives-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            string pack31 = Path.Join(folder, "small.dsk");
            File.WriteAllBytes(pack31, new DiabloPack().ToImage());
            string pack44 = Path.Join(folder, "large.dsk44");
            File.WriteAllBytes(pack44, new DiabloPack(DiabloModel.Model44).ToImage());

            Drives([]).Should().Be(DiabloModel.Model31);
            Drives(new() { ["diabloModel"] = "44" }).Should().Be(DiabloModel.Model44);
            Drives(new() { ["disks"] = new JsonArray(pack31) }).Should().Be(DiabloModel.Model31);
            JsonObject second = new() { ["disks"] = new JsonArray(null, pack44), ["diabloModel"] = "auto" };
            Drives(second).Should().Be(DiabloModel.Model44);

            Action mixed = () => Drives(new() { ["disks"] = new JsonArray(pack31, pack44) });
            mixed.Should().Throw<ArgumentException>().WithMessage("disks?1?:*Model 44*Model 31*");
            Action refused = () => Drives(new() { ["disks"] = new JsonArray(pack44), ["diabloModel"] = "31" });
            refused.Should().Throw<ArgumentException>().WithMessage("*Model 44*Model 31*");
            Action unknown = () => Drives(new() { ["diabloModel"] = "33" });
            unknown.Should().Throw<ArgumentException>();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static DiabloModel Drives(JsonObject launch)
        {
            using AltoDebugTarget target = AltoDebugTarget.Launch(launch);
            return target.Machine.Disk.Model;
        }
    }

    /// <summary>
    ///  The launch fits as many Trident drives as it names, or as its packs need, each pack's size giving its model;
    ///  retro/media ejects and loads them, and a wrong size leaves the drive's pack in.
    /// </summary>
    [TestMethod]
    public void LaunchFitsTridentDrives()
    {
        string folder = Path.Join(Path.GetTempPath(), $"alto-trident-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            string pack = Path.Join(folder, "small.dsk80");
            using (FileStream file = File.Create(pack))
            {
                file.SetLength(TridentModel.T80.ImageBytes);
            }

            string wrong = Path.Join(folder, "wrong.dsk80");
            File.WriteAllBytes(wrong, new byte[100]);

            using (AltoDebugTarget none = AltoDebugTarget.Launch([]))
            {
                none.Machine.Trident.Should().BeNull();
                none.Hardware().Single(row => row.Id == "trident").Value.Should().Be("None");
            }

            string large = Path.Join(folder, "large.dsk300");
            using (FileStream file = File.Create(large))
            {
                file.SetLength(TridentModel.T300.ImageBytes);
            }

            JsonObject launch = new() { ["hardDisks"] = new JsonArray(null, large) };
            using AltoDebugTarget target = AltoDebugTarget.Launch(launch);
            TridentController trident = target.Machine.Trident ?? throw new InvalidOperationException("No Trident.");
            trident.Drives.Should().HaveCount(2);
            trident.Drives[0].Pack.Should().BeNull();
            trident.Drives[1].Pack.Should().NotBeNull();
            trident.Drives[1].Model.Should().Be(TridentModel.T300);
            (trident.Drives[1].Media?.Changed).Should().BeFalse();
            target.InstalledDevices.Select(device => device.Id).Should().Equal("disk0", "disk1", "trident0", "trident1");
            target.Hardware().Single(row => row.Id == "trident").Value.Should().Be("2 drives");

            JsonObject insert = new()
            {
                ["device"] = "trident",
                ["action"] = "insert",
                ["drive"] = 1,
                ["path"] = wrong
            };

            Action refused = () => target.Requests["retro/media"](insert);
            refused.Should().Throw<ArgumentException>().WithMessage("*100 bytes*");
            trident.Drives[1].Pack.Should().NotBeNull();
            JsonObject eject = new() { ["device"] = "trident", ["action"] = "eject", ["drive"] = 1 };
            target.Requests["retro/media"](eject);
            trident.Drives[1].Pack.Should().BeNull();

            Action few = () => AltoDebugTarget.Launch(new()
            {
                ["hardDisks"] = new JsonArray(pack, pack),
                ["tridentDrives"] = 1
            });

            few.Should().Throw<ArgumentException>().WithMessage("*2 images*1 Trident*");
            Action many = () => AltoDebugTarget.Launch(new() { ["tridentDrives"] = 9 });
            many.Should().Throw<ArgumentException>().WithMessage("*0 to 8*");
            Action size = () => AltoDebugTarget.Launch(new() { ["hardDisks"] = new JsonArray(wrong) });
            size.Should().Throw<ArgumentException>().WithMessage("hardDisks?0?:*100 bytes*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The launch fits the Orbit and its Dover when asked to, and the printer's pages go into a PDF file.
    /// </summary>
    [TestMethod]
    public void LaunchFitsTheDover()
    {
        using (AltoDebugTarget none = AltoDebugTarget.Launch([]))
        {
            none.Machine.Orbit.Should().BeNull();
            none.Machine.Dover.Should().BeNull();
            none.InstalledDevices.Select(device => device.Id).Should().Equal("disk0", "disk1");
            none.Hardware().Single(row => row.Id == "printer").Value.Should().Be("None");
        }

        int milliseconds = 0;
        string path = Path.Join(Path.GetTempPath(), $"alto-dover-{Guid.NewGuid():N}.pdf");
        try
        {
            using AltoDebugTarget target = AltoDebugTarget.Launch(new() { ["doverPrinter"] = true });
            DoverPrinter dover = target.Machine.Dover ?? throw new InvalidOperationException("No Dover.");
            target.InstalledDevices.Select(device => device.Id).Should().Equal("disk0", "disk1", "printer");
            target.Hardware().Single(row => row.Id == "printer").Value.Should().Be("Dover laser printer");
            Act("record");

            // Two requests make one blank sheet.
            dover.RequestPrint();
            Run(500);
            dover.RequestPrint();
            Run(3000);
            dover.Sheets.Should().Be(1);
            Act("eject");
            PdfPages.Read(File.ReadAllBytes(path)).Should().ContainSingle();

            // The next file is a document of its own.
            dover.RequestPrint();
            Run(3500);
            Act("record");
            Run(7000);
            Act("eject");
            PdfPages.Read(File.ReadAllBytes(path)).Should().ContainSingle();

            void Act(string action)
            {
                JsonObject args = new() { ["path"] = path };
                MediaActions.Device(dover.Device, action, args, (what, with) => target.DeviceAction(dover.Device, what, with));
            }

            void Run(int time)
            {
                for (int end = milliseconds + time; milliseconds < end; milliseconds++)
                {
                    dover.Step(milliseconds * 1_000_000L);
                }
            }
        }
        finally
        {
            File.Delete(path);
        }
    }

    /// <summary>
    ///  A Trident drive makes a blank pack of either model whatever it holds, in that model's format alone.
    /// </summary>
    [TestMethod]
    public void MakesBlankTridentPacks()
    {
        string folder = Path.Join(Path.GetTempPath(), $"alto-trident-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            using AltoDebugTarget target = AltoDebugTarget.Launch(new() { ["tridentDrives"] = 1 });
            TridentDrive drive = target.Machine.Trident?.Drives[0] ?? throw new InvalidOperationException("No Trident.");
            Blank("300", "first.dsk300");
            (drive.Pack?.Model).Should().Be(TridentModel.T300);
            drive.Info.SaveFormats.Should().Equal("dsk300");
            Blank("80", "second.dsk80");
            (drive.Pack?.Model).Should().Be(TridentModel.T80);
            Action other = () => Blank("300", "third.dsk80");
            other.Should().Throw<ArgumentException>();

            void Blank(string kind, string file)
            {
                target.Requests["retro/media"](new()
                {
                    ["device"] = "trident",
                    ["action"] = "createBlank",
                    ["drive"] = 0,
                    ["blank"] = kind,
                    ["path"] = Path.Join(folder, file),
                    ["mountGeneration"] = drive.MountGeneration
                });
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The Desktop's Trident setting is the drives that the launch's packs bring, and fewer drives take packs with them.
    /// </summary>
    [TestMethod]
    public void TheTridentSettingFollowsThePacks()
    {
        JsonObject two = new() { ["machine"] = "alto", ["hardDisks"] = new JsonArray("a.dsk80", null) };
        MachineChoice drives = (MachineCatalog.Find(two) ?? throw new AssertFailedException("No Alto."))
            .Choices.Single(choice => choice.Option == "tridentDrives");

        MachineCatalog.Value(drives, new() { ["machine"] = "alto" }).Should().Be(0);
        MachineCatalog.Value(drives, two).Should().Be(2);
        MachineCatalog.WithSetting(two, drives, 1).ToJsonString()
            .Should().Be("""{"machine":"alto","hardDisks":["a.dsk80"]}""");

        MachineCatalog.WithSetting(two, drives, 0).ToJsonString().Should().Be("""{"machine":"alto"}""");
        MachineCatalog.WithSetting(two, drives, 3).Int("tridentDrives").Should().Be(3);
    }

    /// <summary>
    ///  Each model's drive makes its own blank pack: a new image of every sector, zeroed, in the drive and unchanged.
    /// </summary>
    /// <param name="model">The launch's <c>diabloModel</c>, and the blank's id.</param>
    /// <param name="bytes">The image's size.</param>
    [TestMethod]
    [DataRow("31", 2_601_648)]
    [DataRow("44", 5_203_296)]
    public void MakesBlankPacks(string model, int bytes)
    {
        string path = Path.Join(Path.GetTempPath(), $"alto-blank-{Guid.NewGuid():N}.dsk");
        try
        {
            using AltoDebugTarget target = AltoDebugTarget.Launch(new() { ["diabloModel"] = model });
            DiabloDrive drive = target.Machine.Disk.Drives[1];
            drive.Info.Blanks.Select(blank => blank.Id).Should().Equal(model);
            target.Requests["retro/media"](new()
            {
                ["device"] = "disk",
                ["action"] = "createBlank",
                ["drive"] = 1,
                ["blank"] = model,
                ["path"] = path,
                ["mountGeneration"] = drive.MountGeneration
            });

            drive.Pack.Should().NotBeNull();
            drive.Media?.Changed.Should().BeFalse();
            File.ReadAllBytes(path).Should().HaveCount(bytes);
            drive.Pack?.ToImage().Should().Equal(new DiabloPack(target.Machine.Disk.Model).ToImage(), "the pack is blank");
        }
        finally
        {
            File.Delete(path);
        }
    }

    /// <summary>
    ///  The Diablo drives are devices: retro/media loads a pack into either, write-protects it and saves a change to
    ///  it back to its file, and a file that isn't a pack leaves the drive's pack in.
    /// </summary>
    [TestMethod]
    public void TheDrivesTakePacks()
    {
        string folder = Path.Join(Path.GetTempPath(), $"alto-packs-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            string dsk = Path.Join(folder, "blank.dsk");
            File.WriteAllBytes(dsk, new DiabloPack().ToImage());
            string small = Path.Join(folder, "small.dsk");
            File.WriteAllBytes(small, new byte[100]);

            using AltoDebugTarget target = AltoDebugTarget.Launch([]);
            target.InstalledDevices.Select(device => device.Id).Should().Equal("disk0", "disk1");
            target.InstalledDevices.Should().AllSatisfy(device => device.Info.Formats.Should().Equal("dsk", "dsk44"));
            Func<JsonObject, JsonObject> media = target.Requests["retro/media"];

            // A retro/media action on drive 1, with its argument.
            JsonObject Drive1(string action, string key = "", JsonNode? value = null)
            {
                JsonObject args = new() { ["device"] = "disk", ["action"] = action, ["drive"] = 1 };
                if (key.Length != 0)
                {
                    args[key] = value;
                }

                return media(args);
            }

            JsonObject state = Drive1("insert", "path", dsk);
            state["disks"]?[1]?["mounted"]?.GetValue<bool>().Should().BeTrue();
            state["disks"]?[1]?["path"]?.GetValue<string>().Should().Be(dsk);
            DiabloPack pack = target.Machine.Disk.Drives[1].Pack ?? throw new AssertFailedException("Drive 1 is empty.");

            Action wrong = () => Drive1("insert", "path", small);
            wrong.Should().Throw<ArgumentException>().WithMessage("*100 bytes*");
            target.Machine.Disk.Drives[1].Pack.Should().BeSameAs(pack, "a file that isn't a pack leaves the pack in");

            Drive1("writeProtect", "writeProtected", value: true);
            pack.IsWriteProtected.Should().BeTrue();
            Drive1("writeProtect", "writeProtected", value: false);

            ushort[] words = new ushort[DiabloPack.ImageSectorWords - 1];
            words[0] = 0x5A5A;
            pack.SetWords(DiabloPack.Index(100, 0, 7), words);
            target.Machine.Disk.Drives[1].Media?.Changed.Should().BeTrue();
            Drive1("save");
            target.Machine.Disk.Drives[1].Media?.Changed.Should().BeFalse();
            DiabloPack.FromImage(File.ReadAllBytes(dsk)).Words(DiabloPack.Index(100, 0, 7))[0].Should().Be(0x5A5A);

            Drive1("eject");
            target.Machine.Disk.Drives[1].Pack.Should().BeNull();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The display panel's mouse moves the Alto's and presses its buttons: 0 red (left), 1 yellow (middle), 2 blue
    ///  (right).
    /// </summary>
    [TestMethod]
    public void TakesTheMouse()
    {
        AltoDebugTarget target = Start(out _);
        Func<JsonObject, JsonObject> mouse = target.Requests["alto/mouse"];
        mouse(new() { ["dx"] = 5, ["dy"] = -3 });
        target.Machine.Mouse.PendingMotion.Should().Be((5, -3));

        mouse(new() { ["pressed"] = true });
        mouse(new() { ["pressed"] = true, ["button"] = 2 });
        target.Machine.Mouse.Buttons.Should().Be(AltoMouseButtons.Red | AltoMouseButtons.Blue);
        mouse(new() { ["pressed"] = false, ["button"] = 0 });
        target.Machine.Mouse.Buttons.Should().Be(AltoMouseButtons.Blue);

        Action wrong = () => mouse(new() { ["pressed"] = true, ["button"] = 3 });
        wrong.Should().Throw<ArgumentException>();
        target.Machine.Mouse.PendingMotion.Should().Be((5, -3), "a refused request doesn't move the mouse");
    }

    /// <summary>
    ///  The display panel's keyset keys, by place from the left, go down and up, or up all together.
    /// </summary>
    [TestMethod]
    public void TakesTheKeyset()
    {
        AltoDebugTarget target = Start(out _);
        AltoMouse mouse = target.Machine.Mouse;
        Func<JsonObject, JsonObject> keyset = target.Requests["alto/keyset"];
        keyset(new() { ["code"] = 0, ["pressed"] = true });
        keyset(new() { ["code"] = 4, ["pressed"] = true });
        Down().Should().Equal(0, 4);
        keyset(new() { ["code"] = 0, ["pressed"] = false });
        Down().Should().Equal(4);
        keyset(new() { ["releaseAll"] = true });
        Down().Should().BeEmpty();

        Action wrong = () => keyset(new() { ["code"] = 5, ["pressed"] = true });
        wrong.Should().Throw<ArgumentException>();

        IEnumerable<int> Down() => Enumerable.Range(0, AltoMouse.KeysetKeys).Where(mouse.IsKeysetDown);
    }

    /// <summary>
    ///  Through the debugger: an <c>alto</c> launch stops at entry between instructions, a step runs one, and the
    ///  Disassembly view writes the instruction at the program counter.
    /// </summary>
    [TestMethod]
    public void DebuggerLaunchesTheAlto()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject
        {
            ["machine"] = "alto",
            ["disks"] = new JsonArray(AltoDiskTests.MediaFile("diags.dsk")),
            ["stopOnEntry"] = true
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        uint entry = Pc(client);

        client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
        client.Event("stopped").String("reason").Should().Be("step");
        uint pc = Pc(client);
        (pc % 2).Should().Be(0, "instructions are words");

        client.Request("alto/mouse", new() { ["dx"] = 3, ["pressed"] = true, ["button"] = 1 });
        client.Request("alto/keyset", new() { ["code"] = 2, ["pressed"] = true });

        JsonObject[] rows = Disassemble(client, (int)pc, count: 1);
        rows[0].String("instruction").Should().NotStartWith(".byte", $"from {entry:X} the step reached a word at {pc:X}");
    }

    private static uint Pc(DapTestClient client)
    {
        JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = 1 });
        JsonArray frames = trace["stackFrames"] as JsonArray ?? throw new AssertFailedException("No frames.");
        string reference = frames[0]?["instructionPointerReference"]?.GetValue<string>()
            ?? throw new AssertFailedException("No instruction pointer.");

        return Convert.ToUInt32(reference, 16);
    }

    // Places the program and starts the emulator at its start, between instructions.
    private static AltoDebugTarget Start(out AltoEmulatorAssembly assembly)
    {
        assembly = AltoEmulatorAssembler.Assemble(Program, "test.asm");
        assembly.Succeeded.Should().BeTrue(string.Join("\n", assembly.Diagnostics));

        AltoMachine alto = new();
        Span<ushort> memory = alto.Memory.Bank(0);
        for (int address = 0; address < AltoMemory.IoPage; address++)
        {
            if (assembly.Lines[address] != 0)
            {
                memory[address] = assembly.Words[address];
            }
        }

        alto.Engine.R[6] = (ushort)assembly.Labels["start"];
        alto.Engine.R[4] = 0;
        alto.Engine.Skip = false;
        ICpuDebugView view = alto.Engine;
        view.TrySetRegister("BANK", (uint)AltoMicrocodeBank.Rom0);
        view.TrySetRegister("PC", (uint)alto.EmulatorStart);
        return new AltoDebugTarget(alto);
    }

    // Runs cycles until the emulator leaves its boundary; true if it started an instruction.
    private static bool LeaveBoundary(AltoDebugTarget cpu)
    {
        bool started = false;
        while (cpu.IsInstructionBoundary)
        {
            started |= cpu.StepCycle();
        }

        return started;
    }

    // Runs cycles until the emulator has started an instruction and reached the next boundary.
    private static void StepInstruction(AltoDebugTarget cpu)
    {
        bool started = false;
        for (int cycle = 0; cycle < cpu.InstructionSteps; cycle++)
        {
            started |= cpu.StepCycle();
            if (started && cpu.IsInstructionBoundary)
            {
                return;
            }
        }

        throw new AssertFailedException("The instruction didn't finish.");
    }

    private static JsonObject[] Disassemble(DapTestClient client, int reference, int count, int instructionOffset = 0)
    {
        JsonArray list = client.Request("disassemble", new JsonObject
        {
            ["memoryReference"] = $"0x{reference:X5}",
            ["instructionOffset"] = instructionOffset,
            ["instructionCount"] = count
        }).Array("instructions") ?? throw new AssertFailedException("No disassembly listing.");

        return [.. list.Select(row => row as JsonObject ?? throw new AssertFailedException("Not an instruction row."))];
    }

    private static FieldInfo SessionField(string name) =>
        typeof(DebugSession).GetField(name, BindingFlags.Instance | BindingFlags.NonPublic)
            ?? throw new AssertFailedException($"No debugger field named {name}.");
}
