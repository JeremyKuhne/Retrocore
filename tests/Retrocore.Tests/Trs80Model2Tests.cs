// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.Z80;
using Retrocore.Hosting;
using Retrocore.Machines.Trs80;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The Model II: its banked memory, the CTC's mode 2 keyboard interrupt, the clock's NMI, the 6845 and the DMA
///  reading the FD1791, run with a test boot ROM in native Z80 source.
/// </summary>
[TestClass]
public class Trs80Model2Tests
{
    // Sets up mode 2 with the CTC's channel 3 counting keyboard interrupts, maps video RAM and shows READY, and
    // enables the clock. A key's code goes to $4000 and keys are counted at $4002; clock NMIs are counted at $4001.
    private const string TestRom = """
        .cpu Z80
                .org 0
                DI
                JP   Start
                .org $66
        Nmi:    PUSH AF
                IN   A,[$FE]            ; acknowledge the clock
                LD   A,[$4001]
                INC  A
                LD   [$4001],A
                POP  AF
                RETN
                .org $100
        Start:  LD   SP,$8000
                LD   A,$07
                LD   I,A
                IM   2
                XOR  A
                LD   [$4000],A
                LD   [$4001],A
                LD   [$4002],A
                LD   A,$10
                OUT  [$F0],A            ; the CTC's vectors from $10
                LD   A,$C7              ; interrupt, counter, falling edge, constant follows, reset
                OUT  [$F3],A
                LD   A,1
                OUT  [$F3],A
                LD   A,$A1              ; video RAM in, the clock on, bank 1 at $8000
                OUT  [$FF],A
                LD   HL,Ready
                LD   DE,$F800
                LD   BC,5
                LDIR
                EI
        Loop:   JR   Loop
        Key:    PUSH AF
                IN   A,[$FC]
                LD   [$4000],A
                LD   A,[$4002]
                INC  A
                LD   [$4002],A
                POP  AF
                EI
                RETI
        Ready:  .byte "READY"
                .org $716
                .word Key
        """;

    /// <summary>
    ///  The boot ROM's program shows READY, takes the clock's NMI 30 times a second and each key through the CTC in
    ///  mode 2, the daisy chain releasing the CTC at each RETI. The keyboard's first code is the <c>$FF</c> it sends at
    ///  power-on.
    /// </summary>
    [TestMethod]
    public void TestRomTakesKeysAndTheClock()
    {
        Trs80Model2Machine machine = Create(new());
        machine.Run(Trs80Model2Timing.ClockHertz / 10);
        machine.Bus.Video.Displayed(0, 0).Should().Be((byte)'R');
        machine.Bus.Video.Displayed(0, 4).Should().Be((byte)'Y');

        machine.Run(Trs80Model2Timing.ClockHertz);
        byte ticks = machine.Bus.Peek(0x4001);
        ticks.Should().BeInRange(28, 34, "the clock interrupts on every other frame");

        machine.Bus.Keyboard.Type((byte)'A');
        machine.Bus.Keyboard.Type((byte)'B');
        machine.Bus.Keyboard.Type(0x1E);
        machine.Run(Trs80Model2Timing.ClockHertz / 10);
        machine.Bus.Peek(0x4002).Should().Be(4, "the keyboard's $FF at power-on and the three typed");
        machine.Bus.Peek(0x4000).Should().Be(0x1E);
        machine.Bus.Keyboard.IsTyping.Should().BeFalse();
    }

    /// <summary>
    ///  The clock's interrupt is a latch that every other vertical sync sets and reading <c>$FE</c> clears, and port
    ///  <c>$FF</c>'s bit 5 only gates it onto the NMI line (the Model II Technical Reference Manual, the RTC and NMIRQ*
    ///  logic: "The 60/30 Hz RTC signal clocks a high into the output of U16 pin 9 to generate an RTC interrupt (RTC
    ///  INT) signal which is ANDed with ENABLE RTC INT"). So enabling the clock again after an acknowledged tick does
    ///  not interrupt a second time, and a tick that came while it was disabled interrupts when it is enabled.
    ///  Previously, each enable interrupted while the divided sync was high, and TRSDOS 2.0a's clock gained two seconds
    ///  as it started.
    /// </summary>
    [TestMethod]
    public void ClockLatchesEachTick()
    {
        Trs80Model2Bus bus = Create(new()).Bus;
        bus.Out(0xFF, 0x20);
        int ticks = 0;
        while (!bus.NmiRequested && ticks++ < 3 * Trs80Model2Timing.CyclesPerFrame) { bus.Tick(); }
        bus.NmiRequested.Should().BeTrue("the clock ticks every other frame");

        bus.In(0xFE);
        bus.NmiRequested.Should().BeFalse("reading $FE clears the latch");
        bus.Out(0xFF, 0x00);
        bus.Out(0xFF, 0x20);
        bus.NmiRequested.Should().BeFalse("the tick was acknowledged");

        // Three vertical syncs: the second ticks, and the third leaves the divided sync low.
        bus.Out(0xFF, 0x00);
        for (int i = 0; i < 3 * Trs80Model2Timing.CyclesPerFrame; i++) { bus.Tick(); }
        bus.NmiRequested.Should().BeFalse("the clock's interrupt is disabled");
        bus.Out(0xFF, 0x20);
        bus.NmiRequested.Should().BeTrue("the tick that came while it was disabled is latched");
    }

