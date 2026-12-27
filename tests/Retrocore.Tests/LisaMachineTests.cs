// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Machines;
using Retrocore.Machines.Lisa;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa as a whole: the 68000 held in reset until the I/O board's COP turns the power on, then the boot ROM's
///  self tests and a boot from a floppy disk.
/// </summary>
/// <remarks>
///  <para>
///   All but the first run on MAME's <c>lisa2</c>, <c>lisa2fdc</c> and <c>lisavideo</c> sets, or the SDK's builds
///   without them (see <see cref="LisaRoms"/>); the boot needs the TOSEC images (see <see cref="LisaDiskController"/>),
///   and is inconclusive without them.
///  </para>
/// </remarks>
[TestClass]
public class LisaMachineTests
{
    // In the Rev H boot ROM: the 68000's first instruction, from the reset vector, and the branch taken when the self
    // tests found no error (at $FE13C4, D7 masked with $0E7FFFFF is 0).
    private const uint ResetEntry = 0xFE_00F6;
    private const uint TestsPassed = 0xFE_15E6;

    // Where the boot ROM loads a floppy's boot sectors and starts them.
    private const uint BootEntry = 0x02_0000;

    /// <summary>
    ///  With COP firmware that never turns the power on, the 68000 never leaves reset, while the boards run.
    /// </summary>
    [TestMethod]
    public void The68000WaitsForThePower()
    {
        LisaMachine machine = new(new byte[LisaBus.BootRomSize], LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        machine.RunTo(LisaMachine.ClocksPerSecond / 5);
        machine.IsRunning.Should().BeFalse();
        machine.Processor.Clocks.Should().Be(0);
        machine.Bus.Video.Clock.Should().BeGreaterThanOrEqualTo(LisaMachine.ClocksPerSecond / 5);
        machine.Clock.Should().BeGreaterThanOrEqualTo(LisaMachine.ClocksPerSecond / 5);
    }

    /// <summary>
    ///  An interrupt less than two clocks before the end of an instruction's last bus cycle waits for the next
    ///  instruction, as the 68000 samples it there. The keyboard VIA's timer raises it as the VIA's cycle ends, every ten
    ///  clocks, among <c>NOP</c>s of four clocks.
    /// </summary>
    /// <param name="count">What the timer counts from, which moves the interrupt among the <c>NOP</c>s.</param>
    [TestMethod]
    [DataRow(0x40)]
    [DataRow(0x41)]
    [DataRow(0x42)]
    [DataRow(0x43)]
    public void ALateInterruptWaitsForAnInstruction(int count)
    {
        LisaMachine machine = Machine($"""
                    LEA [Done + $FE0000].L,A0
                    MOVE.L A0,[$0068].L          ; the level 2 autovector
                    MOVE.B #$C0,[$FCDD9D].L      ; IER: timer 1
                    MOVE.B #{count},[$FCDD89].L
                    MOVE.B #0,[$FCDD8B].L
                    ANDI #$F8FF,SR
                    .repeat 500
                    NOP
                    .endrepeat
            Done:   BRA Done
            """);

        for (int i = 0; i < SetupInstructions + 6; i++) { machine.StepInstruction(); }
        while (machine.Bus.InterruptLevel == 0)
        {
            machine.StepInstruction().Cycles.Should().Be(4, "a NOP");
            machine.Bus.RunTo(machine.Clock);
        }

        ulong raised = machine.Clock - (machine.Clock % LisaBus.ClocksPerViaCycle);
        if (machine.Clock - raised < 2) { machine.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired); }
        machine.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
    }

    /// <summary>
    ///  The <c>RESET</c> instruction resets the boards, a VIA's registers and the latches, and the 68000 goes on.
    /// </summary>
    [TestMethod]
    public void TheResetInstructionResetsTheBoards()
    {
        LisaMachine machine = Machine("""
                    MOVE.B #$FF,[$FCDD85].L      ; the keyboard VIA's DDRB
                    RESET
            Done:   BRA Done
            """);

        for (int i = 0; i < SetupInstructions + 1; i++) { machine.StepInstruction(); }
        machine.Bus.Mmu.IsSetup.Should().BeFalse();
        machine.Bus.KeyboardVia.Peek(2).Should().Be((byte)0xFF);
        machine.StepInstruction();
        machine.Bus.Mmu.IsSetup.Should().BeTrue();
        machine.Bus.KeyboardVia.Peek(2).Should().Be((byte)0);
        machine.IsRunning.Should().BeTrue();
    }

