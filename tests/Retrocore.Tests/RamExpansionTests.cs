// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Media.Commodore;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Commodore's RAM expansion units on the 64 and the 128, against the units' user's guides, <em>Mapping the
///  Commodore 128</em> and the 8726R1's <em>Technical Reference Documentation</em>, what test programs measured on real
///  units, Commodore's own test programs for the 1764 and the 1700, and BASIC 7's STASH, FETCH and SWAP.
/// </summary>
[TestClass]
public sealed class RamExpansionTests
{
    // The command register: execute, at once, then the four types.
    private const byte Stash = 0x90;
    private const byte Fetch = 0x91;
    private const byte Swap = 0x92;
    private const byte Verify = 0x93;
    private const byte AutoLoad = 0x20;

    /// <summary>
    ///  Reset leaves what <em>Mapping</em> gives, bits that are not there read 1, and the size bit tells a 1700.
    /// </summary>
    /// <param name="kilobytes">The unit's RAM.</param>
    /// <param name="model">Its number.</param>
    /// <param name="status">Its status after a reset.</param>
    [TestMethod]
    [DataRow(128, 1700, 0x00)]
    [DataRow(256, 1764, 0x10)]
    [DataRow(512, 1750, 0x10)]
    public void ResetSetsTheRegisters(int kilobytes, int model, int status)
    {
        CommodoreRamExpansion unit = new(kilobytes);
        unit.Model.Should().Be(model);
        for (int register = 1; register <= 10; register++) { unit.Write(register, 0x65); }
        unit.Reset();
        Enumerable.Range(0, 12).Select(register => unit.Read(register)).Should().Equal(
            (byte)status, 0x10, 0, 0, 0, 0, 0xF8, 0xFF, 0xFF, 0x1F, 0x3F, 0xFF);

        unit.Write(6, 0xFF);
        unit.Write(9, 0xFF);
        unit.Write(0xA, 0xFF);
        (unit.Read(6), unit.Read(9), unit.Read(0xA)).Should().Be(((byte)0xFF, (byte)0xFF, (byte)0xFF));
    }

    /// <summary>
    ///  Each type of transfer moves what it says, a byte a cycle or for an exchange one every two, and leaves the addresses
    ///  past its block and the length 1.
    /// </summary>
    [TestMethod]
    public void EachTypeMovesItsBlock()
    {
        CommodoreRamExpansion unit = new(512);
        RamExpansionMemory memory = new();
        for (int offset = 0; offset < 300; offset++) { memory.Bytes[0x2000 + offset] = (byte)(offset * 7); }
        Set(unit, 0x2000, 0x3_FFF0, 300);
        Run(unit, memory, Stash).Should().Be(300);
        unit.Ram.Slice(0x3_FFF0, 300).SequenceEqual(memory.Bytes.AsSpan(0x2000, 300)).Should().BeTrue();
        State(unit).Should().Be((0x2000 + 300, 0x3_FFF0 + 300, 1));
        unit.Read(1).Should().Be(0x10, "the execute bit clears as the command begins");
        unit.Read(0, sideEffects: false).Should().Be(0x50);
        unit.Read(0).Should().Be(0x50, "a debugger's read cleared nothing");
        unit.Read(0).Should().Be(0x10);

        Set(unit, 0x4000, 0x3_FFF0, 300);
        Run(unit, memory, Fetch).Should().Be(300);
        memory.Bytes.AsSpan(0x4000, 300).SequenceEqual(memory.Bytes.AsSpan(0x2000, 300)).Should().BeTrue();

        memory.Bytes.AsSpan(0x4000, 300).Fill(0xAA);
        Set(unit, 0x4000, 0x3_FFF0, 300);
        Run(unit, memory, Swap).Should().Be(600);
        unit.Ram.Slice(0x3_FFF0, 300).IndexOfAnyExcept((byte)0xAA).Should().Be(-1);
        memory.Bytes.AsSpan(0x4000, 300).SequenceEqual(memory.Bytes.AsSpan(0x2000, 300)).Should().BeTrue();
    }

