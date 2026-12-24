// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using AwesomeAssertions.Equivalency;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Chips;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  A IIe's state captured and restored: running on from a restore repeats the run from the capture, cycle for cycle,
///  with a Disk II and a Mockingboard busy and the disk's motor running fast or spinning down; a restore refuses once
///  a medium or a card has changed; and a disk's fast boot leaves the machine as a paced one does.
/// </summary>
/// <remarks>
///  <para>
///   The media speed is the host's: a fast disk runs the same cycles unpaced, and <see cref="Apple2DebugTarget"/>'s
///   <c>Accelerated</c> is its fast disk setting while a Disk II's motor turns. The motor, and the countdown that
///   stops it a second after it is switched off, are the card's, and are captured. The emulated IIe has no cassette,
///   so there is no tape to skip.
///  </para>
/// </remarks>
[TestClass]
public sealed class Apple2MachineStateTests
{
    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    // The boot sector, which the boot ROM loads at $0800 and enters at $0801 after each sector it reads. The first
    // time, it starts the Mockingboard's timer 1 running free with its interrupt enabled, the 6502's interrupts off, and
    // has the left sound chip play a tone, noise and an envelope, and the right one another tone. Each time, it counts
    // timer 1's underflows, takes a key, starts and reads the paddle timers, clicks the speaker, writes the count of
    // sectors read to auxiliary memory and to the language card's bank 1, and has the boot ROM read the next sector.
    // Every 32 sectors it switches the motor off and waits more than the second it takes to stop, then boots again.
    private const string BootSector = """
        Reads = $0280
        Ticks = $0281
        Key = $0282
        Paddle = $0283
        Count = $0284
        Copy = $0285
                .org $0800
                .byte 1                     ; the boot ROM reads one sector
                SEI
                INC Reads
                LDA Reads
                CMP #1
                BNE Again
                LDA #$40
                STA $C40B                   ; the Mockingboard's timer 1 runs free
                LDA #$C0
                STA $C40E                   ; with its interrupt enabled
                LDA #$00
                STA $C404
                LDA #$10
                STA $C405                   ; from $1000
                LDA #$FF
                STA $C403                   ; port A drives the left sound chip's bus
                STA $C483                   ; and the right one's
                LDA #$07
                STA $C402                   ; and port B their control lines
                STA $C482
                LDY #0
        Sound:  LDX Tones,Y                 ; 0 for the left VIA, $80 for the right
                LDA Tones+1,Y
                STA $C401,X
                LDA #7
                STA $C400,X                 ; latch the register's address
                LDA #4
                STA $C400,X
                LDA Tones+2,Y
                STA $C401,X
                LDA #6
                STA $C400,X                 ; write the register
                LDA #4
                STA $C400,X
                INY
                INY
                INY
                CPY #45
                BNE Sound
        Again:  LDA $C40D
                AND #$40
                BEQ Keys
                LDA $C404                   ; reading the counter clears timer 1's flag
                INC Ticks
        Keys:   LDA $C000
                BPL Paddles
                STA Key
                BIT $C010
        Paddles: LDA $C070                  ; start the paddle timers
                LDA $C064
                STA Paddle
                LDA $C030                   ; click the speaker
                LDA Reads
                STA $C005                   ; write auxiliary memory
                STA Copy
                STA $C004
                LDX $C08B
                LDX $C08B                   ; read and write the language card's bank 1
                STA $D000
                LDX $C082                   ; read the ROM again
                AND #$1F
                BNE Read
                LDA $C0E8                   ; motor off
                LDA #0
                STA Count
        Wait:   NOP
                NOP
                NOP
                NOP
                NOP
                NOP
                NOP
                NOP
                DEY
                BNE Wait
                DEC Count
                BNE Wait
                JMP $C600                   ; boot again
        Read:   AND #$0F
                STA $3D                     ; the next sector
                LDA #$20
                STA $27                     ; into $2000
                LDX #$60
                JMP $C65C
        ; Which VIA, register and value. Left: tone on A, noise on B, a repeating envelope on C's tone. Right: another
        ; tone on A.
        Tones:  .byte 0, 7, $2A, 0, 8, $0F, 0, 9, $0F, 0, 10, $10, 0, 0, $40, 0, 4, $33, 0, 6, $07, 0, 11, $20
                .byte 0, 12, 0, 0, 13, $0A, 0, 1, 0, $80, 7, $3E, $80, 8, $0C, $80, 0, $71, $80, 1, 0
        """;

