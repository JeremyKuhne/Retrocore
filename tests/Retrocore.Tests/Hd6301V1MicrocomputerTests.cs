// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Perf;

namespace Retrocore.Tests;

/// <summary>
///  The HD6301V1 microcomputer where it differs from the MC6801, as Hitachi's HD6301/HD6303 Series Handbook (1989)
///  describes it.
/// </summary>
[TestClass]
public class Hd6301V1MicrocomputerTests
{
    /// <summary>
    ///  The 4K ROM answers $F000-$FFFF, and only a ROM of that size, or none, is taken.
    /// </summary>
    [TestMethod]
    public void MapsFourKilobytesOfRom()
    {
        // LDAA $F000; LDAB $F7FF
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, _) = Create([0xB6, 0xF0, 0x00, 0xF6, 0xF7, 0xFF, 0x20, 0xFE]);
        Run(mcu, 2);
        mcu.Registers.A.Should().Be(0xB6);
        mcu.Registers.B.Should().Be(0xE7);

        Action small = () => _ = new M6801Microcomputer<RamBus, M6801TestPins>(
            new RamBus(new byte[0x10000]), new M6801TestPins(), new byte[0x800], M6800Model.Hd6301V1);

        small.Should().Throw<ArgumentException>();
        Action notAMicrocomputer = () => _ = new M6801Microcomputer<RamBus, M6801TestPins>(
            new RamBus(new byte[0x10000]), new M6801TestPins(), [], M6800Model.Mc6800);

        notAMicrocomputer.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  A double-byte store sets the counter to its value, and a store of the high byte alone to $FFF8.
    /// </summary>
    [TestMethod]
    public void CounterTakesADoubleByteStore()
    {
        // LDX #$5AF3; STX $09; LDX $09: the next instruction reads the high byte three cycles after the low one's write.
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, _) = Create([0xCE, 0x5A, 0xF3, 0xDF, 0x09, 0xDE, 0x09, 0x20, 0xFE]);
        Run(mcu, 2);
        mcu.Counter.Should().Be(0x5AF3);
        Run(mcu, 1);
        mcu.Registers.X.Should().Be(0x5AF5);

        // LDAA #$5A; STAA $09
        (mcu, _) = Create([0x86, 0x5A, 0x97, 0x09, 0x20, 0xFE]);
        Run(mcu, 2);
        mcu.Counter.Should().Be(0xFFF8);