    /// <summary>
    ///  A comparison stops a cycle after the byte that differs, its addresses one past it and its length less the bytes
    ///  up to it but never under 1, with the fault set. The end of the block is set too when that was the last byte,
    ///  which ends it at once, or the last but one with the last the same, as QuickReuTest has it: the technical
    ///  reference (2.3.6) doesn't ask that the last be the same.
    /// </summary>
    [TestMethod]
    public void AComparisonStopsAtTheByteThatDiffers()
    {
        CommodoreRamExpansion unit = new(256);
        RamExpansionMemory memory = new();
        unit.Ram.Clear();
        Set(unit, 0x1000, 0, 0x100);
        Run(unit, memory, Verify).Should().Be(0x100);
        unit.Read(0).Should().Be(0x50);

        memory.Bytes[0x1042] = 1;
        Set(unit, 0x1000, 0, 0x100);
        Run(unit, memory, Verify).Should().Be(0x44);
        unit.Read(0).Should().Be(0x30);
        State(unit).Should().Be((0x1043, 0x43, 0x100 - 0x43));

        // One on the last byte leaves the length at 1, as the end of a block does, and so does one on the byte before.
        memory.Bytes[0x1042] = 0;
        memory.Bytes[0x10FF] = 1;
        Set(unit, 0x1000, 0, 0x100);
        Run(unit, memory, Verify).Should().Be(0x100);
        State(unit).Should().Be((0x1100, 0x100, 1));
        unit.Read(0).Should().Be(0x70);

        memory.Bytes[0x10FE] = 1;
        Set(unit, 0x1000, 0, 0x100);
        Run(unit, memory, Verify).Should().Be(0x100);
        State(unit).Should().Be((0x10FF, 0xFF, 1));
        unit.Read(0).Should().Be(0x30, "the last byte differs too");

        memory.Bytes[0x10FF] = 0;
        Set(unit, 0x1000, 0, 0x100);
        Run(unit, memory, Verify).Should().Be(0x100);
        State(unit).Should().Be((0x10FF, 0xFF, 1));
        unit.Read(0).Should().Be(0x70, "the last byte is the same");
        memory.Bytes[0x10FE] = 0;
        memory.Bytes[0x1042] = 1;

        // With bit 5 the registers come back, so where it stopped is lost.
        Set(unit, 0x1000, 0, 0x100);
        Run(unit, memory, Verify | AutoLoad);
        State(unit).Should().Be((0x1000, 0, 0x100));
    }

    /// <summary>
    ///  The computer's address goes round its 64K, the expansion's from bank 7 to bank 0, or on a 1700 from bank 1, and
    ///  a length of 0 is 64K.
    /// </summary>
    /// <param name="kilobytes">The unit's RAM.</param>
    /// <param name="last">Its last bank.</param>
    [TestMethod]
    [DataRow(128, 1)]
    [DataRow(512, 7)]
    public void TheAddressesGoRound(int kilobytes, int last)
    {
        CommodoreRamExpansion unit = new(kilobytes);
        RamExpansionMemory memory = new();
        for (int offset = 0; offset < 0x10000; offset++)
        {
            memory.Bytes[offset] = (byte)(offset ^ (offset >> 8) ^ 0x5A);
        }

        Set(unit, 0xFF00, (last << 16) | 0xFE00, 0);
        Run(unit, memory, Stash).Should().Be(0x10000);
        State(unit).Should().Be((0xFF00, 0xFE00, 1));
        unit.Ram[(last << 16) | 0xFF00].Should().Be(memory.Bytes[0]);
        unit.Ram[0].Should().Be(memory.Bytes[0x100]);
    }

    /// <summary>
    ///  Only a 1700's bank 1 goes round to bank 0; its other banks, which repeat those two, go on to the next.
    /// </summary>
    [TestMethod]
    public void A1700sBanksRepeat()
    {
        CommodoreRamExpansion unit = new(128);
        RamExpansionMemory memory = new();
        memory.Bytes[0x2000] = 0x11;
        memory.Bytes[0x2001] = 0x22;
        Set(unit, 0x2000, 0x2_FFFF, 2);
        Run(unit, memory, Stash);
        State(unit).Should().Be((0x2002, 0x3_0001, 1));
        (unit.Ram[0xFFFF], unit.Ram[0x1_0000]).Should().Be(((byte)0x11, (byte)0x22));
    }