    private const int Cycles = 3_000_000;

    /// <summary>
    ///  Captured mid-read, while the switched-off motor spins down, or once it has stopped, with keys queued, the
    ///  paddle timers running, and the Mockingboard's timer and sound chips running with its interrupt held, the
    ///  machine runs on from a restore just as it ran on from the capture: every cycle's bus activity, acceleration,
    ///  interrupt line and, while the host listens, both sound chips' output, past the motor stopping or starting and
    ///  the next boot, and then both memories, the frame and the registers. The capture does not bring the
    ///  Mockingboard's lazy timing up to the clock. A restore puts back the Mockingboard's state field for
    ///  field, and, before running on, what the run and the host changed since the capture: the soft switches, the
    ///  language card and its banks, auxiliary memory, the speaker, the paddle timers, the keys, the Mockingboard's
    ///  timer, flags and interrupt line, and the video's cells. Restored again, it runs on at once the same.
    /// </summary>
    /// <param name="moment">When the state is captured: mid-read, spinning down or stopped.</param>
    /// <param name="listening">
    ///  Whether the host reads the sound chips' output every cycle, as an audio sink does.
    /// </param>
    [TestMethod]
    [DataRow("reading", false)]
    [DataRow("reading", true)]
    [DataRow("spinning down", false)]
    [DataRow("stopped", true)]
    public void RunningOnFromARestoreRepeatsTheRun(string moment, bool listening)
    {
        (Apple2Machine machine, Apple2DebugTarget target) = Active();
        Run(machine, () => machine.Bus.Peek(0x0280) >= 3);
        switch (moment)
        {
            case "reading":
                machine.Run(12_345);
                machine.Bus.Peek(0x0280).Should().BeLessThan(32);
                target.Accelerated.Should().BeTrue("the motor turns");
                break;
            case "spinning down":
                // The motor is switched off at the 32nd read, and turns on for a second after.
                Run(machine, () => machine.Bus.Peek(0x0280) == 32);
                machine.Run(300_001);
                target.Accelerated.Should().BeTrue("the switched-off motor still turns");
                break;
            case "stopped":
                Run(machine, () => machine.Bus.Peek(0x0280) == 32);
                machine.Run(1_150_001);
                machine.Bus.Peek(0x0280).Should().Be(32, "the wait after the motor is switched off goes on");
                target.Accelerated.Should().BeFalse("the motor has stopped");
                break;
        }

        IKeyboard keyboard = machine;
        foreach (char key in "AB") { keyboard.Type(key); }
        machine.Bus.Read(0xC070);
        if (listening) { _ = machine.Bus.Mockingboard.Left; }
        bool accelerated = target.Accelerated;
        MachineState state = machine.Capture();
        Mockingboard.Snapshot board = machine.Bus.Mockingboard.CaptureState();
        state.Ticks.Should().Be(machine.Bus.CycleCount);
        var atCapture = Observe(machine);
        atCapture.Paddle.Should().BeTrue("the paddle timers run");
        atCapture.Interrupt.Should().BeTrue("timer 1's interrupt is held, the 6502's off");
        var first = Record(machine, target, listening);

        first.Accelerations.Should().BeGreaterThan(0);
        first.Main[0x0281].Should().NotBe(atCapture.Main[0x0281], "timer 1 ran out and was counted");
        if (moment == "reading")
        {
            first.Main[0x0282].Should().Be((byte)('B' | 0x80), "the queued keys went in");
        }
        else
        {
            first.Main[0x0280].Should().BeGreaterThan(32, "the disk booted again");
            first.Accelerations.Should().BeLessThan(Cycles, "the motor was stopped for part of the run");
        }

        // The host shows graphics for a frame, which the video scans into its cells.
        machine.Bus.Write(0xC050, 0);
        machine.Run(17_030);

        // Then it turns on 80 columns, switches in and writes both language card bank 1s and auxiliary memory, sets
        // the speaker to the other level, types keys, restarts the Mockingboard's timer 1 with its interrupt off and
        // sets the left sound chip's tone, leaving its control lines at latch, none of which the capture had. The
        // paddle timers the capture had running have run out.
        machine.Bus.Write(0xC00D, 0);
        machine.Bus.Read(0xC08B);
        machine.Bus.Read(0xC08B);
        machine.Bus.Write(0xD000, 0x55);
        machine.Bus.Write(0xC009, 0);
        machine.Bus.Write(0xD000, 0x66);
        machine.Bus.Write(0xC008, 0);
        machine.Bus.Write(0xC005, 0);
        machine.Bus.Write(0x0285, 0x55);
        machine.Bus.Write(0xC004, 0);
        if (machine.Bus.Speaker == atCapture.Speaker) { machine.Bus.Read(0xC030); }
        foreach (char key in "XYZ") { keyboard.Type(key); }
        machine.Bus.Write(0xC40E, 0x7F);
        machine.Bus.Write(0xC405, 0x20);
        foreach ((byte control, byte value) in ((byte, byte)[])[(7, 0), (4, 0), (6, 0x99), (4, 0), (7, 0)])
        {
            machine.Bus.Write(0xC401, value);
            machine.Bus.Write(0xC400, control);
        }

        var changed = Observe(machine);
        changed.Switches.Should().NotBe(atCapture.Switches);
        changed.Read.Should().NotBe(atCapture.Read);
        changed.Speaker.Should().NotBe(atCapture.Speaker);
        changed.Paddle.Should().BeFalse();
        changed.Keys.Should().NotBe(atCapture.Keys);
        changed.Main.Should().NotEqual(atCapture.Main);
        changed.Auxiliary.Should().NotEqual(atCapture.Auxiliary);
        changed.Timer.Should().NotBe(atCapture.Timer);
        changed.Flags.Should().NotBe(atCapture.Flags);
        changed.Interrupt.Should().BeFalse();
        changed.Frame.Should().NotEqual(atCapture.Frame);

        machine.Restore(state);
        machine.Bus.CycleCount.Should().Be(state.Ticks);
        machine.Bus.Mockingboard.CaptureState().Should().BeEquivalentTo(board, FieldForField);
        target.Accelerated.Should().Be(accelerated, "the restore puts the motor back");
        Observe(machine).Should().BeEquivalentTo(atCapture, ArraysAtOnce, "the restore puts back what changed since the capture");
        Record(machine, target, listening).Should().BeEquivalentTo(first, ArraysAtOnce);

        // Restored again and run on at once, before anything brings the Mockingboard's VIAs up to the clock.
        machine.Restore(state);
        machine.Bus.Mockingboard.CaptureState().Should().BeEquivalentTo(board, FieldForField);
        Record(machine, target, listening).Should().BeEquivalentTo(first, ArraysAtOnce);
    }

