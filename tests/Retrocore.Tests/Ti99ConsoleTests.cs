// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  The TI-99/4A console's chips running together: clocks and interrupts as the documents give them [2 §2.5] [3 A.5]
///  [8, sheets 1-3] [22], numbered as in <c>docs/Ti99.md</c>, with what they leave open taken as
///  <see cref="Ti99Console"/>'s remarks read it.
/// </summary>
[TestClass]
public class Ti99ConsoleTests
{
    private const ushort Program = 0x0100;
    private const ushort InterruptHandler = 0x0200;
    private const ushort LoadHandler = 0x0300;

    /// <summary>
    ///  A console ROM: RESET's vector (WP <c>&gt;8300</c>, PC <c>&gt;0100</c>) and level 1's (WP <c>&gt;83C0</c>, PC
    ///  <c>&gt;0200</c>) [1 §2.1]; at <c>&gt;0100</c> <c>LIMI 2</c> then <c>JMP $</c>, and <c>JMP $</c> at
    ///  <c>&gt;0200</c> and <c>&gt;0300</c>.
    /// </summary>
    /// <returns>The ROM.</returns>
    internal static byte[] Rom()
    {
        byte[] rom = new byte[Ti99Bus.RomSize];
        Word(rom, 0x0000, 0x8300);
        Word(rom, 0x0002, Program);
        Word(rom, 0x0004, 0x83C0);
        Word(rom, 0x0006, InterruptHandler);
        Word(rom, Program, 0x0300);
        Word(rom, Program + 2, 0x0002);
        Word(rom, Program + 4, 0x10FF);
        Word(rom, InterruptHandler, 0x10FF);
        Word(rom, LoadHandler, 0x10FF);
        return rom;
    }

    private static void Word(byte[] rom, int address, ushort value)
    {
        rom[address] = (byte)(value >> 8);
        rom[address + 1] = (byte)value;
    }

    private static Ti99Console Console() => new(Rom(), []);

    private static ushort RunUntil(Ti99Console console, Func<bool> done, ulong limit)
    {
        ulong end = console.Processor.Clocks + limit;
        while (!done() && console.Processor.Clocks < end)
        {
            console.Step();
        }

        done().Should().BeTrue();
        return console.Processor.Registers.ProgramCounter;
    }

    /// <summary>
    ///  The chips catch up with the processor within an instruction: a CRU transfer's bits come two clocks apart, and a
    ///  word written to a card's registers after the waits of the cycles before it [57].
    /// </summary>
    [TestMethod]
    public void ChipsAreReachedAtTheirClockWithinAnInstruction()
    {
        // LDCR R0,3; SETO @>5FF0; JMP $.
        byte[] rom = Rom();
        Word(rom, Program, 0x30C0);
        Word(rom, Program + 2, 0x0720);
        Word(rom, Program + 4, 0x5FF0);
        Word(rom, Program + 6, 0x10FF);
        Ti99RecordingPort port = new();
        Ti99Console console = new(rom, []);
        console.Bus.IoPort = port;
        console.Step();
        console.Bus.Write(0x8318, access: default, 0x1000);
        long start = port.Advanced;
        console.Step();

        // Fetch, decoding, R0, four cycles, R12 and one more are 18 clocks; a bit moves in its cycle's second.
        port.AccessClocks.Should().Equal(start + 19, start + 21, start + 23);
        (port.Advanced - start).Should().Be(26);

        // Fetch, decoding, two cycles, the address and one more are 12 clocks, the read 6 and a cycle 2; the bytes come in
        // the write's sixth clock at the latest.
        port.AccessClocks.Clear();
        start = port.Advanced;
        console.Step();
        port.AccessClocks.Should().Equal(start + 24, start + 24);
        (port.Advanced - start).Should().Be(26);
    }

    /// <summary>
    ///  The VDP's INT reaches the 9901's INT2 [8, sheet 1], and the 9901's request reaches the processor at level 1
    ///  [3 A.5] [8, sheet 2], which takes it once its mask allows.
    /// </summary>
    [TestMethod]
    public void VideoInterruptIsTakenAtLevelOne()
    {
        Ti99Console console = Console();
        console.Bus.Video.WriteControl(0x20);
        console.Bus.Video.WriteControl(0x81);
        console.Bus.Psi.WriteBit(2, value: true);

        RunUntil(console, () => console.Processor.Registers.ProgramCounter == InterruptHandler, 100_000);
        console.Bus.Video.InterruptRequest.Should().BeTrue();
        console.Bus.Psi.InterruptLevel.Should().Be(2);
        console.Processor.InterruptLevel.Should().Be(1);
        console.Processor.Registers.WorkspacePointer.Should().Be(0x83C0);
    }

    /// <summary>
    ///  With the 9901's INT2 masked, the VDP's frame flag reaches nothing.
    /// </summary>
    [TestMethod]
    public void MaskedVideoInterruptIsNotTaken()
    {
        Ti99Console console = Console();
        console.Bus.Video.WriteControl(0x20);
        console.Bus.Video.WriteControl(0x81);

        console.Run(100_000);
        console.Bus.Video.InterruptRequest.Should().BeTrue();
        console.Processor.InterruptLevel.Should().BeNull();
        console.Processor.Registers.ProgramCounter.Should().Be((ushort)(Program + 4));
    }