    /// <summary>
    ///  The CPU board adds a wait state to every M1 opcode fetch, and to every memory access while the boot ROM is
    ///  enabled (the Model II Technical Reference Manual, Wait State Generation Logic, page 20). I/O cycles and the
    ///  interrupt acknowledge get none.
    /// </summary>
    [TestMethod]
    public void BoardWaitStates()
    {
        // In the boot ROM: NOP; LD A,[$1000]; LD [$1001],A; OUT [$F9],A, which switches the ROM out. The RAM under
        // it then runs NOP; LD A,[$1000]; LD [$1001],A; NEG; IN A,[$F9].
        byte[] rom = new byte[Trs80Model2Roms.BootSize];
        ReadOnlySpan<byte> code = [0x00, 0x3A, 0x00, 0x10, 0x32, 0x01, 0x10, 0xD3, 0xF9];
        code.CopyTo(rom);
        Trs80Model2Machine machine = new(new(), new Trs80Model2Roms(rom, new byte[Trs80Model2Roms.CharacterGeneratorSize]));
        ReadOnlySpan<byte> ram = [0x00, 0x3A, 0x00, 0x10, 0x32, 0x01, 0x10, 0xED, 0x44, 0xDB, 0xF9];
        for (int index = 0; index < ram.Length; index++) { machine.Bus.Write((ushort)(9 + index), ram[index]); }
        machine.Bus.Write(0x1000, 0x5A);

        int[] expected =
        [
            4 + 1,          // NOP: its fetch
            13 + 4,         // LD A,[nn]: the fetch, two operand reads and the read
            13 + 4,         // LD [nn],A: the fetch, two operand reads and the write
            11 + 2,         // OUT [n],A: the fetch and the operand read, not the output
            4 + 1,          // NOP: its fetch
            13 + 1,         // LD A,[nn]: the fetch only, with the ROM out
            13 + 1,         // LD [nn],A
            8 + 2,          // NEG: both opcode fetches
            11 + 1          // IN A,[n]: the fetch, not the operand read or the input
        ];

        foreach (int cycles in expected)
        {
            ushort pc = machine.Processor.Registers.PC;
            ProcessorExecutionResult result = machine.StepInstruction();
            result.Stop.Should().Be(StepStop.InstructionRetired);
            ((int)result.Cycles).Should().Be(cycles, $"the instruction at ${pc:X4}");
        }

        machine.Bus.BootRomEnabled.Should().BeFalse();
        machine.Bus.Peek(0x1001).Should().Be(0x5A, "the loads and stores ran");
    }

    /// <summary>
    ///  WAIT another caller asserts while the board's wait state holds a fetch stays asserted until that caller
    ///  clears it: the board's own lasts its one T-state.
    /// </summary>
    [TestMethod]
    public void OtherWaitOutlastsTheBoardsWaitState()
    {
        Trs80Model2Machine machine = Create(new());
        machine.StepCycle();
        machine.StepCycle();
        machine.LastCycle.IsStalled.Should().BeTrue("the board's wait state");
        machine.Processor.Signals |= Z80Signals.Wait;
        for (int tState = 0; tState < 3; tState++)
        {
            machine.StepCycle();
            machine.LastCycle.IsStalled.Should().BeTrue("the other WAIT holds the fetch");
        }

        machine.Processor.Signals &= ~Z80Signals.Wait;
        machine.StepCycle();
        machine.LastCycle.IsOpcodeFetch.Should().BeTrue("no second board wait state follows");
    }

    /// <summary>
    ///  The first 32K is always RAM, under the boot ROM until port <c>$F9</c> switches it out; port <c>$FF</c>
    ///  selects the bank at <c>$8000</c> and maps video RAM over its top 2K.
    /// </summary>
    [TestMethod]
    public void MemoryBanks()
    {
        Trs80Model2Bus bus = Create(new() { RamKilobytes = 128 }).Bus;
        bus.Area(0x0000).Should().Be(Trs80Model2MemoryArea.Rom);
        bus.Write(0x0000, 0x55);
        bus.Read(0x0000).Should().Be(0xF3, "the ROM's DI");
        bus.Out(0xF9, 0);
        bus.Read(0x0000).Should().Be(0x55, "the RAM under the ROM");

        bus.Area(0x8000).Should().Be(Trs80Model2MemoryArea.None, "no bank is selected at reset");
        bus.Out(0xFF, 0x01);
        bus.Write(0x8000, 0x11);
        bus.Out(0xFF, 0x02);
        bus.Write(0x8000, 0x22);
        bus.Out(0xFF, 0x01);
        bus.Read(0x8000).Should().Be(0x11);
        bus.Out(0xFF, 0x03);
        bus.Read(0x8000).Should().Be(0x00, "bank 3 is the last 32K of 128K");
        bus.Out(0xFF, 0x04);
        bus.Area(0x8000).Should().Be(Trs80Model2MemoryArea.None, "bank 4 is beyond 128K");
        bus.Out(0xFF, 0x81);
        bus.Area(0xF800).Should().Be(Trs80Model2MemoryArea.Video);
        bus.Area(0xF7FF).Should().Be(Trs80Model2MemoryArea.Ram);
    }

