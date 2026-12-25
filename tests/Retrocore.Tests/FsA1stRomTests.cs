// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Cpu.Z80;
using Retrocore.Machines;
using Retrocore.Machines.Msx;
using Retrocore.Media.Fat;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The FS-A1ST's own ROMs on the model: MSX BASIC 4.0 on both processors, Disk BASIC 2, the PCM sound, the PAUSE key
///  and the built-in programs' menu.
/// </summary>
[TestClass]
public class FsA1stRomTests
{
    // Bytes of a routine at $D000 for USR: LD A with bit 7, for the light, and a mode, and JP to CHGCPU.
    private const string ChangeProcessor =
        "poke &hd000,&h3e:poke &hd001,&h80:poke &hd002,&hc3:poke &hd003,&h80:poke &hd004,1:defusr=&hd000\r";

    /// <summary>
    ///  BASIC starts on the R800 with the ROMs in RAM, runs an empty loop six times as fast there as on the Z80, and
    ///  the BIOS changes processors within a program.
    /// </summary>
    [TestMethod]
    public void BasicRunsOnBothProcessors()
    {
        MsxMachine machine = Basic();
        MsxS1990 system = machine.Bus.SystemIc ?? throw new AssertFailedException();
        machine.Processor.Model.Should().Be(Z80Model.R800);
        system.IsRomInRam.Should().BeTrue();
        system.TurboLight.Should().BeTrue();
        system.IsAudible.Should().BeTrue();
        machine.Bus.Ram[0x3_0000..].StartsWith(machine.Bus.Bios).Should().BeTrue();

        Type(machine, ChangeProcessor);
        const string Loop = "t=time:for i=1 to 1000:next:print\"<\";time-t;\">\"\r";
        Type(machine, $"cls:{Loop}", seconds: 2);
        int fast = Printed(machine);
        Type(machine, "a=usr(0)\r");
        machine.Processor.Model.Should().Be(Z80Model.Z80);
        system.IsRomInRam.Should().BeFalse();
        system.TurboLight.Should().BeFalse();
        Type(machine, $"cls:{Loop}", seconds: 5);
        (Printed(machine) / (double)fast).Should().BeInRange(5, 8);

        // The R800 with the ROMs, and back.
        ReadOnlySpan<int> modes = [1, 0, 2];
        foreach (int mode in modes)
        {
            Type(machine, $"poke &hd001,{mode + 128}:a=usr(0)\r");
            machine.Processor.Model.Should().Be(mode == 0 ? Z80Model.Z80 : Z80Model.R800);
            system.IsRomInRam.Should().Be(mode == 2);
        }

        Type(machine, "cls:print\"<\";6*7;\">\"\r");
        Printed(machine).Should().Be(42);
    }