    // The instructions of Machine's setup, with the reset sequence.
    private const int SetupInstructions = 9;

    // A machine whose power comes on at once, with a boot program that maps memory and I/O, leaves setup mode and goes on
    // with `source`; stepped to the 68000's reset.
    private static LisaMachine Machine(string source)
    {
        const string Setup = """
                    .cpu M68000
                    .org 0
                    .dbyt $0000, $8000
                    .dbyt $0000, Start
            Start:  JMP [Mapped + $FE0000].L
            Mapped: MOVE.W #$0700,[$008000].L    ; segment 0: memory
                    MOVE.W #$0000,[$008008].L
                    MOVE.W #$0900,[$FC8000].L    ; segment 126: I/O
                    MOVE.W #$0000,[$FC8008].L
                    MOVE.W #$0F00,[$FE8000].L    ; segment 127: special I/O
                    MOVE.W #$0000,[$FE8008].L
                    TST.W [$FCE012].L            ; leave setup mode

            """;

        byte[] rom = LisaBusTests.Rom(Setup + source);
        LisaMachine machine = new(rom, LisaVideoProms.Synthetic, LisaVideoProms.PowerOnCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        while (!machine.Bus.Cops.PowerOn)
        {
            machine.Step();
        }

        return machine;
    }

    /// <summary>
    ///  The COP turns the power on about 75 ms after power-up; the 68000 then takes its reset exception, in step with
    ///  the memory cycles, and starts at the boot ROM's entry.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void PowerOnStartsTheBootRom()
    {
        LisaMachine machine = LisaRoms.CreateMachine();
        LisaRoms.RunUntil(machine, ResetEntry, seconds: 0.2).Should().BeTrue();
        ulong start = machine.Clock - machine.Processor.Clocks;
        (start % LisaBus.MemoryCycleClocks).Should().Be(0);
        ((double)start / LisaMachine.ClocksPerSecond).Should().BeApproximately(0.075, 0.001);
        machine.Bus.Cops.PowerOn.Should().BeTrue();
    }

    /// <summary>
    ///  The clock set in the I/O board's COP runs with the firmware: set to 23:59:59.5 on day 349, three seconds later
    ///  it reads a second or two past midnight on day 350, the year kept (the firmware starts counting within a second
    ///  of the set). The nibbles are where the clock commands leave them, the tenths at
    ///  <c>$10</c> up to the year at <c>$1A</c>.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void ClockRunsFromWhereItIsSet()
    {
        LisaMachine machine = LisaRoms.CreateMachine();
        LisaRoms.RunUntil(machine, ResetEntry, seconds: 0.2).Should().BeTrue();
        machine.Bus.Cops.SetClock(year: 10, day: 349, hour: 23, minute: 59, second: 59, tenths: 5);
        machine.Run(3 * LisaMachine.ClocksPerSecond);
        byte[] clock = machine.Bus.Cops.IoCop.Ram[0x10..0x1B].ToArray();
        clock[1].Should().BeInRange(1, 2, "the firmware counts from within a second of the set");
        clock[2..].Should().Equal([0, 0, 0, 0, 0, 0, 5, 3, 10], "seconds, minutes and hours roll to day 350");
    }

    /// <summary>
    ///  With 1 MB and no disk, the boot ROM's self tests (CPU board, memory, I/O board) find no error.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void BootRomSelfTestsPass()
    {
        LisaMachine machine = LisaRoms.CreateMachine();
        LisaRoms.RunUntil(machine, TestsPassed, seconds: 30).Should().BeTrue("the self tests finish without an error");
        (machine.Processor.Registers.D7 & 0x0E7F_FFFF).Should().Be(0);
    }

    /// <summary>
    ///  The boot ROM turns the contrast off while it tests the screen's memory, so the screen is black (about 0.23 s
    ///  to 0.89 s), then sets its default, <c>$80</c>, which shows white.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void BootRomHidesTheScreenWhileTestingIt()
    {
        LisaMachine machine = LisaRoms.CreateMachine();
        machine.RunTo(LisaMachine.ClocksPerSecond / 2);
        machine.Bus.Video.Contrast.Should().Be(0xFF);
        LisaRoms.RunUntil(machine, TestsPassed, seconds: 30).Should().BeTrue("the self tests finish without an error");
        machine.Bus.Video.Contrast.Should().Be(LisaVideo.DefaultContrast);
    }

    /// <summary>
    ///  After its self tests, the boot ROM finds no disk in the floppy drive and sounds three high tones
    ///  (<c>ShowBootError</c>): the keyboard VIA's tone reaches the sound output, past the run's first half second,
    ///  as a wave that swings back and forth, where a volume change alone only steps.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void BootRomSoundsTheSpeaker()
    {
        LisaMachine machine = LisaRoms.CreateMachine();
        IAudioSource audio = machine;
        CollectingAudioSink sink = new();
        audio.Attach(sink);
        LisaRoms.RunUntil(machine, TestsPassed, seconds: 30).Should().BeTrue("the self tests finish without an error");
        machine.RunTo(machine.Clock + (2 * LisaMachine.ClocksPerSecond));
        audio.Flush();
        ReadOnlySpan<float> samples = sink.Samples[audio.SampleRate..];
        int rising = 0;
        for (int i = 0; i + 2 < samples.Length; i += 2)
        {
            if (samples[i] < 0 && samples[i + 2] >= 0) { rising++; }
        }

        rising.Should().BeGreaterThan(20, "a tone swings the speaker back and forth");
    }

    /// <summary>
    ///  A double bus fault resets the system, as the Office System's restart relies on: the 68000 takes its reset
    ///  exception and starts the boot ROM again, in setup mode, with memory, the MMU's registers and parameter memory
    ///  kept, and the floppy disk controller, sent away (command <c>$89</c>, which loops until a reset), answers the
    ///  boot ROM's self tests again.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void DoubleBusFaultRestartsTheBootRom()
    {
        LisaMachine machine = LisaRoms.CreateMachine();
        LisaRoms.RunUntil(machine, TestsPassed, seconds: 30).Should().BeTrue("the self tests finish without an error");
        machine.Bus.Mmu.IsSetup.Should().BeFalse();
        machine.Bus.Mmu.Context.Should().Be(0);

        // The boot ROM maps segment 126, context 0, to the I/O space with a limit of $900 (the manual's section 2.1).
        machine.Bus.Mmu.ReadLimit(126).Should().Be(0x900);
        machine.Bus.Ram[0x1000] = 0x5A;

        // Once the boot ROM has given up on the empty drive, send the controller away.
        machine.RunTo(machine.Clock + (5 * LisaMachine.ClocksPerSecond));
        machine.Bus.Floppy.Ram[0].Should().Be(0, "the controller is idle");
        machine.Bus.Floppy.Ram[0] = 0x89;
        machine.RunTo(machine.Clock + (LisaMachine.ClocksPerSecond / 10));
        machine.Bus.Floppy.Ram[0].Should().Be(0, "the controller took the command");
        while (!machine.Processor.IsInstructionBoundary)
        {
            machine.Step();
        }

        // Parameter memory is the controller's RAM from $C0, which its reset leaves alone.
        byte[] parameters = machine.Bus.Floppy.Ram[0xC0..0x100].ToArray();

        // An odd program counter takes an address error, and the odd stack pointer faults the error's stacking.
        M68000Registers registers = machine.Processor.Registers;
        registers.ProgramCounter = 0x02_0001;
        registers.SupervisorStackPointer = 0x00_0801;
        machine.Processor.Registers = registers;
        ulong faultEnd = machine.Clock + 1000;
        while (!machine.Processor.IsHalted && machine.Clock < faultEnd)
        {
            machine.Step();
        }

        machine.Processor.IsHalted.Should().BeTrue("the stacking faults");
        ulong halted = machine.Clock;
        machine.IsRunning.Should().BeFalse();
        bool restarted = LisaRoms.RunUntil(machine, ResetEntry, seconds: Seconds(machine) + 0.001);
        restarted.Should().BeTrue("the reset starts the boot ROM");
        (machine.Clock - halted).Should().BeLessThan(100);
        machine.Bus.Mmu.IsSetup.Should().BeTrue();
        machine.Bus.Mmu.Context.Should().Be(0);
        machine.Bus.Mmu.ReadLimit(126).Should().Be(0x900);
        machine.Bus.Ram[0x1000].Should().Be(0x5A);
        machine.Bus.Floppy.Ram[0xC0..0x100].ToArray().Should().Equal(parameters);
        bool passed = LisaRoms.RunUntil(machine, TestsPassed, seconds: Seconds(machine) + 30);
        passed.Should().BeTrue("the self tests pass again");
        machine.Bus.Floppy.Ram[0xC0..0x100].ToArray().Should().Equal(parameters);
    }

    /// <summary>
    ///  At power-up the COPs pass the keyboard VIA the keyboard's reset code and US layout ID (<c>$80 $BF</c>, as the
    ///  LisaKeys project describes), and never report the keyboard unplugged (<c>$80 $FD</c>). Once the self tests
    ///  have passed and the boot ROM reads the keyboard VIA, the I/O board's COP passes it a mouse move (<c>$00</c>,
    ///  then the steps right and down) and a key going down (its code with bit 7 set) within a few milliseconds, then
    ///  the key going up.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void KeysAndMouseReachTheKeyboardVia()
    {
        LisaMachine machine = LisaRoms.CreateMachine();
        List<byte> sent = [];
        bool strobe = machine.Bus.KeyboardVia.CA1;
        ulong passed = 0;
        ulong pressed = 0;
        ulong down = 0;
        ulong released = 0;
        ulong up = 0;
        while (up == 0 && machine.Clock < 40 * LisaMachine.ClocksPerSecond)
        {
            machine.Step();
            M68000Processor<LisaBus> cpu = machine.Processor;
            if (passed == 0 && cpu.IsInstructionBoundary && cpu.Registers.ProgramCounter == TestsPassed)
            {
                passed = machine.Clock;
            }
            else if (passed != 0 && pressed == 0 && machine.Clock >= passed + LisaMachine.ClocksPerSecond)
            {
                machine.Mouse.Move(right: 3, down: -2);
                machine.Keyboard.Press(LisaKey.A);
                pressed = machine.Clock;
            }
            else if (down != 0 && released == 0 && machine.Clock >= down + (LisaMachine.ClocksPerSecond / 10))
            {
                machine.Keyboard.Release(LisaKey.A);
                released = machine.Clock;
            }

            if (machine.Bus.KeyboardVia.CA1 != strobe)
            {
                strobe = !strobe;
                if (!strobe) { continue; }
                byte code = machine.Bus.KeyboardVia.PortAInput;
                sent.Add(code);
                if (code == 0xF0) { down = machine.Clock; }
                if (code == 0x70 && released != 0) { up = machine.Clock; }
            }
        }

        passed.Should().NotBe(0, "the self tests pass");
        sent.Should().StartWith([0x80, 0xBF], "the keyboard's reset code and layout come first");
        sent.Should().ContainInConsecutiveOrder(0x00, 0x03, 0xFE);
        sent.Should().NotContainInConsecutiveOrder(0x80, 0xFD);
        down.Should().NotBe(0, "the key's down code arrives");
        (down - pressed).Should().BeLessThan(LisaMachine.ClocksPerSecond / 100);
        up.Should().NotBe(0, "the key's up code arrives");
        (up - released).Should().BeLessThan(LisaMachine.ClocksPerSecond / 100);
    }

    private static double Seconds(LisaMachine machine) => machine.Clock / (double)LisaMachine.ClocksPerSecond;

    /// <summary>
    ///  The boot ROM reads LisaTest's boot sectors from the floppy drive and starts them, and LisaTest runs.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void BootsLisaTestFromTheFloppyDrive()
    {
        LisaMachine machine = LisaRoms.CreateMachine();
        string image = Path.Join(LisaDiskController.DiskDirectory(), "LisaTest (1984)(Apple)(Disk 1 of 2).image");
        machine.Bus.Floppy.Drive.Insert(DiskCopyImage.Load(File.ReadAllBytes(image)));

        LisaRoms.RunUntil(machine, BootEntry, seconds: 30).Should().BeTrue("the boot ROM starts the boot sectors");
        machine.RunTo(machine.Clock + (5 * LisaMachine.ClocksPerSecond));
        while (!machine.Processor.IsInstructionBoundary)
        {
            machine.Step();
        }

        machine.Processor.IsHalted.Should().BeFalse();
        machine.Processor.Registers.ProgramCounter.Should().BeLessThan(0xFE_0000u, "LisaTest runs from memory");
    }

    /// <summary>
    ///  The Office System 3.0 startup diskette boots: its loader programs the serial controller at <c>$D201</c> and
    ///  <c>$D203</c> and writes <c>$D01C</c>, which a decode of only <c>$D240</c>-<c>$D247</c> answered with a bus
    ///  error and the error 10201 it reports through the boot ROM, and the operating system comes up and enters user
    ///  mode.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void BootsTheOfficeSystemFromTheFloppyDrive()
    {
        LisaMachine machine = LisaRoms.CreateMachine();
        string image = Path.Join(LisaDiskController.DiskDirectory(), "Lisa Office System (1984)(Apple)(Disk 1 of 5).image");
        machine.Bus.Floppy.Drive.Insert(DiskCopyImage.Load(File.ReadAllBytes(image)));

        ulong end = 70 * LisaMachine.ClocksPerSecond;
        bool user = false;
        while (!user && machine.Clock < end)
        {
            machine.Step();
            user = machine.Processor.IsInstructionBoundary
                && !machine.Processor.IsHalted
                && (machine.Processor.Registers.StatusRegister & 0x2000) == 0;
        }

        user.Should().BeTrue("the operating system starts a program in user mode");
    }

    /// <summary>
    ///  MacWorks boots from the floppy drive and ejects its disk; with the MacWorks XL system disk put in the drive,
    ///  the Macintosh system starts the Finder. The Macintosh's <c>CurApName</c> (<c>$910</c>, Inside Macintosh volume
    ///  II, chapter 2, The Segment Loader) names the application that is running.
    /// </summary>
    /// <param name="folder">The image's folder in <see cref="MacWorksDisks"/>.</param>
    /// <param name="image">The MacWorks disk's file name.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow("MacWorks + LisaBug", "MacWorks + LisaBug.dc42", DisplayName = "MacWorks + LisaBug")]
    [DataRow("MacWorks XL", "MacWorks XL 3.0.dc42", DisplayName = "MacWorks XL 3.0")]
    public void MacWorksStartsTheFinder(string folder, string image)
    {
        string directory = MacWorksDisks.Directory();
        LisaMachine machine = LisaRoms.CreateMachine();
        LisaSonyDrive drive = machine.Bus.Floppy.Drive;
        drive.Insert(DiskCopyImage.Load(File.ReadAllBytes(Path.Join(directory, folder, image))));

        bool ejected = false;
        while (!ejected && machine.Clock < 60 * LisaMachine.ClocksPerSecond)
        {
            machine.RunTo(machine.Clock + (LisaMachine.ClocksPerSecond / 10));
            ejected = drive.HasEjected;
        }

        ejected.Should().BeTrue("MacWorks ejects its disk once it has loaded");
        drive.Disk.Should().BeNull();
        drive.TakeEjected();
        drive.Insert(DiskCopyImage.Load(File.ReadAllBytes(Path.Join(directory, "MacWorks XL", "MacWorks XL System Disk.dc42"))));

        string application = "";
        ulong end = machine.Clock + (60 * LisaMachine.ClocksPerSecond);
        while (application != "Finder" && machine.Clock < end)
        {
            machine.RunTo(machine.Clock + LisaMachine.ClocksPerSecond);
            application = CurrentApplication(machine);
        }

        application.Should().Be("Finder", $"the Finder starts within a minute ({Seconds(machine):F1} s)");
    }

    /// <summary>
    ///  MacWorks Plus 1.0.18 and 1.1h boot, eject their disk and wait for a Macintosh system disk. They poll the floppy
    ///  disk controller without watching DSKDIAG, so a poll can meet DIS: the cycle must wait for the controller, not
    ///  end in a bus error, which the Macintosh ROM takes for a system error, restarting the Lisa.
    /// </summary>
    /// <param name="image">The MacWorks Plus disk's file name.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow("macworksplus_1.1_boot_1989_400k.dc42", DisplayName = "MacWorks Plus 1.0.18")]
    [DataRow("macworksplus_boot_1.1H.dc42", DisplayName = "MacWorks Plus 1.1h")]
    public void MacWorksPlusWaitsForASystemDisk(string image)
    {
        string directory = MacWorksDisks.Directory();
        LisaMachine machine = LisaRoms.CreateMachine();
        LisaSonyDrive drive = machine.Bus.Floppy.Drive;
        drive.Insert(DiskCopyImage.Load(File.ReadAllBytes(Path.Join(directory, "macworksPlus", image))));

        bool ejected = false;
        while (!ejected && machine.Clock < 60 * LisaMachine.ClocksPerSecond)
        {
            machine.RunTo(machine.Clock + (LisaMachine.ClocksPerSecond / 10));
            ejected = drive.HasEjected;
        }

        ejected.Should().BeTrue("MacWorks Plus ejects its disk once it has loaded");

        // Before DIS held the cycle, both restarted within 75 seconds of the eject (hand runs).
        ulong end = machine.Clock + (90 * LisaMachine.ClocksPerSecond);
        while (machine.Clock < end)
        {
            machine.RunTo(machine.Clock + LisaMachine.ClocksPerSecond);
            machine.Processor.Registers.ProgramCounter.Should().BeInRange(
                MacWorksPlusRom,
                MacWorksPlusRomEnd - 1,
                $"MacWorks Plus waits in its Macintosh ROM ({Seconds(machine):F1} s)");
        }
    }

    /// <summary>
    ///  With Sun Remarketing's 800K drive and its floppy disk controller ROM, MacWorks Plus 1.1h boots from its 400K
    ///  disk, and with MacWorks Plus's 800K installer disk, which holds System 6, put in the drive, the Macintosh
    ///  system starts the Finder.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void MacWorksPlusStartsTheFinderFromAn800KDisk()
    {
        string directory = Path.Join(MacWorksDisks.Directory(), "macworksPlus");
        LisaMachine machine = LisaRoms.CreateMachine(doubleSided: true);
        LisaSonyDrive drive = machine.Bus.Floppy.Drive;
        drive.Insert(DiskCopyImage.Load(File.ReadAllBytes(Path.Join(directory, "macworksplus_boot_1.1H.dc42"))));

        bool ejected = false;
        while (!ejected && machine.Clock < 60 * LisaMachine.ClocksPerSecond)
        {
            machine.RunTo(machine.Clock + (LisaMachine.ClocksPerSecond / 10));
            ejected = drive.HasEjected;
        }

        ejected.Should().BeTrue("MacWorks Plus ejects its disk once it has loaded");
        drive.TakeEjected();
        DiskCopyImage installer = DiskCopyImage.Load(File.ReadAllBytes(Path.Join(directory, "MacWorks Plus Install Disk 1.dc42")));
        installer.Sides.Should().Be(2);
        drive.Insert(installer);

        string application = "";
        ulong end = machine.Clock + (60 * LisaMachine.ClocksPerSecond);
        while (application != "Finder" && machine.Clock < end)
        {
            machine.RunTo(machine.Clock + LisaMachine.ClocksPerSecond);
            application = CurrentApplication(machine);
        }

        application.Should().Be("Finder", $"the Finder starts within a minute ({Seconds(machine):F1} s)");
    }

    // Where MacWorks Plus puts the Macintosh Plus ROM and its own patches to it, in the Macintosh's memory.
    private const uint MacWorksPlusRom = 0x40_0000;
    private const uint MacWorksPlusRomEnd = 0x44_0000;

    // The Macintosh's CurApName, a Pascal string at $910 in the Macintosh's memory, which MacWorks maps at 0 in the
    // MMU's current context (a user-mode read).
    private static string CurrentApplication(LisaMachine machine)
    {
        const uint CurApName = 0x910;
        int length = Math.Min((int)machine.Bus.Peek(CurApName, supervisor: false), 31);
        char[] name = new char[length];
        for (int i = 0; i < length; i++)
        {
            name[i] = (char)machine.Bus.Peek(CurApName + 1 + (uint)i, supervisor: false);
        }

        return new string(name);
    }
}