    /// <summary>
    ///  A state restores only on the machine it came from.
    /// </summary>
    [TestMethod]
    public void RestoreRefusesAnotherMachinesState()
    {
        (Apple2Machine machine, _) = Active();
        (Apple2Machine other, _) = Active();
        machine.Invoking(target => target.Restore(other.Capture())).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A restore refuses once a disk has been swapped, ejected, reinserted, written or write-protected, a disk has
    ///  gone into an empty drive, the block device has been write-protected, a card has been put in or taken out or a
    ///  Disk II card's firmware has changed, and leaves the registers and memory as they were.
    /// </summary>
    /// <param name="change">The change.</param>
    [TestMethod]
    [DataRow("swap")]
    [DataRow("eject")]
    [DataRow("reinsert")]
    [DataRow("insert")]
    [DataRow("protect")]
    [DataRow("write")]
    [DataRow("blocks")]
    [DataRow("card")]
    [DataRow("mockingboard")]
    [DataRow("firmware")]
    public void RestoreRefusesAChangedMediumOrCard(string change)
    {
        MemoryBlockDevice blocks = new(new byte[512 * 280]);
        (Apple2Machine machine, _) = Active(blocks);
        machine.Run(100_000);
        MachineState state = machine.Capture();
        machine.Run(1_000);
        WozDisk disk = machine.Drives[0].Disk ?? throw new AssertFailedException("No disk in drive 1.");
        switch (change)
        {
            case "swap":
                machine.Drives[0].Insert(Disk(), "other", "DSK");
                break;
            case "eject":
                machine.Drives[0].Eject();
                break;
            case "reinsert":
                machine.Drives[0].Insert(machine.Drives[0].Eject() ?? disk, "boot", "DSK");
                break;
            case "insert":
                machine.Drives[1].Insert(Disk(), "other", "DSK");
                break;
            case "protect":
                disk.IsWriteProtected = true;
                break;
            case "write":
                disk.WriteBit(quarterTrack: 0, position: 0, transition: true);
                break;
            case "blocks":
                blocks.IsWriteProtected = !blocks.IsWriteProtected;
                break;
            case "card":
                machine.Bus.InstallDiskII(slot: 5, Firmware());
                break;
            case "firmware":
                machine.Bus.DiskII.SetFirmware(Firmware());
                break;
            case "mockingboard":
                machine.Bus.RemoveMockingboard();
                break;
        }

        ProcessorRegisters registers = machine.Processor.Registers;
        byte[] main = machine.Bus.MainMemory.ToArray();
        byte[] auxiliary = machine.Bus.AuxiliaryMemory.ToArray();
        string named = change switch
        {
            "insert" => "*Drive 2*",
            "blocks" => "*Retrocore Block Controller*",
            "card" or "firmware" or "mockingboard" => "*card*",
            _ => "*Drive 1*"
        };

        machine.Invoking(target => target.Restore(state)).Should().Throw<InvalidOperationException>().WithMessage(named);

        machine.Processor.Registers.Should().Be(registers);
        machine.Bus.MainMemory.ToArray().Should().Equal(main);
        machine.Bus.AuxiliaryMemory.ToArray().Should().Equal(auxiliary);
    }

    /// <summary>
    ///  A IIe with a card whose state is not captured yet, or a II Plus, refuses to capture.
    /// </summary>
    [TestMethod]
    public void CaptureRefusesWhatItDoesNotCaptureYet()
    {
        (Apple2Machine mouse, _) = Active();
        mouse.Bus.InstallMouse(slot: 2);
        mouse.Invoking(machine => machine.Capture()).Should().Throw<NotSupportedException>().WithMessage("*mouse*");

        Apple2Machine plus = new(Apple2Model.IIPlus, SdkModules.BuildRoms(Apple2Model.IIPlus, s_inputs));
        plus.Invoking(machine => machine.Capture()).Should().Throw<NotSupportedException>().WithMessage("*II Plus*");
    }

    /// <summary>
    ///  A disk's fast boot, run in slices as a debug session's unpaced launch runs it, and a paced boot, run a
    ///  cycle at a time with the fast disk off, leave the machine the same at the same cycle, and a state captured
    ///  there restores to run on the same. The machine has no Mockingboard, which a capture needs no more than a
    ///  restore.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A state belongs to the machine that captured it, so two machines are compared by what they show and by
    ///   running on. A session boots a disk image the same way at either speed, only waiting between its steps when
    ///   paced.
    ///  </para>
    /// </remarks>
    [TestMethod]
    public void AFastBootLeavesTheMachineAsAPacedOne()
    {
        var fast = Boot(fastDisk: true);
        var paced = Boot(fastDisk: false);
        paced.Should().BeEquivalentTo(fast);

        static (byte[] Main, byte[] Auxiliary, byte[] Frame, ProcessorRegisters Registers, ulong BusHash) Boot(bool fastDisk)
        {
            (Apple2Machine machine, Apple2DebugTarget target) = Active(mockingboard: false);
            target.FastDisk = fastDisk;
            Apple2DebugTarget debug = target;
            const ulong Booted = 4_000_000;
            if (fastDisk)
            {
                int[] slices = [4096, 1000, 2731, 17];
                for (int index = 0; machine.Bus.CycleCount + 4096 < Booted; index++)
                {
                    debug.RunCycles(slices[index % slices.Length]);
                }
            }

            while (machine.Bus.CycleCount < Booted) { debug.StepCycle(); }
            machine.Bus.Peek(0x0280).Should().BeGreaterThan(3, "the disk booted and reads on");
            // The run on is compared with the fast disk on in both, as Accelerated is the host's.
            target.FastDisk = true;
            MachineState state = machine.Capture();
            var run = Record(machine, target, listening: false);
            machine.Restore(state);
            Record(machine, target, listening: false).Should().BeEquivalentTo(run, ArraysAtOnce, "the restored state runs on the same");
            return (run.Main, run.Auxiliary, run.Frame, run.Registers, run.BusHash);
        }
    }

    // Compares the memories and the frame whole, and byte by byte only to say where they differ.
    private static EquivalencyOptions<T> ArraysAtOnce<T>(EquivalencyOptions<T> options)
    {
        return options.Using<byte[]>(context => Compare(context.Subject, context.Expectation)).WhenTypeIs<byte[]>();

        static void Compare(byte[] actual, byte[] expected)
        {
            if (!actual.AsSpan().SequenceEqual(expected)) { actual.Should().Equal(expected); }
        }
    }

    // Compares the Mockingboard's snapshots, and the chips' within them, field for field, internal fields included.
    private static EquivalencyOptions<Mockingboard.Snapshot> FieldForField(
        EquivalencyOptions<Mockingboard.Snapshot> options)
    {
        options.IncludingInternalFields();
        options.ComparingByMembers<Mockingboard.Snapshot>();
        options.ComparingByMembers<Via6522.State>();
        options.ComparingByMembers<Ay38910.Snapshot>();
        return options;
    }

    // An enhanced IIe with a Disk II in slot 6 booting the boot sector's disk, and a Mockingboard in slot 4.
    private static (Apple2Machine Machine, Apple2DebugTarget Target) Active(IBlockDevice? blocks = null, bool mockingboard = true)
    {
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, SdkModules.BuildRoms(Apple2Model.IIeEnhanced, s_inputs), blocks);
        machine.Bus.InstallDiskII(slot: 6, Firmware());
        if (mockingboard) { machine.Bus.InstallMockingboard(); }
        machine.Drives[0].Insert(Disk(), "boot", "DSK");
        machine.Reset();
        return (machine, new Apple2DebugTarget(machine, Apple2Model.IIeEnhanced));
    }