        // LDX #$0000; STX $09: a zero that is stored, not counted to, is no overflow.
        (mcu, _) = Create([0xCE, 0x00, 0x00, 0xDF, 0x09, 0x20, 0xFE]);
        Run(mcu, 2);
        mcu.Counter.Should().Be(0);
        mcu.Peek(0x08).Should().Be(0);
    }

    /// <summary>
    ///  Mode 4 is mode 2, and mode 1 has the whole of $F000-$FFFF outside and port 1 on the address bus.
    /// </summary>
    /// <param name="mode">The mode.</param>
    /// <param name="port1">What a read of $02 gives: port 1, or the memory there.</param>
    [TestMethod]
    [DataRow(1, 0x77)]
    [DataRow(2, 0x5A)]
    [DataRow(4, 0x5A)]
    public void ExpandedModesRunFromOutside(int mode, int port1)
    {
        byte[] memory = new byte[0x10000];

        // LDAA $02; LDAB #$20; STAB $03; STAB $4080; BRA *
        byte[] program = [0x96, 0x02, 0xC6, 0x20, 0xD7, 0x03, 0xF7, 0x40, 0x80, 0x20, 0xFE];
        program.CopyTo(memory, 0xF000);
        memory[0x02] = 0x77;
        memory[0xFFFE] = 0xF0;
        M6801TestPins pins = new();
        pins.Inputs[1] = 0x5A;
        pins.Inputs[2] = (byte)mode;
        M6801Microcomputer<RamBus, M6801TestPins> mcu = new(
            new RamBus(memory), pins, new byte[0x1000], M6800Model.Hd6301V1);

        mcu.Reset();
        Run(mcu, 5);
        mcu.Mode.Should().Be(mode);
        mcu.Registers.A.Should().Be((byte)port1);
        memory[0x4080].Should().Be(0x20);
        mcu.Registers.PC.Should().Be(0xF009);
    }

    /// <summary>
    ///  The unused bits of port 3's control register read as 1s, and the rate and mode control register as $FF.
    /// </summary>
    [TestMethod]
    public void UnusedBitsReadAsOnes()
    {
        // LDAA $0F; LDAB $10
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, _) = Create([0x96, 0x0F, 0xD6, 0x10, 0x20, 0xFE]);
        Run(mcu, 2);
        mcu.Registers.A.Should().Be(0x27);
        mcu.Registers.B.Should().Be(0xFF);
    }

    /// <summary>
    ///  The overflow flag sets when the counter reaches $0000, not at $FFFF.
    /// </summary>
    [TestMethod]
    public void OverflowSetsAtZero()
    {
        // STAA $09; NOP...
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, _) = Create([0x97, 0x09, .. Enumerable.Repeat((byte)0x01, 20)]);
        Run(mcu, 1);
        while (mcu.Counter != 0xFFFF) { mcu.StepCycle(); }
        (mcu.Peek(0x08) & 0x20).Should().Be(0);
        mcu.StepCycle();
        mcu.Counter.Should().Be(0);
        (mcu.Peek(0x08) & 0x20).Should().Be(0x20);
    }

    /// <summary>
    ///  The compare is held off in the cycle that writes the compare register's high byte and the one after it.
    /// </summary>
    /// <param name="offset">How far after the high byte's write the counter reaches the value.</param>
    /// <param name="matches">Whether the output compare flag sets.</param>
    [TestMethod]
    [DataRow(1, false)]
    [DataRow(2, true)]
    public void CompareWaitsForTheLowByte(int offset, bool matches)
    {
        // LDX #value; STX $0B: the high byte's write is cycle 6 of the two.
        (M6801Microcomputer<RamBus, M6801TestPins> probe, _) = Create([0xCE, 0x00, 0x00, 0xDF, 0x0B, 0x20, 0xFE]);
        for (int cycle = 0; cycle < 6; cycle++) { probe.StepCycle(); }
        int value = probe.Counter + offset;

        (M6801Microcomputer<RamBus, M6801TestPins> mcu, _) = Create(
            [0xCE, (byte)(value >> 8), (byte)value, 0xDF, 0x0B, 0x20, 0xFE]);

        for (int cycle = 0; cycle < 20; cycle++) { mcu.StepCycle(); }
        ((mcu.Peek(0x08) & 0x40) != 0).Should().Be(matches);
    }

    /// <summary>
    ///  An opcode fetched from the registers, or from an address mode 7 leaves unused, takes the TRAP vector; one from
    ///  RAM runs.
    /// </summary>
    /// <param name="address">Where the program jumps.</param>
    /// <param name="traps">Whether it traps.</param>
    [TestMethod]
    [DataRow(0x0002, true)]
    [DataRow(0x0040, true)]
    [DataRow(0x4000, true)]
    [DataRow(0x0090, false)]
    [DataRow(0xF100, false)]
    public void FetchesOutsideMemoryTrap(int address, bool traps)
    {
        // LDS #$00FF; JMP address
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, _) = Create(
            [0x8E, 0x00, 0xFF, 0x7E, (byte)(address >> 8), (byte)address], trap: 0xF200);

        mcu.Ram[0x10] = 0x01;
        Run(mcu, 3);
        mcu.Registers.PC.Should().Be(traps ? (ushort)0xF200 : (ushort)(address + 1));
        if (traps)
        {
            ((mcu.Peek(0xFE) << 8) | mcu.Peek(0xFF)).Should().Be(address, "TRAP stacks the opcode's own address");
        }
    }

    /// <summary>
    ///  The timer goes on through SLP, and its interrupt ends it.
    /// </summary>
    [TestMethod]
    public void TimerEndsSleep()
    {
        // LDS #$00FF; LDAA #$08; STAA $08; LDX #$0100; STX $0B; CLI; SLP
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, _) = Create(
            [0x8E, 0x00, 0xFF, 0x86, 0x08, 0x97, 0x08, 0xCE, 0x01, 0x00, 0xDF, 0x0B, 0x0E, 0x1A, 0x01, 0x20, 0xFE],
            compare: 0xF300);

        Run(mcu, 6);
        mcu.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        mcu.Processor.IsSleeping.Should().BeTrue();
        while (mcu.Processor.IsSleeping && mcu.Counter < 0x200) { mcu.StepCycle(); }
        mcu.Counter.Should().BeInRange(0x100, 0x102);
        while (mcu.Registers.PC != 0xF300 && mcu.Counter < 0x200) { mcu.StepCycle(); }
        mcu.Registers.PC.Should().Be(0xF300);
    }

    private static void Run(M6801Microcomputer<RamBus, M6801TestPins> mcu, int instructions)
    {
        for (int index = 0; index < instructions; index++) { mcu.StepInstruction(); }
    }

    // A program at $F000 in mode 7, reset and about to run. $F100, $F200 and $F300 hold NOPs, and $F7FF an $E7.
    private static (M6801Microcomputer<RamBus, M6801TestPins> Mcu, M6801TestPins Pins) Create(
        byte[] program,
        int trap = 0,
        int compare = 0)
    {
        byte[] rom = new byte[M6801Microcomputer<RamBus, M6801TestPins>.Hd6301V1RomSize];
        Array.Fill(rom, (byte)0x01);
        program.CopyTo(rom, 0);
        rom[0x7FF] = 0xE7;
        SetVector(0xFFFE, 0xF000);
        SetVector(0xFFEE, trap);
        SetVector(0xFFF4, compare);
        M6801TestPins pins = new();
        pins.Inputs[2] = 0x07;
        M6801Microcomputer<RamBus, M6801TestPins> mcu = new(new RamBus(new byte[0x10000]), pins, rom, M6800Model.Hd6301V1);
        mcu.Reset();
        mcu.StepInstruction();
        mcu.Registers.PC.Should().Be(0xF000);
        return (mcu, pins);

        void SetVector(int vector, int address)
        {
            rom[vector - 0xF000] = (byte)(address >> 8);
            rom[vector - 0xF000 + 1] = (byte)address;
        }
    }
}
