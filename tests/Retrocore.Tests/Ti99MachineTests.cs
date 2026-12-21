// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  The TI-99/4A machine around <see cref="Ti99Console"/>, with a made-up ROM and GROMs, as no console dumps are in
///  the repository: the ROM set's layouts [5 §24.2.1.2-24.2.1.3], the memory map [3 A.3], the frame's length in
///  processor clocks [22], the sound reaching the host, and power-on.
/// </summary>
[TestClass]
public class Ti99MachineTests
{
    private const ushort Program = 0x0100;

    // RESET's vector (WP >8300, PC >0100), then JMP $ at >0100.
    private static byte[] Rom()
    {
        byte[] rom = new byte[Ti99Bus.RomSize];
        rom[0] = 0x83;
        rom[2] = Program >> 8;
        rom[3] = Program & 0xFF;
        rom[Program] = 0x10;
        rom[Program + 1] = 0xFF;
        return rom;
    }

    // Each GROM's bytes are its number times >40 plus the offset and the offset's high byte.
    private static byte[] Groms(int stride)
    {
        byte[] groms = new byte[Ti99Roms.ConsoleGroms * stride];
        for (int number = 0; number < Ti99Roms.ConsoleGroms; number++)
        {
            for (int offset = 0; offset < Tmc0430.Size; offset++)
            {
                groms[(number * stride) + offset] = (byte)((number * 0x40) + offset + (offset >> 8));
            }
        }

        return groms;
    }

    private static Ti99Machine Machine(Tms9918Model video = Tms9918Model.Tms9918A) =>
        new(new Ti99Roms(Rom(), Groms(Tmc0430.Size)), video);

    private static byte ReadGrom(Ti99Machine machine, ushort address)
    {
        Ti99Bus bus = machine.Console.Bus;
        bus.Write(0x9C02, Cpu.Tms9900.Tms9900BusAccess.None, (ushort)(address & 0xFF00));
        bus.Write(0x9C02, Cpu.Tms9900.Tms9900BusAccess.None, (ushort)(address << 8));
        bus.Read(0x9800, Cpu.Tms9900.Tms9900BusAccess.None, out ushort value);
        return (byte)(value >> 8);
    }