    /// <summary>
    ///  A 1764's banks 4 to 7 have no RAM: a read finds the byte last written, or the one after the last transfer's to
    ///  the computer, which the controller fetched, as VICE's <c>floatingbus</c> programs measured on one.
    /// </summary>
    [TestMethod]
    public void A1764sUpperBanksFloat()
    {
        CommodoreRamExpansion unit = new(256);
        RamExpansionMemory memory = new();
        unit.Ram[0x100] = 0x33;
        unit.Ram[0x101] = 0x44;
        memory.Bytes[0x2000] = 0x55;
        Transfer(Stash, 0x2000, 0x4_0100);
        Transfer(Fetch, 0x3000, 0x7_0000);
        memory.Bytes[0x3000].Should().Be(0x55);
        unit.Ram[0x100].Should().Be(0x33, "nothing took the byte");

        Transfer(Fetch, 0x3000, 0x100);
        memory.Bytes[0x3000].Should().Be(0x33);
        Transfer(Fetch, 0x3000, 0x4_0100);
        memory.Bytes[0x3000].Should().Be(0x44);

        // The address goes on from bank 3 into them, not round.
        Set(unit, 0x2000, 0x3_FFFF, 1);
        Run(unit, memory, Stash);
        State(unit).Expansion.Should().Be(0x4_0000);

        void Transfer(byte command, int computer, int expansion)
        {
            Set(unit, computer, expansion, 1);
            Run(unit, memory, command);
        }
    }

    /// <summary>
    ///  The RAM powers up as VICE's <c>raminitpattern</c> notes for a real 1764.
    /// </summary>
    [TestMethod]
    public void TheRamPowersUpInAPattern()
    {
        CommodoreRamExpansion unit = new(256);
        unit.Ram[..8].ToArray().Should().Equal(0xFF, 0, 0, 0xFF, 0xFF, 0, 0, 0xFF);
        unit.Ram.Slice(0x2_0000, 8).ToArray().Should().Equal(0, 0xFF, 0xFF, 0, 0, 0xFF, 0xFF, 0);
    }

    /// <summary>
    ///  A write to one byte of an address or the length brings back the other byte last written, and the bank is by
    ///  itself (the technical reference, 3.2).
    /// </summary>
    [TestMethod]
    public void AWriteBringsBackTheOtherByte()
    {
        CommodoreRamExpansion unit = new(512);
        RamExpansionMemory memory = new();
        Set(unit, 0x1080, 0x2_3080, 0x180);
        Run(unit, memory, Stash);
        State(unit).Should().Be((0x1200, 0x2_3200, 1));
        unit.Write(2, 0x40);
        unit.Write(4, 0x50);
        unit.Write(7, 0x60);
        State(unit).Should().Be((0x1040, 0x2_3050, 0x160));

        Set(unit, 0x1080, 0x2_FF80, 0x180);
        Run(unit, memory, Stash);
        State(unit).Should().Be((0x1200, 0x3_0100, 1));
        unit.Write(3, 0x77);
        unit.Write(5, 0x66);
        unit.Write(8, 0x55);
        State(unit).Should().Be((0x7780, 0x3_6680, 0x5580));
    }