    // Runs on, hashing every cycle's bus activity, whether the run is accelerated, the interrupt line and the 6502's
    // signals, and, while the host listens, both sound chips' output, then takes both memories, the frame and the
    // registers, and, while the host listens, the sound chips' output at the end.
    private static (ulong BusHash, long Accelerations, byte[] Main, byte[] Auxiliary, byte[] Frame, ProcessorRegisters Registers,
        ulong CycleCount, float Left, float Right) Record(Apple2Machine machine, Apple2DebugTarget target, bool listening)
    {
        ulong hash = 14695981039346656037;
        long accelerations = 0;
        for (int cycle = 0; cycle < Cycles; cycle++)
        {
            machine.StepCycle();
            ProcessorCycle last = machine.LastCycle;
            bool accelerated = target.Accelerated;
            if (accelerated) { accelerations++; }
            ulong activity = (accelerated ? 1UL << 40 : 0)
                | (machine.Bus.Mockingboard.InterruptRequested ? 1UL << 41 : 0)
                | ((ulong)machine.Processor.Signals << 48)
                | ((ulong)last.Address << 16)
                | ((ulong)last.Value << 8)
                | (ulong)last.Operation;

            hash = (hash ^ activity) * 1099511628211;
            if (listening)
            {
                ulong sound = ((ulong)(uint)BitConverter.SingleToInt32Bits(machine.Bus.Mockingboard.Left) << 32)
                    | (uint)BitConverter.SingleToInt32Bits(machine.Bus.Mockingboard.Right);

                hash = (hash ^ sound) * 1099511628211;
            }
        }

        byte[] frame = new byte[Apple2Video.Width * Apple2Video.Height * 4];
        machine.Bus.Video.RenderScannedBitmap(frame);
        return (
            hash,
            accelerations,
            machine.Bus.MainMemory.ToArray(),
            machine.Bus.AuxiliaryMemory.ToArray(),
            frame,
            machine.Processor.Registers,
            machine.Bus.CycleCount,
            listening ? machine.Bus.Mockingboard.Left : 0,
            listening ? machine.Bus.Mockingboard.Right : 0);
    }