    /// <summary>
    ///  The console GROMs come packed or in their 8 KB slots, each 6 KB at the start of its slot [5 §24.2.1.3]; the
    ///  ROM is 8 KB [5 §24.2.1.2].
    /// </summary>
    [TestMethod]
    public void RomSetTakesPackedOrSlottedGroms()
    {
        foreach (int stride in (int[])[Tmc0430.Size, 0x2000])
        {
            byte[] groms = Groms(stride);
            Ti99Machine machine = new(new Ti99Roms(Rom(), groms));
            foreach (int number in (int[])[0, 1, 2])
            {
                foreach (int offset in (int[])[0x0000, 0x0005, 0x0123, 0x0A5A, 0x1600, 0x17FE, 0x17FF])
                {
                    ReadGrom(machine, (ushort)((number * 0x2000) + offset))
                        .Should().Be(groms[(number * stride) + offset], $"GROM {number} offset >{offset:X4}");
                }
            }
        }

        Action shortRom = () => _ = new Ti99Roms(new byte[0x1000], Groms(Tmc0430.Size));
        shortRom.Should().Throw<ArgumentException>();
        Action oddGroms = () => _ = new Ti99Roms(Rom(), new byte[0x4000]);
        oddGroms.Should().Throw<ArgumentException>();
        Action wrongVideo = () => _ = Machine(Tms9918Model.Tms9928A);
        wrongVideo.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  The first step runs RESET's sequence to the vector's program counter, and a step after that is one
    ///  instruction.
    /// </summary>
    [TestMethod]
    public void StepsRunResetThenInstructions()
    {
        Ti99Machine machine = Machine();
        IMachine host = machine;
        ProcessorExecutionResult reset = host.StepInstruction(128);
        reset.Stop.Should().Be(StepStop.ResetCompleted);
        host.Cpu.ProgramCounter.Should().Be(Program);
        ((IMachineLifecycle)machine).AtResetEntry.Should().BeTrue();

        ProcessorExecutionResult jump = host.StepInstruction(128);
        jump.Stop.Should().Be(StepStop.InstructionRetired);
        jump.Cycles.Should().BeGreaterThan(0UL);
        host.Cpu.ProgramCounter.Should().Be(Program);
        ((IMachineClock)machine).Ticks.Should().Be(reset.Cycles + jump.Cycles);
    }

    /// <summary>
    ///  The memory map [3 A.3]: the ROM and the repeating scratchpad peek as they are, the rest peeks as
    ///  <c>&gt;FF</c>, and only the scratchpad can be poked. A write in the speech or GROM read block reaches the
    ///  write port, since only reads are decoded by A5 there [8, sheet 4].
    /// </summary>
    [TestMethod]
    public void MemoryMapAndPeeks()
    {
        Ti99Machine machine = Machine();
        IMachine host = machine;
        IMemoryInspection memory = machine;
        host.Peek(0x0000).Should().Be(0x83);

        memory.Poke(0x8300, 0x5A);
        host.Peek(0x8000).Should().Be(0x5A);
        host.Peek(0x8300).Should().Be(0x5A);
        memory.CanPoke(0x0000).Should().BeFalse();
        Action rom = () => memory.Poke(0x0000, 1);
        rom.Should().Throw<ArgumentException>();

        host.Peek(0x8800).Should().Be(0xFF);
        host.Peek(0x6000).Should().Be(0xFF);
        host.Peek(0xA000).Should().Be(0xFF);

        host.MemoryAreas[host.MemoryArea(0x8402)].Should().Be(nameof(Ti99MemoryArea.Sound));
        host.MemoryAreas[host.MemoryArea(0x9C02)].Should().Be(nameof(Ti99MemoryArea.GromWrite));
        host.MemoryAreas[host.MemoryArea(0x5FFF)].Should().Be(nameof(Ti99MemoryArea.Dsr));
        host.AreaKind(host.MemoryArea(0x8800)).Should().Be(MemoryKind.Io);
        memory.KindAt(0x6000).Should().Be(MemoryKind.None);
        memory.KindAt(0x2000).Should().Be(MemoryKind.None);
        memory.KindAt(0x83FF).Should().Be(MemoryKind.Ram);
        memory.KindAt(0x9000).Should().Be(MemoryKind.None);
        memory.WriteArea(0x9000).Should().Be(Ti99MemoryArea.SpeechWrite);
        memory.WriteArea(0x9800).Should().Be(Ti99MemoryArea.GromWrite);
        memory.WriteArea(0x9400).Should().Be(Ti99MemoryArea.SpeechWrite);
        memory.WriteArea(0x9C00).Should().Be(Ti99MemoryArea.GromWrite);

        Ti99RecordingCartridge cartridge = new();
        machine.Console.Bus.Cartridge = cartridge;
        host.Peek(0x7000).Should().Be(0xFF);
        cartridge.Cycles.Should().BeEmpty();
        memory.WriteArea(0x8800).Should().Be(Ti99MemoryArea.VideoRead);
        memory.ReadArea(0x9800).Should().Be(Ti99MemoryArea.GromRead);

        Ti99RecordingPort port = new();
        port.Memory[0xA000] = 0x42;
        machine.Console.Bus.IoPort = port;
        machine.Console.Bus.Read(0xA000, Cpu.Tms9900.Tms9900BusAccess.None, out ushort word);
        (word >> 8).Should().Be(0x42);
        port.Cycles.Clear();
        host.Peek(0xA000).Should().Be(0x42, "a peek reaches the port's memory");
        port.Cycles.Should().BeEmpty("a peek is no cycle");
        memory.KindAt(0xA000).Should().Be(MemoryKind.None);
    }

    /// <summary>
    ///  A frame is the video display processor's master clocks over its 10.738635 MHz [22], in the processor's
    ///  3 MHz clocks: about 50,064 for the 9918A's 262 lines and 59,810 for the 9929A's 313.
    /// </summary>
    [TestMethod]
    public void FrameIsCountedInProcessorClocks()
    {
        Machine().Video.CyclesPerFrame.Should().Be(50_064);
        Machine(Tms9918Model.Tms9929A).Video.CyclesPerFrame.Should().Be(59_810);
        Ti99Machine machine = Machine();
        ((IMachine)machine).Video.Should().BeSameAs(machine.Video);
        machine.Video.Width.Should().Be(machine.Console.Bus.Video.Width);
    }

    /// <summary>
    ///  A tone reaches the host's samples at 48 kHz: a tenth of a second's clocks give about 4,800 samples that
    ///  swing.
    /// </summary>
    [TestMethod]
    public void SoundReachesTheSink()
    {
        Ti99Machine machine = Machine();
        SampleRecorder recorder = new();
        IAudioSource audio = machine;
        audio.Attach(recorder);
        machine.Console.Bus.Sound.Write(0x80 | 4);
        machine.Console.Bus.Sound.Write(100 >> 4);
        machine.Console.Bus.Sound.Write(0x90);

        machine.Run((ulong)Ti99Console.ProcessorHz / 10);
        audio.Flush();
        recorder.Values.Count.Should().BeInRange(4_790, 4_810);
        recorder.Spread.Should().BeGreaterThan(0.1f);
    }

    /// <summary>
    ///  Power-on is the console's only reset: RESET reaches the processor, the 9901 and the video display processor,
    ///  and the scratchpad starts clear.
    /// </summary>
    [TestMethod]
    public void PowerOnResets()
    {
        Ti99Machine machine = Machine();
        IMachineLifecycle lifecycle = machine;
        machine.Run(1_000);
        ((IMemoryInspection)machine).Poke(0x8310, 0x77);
        machine.Console.ExternalInterrupt = true;
        machine.Console.Bus.Psi.WriteBit(1, value: true);
        machine.Console.Bus.Psi.InterruptLevel.Should().Be(1);

        lifecycle.Supported.Should().Be(ResetKind.PowerOn);
        Action warm = () => lifecycle.Reset(ResetKind.Warm);
        warm.Should().Throw<NotSupportedException>();

        lifecycle.Reset(ResetKind.PowerOn);
        machine.Console.Bus.Ram.ToArray().Should().HaveCount(Ti99Bus.RamSize).And.AllBeEquivalentTo((byte)0);
        machine.Console.Bus.Psi.InterruptLevel.Should().BeNull();
        ((IMachine)machine).StepInstruction(128).Stop.Should().Be(StepStop.ResetCompleted);
    }
}