    /// <summary>
    ///  In the three cycles BA is low before the VIC-II takes the bus the controller goes on but gets no further, as
    ///  VICE's <c>reutiming2</c> programs measured: a read is done again, a write is done and repeated, and an exchange
    ///  does both its cycles again.
    /// </summary>
    /// <param name="command">The command.</param>
    /// <param name="before">The cycles before BA falls.</param>
    /// <param name="length">The block's length.</param>
    /// <param name="cycles">The cycles it takes, those of BA low included.</param>
    /// <param name="last">Which byte the last access of BA's three cycles was to, from 0, or -1 for none.</param>
    [TestMethod]
    [DataRow(Stash, 4, 8, 11, 4)]
    [DataRow(Stash, 7, 8, 11, 7)]
    [DataRow(Fetch, 4, 8, 10, 4)]
    [DataRow(Fetch, 7, 8, 11, -1)]
    [DataRow(Swap, 4, 4, 10, 2)]
    [DataRow(Swap, 5, 4, 12, 2)]
    [DataRow(Swap, 6, 4, 8, 3)]
    [DataRow(Stash, 0, 8, 11, -1)]
    [DataRow(Fetch, 0, 8, 11, 0)]
    [DataRow(Swap, 0, 4, 11, -1)]
    public void TheVideoChipsRequestHoldsTheBlock(int command, int before, int length, int cycles, int last)
    {
        CommodoreRamExpansion unit = new(512);
        RamExpansionMemory memory = new();
        for (int offset = 0; offset < length; offset++)
        {
            memory.Bytes[0x2000 + offset] = (byte)(0x10 + offset);
            unit.Ram[offset] = (byte)(0x80 + offset);
        }

        Set(unit, 0x2000, 0, length);
        unit.Write(1, (byte)command);
        int took = 0;
        int accessed = -1;
        while (unit.HasBus)
        {
            bool low = took >= before && took < before + 3;
            memory.LastAddress = -1;
            unit.StepCycle(memory, low ? took - before + 1 : 0);
            took++;
            if (low && memory.LastAddress >= 0) { accessed = memory.LastAddress - 0x2000; }
        }

        (took, accessed).Should().Be((cycles, last));
        State(unit).Should().Be((0x2000 + length, length, 1));
        for (int offset = 0; offset < length; offset++)
        {
            byte computer = (byte)(command == Stash ? 0x10 + offset : 0x80 + offset);
            byte expansion = (byte)(command == Fetch ? 0x80 + offset : 0x10 + offset);
            (memory.Bytes[0x2000 + offset], unit.Ram[offset]).Should().Be((computer, expansion), $"byte {offset}");
        }
    }

    /// <summary>
    ///  Eight sprites take 18 of a line's 63 cycles from a transfer to the 64, as VICE's <c>spritetiming</c> measured,
    ///  and 19 from one to the unit, but one fewer in the line where sprite 0's DMA starts.
    /// </summary>
    /// <param name="command">The command.</param>
    /// <param name="cycles">What a line leaves it.</param>
    /// <param name="first">What the sprites' first line leaves it.</param>
    [TestMethod]
    [DataRow(Fetch, 45, 46)]
    [DataRow(Stash, 44, 45)]
    public void SpritesTakeCycles(int command, int cycles, int first)
    {
        CommodoreRamExpansion unit = new(512);
        C64Machine machine = new(C64MachineTests.Roms(), VicIIModel.Mos6569, ramExpansion: unit);
        C64MachineTests.RunToReady(machine);
        C64Bus bus = machine.Bus;
        bus.Load(0xC000, [0x78, 0xA9, (byte)command, 0x8D, 0x01, 0xDF, 0x4C, 0x06, 0xC0]);
        for (int sprite = 0; sprite < 8; sprite++) { bus.Write((ushort)(0xD001 + (2 * sprite)), 20); }
        bus.Write(0xD015, 0xFF);
        Set(unit, 0x4000, 0, 0x4000);
        machine.Bus.Vic.LinesPerFrame.Should().Be(312);
        while (bus.Vic.Line != 300) { machine.StepCycle(); }
        StartAtC000(machine);
        LineLeaves(18).Should().Be(63);
        LineLeaves(20).Should().Be(first);
        LineLeaves(21).Should().Be(cycles);
        LineLeaves(22).Should().Be(cycles);

        // From cycle 30 of a line, clear of the sprites' accesses, to the same of the next.
        int LineLeaves(int line)
        {
            while (bus.Vic.Line != line || bus.Vic.Cycle != 30) { machine.StepCycle(); }
            int length = State(unit).Length;
            for (int cycle = 0; cycle < 63; cycle++) { machine.StepCycle(); }
            return length - State(unit).Length;
        }
    }

    /// <summary>
    ///  The address control holds either address, or both.
    /// </summary>
    [TestMethod]
    public void AnAddressCanStay()
    {
        CommodoreRamExpansion unit = new(128);
        RamExpansionMemory memory = new();
        unit.Ram[0x500] = 0x77;
        unit.Write(0xA, 0x40);
        Set(unit, 0x3000, 0x500, 0x400);
        Run(unit, memory, Fetch);
        memory.Bytes.AsSpan(0x3000, 0x400).IndexOfAnyExcept((byte)0x77).Should().Be(-1);
        State(unit).Should().Be((0x3400, 0x500, 1));

        unit.Write(0xA, 0x80);
        Set(unit, 0x3000, 0x1_0000, 0x10);
        Run(unit, memory, Stash);
        unit.Ram.Slice(0x1_0000, 0x10).IndexOfAnyExcept((byte)0x77).Should().Be(-1);
        State(unit).Should().Be((0x3000, 0x1_0010, 1));

        unit.Write(0xA, 0xC0);
        Set(unit, 0x3000, 0, 5);
        Run(unit, memory, Stash).Should().Be(5);
        State(unit).Should().Be((0x3000, 0, 1));
    }