    /// <summary>
    ///  The DMA, ready on the FD1791's DRQ, moves a sector from the controller's data port into memory and
    ///  stops after its block.
    /// </summary>
    /// <param name="variant">The Model II family variant.</param>
    [TestMethod]
    [DataRow(Trs80Model2Variant.Model2)]
    [DataRow(Trs80Model2Variant.Model12)]
    [DataRow(Trs80Model2Variant.Model16)]
    public void DmaReadsASector(Trs80Model2Variant variant)
    {
        Trs80Model2Machine machine = Create(new() { Variant = variant });
        Trs80Model2Bus bus = machine.Bus;
        MediaSpeedPolicy speed = new(new Trs80Model2DebugTarget(machine));
        speed.Apply((MediaSpeed.Fast, MediaSpeed.Fast));
        speed.HasDisk.Should().BeTrue();
        speed.Accelerated.Should().BeFalse();
        FloppyDisk disk = new();
        for (int sector = 1; sector <= 26; sector++)
        {
            byte[] data = new byte[128];
            for (int index = 0; index < data.Length; index++) { data[index] = (byte)((sector * 3) + index); }
            disk.Add(0, 0, new FloppySector(0, 0, (byte)sector, data, doubleDensity: false));
        }

        machine.Drives[0].Insert(disk, "test", "IMD");
        bus.Out(0xEF, 0x4E);
        bus.Disks.SelectedDrive.Should().Be(0);
        bus.Disks.Side.Should().Be(0);
        bus.Disks.DoubleDensity.Should().BeFalse();

        // B (the controller's data port) to A (memory at $2000, counting up), 128 bytes, a byte at each DRQ.
        foreach (byte value in (byte[])[0xC3, 0x79, 0x00, 0x20, 0x7F, 0x00, 0x14, 0x28, 0x85, 0xE7, 0x8A, 0xCF, 0x87])
        {
            bus.Out(0xF8, value);
        }

        bus.Dma.Enabled.Should().BeTrue();
        bus.Out(0xE6, 2);
        bus.Out(0xE4, 0x88);
        speed.Active(tape: false).Should().BeSameAs(machine.Drives[0]);
        speed.Accelerated.Should().BeTrue();
        speed.Set(tape: false, MediaSpeed.Normal);
        speed.Accelerated.Should().BeFalse();
        speed.Set(tape: false, MediaSpeed.Skip);
        speed.Accelerated.Should().BeTrue();
        for (int cycle = 0; cycle < Trs80Model2Timing.ClockHertz && (bus.Disks.IsBusy || bus.Dma.Enabled); cycle++)
        {
            bus.Tick();
        }

        bus.Dma.Enabled.Should().BeFalse("the block ended");
        speed.Active(tape: false).Should().BeNull();
        speed.Accelerated.Should().BeFalse();
        bus.Dma.Counter.Should().Be(127, "the byte counter stops at the length for the last byte (Zilog's Table 11)");
        bus.Read(0x2000).Should().Be(6);
        bus.Read(0x207F).Should().Be(6 + 127);
        bus.Read(0x2080).Should().Be(0);
        (bus.Pio.Read(0) & 0x01).Should().Be(1, "the PIO's port A shows INTRQ");
        bus.In(0xE4).Should().Be(0x00, "success");
    }