    /// <summary>
    ///  EXTINT from the I/O port is the 9901's INT1 [3 A.5] [8, sheet 3]. RESET masks it again [2 §2.6], but the
    ///  line stays low.
    /// </summary>
    [TestMethod]
    public void ExternalInterruptIsIntOne()
    {
        Ti99Console console = Console();
        console.Bus.Psi.WriteBit(1, value: true);
        console.ExternalInterrupt = true;
        console.Step();
        console.Bus.Psi.InterruptLevel.Should().Be(1);
        console.Processor.InterruptLevel.Should().Be(1);

        console.Reset();
        console.Bus.Psi.InterruptLevel.Should().BeNull();
        console.Bus.Psi.WriteBit(1, value: true);
        console.Bus.Psi.InterruptLevel.Should().Be(1);

        console.ExternalInterrupt = false;
        console.Bus.Psi.InterruptLevel.Should().BeNull();
    }

    /// <summary>
    ///  The 9901 counts the processor's clock, decrementing once each 64 [2 §2.5]: a clock of 100 interrupts at
    ///  level 3 after 6,400 clocks, which the processor sees at level 1.
    /// </summary>
    [TestMethod]
    public void TimerCountsProcessorClocks()
    {
        Ti99Console console = Console();
        console.Step();
        Tms9901 psi = console.Bus.Psi;
        psi.WriteBit(0, value: true);
        for (int bit = 0; bit < 14; bit++)
        {
            psi.WriteBit(bit + 1, (100 >> bit & 1) != 0);
        }

        psi.WriteBit(0, value: false);
        psi.WriteBit(Tms9901.ClockLevel, value: true);
        ulong start = console.Processor.Clocks;

        console.Run(6_300);
        psi.InterruptLevel.Should().BeNull();
        RunUntil(console, () => psi.InterruptLevel is not null, 200);
        psi.InterruptLevel.Should().Be(Tms9901.ClockLevel);
        (console.Processor.Clocks - start).Should().BeInRange(6_400, 6_500);

        console.Step();
        console.Processor.InterruptLevel.Should().Be(1);
    }

    /// <summary>
    ///  The VDP runs from its own crystal, 10.738635 MHz [22] [8, sheet 1], so a frame of 262 lines of 342 dots,
    ///  two master clocks each, takes about 50,064 processor clocks at 3 MHz.
    /// </summary>
    [TestMethod]
    public void VideoFramesFollowTheirOwnCrystal()
    {
        Ti99Console console = Console();
        Tms9918 video = console.Bus.Video;
        RunUntil(console, () => video.Frames == 1, 100_000);
        ulong first = console.Processor.Clocks;
        RunUntil(console, () => video.Frames == 11, 1_000_000);

        double perFrame = (console.Processor.Clocks - first) / 10.0;
        double expected = video.ClocksPerFrame * (double)Ti99Console.ProcessorHz / Ti99Console.VideoHz;
        perFrame.Should().BeApproximately(expected, 3);
        expected.Should().BeApproximately(50_064, 1);
    }

    /// <summary>
    ///  The sound chip's clock is the VDP's CPUCLK, its master clock over 3 [8, sheet 1] [22], which the chip divides
    ///  by 16 [12]: a tone of period N changes its output every 48N master clocks.
    /// </summary>
    [TestMethod]
    public void SoundStepsEveryFortyEightMasterClocks()
    {
        Ti99Console console = Console();
        Sn76489 sound = console.Bus.Sound;
        sound.Write(0x80 | 4);
        sound.Write(100 >> 4);
        sound.Write(0x90);

        int changes = 0;
        float last = sound.Output;
        ulong end = console.Processor.Clocks + 134_100;
        while (console.Processor.Clocks < end)
        {
            console.Step();
            if (sound.Output != last)
            {
                changes++;
                last = sound.Output;
            }
        }

        // 134,100 processor clocks are about 480,017 master clocks: 10,000 steps of the chip, so 100 changes.
        changes.Should().BeInRange(99, 101);
    }

    /// <summary>
    ///  The port's audio plays on through an instruction whose cycle a peripheral holds with READY, as a disk card
    ///  behind the speech module can for many of its samples: a square wave that turns every 1,500 clocks is heard to
    ///  turn through a 30,000-clock wait.
    /// </summary>
    [TestMethod]
    public void ThePortsAudioPlaysThroughALongWait()
    {
        Ti99Console console = Console();
        Ti99RecordingPort port = new()
        {
            ReadyClocks = 30_000,
            AudioAt = clocks => clocks / 1_500 % 2 == 0 ? 0.5f : -0.5f,
        };

        console.Bus.IoPort = port;
        CollectingAudioSink sink = new();
        console.Audio.Sink = sink;

        ulong before = console.Processor.Clocks;
        console.Step();
        console.Audio.Flush();

        port.Advanced.Should().Be((long)(console.Processor.Clocks - before)).And.BeGreaterThan(30_000);
        int turns = 0;
        for (int i = 2; i < sink.Samples.Length; i += 2)
        {
            turns += sink.Samples[i] > 0 != sink.Samples[i - 2] > 0 ? 1 : 0;
        }

        turns.Should().BeInRange(19, 21);
    }

    /// <summary>
    ///  LOAD from the I/O port [3 A.2] takes the vector at <c>&gt;FFFC</c> [1 §2.1] [3 A.5], here in the memory
    ///  expansion's block on the 8-bit side.
    /// </summary>
    [TestMethod]
    public void LoadTakesTheVectorAtFFFC()
    {
        Ti99Console console = Console();
        Ti99RecordingPort port = new();
        port.Memory[0xFFFC] = 0x83;
        port.Memory[0xFFFD] = 0xA0;
        port.Memory[0xFFFE] = LoadHandler >> 8;
        port.Memory[0xFFFF] = LoadHandler & 0xFF;
        console.Bus.IoPort = port;
        console.Run(100);

        console.Load();
        RunUntil(console, () => console.Processor.Registers.ProgramCounter == LoadHandler, 200);
        console.Processor.Registers.WorkspacePointer.Should().Be(0x83A0);
    }
}
