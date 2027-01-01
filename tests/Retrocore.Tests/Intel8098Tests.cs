// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Mcs96;

namespace Retrocore.Tests;

/// <summary>
///  The 8098's instructions, interrupts, timer and serial port, by Intel's <i>8X9X User's Manual</i> and the
///  instruction set in its <i>Embedded Controller Handbook</i>, volume II. The programs are machine code.
/// </summary>
[TestClass]
public class Intel8098Tests
{
    private const Mcs96Status Flags = Mcs96Status.Zero
        | Mcs96Status.Negative
        | Mcs96Status.Overflow
        | Mcs96Status.OverflowTrap
        | Mcs96Status.Carry
        | Mcs96Status.Sticky;

    /// <summary>
    ///  An operation on the long word at register 40h gives the manual's result and flags.
    /// </summary>
    /// <param name="what">The operation.</param>
    /// <param name="before">The long word before it.</param>
    /// <param name="code">Its machine code.</param>
    /// <param name="after">The long word after it.</param>
    /// <param name="flags">The flags that are set after it.</param>
    [TestMethod]
    [DataRow("ADD past the sign", 0x7FFFu, "65 01 00 40", 0x8000u, Mcs96Status.Overflow | Mcs96Status.OverflowTrap)]
    [DataRow("ADD to zero", 0xFFFFu, "65 01 00 40", 0u, Mcs96Status.Zero | Mcs96Status.Carry)]
    [DataRow("SUB with a borrow", 5u, "69 06 00 40", 0xFFFFu, Mcs96Status.Negative)]
    [DataRow("SUB to zero", 6u, "69 06 00 40", 0u, Mcs96Status.Zero | Mcs96Status.Carry)]
    [DataRow("CMP keeps its operand", 7u, "89 06 00 40", 7u, Mcs96Status.Carry)]
    [DataRow("ADDB keeps the next byte", 0x12F0u, "75 20 40", 0x1210u, Mcs96Status.Carry)]
    [DataRow("SETC, ADDC", 0x10u, "F9 A5 01 00 40", 0x12u, Mcs96Status.None)]
    [DataRow("CLRC, SUBC takes one more", 0x10u, "F8 A9 01 00 40", 0x0Eu, Mcs96Status.Carry)]
    [DataRow("MULU", 0x1234u, "6D 78 56 40", 0x0626_0060u, Mcs96Status.None)]
    [DataRow("MUL", 0xFFFEu, "FE 6D 03 00 40", 0xFFFF_FFFAu, Mcs96Status.None)]
    [DataRow("DIVU", 0x0001_0005u, "8D 10 00 40", 0x0005_1000u, Mcs96Status.None)]
    [DataRow("DIV", 0xFFFF_FFF9u, "FE 8D 02 00 40", 0xFFFF_FFFDu, Mcs96Status.None)]
    [DataRow("DIVB to the least", 0xFF80u, "FE 9D 01 40", 0x0080u, Mcs96Status.None)]
    [DataRow("DIVB past it", 0xFF7Fu, "FE 9D 01 40", 0x007Fu, Mcs96Status.Overflow | Mcs96Status.OverflowTrap)]
    [DataRow("SHL by 1 changes the sign", 0x4001u, "09 01 40", 0x8002u, Mcs96Status.Negative | Mcs96Status.Overflow | Mcs96Status.OverflowTrap)]
    [DataRow("SHR by 4", 0x0018u, "08 04 40", 1u, Mcs96Status.Carry)]
    [DataRow("SHRA loses a one through the carry", 0x8003u, "0A 02 40", 0xE000u, Mcs96Status.Carry | Mcs96Status.Sticky | Mcs96Status.Negative)]
    [DataRow("SHRL", 0x0001_0000u, "0C 04 40", 0x1000u, Mcs96Status.None)]
    [DataRow("EXT", 0x8000u, "06 40", 0xFFFF_8000u, Mcs96Status.Negative)]
    [DataRow("NEG", 1u, "03 40", 0xFFFFu, Mcs96Status.Negative)]
    [DataRow("NOT", 0xFFFFu, "02 40", 0u, Mcs96Status.Zero)]
    [DataRow("LDBSE", 0u, "BD 80 40", 0xFF80u, Mcs96Status.None)]
    public void Calculates(string what, uint before, string code, uint after, Mcs96Status flags)
    {
        Intel8098<Intel8098Memory> processor = Create(
            $"A1 {before & 0xFF:X2} {(before >> 8) & 0xFF:X2} 40 A1 {(before >> 16) & 0xFF:X2} {before >> 24:X2} 42 {code}",
            out int length);

        RunTo(processor, length);
        BitConverter.ToUInt32(processor.Registers[0x40..]).Should().Be(after, what);
        ((Mcs96Status)processor.StatusWord & Flags).Should().Be(flags, what);
    }