    /// <summary>
    ///  A block's end interrupts with the vector the program gave, and when status affects the vector, with bits 1-2
    ///  set to 10, the end of a block, as Zilog's DMA gives them. TRSDOS's DMA test copies memory to video RAM and
    ///  waits for the handler at that vector's entry; with 01, a match's, it stopped at <c>BOOT ERROR DM 23</c>.
    /// </summary>
    /// <param name="interruptControl">
    ///  The interrupt control byte: the end of a block and a vector, with or without status affecting it.
    /// </param>
    /// <param name="expected">The vector the DMA gives.</param>
    [TestMethod]
    [DataRow((byte)0x32, (byte)0xAC)]
    [DataRow((byte)0x12, (byte)0xA8)]
    public void DmaEndOfBlockVector(byte interruptControl, byte expected)
    {
        Trs80Model2Bus bus = Create(new()).Bus;
        for (int index = 0; index < 0x50; index++) { bus.Write((ushort)(0x2100 + index), (byte)(index + 1)); }

        // As TRSDOS's test: A (memory at $2100, counting up) to B (memory at $3000, counting up), $4F, continuous,
        // forced ready, interrupting at the block's end with vector $A8.
        foreach (byte value in (byte[])[
            0xC3, 0x7D, 0x00, 0x21, 0x4F, 0x00, 0x14, 0x10, 0xBD, 0x00, 0x30, interruptControl, 0xA8, 0x92, 0xCF, 0xB3,
            0xAB, 0x87])
        {
            bus.Out(0xF8, value);
        }

        for (int cycle = 0; cycle < 10_000 && bus.Dma.Enabled; cycle++) { bus.Tick(); }

        bus.Dma.Enabled.Should().BeFalse("the block ended");
        bus.Read(0x3000).Should().Be(1);
        bus.Read(0x304F).Should().Be(0x50, "a block moves one byte more than its length");
        bus.Dma.PendingVector.Should().Be(expected);
    }

    /// <summary>
    ///  The PIO's port A shows, in bit 1, that the selected drive's disk has sectors on side 1, following the sectors
    ///  an image adds and formatting replaces.
    /// </summary>
    [TestMethod]
    public void PortAShowsATwoSidedDisk()
    {
        Trs80Model2Machine machine = Create(new());
        Trs80Model2Bus bus = machine.Bus;
        FloppyDisk disk = new();
        disk.Add(0, 0, new FloppySector(0, 0, 1, new byte[128], doubleDensity: false));
        machine.Drives[0].Insert(disk, "test", "IMD");
        bus.Out(0xEF, 0x4E);

        disk.Sides.Should().Be(1);
        (bus.In(0xE0) & 0x02).Should().Be(0);
        FloppySector tooLong = new(3, 1, 1, new byte[16384], doubleDensity: true);
        disk.Invoking(target => target.Add(3, 1, tooLong)).Should().Throw<InvalidDataException>("the sector is longer than a track");
        disk.Sides.Should().Be(1, "the sector that did not fit left side 1 empty");
        disk.Add(1, 1, new FloppySector(1, 1, 1, new byte[256], doubleDensity: true));
        disk.Sides.Should().Be(2);
        (bus.In(0xE0) & 0x02).Should().Be(0x02);
        disk.Format(1, 1, []);
        disk.Sides.Should().Be(1, "formatting left side 1 empty");
        (bus.In(0xE0) & 0x02).Should().Be(0);
        disk.Format(2, 1, [new FloppySector(2, 1, 1, new byte[256], doubleDensity: true)]);
        disk.Sides.Should().Be(2);
        disk.Format(2, 1, [new FloppySector(2, 1, 2, new byte[256], doubleDensity: true)]);
        disk.Sides.Should().Be(2, "reformatting a track on side 1 keeps it");
    }

    /// <summary>
    ///  The PIO's port A shows, in bit 2, that the selected drive's door has opened since the drive was last selected,
    ///  as the Technical Reference Manual's Table 7 gives it: a drive latches it as a disk goes in or comes out, shows
    ///  it while selected, and clears it as it is deselected with a disk in, as Shugart's drives reset their disk
    ///  change line. Writing the select again for the same drive is no deselect, as TRSDOS 1.2 does before each
    ///  access.
    /// </summary>
    [TestMethod]
    public void PortAShowsADiskChange()
    {
        Trs80Model2Machine machine = Create(new());
        Trs80Model2Bus bus = machine.Bus;
        const byte SelectDrive0 = 0xCE;
        const byte SelectDrive1 = 0xCD;
        const byte SelectNone = 0xCF;

        bus.Out(0xEF, SelectDrive0);
        (bus.In(0xE0) & 0x04).Should().Be(0, "no door has opened");
        machine.Drives[1].Eject();
        bus.Out(0xEF, SelectDrive1);
        (bus.In(0xE0) & 0x04).Should().Be(0, "ejecting from an empty drive opens no door");

        machine.Drives[0].Insert(new FloppyDisk(), "first", "IMD");
        (bus.In(0xE0) & 0x04).Should().Be(0, "drive 0 is not selected");
        bus.Out(0xEF, SelectDrive0);
        (bus.In(0xE0) & 0x04).Should().Be(0x04, "a disk went into drive 0 while it was deselected");
        bus.Out(0xEF, SelectDrive0);
        (bus.In(0xE0) & 0x04).Should().Be(0x04, "selecting the same drive again does not deselect it");
        bus.Out(0xEF, SelectNone);
        (bus.In(0xE0) & 0x04).Should().Be(0, "no drive is selected");
        bus.Out(0xEF, SelectDrive0);
        (bus.In(0xE0) & 0x04).Should().Be(0, "deselecting drive 0 with its disk in cleared it");

        machine.Drives[0].Insert(new FloppyDisk(), "second", "IMD");
        (bus.In(0xE0) & 0x04).Should().Be(0x04, "the disk was swapped since drive 0 was last selected");
        bus.Out(0xEF, SelectDrive1);
        bus.Out(0xEF, SelectDrive0);
        (bus.In(0xE0) & 0x04).Should().Be(0);

        machine.Drives[0].Eject();
        bus.Out(0xEF, SelectDrive1);
        bus.Out(0xEF, SelectDrive0);
        (bus.In(0xE0) & 0x04).Should().Be(0x04, "a drive deselected with its door open keeps the latch");
        machine.Drives[0].Insert(new FloppyDisk(), "third", "IMD");
        bus.Out(0xEF, SelectDrive1);
        bus.Out(0xEF, SelectDrive0);
        (bus.In(0xE0) & 0x04).Should().Be(0);

        machine.Drives[1].Insert(new FloppyDisk(), "fourth", "IMD");
        (bus.In(0xE0) & 0x04).Should().Be(0, "only the selected drive's latch is read");
        bus.Out(0xEF, SelectDrive1);
        (bus.In(0xE0) & 0x04).Should().Be(0x04, "drive 1 keeps its own latch");
    }