    /// <summary>
    ///  An interrupt needs its enable, its mask and its flag, and a read of the status ends it.
    /// </summary>
    [TestMethod]
    public void TheStatusEndsAnInterrupt()
    {
        CommodoreRamExpansion unit = new(128);
        RamExpansionMemory memory = new();
        (byte, byte, bool)[] cases =
        [
            (0x40, Stash, false), (0xA0, Stash, false), (0xC0, Stash, true), (0x40, Verify, false), (0xA0, Verify, true)
        ];

        foreach ((byte mask, byte command, bool asserted) in cases)
        {
            unit.Reset();
            memory.Bytes[0x1000] = 0x55;
            unit.Ram.Clear();
            unit.Write(9, mask);
            Set(unit, 0x1000, 0, 1);
            Run(unit, memory, command).Should().Be(1);
            (unit.Read(0, sideEffects: false) & 0x60).Should().Be(command == Verify ? 0x60 : 0x40);
            unit.InterruptRequested.Should().Be(asserted, $"mask ${mask:X2}, command ${command:X2}");
            ((unit.Read(0) & 0x80) != 0).Should().Be(asserted);
            unit.InterruptRequested.Should().BeFalse();
        }
    }

    /// <summary>
    ///  On the 64 the 6510 loses a cycle for each byte, and the VIC-II's bad lines come first; a command that waits for
    ///  <c>$FF00</c> reaches the RAM under the I/O.
    /// </summary>
    [TestMethod]
    public void TheProcessorWaitsOnThe64()
    {
        C64Machine machine = new(C64MachineTests.Roms(), ramExpansion: new(256));
        C64MachineTests.RunToReady(machine);
        machine.RamExpansion.Should().NotBeNull();

        // SEI, the screen off, then a wait for the next frame, as the VIC-II looks at DEN at the frame's start.
        // LDA #$xx, STA $DF01; NOP; JMP to itself.
        C64Bus bus = machine.Bus;
        bus.Load(0xC000, [0x78, 0xA9, 0x90, 0x8D, 0x01, 0xDF, 0xEA, 0x4C, 0x07, 0xC0]);
        bus.Write(0xD011, 0x0B);
        machine.Run(40_000);
        Setup(0x2000, 0, 1000);
        StartAtC000(machine);
        for (int instruction = 0; instruction < 3; instruction++) { machine.StepInstruction(); }
        ulong start = machine.Processor.CycleCount;
        machine.Run(100);
        ((IMemoryInspection)machine).Poke(0x4000, 0xA5);
        bus.PeekRam(0x4000).Should().Be(0xA5, "a debugger writes while the 6510 is held");
        machine.StepInstruction(2000);
        (machine.Processor.CycleCount - start).Should().Be(1002, "the bytes, then the NOP's two cycles");

        // With the screen on, 25 bad lines a frame each take 40 to 43 cycles. That makes the frame's worth
        // of bytes last up to 17 lines longer, and up to three more bad lines fall in those.
        bus.Write(0xD011, 0x1B);
        machine.Run(40_000);
        Setup(0x2000, 0, 17_095);
        StartAtC000(machine);
        for (int instruction = 0; instruction < 3; instruction++) { machine.StepInstruction(); }
        start = machine.Processor.CycleCount;
        machine.StepInstruction(40_000);
        ulong took = machine.Processor.CycleCount - start;
        took.Should().BeInRange(17_095 + (25 * 40), 17_095 + (28 * 43) + 2);

        // The registers are set with the I/O mapped; STA $FF00 with it out starts the transfer to $D800's RAM.
        for (int offset = 0; offset < 8; offset++) { bus.RamExpansion?.Ram[0x3_0000 + offset] = (byte)(0xF0 + offset); }
        byte colour = bus.ColourRam[0];
        Setup(0xD800, 0x3_0000, 8);
        bus.Load(0xC000, [0x78, 0xA9, 0x81, 0x8D, 0x01, 0xDF, 0xA9, 0x34, 0x85, 0x01, 0xA9, 0x37, 0x8D, 0x00, 0xFF, 0x85, 0x01, 0x4C, 0x11, 0xC0]);
        StartAtC000(machine);
        machine.Run(12);
        bus.Peek(0xDF01).Should().Be(0x81, "the command waits");
        machine.Run(60);
        Enumerable.Range(0, 8).Select(offset => bus.PeekRam((ushort)(0xD800 + offset)))
            .Should().Equal(Enumerable.Range(0xF0, 8).Select(value => (byte)value));

        bus.ColourRam[0].Should().Be(colour);
        bus.Peek(0xDF01).Should().Be(0x11, "the $FF00 option is used up");

        void Setup(int computer, int expansion, int length)
        {
            for (int register = 0; register < 7; register++)
            {
                int value = register switch
                {
                    0 or 1 => computer >> (register * 8),
                    2 or 3 or 4 => expansion >> ((register - 2) * 8),
                    _ => length >> ((register - 5) * 8)
                };

                bus.Write((ushort)(0xDF02 + register), (byte)value);
            }
        }
    }