    /// <summary>
    ///  NORML shifts a long word until its top bit is set and counts the shifts.
    /// </summary>
    [TestMethod]
    public void Normalizes()
    {
        Intel8098<Intel8098Memory> processor = Create("A1 01 00 42 0F 50 40", out int length);
        RunTo(processor, length);
        BitConverter.ToUInt32(processor.Registers[0x40..]).Should().Be(0x8000_0000);
        processor.Registers[0x50].Should().Be(15);
    }

    /// <summary>
    ///  An address is a register's, which an odd one counts up, or has a byte or a word added to it.
    /// </summary>
    [TestMethod]
    public void Addresses()
    {
        // LDB 40,[50]+; LD 42,[50]+; LD 44,-1[50]; LD 46,1000[50]; ST 42,[50]+
        Intel8098<Intel8098Memory> processor = Create("A1 00 30 50 B2 51 40 A2 51 42 A3 50 FF 44 A3 51 00 10 46 C2 51 42", out int length);
        byte[] memory = processor.Bus.Bytes;
        memory[0x3000] = 0x11;
        memory[0x3001] = 0x22;
        memory[0x3002] = 0x33;
        memory[0x4003] = 0x44;
        memory[0x4004] = 0x55;
        RunTo(processor, length);
        processor.Registers[0x40].Should().Be(0x11);

        // A word at an odd address is the two bytes from there.
        Word(0x42).Should().Be(0x3322);
        Word(0x44).Should().Be(0x0033);
        Word(0x46).Should().Be(0x5544);
        memory[0x3003].Should().Be(0x22);
        memory[0x3004].Should().Be(0x33);
        Word(0x50).Should().Be(0x3005);

        ushort Word(int register) => BitConverter.ToUInt16(processor.Registers[register..]);
    }

    /// <summary>
    ///  DJNZ counts a loop, and a call comes back.
    /// </summary>
    [TestMethod]
    public void LoopsAndCalls()
    {
        // LD SP,8000; LDB 40,5; loop: INC 42; DJNZ 40,loop; LCALL past the end; INC 44; end.
        Intel8098<Intel8098Memory> processor = Create("A1 00 80 18 B1 05 40 07 42 E0 40 FB EF 02 00 07 44", out int length);
        processor.Bus.Bytes[0x2080 + length] = 0xFD;
        processor.Bus.Bytes[0x2080 + length + 1] = 0xFD;
        int routine = 0x2080 + length;
        for (int step = 0; step < 13; step++) { processor.Step(); }
        processor.Registers[0x42].Should().Be(5);
        processor.ProgramCounter.Should().Be((ushort)routine);
        processor.Bus.Bytes[routine] = 0xF0;
        processor.Step();
        processor.Step();
        processor.Registers[0x44].Should().Be(1);
        processor.Registers[0x19].Should().Be(0x80);
    }

    /// <summary>
    ///  The rise of EXTINT calls its vector, once, when its mask and EI let it, and not right after EI.
    /// </summary>
    [TestMethod]
    public void TakesAnInterrupt()
    {
        // LD SP,8000; LDB INT_MASK,80; EI; SKIP; SKIP...
        Intel8098<Intel8098Memory> processor = Create("A1 00 80 18 B1 80 08 FB", out int length);
        byte[] memory = processor.Bus.Bytes;
        Array.Fill(memory, (byte)0xFD, 0x2080 + length, 20);
        (memory[0x200E], memory[0x200F]) = (0x00, 0x50);

        // INC 40; RET
        (memory[0x5000], memory[0x5001], memory[0x5002]) = (0x07, 0x40, 0xF0);
        processor.SetExternalInterrupt(level: true);
        processor.Pending.Should().Be(Mcs96Interrupts.External);
        for (int step = 0; step < 4; step++) { processor.Step(); }
        processor.ProgramCounter.Should().Be((ushort)(0x2080 + length + 1));
        processor.Step();
        processor.ProgramCounter.Should().Be(0x5000);
        processor.Pending.Should().Be(Mcs96Interrupts.None);
        for (int step = 0; step < 5; step++) { processor.Step(); }
        processor.Registers[0x40].Should().Be(1);
        processor.ProgramCounter.Should().Be((ushort)(0x2080 + length + 4));
    }