    /// <summary>
    ///  With the PIO's port A in bit control mode, as LS-DOS 6.3.1 sets it to take the FD1791's INTRQ as an interrupt,
    ///  the PIO reads port A at every T-state, and with it whether the selected drive's disk is two-sided. That costs
    ///  nothing: once it sorted all the disk's tracks each time, which slowed LS-DOS's boot after its welcome screen
    ///  from seconds to minutes.
    /// </summary>
    [TestMethod]
    public void PioWatchingTheControllerDoesNotAllocate()
    {
        Trs80Model2Machine machine = Create(new());
        Trs80Model2Bus bus = machine.Bus;
        FloppyDisk disk = new();
        for (int cylinder = 0; cylinder < 77; cylinder++)
        {
            for (int side = 0; side < 2; side++)
            {
                for (int sector = 1; sector <= 26; sector++)
                {
                    disk.Add(cylinder, side, new FloppySector((byte)cylinder, (byte)side, (byte)sector, new byte[256], doubleDensity: true));
                }
            }
        }

        machine.Drives[0].Insert(disk, "test", "DMK");
        bus.Out(0xEF, 0x4E);

        // Port A in mode 3, bit 0 (INTRQ) an input, its interrupt enabled on bit 0 going high.
        foreach (byte value in (byte[])[0xCF, 0xFF, 0xB7, 0xFE]) { bus.Out(0xE2, value); }
        bus.Pio.Mode(0).Should().Be(3);
        (bus.Pio.Read(0) & 0x02).Should().Be(0x02, "port A's bit 1 shows a two-sided disk");

        void Run()
        {
            for (int cycle = 0; cycle < 10_000; cycle++) { bus.Tick(); }
        }

        Run();
        Allocations.During(Run).Should().Be(0);
    }

    /// <summary>
    ///  Vertical sync copies all rendering state without aliasing the live registers or allocating a new snapshot.
    /// </summary>
    [TestMethod]
    public void VideoRegisterSnapshotIsIndependentAndDoesNotAllocate()
    {
        byte[] font = new byte[0x800];
        for (int index = 0; index < font.Length; index++) { font[index] = (byte)(index * 37); }
        Trs80Model2Video video = new(font);
        for (int index = 0; index < 0x800; index++) { video.Write(index, (byte)index); }

        void Register(int register, byte value)
        {
            video.CrtcWrite(data: false, (byte)register);
            video.CrtcWrite(data: true, value);
        }

        Register(1, 40);
        Register(6, 12);
        Register(9, 11);
        Register(10, 0);
        Register(11, 11);
        Register(12, 7);
        Register(13, 0xF0);
        Register(14, 7);
        Register(15, 0xF1);
        video.WideCharacters = true;
        byte[] expected = new byte[video.Width * video.Height * 4];
        byte[] actual = new byte[expected.Length];
        video.Render(expected, scanned: false);
        while (!video.Tick()) { }
        for (int register = 0; register < 18; register++) { Register(register, 0); }
        video.WideCharacters = false;
        video.Blanked = true;
        video.Write(0x7F0, 0xFF);
        video.Render(actual, scanned: true);
        actual.Should().Equal(expected, "the latched RAM, registers and flags must not alias the live state");

        void Frame()
        {
            for (int cycle = 0; cycle < video.CyclesPerFrame; cycle++) { video.Tick(); }
        }

        Frame();
        long allocated = Allocations.During(Frame);
        Console.WriteLine($"Model II video snapshot: {allocated} bytes/frame");
        allocated.Should().Be(0);
        video.Render(actual, scanned: true);
        video.Render(expected, scanned: false);
        actual.Should().Equal(expected, "the next vertical sync must refresh the reused register snapshot");
    }