    /// <summary>
    ///  Disk BASIC 2 says that there is no disk, saves to one and loads from another that takes its place.
    /// </summary>
    [TestMethod]
    public void BasicUsesDisks()
    {
        MsxMachine machine = Basic();
        Screen(machine).Should().Contain("MSX BASIC version 4.0").And.Contain("Disk BASIC version 2.01");
        machine.Bus.DiskInterface.Should().BeOfType<MsxTc8566DiskInterface>();
        MsxTc8566DiskInterface disks = (MsxTc8566DiskInterface)machine.Bus.DiskInterface;
        Type(machine, "cls:files\r", seconds: 20);
        Screen(machine).Should().Contain("Disk offline");
        FloppyDisk first = Disk();
        disks.Chip.Insert(0, first);
        Type(machine, "10 print\"<\";5*5;\">\"\rsave\"first.bas\"\r", seconds: 6);
        disks.Chip.Insert(0, Disk());
        Type(machine, "10 print\"<\";6*7;\">\"\rsave\"second.bas\"\r", seconds: 6);
        Type(machine, "cls:files\r", seconds: 4);
        Screen(machine).Should().Contain("SECOND  .BAS").And.NotContain("FIRST");
        disks.Chip.Insert(0, first);
        Type(machine, "cls:load\"first.bas\",r\r", seconds: 6);
        Printed(machine).Should().Be(25);
        byte[] image = StDiskFormat.Encode(first).Bytes;
        FatVolume volume = FatVolume.Read(image, FatMedium.Floppy) ?? throw new AssertFailedException();
        volume.List().Should().ContainSingle();
        volume.Problems.Should().BeEmpty();

        static FloppyDisk Disk() =>
            StDiskFormat.Read(NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msx"), ".dsk"));
    }

    /// <summary>
    ///  <c>CALL PCMREC</c> finds the silence of no microphone, and <c>CALL PCMPLAY</c> plays a square wave in the
    ///  time its 15.75 kHz ask for.
    /// </summary>
    [TestMethod]
    public void BasicRecordsAndPlays()
    {
        MsxMachine machine = Basic();
        Type(machine, "cls:call pcmrec(@&hd100,&hd1ff,0):print\"<\";peek(&hd100)+peek(&hd1fe);\">\"\r", seconds: 2);
        Printed(machine).Should().Be(2 * MsxS1990.Silence);
        Type(machine, "for i=&hd100 to &hd4ff:poke i,(i and 16)*14+8:next\r", seconds: 8);
        MsxS1990 system = machine.Bus.SystemIc ?? throw new AssertFailedException();
        foreach (char character in "call pcmplay(@&hd100,&hd4ff,0)\r")
        {
            machine.Bus.Typing.Type(character).Should().BeTrue();
        }

        IMachineClock clock = machine;
        ulong start = 0;
        ulong end = 0;
        int changes = 0;
        byte level = system.Level;
        for (ulong stop = clock.Ticks + (5UL * MsxTiming.R800ClockHertz); clock.Ticks < stop;)
        {
            machine.StepCycle();
            if (system.Level == level) { continue; }
            level = system.Level;
            changes++;
            if (start == 0) { start = clock.Ticks; }
            end = clock.Ticks;
        }

        // 1,024 bytes, 16 at each level. None is 0, which the BIOS takes for a count of silence.
        changes.Should().BeInRange(63, 65);
        ((end - start) / (double)MsxTiming.R800ClockHertz).Should().BeApproximately(1008 / 15750.0, 0.0015);
    }

    /// <summary>
    ///  The PAUSE key stops BASIC on the R800, by its interrupt routine, and on the Z80, by its clock.
    /// </summary>
    [TestMethod]
    public void PauseStopsBasic()
    {
        MsxMachine machine = Basic();
        MsxS1990 system = machine.Bus.SystemIc ?? throw new AssertFailedException();
        Type(machine, ChangeProcessor);
        Paused(machine, system);
        Type(machine, "a=usr(0)\r");
        Paused(machine, system);

        static void Paused(MsxMachine machine, MsxS1990 system)
        {
            system.IsPaused = true;
            Run(machine, 0.1);
            system.PauseLight.Should().BeTrue();
            Type(machine, "cls:print\"<\";8*8;\">\"\r");
            Screen(machine).Should().NotContain("64");
            system.IsPaused = false;
            Run(machine, 0.5);
            system.PauseLight.Should().BeFalse();
            Type(machine, "cls:print\"<\";7*8;\">\"\r");
            Printed(machine).Should().Be(56);
        }
    }

    /// <summary>
    ///  With the front switch on the machine starts with its own menu, drawn in 16 colors.
    /// </summary>
    [TestMethod]
    public void SwitchStartsBuiltInPrograms()
    {
        MsxMachine machine = MsxMachine.CreateFsA1st(MsxMameTraces.LoadStOrSkip());
        (machine.Bus.SystemIc ?? throw new AssertFailedException()).ProgramSwitch = true;
        Run(machine, 20);
        Screen(machine).Should().NotContain("BASIC");
        byte[] pixels = new byte[machine.Bus.Video.Width * machine.Bus.Video.Height * 4];
        machine.Bus.Video.Render(pixels, scanned: true);
        System.Runtime.InteropServices.MemoryMarshal.Cast<byte, uint>(pixels).ToArray().Distinct().Count()
            .Should().BeGreaterThan(8);
    }

    private static MsxMachine Basic()
    {
        MsxMachine machine = MsxMachine.CreateFsA1st(MsxMameTraces.LoadStOrSkip());
        Run(machine, 18);
        return machine;
    }

    private static void Run(MsxMachine machine, double seconds)
    {
        IMachineClock clock = machine;
        ulong end = clock.Ticks + (ulong)(seconds * MsxTiming.R800ClockHertz);
        while (clock.Ticks < end) { machine.StepCycle(); }
    }

    private static void Type(MsxMachine machine, string text, double seconds = 1)
    {
        foreach (char character in text) { machine.Bus.Typing.Type(character).Should().BeTrue(); }
        while (machine.Bus.Typing.IsActive) { machine.Run(10_000); }
        Run(machine, seconds);
    }

    // The number that a program printed between angle brackets.
    private static int Printed(MsxMachine machine)
    {
        string screen = Screen(machine);
        int start = screen.LastIndexOf('<') + 1;
        int end = screen.LastIndexOf('>');
        (start > 0 && end > start).Should().BeTrue(screen);
        return int.Parse(screen.AsSpan(start, end - start));
    }

    // SCREEN 1's lines, whose names are at $1800.
    private static string Screen(MsxMachine machine)
    {
        string[] lines = new string[24];
        for (int row = 0; row < lines.Length; row++)
        {
            ReadOnlySpan<byte> line = MsxMameTraces.VideoMemory(machine.Bus).Slice(0x1800 + (row * 32), 32);
            lines[row] = Encoding.Latin1.GetString(line).Trim();
        }

        return string.Join('\n', lines);
    }
}