    /// <summary>
    ///  At MIDI's 31,250 bits a second from 12 MHz, a byte takes 1,280 states either way.
    /// </summary>
    [TestMethod]
    public void SerialPortKeepsMidisTime()
    {
        // BAUD_RATE 8005h, low byte first; SP_CON mode 1 with the receiver on; SBUF; SJMP to itself.
        Intel8098<Intel8098Memory> processor = Create("B1 05 0E B1 80 0E B1 09 11 B1 A5 07 27 FE", out int length);
        RunTo(processor, length - 2);
        processor.SerialStates.Should().Be(1280);
        ulong start = processor.States;
        processor.Receive(0x3C);
        processor.CanReceive.Should().BeFalse();
        while (processor.Pending == Mcs96Interrupts.None) { processor.Step(); }
        ((int)(processor.States - start)).Should().BeInRange(1088, 1100, "the byte is there in the middle of its last bit");
        processor.CanReceive.Should().BeFalse("the stop bit isn't over");
        while (!processor.CanReceive) { processor.Step(); }
        ((int)(processor.States - start)).Should().BeInRange(1280, 1292);
        processor.Bus.Sent.Should().Equal(0xA5);
    }

    /// <summary>
    ///  A byte written as soon as the last has gone still waits for its stop bit.
    /// </summary>
    [TestMethod]
    public void SenderWaitsForTheStopBit()
    {
        // BAUD_RATE 8005h; SP_CON mode 1; SBUF; wait: LDB 40,SP_STAT; JBC 40.5,wait; the second byte is written when TI shows in SP_STAT.
        Intel8098<Intel8098Memory> processor = Create("B1 05 0E B1 80 0E B1 01 11 B1 A5 07 B0 11 40 35 40 FA B1 5A 07 27 FE", out _);
        while (processor.Bus.Sent.Count == 0) { processor.Step(); }
        ulong first = processor.States;
        while (processor.Bus.Sent.Count == 1) { processor.Step(); }
        ((int)(processor.States - first)).Should().BeInRange(1268, 1292);
        processor.Bus.Sent.Should().Equal(0xA5, 0x5A);
    }