    /// <summary>
    ///  LS-DOS 6.3.1 boots from its DMK image with the SDK's version 5 boot ROM: its welcome screen, the date, its
    ///  prompt and a directory listing. The image is <c>M2LSDOS631.dmk</c> in <c>trs80-disks</c> under
    ///  <see cref="ExternalTestData.Root"/>; the test is inconclusive without it.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   By the date prompt LS-DOS has put the PIO's port A in bit control mode, which once made each T-state sort
    ///   the disk's tracks (<see cref="PioWatchingTheControllerDoesNotAllocate"/>). Each step is given the machine's
    ///   own time, so that slowed this test from seconds to minutes without failing it.
    ///  </para>
    /// </remarks>
    [TestMethod]
    public void BootsLsDos()
    {
        string path = Path.Join(ExternalTestData.Root, "trs80-disks", "M2LSDOS631.dmk");
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }

        string roms = Path.Join(AppContext.BaseDirectory, "Inputs", "Trs80");
        byte[] boot = Trs80SdkModules.AssembleModel2Boot(Path.Join(roms, "Model2Boot.asm"), 5).Sections[0].Bytes.ToArray();
        byte[] characters = Trs80SdkModules.AssembleModel2CharacterGenerator(Path.Join(roms, "Model2CharacterGenerator.asm"))
            .Sections[0].Bytes.ToArray();

        Trs80Model2Machine machine = new(new Trs80Model2Configuration(), new Trs80Model2Roms(boot, characters));
        (FloppyDisk disk, string format) = Trs80DiskImage.Read(File.ReadAllBytes(path), ".dmk");
        machine.Drives[0].Insert(disk, "M2LSDOS631.dmk", format);