    // What a restore puts back that the run or the host may have changed: the soft switches, the language card, the
    // speaker, both memories with their language card banks, whether a paddle timer runs, the keys, the Mockingboard's
    // timer 1, interrupt flags and interrupt line, and the frame as the video scanned it.
    private static (Apple2Switches Switches, bool Read, bool Write, bool Bank2, bool Speaker, byte[] Main, byte[] Auxiliary,
        bool Paddle, int Keys, byte Timer, byte Flags, bool Interrupt, byte[] Frame) Observe(Apple2Machine machine)
    {
        byte[] frame = new byte[Apple2Video.Width * Apple2Video.Height * 4];
        machine.Bus.Video.RenderScannedBitmap(frame);
        byte[] main = new byte[0x10000];
        byte[] auxiliary = new byte[0x10000];
        machine.Bus.CopyPhysicalRam(auxiliary: false, main);
        machine.Bus.CopyPhysicalRam(auxiliary: true, auxiliary);
        return (
            machine.Bus.Switches,
            machine.Bus.LanguageCardRead,
            machine.Bus.LanguageCardWrite,
            machine.Bus.LanguageCardBank2,
            machine.Bus.Speaker,
            main,
            auxiliary,
            (machine.Bus.Peek(0xC064) & 0x80) != 0,
            machine.Bus.KeysWaiting,
            machine.Bus.Peek(0xC404),
            machine.Bus.Peek(0xC40D),
            machine.Bus.Mockingboard.InterruptRequested,
            frame);
    }