    /// <summary>
    ///  Instructions take the manual's times, and what the bus of eight bits adds: a state for a word read and two for one
    ///  written.
    /// </summary>
    /// <param name="code">The instruction, after register 40h is given an address and the queue is filled.</param>
    /// <param name="address">The address.</param>
    /// <param name="stack">The stack's.</param>
    /// <param name="states">The states.</param>
    [TestMethod]
    [DataRow("A0 44 50", 0x0060, 0x80, 4)]
    [DataRow("A2 40 50", 0x0060, 0x80, 6)]
    [DataRow("A2 40 50", 0x3000, 0x80, 12)]
    [DataRow("A2 41 50", 0x3000, 0x80, 13)]
    [DataRow("B2 40 50", 0x3000, 0x80, 11)]
    [DataRow("C2 40 50", 0x0060, 0x80, 7)]
    [DataRow("C2 40 50", 0x3000, 0x80, 13)]
    [DataRow("8C 50 44", 0x0060, 0x80, 25)]
    [DataRow("8E 40 44", 0x0060, 0x80, 28)]
    [DataRow("8E 40 44", 0x3000, 0x80, 33)]
    [DataRow("FE 9E 40 44", 0x0060, 0x80, 24)]
    [DataRow("FE 9E 40 44", 0x3000, 0x80, 28)]
    [DataRow("C8 50", 0, 0x80, 8)]
    [DataRow("C8 50", 0, 0x8000, 14)]
    [DataRow("C9 34 12", 0, 0x80, 8)]
    [DataRow("C9 34 12", 0, 0x8000, 14)]
    [DataRow("CA 40", 0x0060, 0x80, 11)]
    [DataRow("CA 41", 0x0060, 0x80, 12)]
    [DataRow("CA 40", 0x3000, 0x80, 16)]
    [DataRow("CA 40", 0x0060, 0x8000, 17)]
    [DataRow("CA 40", 0x3000, 0x8000, 22)]
    [DataRow("CC 50", 0, 0x80, 12)]
    [DataRow("CC 50", 0, 0x8000, 15)]
    [DataRow("CE 41", 0x0060, 0x80, 14)]
    [DataRow("CE 40", 0x3000, 0x80, 20)]
    [DataRow("CE 41", 0x3000, 0x8000, 23)]
    [DataRow("F2", 0, 0x80, 8)]
    [DataRow("F2", 0, 0x8000, 14)]
    [DataRow("F3", 0, 0x80, 9)]
    [DataRow("F3", 0, 0x8000, 14)]
    [DataRow("F0", 0, 0x8000, 17)]
    [DataRow("EF 00 01", 0, 0x80, 13)]
    [DataRow("EF 00 01", 0, 0x8000, 18)]
    [DataRow("F7", 0, 0x80, 22)]
    [DataRow("F7", 0, 0x8000, 27)]
    [DataRow("20 10", 0, 0x80, 8)]
    public void TakesTheManualsTime(string code, int address, int stack, int states)
    {
        // LD 40,address; LD SP,stack; LDB 54,31; SHL 52,54, which takes long enough to fill the queue.
        string start = $"A1 {address & 0xFF:X2} {address >> 8:X2} 40 A1 {stack & 0xFF:X2} {stack >> 8:X2} 18 B1 1F 54 09 54 52";
        Intel8098<Intel8098Memory> processor = Create($"{start} {code}", out int length);
        RunTo(processor, length - Convert.FromHexString(code.Replace(" ", "", StringComparison.Ordinal)).Length);
        processor.Step().Should().Be(states);
    }

    /// <summary>
    ///  A jump empties the queue, so the instruction that it goes to waits for its bytes.
    /// </summary>
    [TestMethod]
    public void JumpEmptiesTheQueue()
    {
        // LDB 54,31; SHL 52,54; LD 40,1234; SJMP to the next; LD 40,1234.
        Intel8098<Intel8098Memory> processor = Create("B1 1F 54 09 54 52 A1 34 12 40 20 00 A1 34 12 40", out int length);
        RunTo(processor, length - 10);
        processor.Step().Should().Be(5);
        processor.Step();
        processor.Step().Should().Be(6);
    }

    /// <summary>
    ///  Timer 1 counts every eighth state.
    /// </summary>
    [TestMethod]
    public void TimerCounts()
    {
        // LD 40,TIMER1; LD 42,TIMER1, with 800 states of SKIP between them.
        Intel8098<Intel8098Memory> processor = Create("A0 0A 40" + string.Concat(Enumerable.Repeat(" 00 00", 200)) + " A0 0A 42", out int length);
        RunTo(processor, length);
        int count = BitConverter.ToUInt16(processor.Registers[0x42..]) - BitConverter.ToUInt16(processor.Registers[0x40..]);
        count.Should().BeInRange(100, 102);
    }

    private static Intel8098<Intel8098Memory> Create(string code, out int length)
    {
        Intel8098Memory memory = new();
        byte[] bytes = Convert.FromHexString(code.Replace(" ", "", StringComparison.Ordinal));
        bytes.CopyTo(memory.Bytes, Intel8098<Intel8098Memory>.ResetAddress);
        length = bytes.Length;
        return new(memory);
    }

    private static void RunTo(Intel8098<Intel8098Memory> processor, int length)
    {
        ushort end = (ushort)(Intel8098<Intel8098Memory>.ResetAddress + length);
        for (int step = 0; step < 1000 && processor.ProgramCounter != end; step++) { processor.Step(); }
        processor.ProgramCounter.Should().Be(end);
    }
}