    /// <summary>
    ///  The end of a block interrupts the 6510 while the program has the mask set.
    /// </summary>
    [TestMethod]
    public void TheEndOfABlockInterruptsThe64()
    {
        C64Machine machine = new(C64MachineTests.Roms(), ramExpansion: new(128));
        C64MachineTests.RunToReady(machine);

        // $C100 counts at $C200 and reads the status, which ends the interrupt.
        machine.Bus.Load(0xC100, [0xEE, 0x00, 0xC2, 0xAD, 0x00, 0xDF, 0x8D, 0x01, 0xC2, 0x4C, 0x81, 0xEA]);
        machine.Bus.Load(0xC200, [0, 0]);
        byte[] program =
        [
            0x78, 0xA9, 0x00, 0x8D, 0x14, 0x03, 0xA9, 0xC1, 0x8D, 0x15, 0x03, 0xA9, 0x7F, 0x8D, 0x0D, 0xDC, 0xAD, 0x0D, 0xDC,
            0x58, 0xA9, 0xC0, 0x8D, 0x09, 0xDF, 0xA9, 0x90, 0x8D, 0x01, 0xDF, 0x4C, 0x1E, 0xC0
        ];

        machine.Bus.Load(0xC000, program);
        machine.Bus.Write(0xDF07, 4);
        machine.Bus.Write(0xDF08, 0);
        StartAtC000(machine);
        machine.Run(1000);
        machine.Bus.PeekRam(0xC200).Should().Be(1);
        machine.Bus.PeekRam(0xC201).Should().Be(0xC0);
    }

    /// <summary>
    ///  Commodore's diagnostic program passes a 1764 on the 64: every byte, the areas a transfer must leave alone, the
    ///  registers bit 5 brings back, a fixed address, the $FF00 option and the interrupt.
    /// </summary>
    [TestMethod]
    public void CommodoresTestPassesA1764()
    {
        byte[] test = CbmDosDisk.FromD64(C64DiskTests.Image("1764demo", "1764-utility.d64")).ReadFile("1764 RAMTEST.BIN");
        using C64DebugTarget target = C64DebugTarget.Launch(Unit("1764"));
        C64Machine machine = target.Machine;
        C64MachineTests.RunToReady(machine);
        machine.LoadProgram(test);
        C64MachineTests.Type(machine, "SYS32768\r");
        bool ended = false;
        for (int second = 0; second < 100 && !ended; second++)
        {
            machine.RunFor(TimeSpan.FromSeconds(1));
            ended = Array.Exists(machine.ReadTextScreen(), static line => line.Trim() == "PASS RAM EXPANSION");
        }

        ended.Should().BeTrue(string.Join("\n", machine.ReadTextScreen()));
    }