    private static void Run(Apple2Machine machine, Func<bool> done)
    {
        ulong limit = machine.Bus.CycleCount + 50_000_000;
        while (!done())
        {
            machine.Bus.CycleCount.Should().BeLessThan(limit);
            machine.Run(1_000);
        }
    }

    // A 16-sector disk whose track 0 sector 0 is the boot sector, and whose other sectors count up.
    private static WozDisk Disk()
    {
        byte[] image = new byte[35 * 16 * 256];
        for (int index = 0; index < image.Length; index++) { image[index] = (byte)((index >> 8) + index); }
        AssemblyOptions options = new(ProcessorVariant.Mos6502, origin: 0x0800, imageSize: 256);
        AssemblyResult result = new Assembler.Assembler().Assemble(new AssemblySource(BootSector, "boot.asm"), options);
        result.Diagnostics.Should().BeEmpty(string.Join("; ", result.Diagnostics.Select(diagnostic => diagnostic.Message)));
        result.Sections[0].Bytes.Span.CopyTo(image);
        WozDisk disk = SectorDiskConverter.Convert(image, proDosOrder: false);
        disk.IsWriteProtected = false;
        return disk;
    }

    private static DiskIIFirmware Firmware() => SdkModules.BuildDiskII(sectors: 16, s_inputs);
}