        ShowsWithin(machine, "W E L C O M E", seconds: 20);
        ShowsWithin(machine, "Date", seconds: 20);
        machine.Bus.Pio.Mode(0).Should().Be(3, "LS-DOS watches the controller's INTRQ through port A");
        Type(machine, "11/14/86\r");
        Type(machine, "\r");
        ShowsWithin(machine, "LS-DOS Ready", seconds: 20);
        Type(machine, "DIR\r");
        ShowsWithin(machine, "FLOPPY/DCT", seconds: 20);
    }

    // Types text a key at a time, then runs a second.
    private static void Type(Trs80Model2Machine machine, string text)
    {
        foreach (char character in text) { machine.Bus.Keyboard.Type((byte)character); }
        for (int ticks = 0; machine.Bus.Keyboard.IsTyping && ticks < 3000; ticks++)
        {
            machine.Run(Trs80Model2Timing.ClockHertz / 60);
        }

        machine.Run(Trs80Model2Timing.ClockHertz);
    }

    // Runs a second at a time until the screen shows the text, for at most some seconds of the machine's time.
    private static void ShowsWithin(Trs80Model2Machine machine, string text, int seconds)
    {
        for (int second = 0; second < seconds && !Text(machine).Contains(text, StringComparison.Ordinal); second++)
        {
            machine.Run(Trs80Model2Timing.ClockHertz);
        }

        Text(machine).Should().Contain(text, $"it shows within {seconds} seconds");
    }

    // The screen as shown, a line to a row, with inverse characters as their plain ones.
    private static string Text(Trs80Model2Machine machine)
    {
        Trs80Model2Video video = machine.Bus.Video;
        return string.Join('\n', Enumerable.Range(0, video.Rows).Select(row => new string([..
            Enumerable.Range(0, video.Columns).Select(column => (char)(video.Displayed(row, column) & 0x7F))])));
    }

    /// <summary>
    ///  The 6845 reads back R12-R17 as the HD6845S does, and keeps only the bits each register has: R12's six, and
    ///  none of the light pen's, which only a strobe latches.
    /// </summary>
    [TestMethod]
    public void CrtcReadsBackAsTheHd6845S()
    {
        Trs80Model2Bus bus = Create(new()).Bus;
        foreach ((int register, byte written, byte read) in new (int, byte, byte)[]
        {
            (1, 80, 0), (9, 9, 0), (12, 0xFF, 0x3F), (13, 0x5A, 0x5A), (14, 0xC1, 0x01), (15, 0x77, 0x77),
            (16, 0x12, 0x00), (17, 0x34, 0x00)
        })
        {
            bus.Out(0xFC, (byte)register);
            bus.Out(0xFD, written);
            bus.In(0xFD).Should().Be(read, "R{0} written ${1:X2}", register, written);
        }

        bus.Video.StartAddress.Should().Be(0x3F5A);
    }

    /// <summary>
    ///  The 6845's registers set the picture: rows, scanlines, the start address and the cursor.
    /// </summary>
    [TestMethod]
    public void CrtcSetsThePicture()
    {
        Trs80Model2Bus bus = Create(new()).Bus;
        Trs80Model2Video video = bus.Video;
        video.Columns.Should().Be(80);
        video.Rows.Should().Be(24);
        video.LinesPerRow.Should().Be(10);
        bus.Out(0xFC, 12);
        bus.Out(0xFD, 0x01);
        bus.Out(0xFC, 13);
        bus.Out(0xFD, 0x00);
        video.StartAddress.Should().Be(0x100);
        bus.Out(0xFC, 14);
        bus.Out(0xFD, 0x01);
        bus.In(0xFD).Should().Be(0x01, "the cursor address reads back");
        bus.Out(0xFF, 0x80);
        bus.Write(0xF900, (byte)'X');
        video.Displayed(0, 0).Should().Be((byte)'X');
    }

    /// <summary>
    ///  A <c>.dsk</c> is read by its contents: JV1 for any whole number of 256-byte sectors, a last track cut short
    ///  included, and JV3 by its sector table, even when its length is whole JV1 tracks.
    /// </summary>
    [TestMethod]
    public void DetectsTheFormatOfADsk()
    {
        Trs80DiskImage.Read(new byte[256], ".dsk").Format.Should().Be("JV1", "one sector is a JV1 track cut short");
        Trs80DiskImage.Read(new byte[2560 + 512], ".dsk").Format.Should().Be("JV1");
        Trs80DiskImage.Read(new byte[2560 * 4], ".dsk").Format.Should().Be("JV1");

        FloppyDisk disk = new();
        for (int sector = 0; sector < 10; sector++)
        {
            disk.Add(0, 0, new FloppySector(0, 0, (byte)sector, new byte[256], doubleDensity: false));
        }

        byte[] jv3 = Jv3Format.Write(disk);
        (FloppyDisk read, string format) = Trs80DiskImage.Read(jv3, ".dsk");
        format.Should().Be("JV3");
        read.Track(0, 0).Should().HaveCount(10);
    }

    // The key's CTC interrupt runs a long loop of NEGs (ED 44) with interrupts off; the clock's NMI handler starts
    // with LD C,L (4D). $4003 is set when the key's handler starts, $4001 counts NMIs and $4004 is set as the key's
    // handler ends with its own RETI.
    private const string NmiRom = """
        .cpu Z80
                .org 0
                DI
                JP   Start
                .org $66
        Nmi:    LD   C,L
                PUSH AF
                IN   A,[$FE]            ; acknowledge the clock
                LD   A,[$4001]
                INC  A
                LD   [$4001],A
                POP  AF
                RETN
                .org $100
        Start:  LD   SP,$8000
                LD   A,$07
                LD   I,A
                IM   2
                XOR  A
                LD   [$4001],A
                LD   [$4003],A
                LD   [$4004],A
                LD   A,$10
                OUT  [$F0],A
                LD   A,$C7
                OUT  [$F3],A
                LD   A,1
                OUT  [$F3],A
                LD   A,$A1              ; video RAM in, the clock on
                OUT  [$FF],A
                EI
        Loop:   JR   Loop
        Key:    LD   A,1
                LD   [$4003],A
                IN   A,[$FC]
                LD   DE,2000
        Negs:   .repeat 16
                NEG
                .endrepeat
                DEC  DE
                LD   A,D
                OR   E
                JR   NZ,Negs
                LD   A,1
                LD   [$4004],A
                EI
                RETI
                .org $716
                .word Key
        """;

    /// <summary>
    ///  The daisy chain sees RETI in the opcodes the Z80 fetches, as the Z80's peripherals watch the data bus during
    ///  opcode fetches. An NMI's response fetches an opcode it ignores, so an NMI taken before an ED-prefixed
    ///  instruction, whose handler starts with $4D, reads as RETI and ends the service of the interrupt it
    ///  interrupted. The chips' manuals describe their decoding that way, but no trace of the chips confirms it
    ///  (docs/Trs80Model3And2.md).
    /// </summary>
    [TestMethod]
    public void NmiDummyFetchCanReadAsReti()
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(NmiRom, "boot.asm"),
            new AssemblyOptions(Z80Isa.Name, 0, Trs80Model2Roms.BootSize));

        result.Diagnostics.Should().BeEmpty();
        Trs80Model2Machine machine = new(
            new Trs80Model2Configuration(),
            new Trs80Model2Roms(result.Sections[0].Bytes.Span, new byte[Trs80Model2Roms.CharacterGeneratorSize]));

        // The keyboard's $FF at power-on runs the handler through first.
        for (int step = 0; step < 100_000 && machine.Bus.Peek(0x4004) == 0; step++) { machine.Run(10); }
        machine.Bus.Peek(0x4004).Should().Be(1, "the power-on code's handler finished");
        machine.Bus.Write(0x4003, 0);
        machine.Bus.Write(0x4004, 0);
        machine.Bus.Keyboard.Type((byte)'A');
        for (int step = 0; step < 100_000 && machine.Bus.Peek(0x4003) == 0; step++) { machine.Run(10); }
        machine.Bus.Peek(0x4003).Should().Be(1, "the key's handler started");
        machine.Bus.Ctc.InService.Should().BeTrue("the CTC is in service while its handler runs");

        byte ticks = machine.Bus.Peek(0x4001);
        for (int step = 0; step < 1_000_000 && machine.Bus.Peek(0x4001) == ticks; step++) { machine.Run(1); }
        machine.Bus.Peek(0x4001).Should().NotBe(ticks, "the clock's NMI came");
        machine.Bus.Peek(0x4004).Should().Be(0, "the key's handler has not reached its RETI");
        machine.Bus.Ctc.InService.Should().BeFalse("the NMI's ignored fetch of ED and its handler's 4D read as RETI");
    }

    /// <summary>
    ///  IMD images read their sectors, compressed and deleted records among them.
    /// </summary>
    [TestMethod]
    public void ReadsImd()
    {
        List<byte> image = [.. "IMD 1.18: test\r\n"u8, 0x1A];
        image.AddRange([3, 0, 0, 2, 1, 1, 2]);
        image.Add(1);
        image.AddRange(Enumerable.Range(0, 256).Select(index => (byte)index));
        image.AddRange([4, 0xE5]);
        (FloppyDisk disk, string format) = Trs80DiskImage.Read([.. image], ".dsk");
        format.Should().Be("IMD");
        IReadOnlyList<FloppySector> sectors = disk.Track(0, 0);
        sectors.Should().HaveCount(2);
        sectors[0].DoubleDensity.Should().BeTrue();
        sectors[0].Data[255].Should().Be(255);
        sectors[1].Sector.Should().Be(2);
        sectors[1].Data.ToArray().Should().AllSatisfy(value => value.Should().Be(0xE5));
        sectors[1].DataAddressMark.Should().Be(0xF8, "record 4 is compressed deleted data");
    }

    /// <summary>
    ///  DMK images read each ID mark the track's table points to, and the data field after it, with a CRC error when
    ///  the data field's stored CRC does not match.
    /// </summary>
    [TestMethod]
    public void ReadsDmk()
    {
        const int Length = 0x200;
        byte[] image = new byte[16 + Length];
        image[1] = 1;
        image[2] = Length & 0xFF;
        image[3] = Length >> 8;
        image[4] = 0x10;
        int track = 16;
        image[track] = 0x80;
        image[track + 1] = 0x80;
        int id = track + 0x80;
        image[id] = 0xFE;
        image[id + 1] = 0;
        image[id + 2] = 0;
        image[id + 3] = 7;
        image[id + 4] = 1;
        int data = id + 7 + 22;
        image[data] = 0xFB;
        for (int index = 0; index < 256; index++) { image[data + 1 + index] = (byte)(255 - index); }

        // CRC-CCITT over the three A1 sync bytes, the mark and the data, high byte first.
        ushort crc = 0xFFFF;
        foreach (byte value in (byte[])[0xA1, 0xA1, 0xA1, .. image.AsSpan(data, 257)])
        {
            crc ^= (ushort)(value << 8);
            for (int bit = 0; bit < 8; bit++)
            {
                crc = (crc & 0x8000) != 0 ? (ushort)((crc << 1) ^ 0x1021) : (ushort)(crc << 1);
            }
        }

        image[data + 257] = (byte)(crc >> 8);
        image[data + 258] = (byte)crc;
        (FloppyDisk disk, string format) = Trs80DiskImage.Read(image, ".dmk");
        format.Should().Be("DMK");
        FloppySector sector = disk.Track(0, 0).Should().ContainSingle().Subject;
        sector.Sector.Should().Be(7);
        sector.DoubleDensity.Should().BeTrue();
        sector.Data[0].Should().Be(255);
        sector.Data[255].Should().Be(0);
        sector.CrcError.Should().BeFalse();

        image[data + 100] ^= 0x01;
        Trs80DiskImage.Read(image, ".dmk").Disk.Track(0, 0).Single().CrcError.Should().BeTrue("a data byte no longer matches the CRC");
    }

    /// <summary>
    ///  Creates a Model II with a test boot ROM and a blank character generator.
    /// </summary>
    /// <param name="configuration">The machine's configuration.</param>
    /// <returns>The machine, not yet reset.</returns>
    internal static Trs80Model2Machine Create(Trs80Model2Configuration configuration)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(TestRom, "boot.asm"),
            new AssemblyOptions(Z80Isa.Name, 0, Trs80Model2Roms.BootSize));

        result.Diagnostics.Should().BeEmpty();
        byte[] font = new byte[Trs80Model2Roms.CharacterGeneratorSize];
        return new(configuration, new Trs80Model2Roms(result.Sections[0].Bytes.Span, font));
    }
}