    /// <summary>
    ///  Commodore's test program for the 128 passes a 1700. It passes a 1750 too, whose size it tells by the status, but
    ///  takes longer.
    /// </summary>
    [TestMethod]
    public void CommodoresTestPassesA1700()
    {
        CbmDosDisk disk = CbmDosDisk.FromD64(C128CpmTests.Image("1700-demo.d64", "1700demo"));
        using C128DebugTarget target = C128DebugTarget.Launch(Unit("1700"));
        C128Machine machine = target.Machine;
        C128TapeTests.WaitForReady(machine);
        disk.ReadFile("RAMTEST.BIN").AsSpan(2).CopyTo(machine.Bus.Ram[0x1300..]);
        target.LoadPrg(disk.ReadFile("RAMTEST"), run: false, entry: null);
        C128TapeTests.Type(machine, "30\rRUN\r");
        bool passed = false;
        for (int second = 0; second < 300 && !passed; second++)
        {
            machine.RunFor(TimeSpan.FromSeconds(1));
            passed = C128TapeTests.Screen(machine).Contains("TEST COMPLETED SUCCESSFULLY", StringComparison.Ordinal);
        }

        passed.Should().BeTrue(C128TapeTests.Screen(machine));
    }

    /// <summary>
    ///  BASIC 7's commands move memory to the unit and back; the unit sees the VIC-IIe's bank of RAM.
    /// </summary>
    [TestMethod]
    public void Basic7MovesMemory()
    {
        using C128DebugTarget target = C128DebugTarget.Launch(Unit("1750"));
        C128Machine machine = target.Machine;
        C128TapeTests.WaitForReady(machine);
        machine.Bus.Ram.Slice(0x3000, 0x200).Fill(0x5A);
        machine.Bus.Ram.Slice(0x3200, 0x200).Fill(0xC3);
        machine.Bus.RamExpansion?.Ram.Clear();
        C128TapeTests.Type(machine, "STASH512,12288,4660,5\r");
        C128TapeTests.WaitForReady(machine);
        CommodoreRamExpansion? unit = machine.Bus.RamExpansion;
        unit?.Ram.Slice(0x5_1234, 0x200).IndexOfAnyExcept((byte)0x5A).Should().Be(-1);
        (unit?.Ram[0x5_1434]).Should().Be(0);
        C128TapeTests.Type(machine, "SWAP512,12800,4660,5\r");
        C128TapeTests.WaitForReady(machine);
        machine.Bus.Ram.Slice(0x3200, 0x200).IndexOfAnyExcept((byte)0x5A).Should().Be(-1);
        unit?.Ram.Slice(0x5_1234, 0x200).IndexOfAnyExcept((byte)0xC3).Should().Be(-1);
        C128TapeTests.Type(machine, "FETCH256,12288,4660,5\r");
        C128TapeTests.WaitForReady(machine);
        machine.Bus.Ram.Slice(0x3000, 0x100).IndexOfAnyExcept((byte)0xC3).Should().Be(-1);
        machine.Bus.Ram[0x3100].Should().Be(0x5A);
    }

    /// <summary>
    ///  The launch puts the unit in the port, which then takes no cartridge, and the debugger shows its RAM and its
    ///  controller.
    /// </summary>
    [TestMethod]
    public void TheDebuggerShowsIt()
    {
        using C64DebugTarget target = C64DebugTarget.Launch(Unit("1764"));
        using C128DebugTarget c128 = C128DebugTarget.Launch(Unit("1700"));
        target.Hardware().Single(row => row.Id == "ramExpansion").Value.Should().Be("1764, 256 KB");
        c128.Hardware().Single(row => row.Id == "ramExpansion").Value.Should().Be("1700, 128 KB");
        DebugMemoryBank bank = target.Banks.Single(bank => bank.Name == "reu3");
        bank.PokeByte(0xFFFF, 0x42).Should().BeTrue();
        (target.Machine.RamExpansion?.Ram[0x3_FFFF]).Should().Be(0x42);
        bank.PeekByte(0xFFFF).Should().Be(0x42);
        target.Banks.Count(bank => bank.IsOffTheBus).Should().Be(4);
        c128.Banks.Count(bank => bank.IsOffTheBus).Should().Be(2);
        target.KindOf(C64MemoryArea.ExpansionRam).Should().Be("ram");
        c128.KindOf(C128MemoryArea.ExpansionRam).Should().Be("ram");

        DebugChip chip = target.Chips.Single(chip => chip.Name == "RAM expansion controller");
        chip.Summary().Should().Be("idle");
        foreach ((int register, byte value) in (ReadOnlySpan<(int, byte)>)[(6, 3), (8, 0x10), (7, 0), (1, 0xA1), (9, 0xC0)])
        {
            target.Machine.Bus.Write((ushort)(0xDF00 + register), value);
        }

        chip.Summary().Should().Be("waits for a write to $FF00: expansion to computer");
        chip.Registers().Select(register => register.Value).Should().Equal(
            "$10",
            "$A1: expansion to computer, after a write to $FF00, registers brought back",
            "$0000",
            "$30000",
            "$1000",
            "$DF, at the end of a block",
            "$3F: both move on");

        c128.Chips.Should().Contain(chip => chip.Name == "RAM expansion controller");
        using C64DebugTarget none = C64DebugTarget.Launch(Unit("none"));
        none.Hardware().Single(row => row.Id == "ramExpansion").Value.Should().Be("none");
        none.Banks.Should().NotContain(bank => bank.IsOffTheBus);

        Action unknown = () => C128DebugTarget.Launch(Unit("8k"));
        unknown.Should().Throw<ArgumentException>().WithMessage("ramExpansion must be none, 1700, 1764 or 1750.");
        string cartridge = Path.Join(Path.GetTempPath(), Path.GetRandomFileName() + ".bin");
        File.WriteAllBytes(cartridge, new byte[0x2000]);
        try
        {
            JsonObject both = Unit("1764");
            both["cartridge"] = cartridge;
            Action launch = () => C64DebugTarget.Launch(both);
            launch.Should().Throw<ArgumentException>().WithMessage("*a cartridge or a ramExpansion, not both.");
        }
        finally
        {
            File.Delete(cartridge);
        }
    }

    /// <summary>
    ///  The Memory view says that no processor reads the unit's RAM, at any of its addresses.
    /// </summary>
    [TestMethod]
    public void TheMemoryViewSaysTheCpuDoesNotReachIt()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject
        {
            ["machine"] = "c64",
            ["roms"] = "sdk",
            ["ramExpansion"] = "1764",
            ["stopOnEntry"] = true
        });

        client.Request("configurationDone", []);
        client.Event("stopped");
        JsonArray banks = client.Request("retro/memoryBanks", []).Array("banks") ?? [];
        JsonNode? bank = banks.Single(bank => bank.String("name") == "reu1");
        bank.String("reads").Should().Be("nowhere");
        bank.String("writes").Should().Be("nowhere");
        JsonObject arguments = new()
        {
            ["memoryReference"] = bank.String("memoryReference"),
            ["address"] = 0xA000
        };

        JsonObject inspected = client.Request("retro/memory/inspect", arguments);
        inspected.ToJsonString().Should().Contain("The CPU reaches it only through a chip\\u0027s registers");
    }

    // Finishes the instruction and goes on at $C000.
    private static void StartAtC000(C64Machine machine)
    {
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = machine.Processor.Registers with { ProgramCounter = 0xC000 };
    }

    // A unit's registers: the computer's address, the expansion's with its bank, and the length.
    private static void Set(CommodoreRamExpansion unit, int computer, int expansion, int length)
    {
        unit.Write(2, (byte)computer);
        unit.Write(3, (byte)(computer >> 8));
        unit.Write(4, (byte)expansion);
        unit.Write(5, (byte)(expansion >> 8));
        unit.Write(6, (byte)(expansion >> 16));
        unit.Write(7, (byte)length);
        unit.Write(8, (byte)(length >> 8));
    }

    private static (int Computer, int Expansion, int Length) State(CommodoreRamExpansion unit) => (
        unit.Read(2) | (unit.Read(3) << 8),
        unit.Read(4) | (unit.Read(5) << 8) | ((unit.Read(6) & 7) << 16),
        unit.Read(7) | (unit.Read(8) << 8));

    // Runs a command that starts at once, and returns the cycles it took.
    private static int Run(CommodoreRamExpansion unit, RamExpansionMemory memory, int command)
    {
        unit.Write(1, (byte)command);
        int cycles = 0;
        while (unit.HasBus)
        {
            unit.StepCycle(memory);
            cycles++;
        }

        return cycles;
    }

    private static JsonObject Unit(string model) => new()
    {
        ["roms"] = "sdk",
        ["controllers"] = false,
        ["ramExpansion"] = model
    };
}
