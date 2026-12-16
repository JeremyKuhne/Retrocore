// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Cop400;

namespace Retrocore.Tests;

/// <summary>
///  The COP421 core, instruction by instruction, on hand-assembled programs.
/// </summary>
[TestClass]
public class Cop421ProcessorTests
{
    /// <summary>
    ///  Reset clears the program counter, A, B, the carry, EN and G, drives D to 0, floats L, sets the SK latch with
    ///  SK low, and clears the timer with its overflow pending.
    /// </summary>
    [TestMethod]
    public void ResetSetsThePins()
    {
        Cop421Processor<Cop421TestPins> cop = Cop([]);
        cop.ProgramCounter.Should().Be(0);
        cop.A.Should().Be(0);
        cop.B.Should().Be(0);
        cop.Carry.Should().BeFalse();
        cop.Enable.Should().Be(0);
        cop.SkLatch.Should().BeTrue();
        cop.TimerOverflow.Should().BeTrue();
        cop.Pins.D.Should().Be(0);
        cop.Pins.G.Should().Be(0);
        cop.Pins.LDriven.Should().BeFalse();
        cop.Pins.SerialClock.Should().BeFalse();

        Action wrongSize = () => _ = new Cop421Processor<Cop421TestPins>(new byte[0x200], new Cop421TestPins());
        wrongSize.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  AISC skips when it carries out of A without touching C; ASC and CASC carry into C and skip on it; ADD, ADT,
    ///  COMP and XOR leave C alone.
    /// </summary>
    [TestMethod]
    public void ArithmeticSetsCarryAndSkips()
    {
        Cop421Processor<Cop421TestPins> cop = Cop(
            0x59,       // AISC 9: A = 9
            0x59,       // AISC 9: A = 2, carry out, skips
            0x5F,       // (skipped)
            0x7C,       // STII 12: M(0,0) = 12, B = 0,1
            0x0F,       // LBI 0,0
            0x30,       // ASC: 2 + 12 + 0 = 14, no carry
            0x52,       // AISC 2: A = 0, skips
            0x44,       // (skipped)
            0x22,       // SC
            0x30,       // ASC: 0 + 12 + 1 = 13
            0x10,       // CASC: ~13 (2) + 12 + 0 = 14, no carry
            0x40,       // COMP: 1
            0x22,       // SC
            0x10,       // CASC: ~1 (14) + 12 + 1 = 27: 11, carry, skips
            0x44,       // (skipped)
            0x4A,       // ADT: 11 + 10 = 5
            0x31,       // ADD: 5 + 12 = 1
            0x02);      // XOR: 1 ^ 12 = 13

        Run(cop, cycles: 18);
        cop.A.Should().Be(13);
        cop.Carry.Should().BeTrue();
        cop.ProgramCounter.Should().Be(18);
    }

    /// <summary>
    ///  LBI loads B, its one-byte form d + 1 within 9-15 and 0; STII stores and counts Bd up; LD, X, XIS and XDS
    ///  read or exchange M and flip Br by r; XIS skips as Bd wraps to 0 and XDS as it wraps to 15; LDD and XAD reach
    ///  any digit directly.
    /// </summary>
    [TestMethod]
    public void MemoryInstructionsAddressAndSkip()
    {
        Cop421Processor<Cop421TestPins> cop = Cop(
            0x2F,               // LBI 2,0
            0x71, 0x72,         // STII 1, STII 2: M(2,0) = 1, M(2,1) = 2, B = 2,2
            0x33, 0xBF,         // LBI 3,15
            0x75,               // STII 5: M(3,15) = 5, B = 3,0
            0x33, 0xBF,         // LBI 3,15
            0x34,               // XIS 3: A <-> M(3,15) (A = 5, M = 0), B = 0,0 after flipping Br by 3, skips
            0x44,               // (skipped)
            0x23, 0x20,         // LDD 2,0: A = 1
            0x23, 0xA1,         // XAD 2,1: A = 2, M(2,1) = 1
            0x07,               // XDS 0: A <-> M(0,0), Bd 0 -> 15, skips
            0x44,               // (skipped)
            0x15);              // LD 1: A = M(0,15), B = 1,15

        Run(cop, cycles: 17);
        cop.Ram[0x20].Should().Be(1);
        cop.Ram[0x21].Should().Be(1);
        cop.Ram[0x3F].Should().Be(0);
        cop.Ram[0x00].Should().Be(2);
        cop.A.Should().Be(0);
        cop.B.Should().Be(0x1F);
        cop.ProgramCounter.Should().Be(17);
    }

    /// <summary>
    ///  Each LBI that directly follows an LBI is skipped, though it takes its cycles.
    /// </summary>
    [TestMethod]
    public void SuccessiveLbisAreSkipped()
    {
        Cop421Processor<Cop421TestPins> cop = Cop(
            0x2F,               // LBI 2,0
            0x08,               // LBI 0,9 (skipped)
            0x33, 0x85,         // LBI 0,5 (skipped)
            0x4E);              // CBA

        Run(cop, cycles: 5);
        cop.B.Should().Be(0x20);
        cop.A.Should().Be(0);
    }

    /// <summary>
    ///  SKMBZ, SKE and SKC test M's bits, A against M and the carry; CAB and CBA move Bd; XABR exchanges A and Br; RMB
    ///  and SMB clear and set M's bits.
    /// </summary>
    [TestMethod]
    public void BitTestsAndRegisterMoves()
    {
        Cop421Processor<Cop421TestPins> cop = Cop(
            0x4D, 0x4B,         // SMB0, SMB3: M(0,0) = 9
            0x11,               // SKMBZ1: bit 1 clear, skips
            0x44,               // (skipped)
            0x13,               // SKMBZ3: bit 3 set
            0x45,               // RMB1 (runs): M = 9
            0x4C,               // RMB0: M = 8
            0x58,               // AISC 8: A = 8
            0x21,               // SKE: A == M, skips
            0x44,               // (skipped)
            0x20,               // SKC: carry clear
            0x53,               // AISC 3 (runs): A = 11
            0x50,               // CAB: Bd = 11
            0x12,               // XABR: A = Br (0), Br = 11 & 3 = 3
            0x4E);              // CBA: A = Bd = 11

        Run(cop, cycles: 15);
        cop.Ram[0x00].Should().Be(8);
        cop.B.Should().Be(0x3B);
        cop.A.Should().Be(11);
    }

    /// <summary>
    ///  JMP and JSR reach the whole 1K; RET and RETSK return through a three-level stack, RETSK skipping; JP stays in
    ///  its 64-byte page, JSRP calls page 2, and in pages 2 and 3 JP reaches the whole 128 bytes.
    /// </summary>
    [TestMethod]
    public void JumpsCallsAndReturns()
    {
        byte[] rom = new byte[Cop421Processor<Cop421TestPins>.RomSize];
        Put(rom, 0x000, 0x68, 0x40);                // JSR $040
        Put(rom, 0x002, 0x51);                      // AISC 1 (skipped by RETSK)
        Put(rom, 0x003, 0x52, 0x60, 0xC8);          // AISC 2, JMP $0C8 (page 3)
        Put(rom, 0x040, 0x8A);                      // JSRP $08A
        Put(rom, 0x041, 0x49);                      // RETSK
        Put(rom, 0x08A, 0x54, 0xB0);                // AISC 4, JP $0B0 (page 2's whole 128 bytes)
        Put(rom, 0x0B0, 0x48);                      // RET
        Put(rom, 0x0C8, 0xC3);                      // JP $0C3 (page 3, from $0C9)
        Put(rom, 0x0C3, 0xC5);                      // JP $0C5 (page 3, $80-$FF)
        Put(rom, 0x0C5, 0x6B, 0x00);                // JSR $300
        Put(rom, 0x300, 0xC7);                      // JP $307, in page 12
        Put(rom, 0x307, 0x48);                      // RET
        Put(rom, 0x0C7, 0x44);                      // NOP

        Cop421Processor<Cop421TestPins> cop = new(rom, new Cop421TestPins());
        Run(cop, cycles: 2 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 2 + 1 + 1 + 2 + 1 + 1);
        cop.A.Should().Be(6, "AISC 4 then AISC 2, with AISC 1 skipped");
        cop.ProgramCounter.Should().Be(0x0C7);
    }

    /// <summary>
    ///  JID jumps, within the 256-byte block, to the byte stored at the address in A and M; LQID loads Q from that
    ///  byte and returns, Q reaching L once LEI sets EN2.
    /// </summary>
    [TestMethod]
    public void IndirectJumpAndLoadQ()
    {
        byte[] rom = new byte[Cop421Processor<Cop421TestPins>.RomSize];
        Put(rom, 0x000, 0x7A, 0x0F);                // STII 10 at M(0,0), LBI 0,0
        Put(rom, 0x002, 0x57, 0xFF);                // AISC 7, JID: to $07A
        Put(rom, 0x07A, 0xC0);                      // the table: $C0, JID's target
        Put(rom, 0x0C0, 0xBF);                      // LQID: Q = byte at $07A ($C0), returns to $0C1
        Put(rom, 0x0C1, 0x33, 0x64);                // LEI 4
        Put(rom, 0x0C3, 0x00, 0x7F, 0x33, 0x2C);    // CLRA, STII 15, CQMA (B = 0,1)

        Cop421Processor<Cop421TestPins> cop = new(rom, new Cop421TestPins());
        Run(cop, cycles: 2 + 1 + 2 + 2 + 2);
        cop.ProgramCounter.Should().Be(0x0C3);
        cop.Q.Should().Be(0xC0);
        cop.Pins.LDriven.Should().BeTrue();
        cop.Pins.L.Should().Be(0xC0);

        Run(cop, cycles: 1 + 1 + 2);
        cop.A.Should().Be(0);
        cop.Ram[0x01].Should().Be(0xC);
    }

    /// <summary>
    ///  A skipped two-byte instruction takes two cycles.
    /// </summary>
    [TestMethod]
    public void SkippedTwoByteInstructionsTakeTwoCycles()
    {
        Cop421Processor<Cop421TestPins> cop = Cop(
            0x22, 0x20,         // SC, SKC: skips
            0x60, 0x10,         // JMP $010 (skipped)
            0x51);              // AISC 1

        Run(cop, cycles: 4);
        cop.ProgramCounter.Should().Be(4);
        cop.IsInstructionBoundary.Should().BeTrue();
        Run(cop, cycles: 1);
        cop.A.Should().Be(1);
    }

    /// <summary>
    ///  ING, SKGZ and SKGBZ read G's pins; OGI and OMG drive them; OBD drives D with Bd; INL reads L's high digit to M
    ///  and low to A; CAMQ loads Q from A and M.
    /// </summary>
    [TestMethod]
    public void PortsReadAndDrive()
    {
        Cop421Processor<Cop421TestPins> cop = Cop(
            0x33, 0x2A,         // ING: A = 5
            0x33, 0x21,         // SKGZ: not zero
            0x33, 0x13,         // SKGBZ3 (runs): bit 3 clear, skips
            0x44,               // (skipped)
            0x33, 0x11,         // SKGBZ1: bit 1 clear, skips
            0x44,               // (skipped)
            0x33, 0x56,         // OGI 6
            0x33, 0x8D,         // LBI 0,13
            0x33, 0x3E,         // OBD: D = 13
            0x33, 0x2E,         // INL: M(0,13) = $A, A = $5
            0x33, 0x3A,         // OMG: G = $A
            0x33, 0x3C);        // CAMQ: Q = $5A

        cop.Pins.GInput = 5;
        cop.Pins.LInput = 0xA5;
        Run(cop, cycles: 6);
        cop.A.Should().Be(5);
        Run(cop, cycles: 1 + 2 + 1 + 2);
        cop.Pins.G.Should().Be(6);
        Run(cop, cycles: 2 + 2);
        cop.Pins.D.Should().Be(13);
        Run(cop, cycles: 2 + 2 + 2);
        cop.Ram[0x0D].Should().Be(0xA);
        cop.Pins.G.Should().Be(0xA);
        cop.Q.Should().Be(0x5A);
        cop.Pins.LDriven.Should().BeFalse("EN2 is clear");
    }

    /// <summary>
    ///  The timer counts at the start of every fourth cycle since power-up, the first included, and SKT skips once
    ///  after it overflows: reset leaves an overflow pending, and the next comes at the start of the 1,021st cycle
    ///  since power-up.
    /// </summary>
    [TestMethod]
    public void TimerOverflowsEvery1024Cycles()
    {
        byte[] rom = new byte[Cop421Processor<Cop421TestPins>.RomSize];
        Put(rom, 0x000, 0x41, 0x44);                // SKT: skips (reset's overflow)
        Put(rom, 0x002, 0x41, 0xC2);                // SKT, JP $002, until the timer overflows
        Put(rom, 0x004, 0xC4);                      // JP $004

        Cop421Processor<Cop421TestPins> cop = new(rom, new Cop421TestPins());
        Run(cop, cycles: 2);
        cop.ProgramCounter.Should().Be(2);
        cop.TimerOverflow.Should().BeFalse();
        Run(cop, cycles: 1018);
        cop.ProgramCounter.Should().BeLessThan(4, "the timer hasn't overflowed");
        Run(cop, cycles: 3);
        cop.ProgramCounter.Should().Be(4);
        cop.Timer.Should().Be(0);
    }

    /// <summary>
    ///  With EN0 clear, SIO shifts SI in each cycle and its top bit out on SO while EN3 is set, and SK pulses while the
    ///  SK latch is set; XAS exchanges A and SIO and loads the SK latch from the carry.
    /// </summary>
    [TestMethod]
    public void ShiftRegisterShifts()
    {
        Cop421Processor<Cop421TestPins> cop = Cop(
            0x33, 0x68,         // LEI 8: SO from SIO
            0x59,               // AISC 9: A = 9
            0x4F,               // XAS: SIO = 9 (C clear: SK latch clear)
            0x44,               // NOP: SIO shifts
            0x44);

        cop.Pins.SerialInput = true;
        Run(cop, cycles: 3);
        cop.Pins.SerialClockRises.Should().Be(3, "SK pulses each cycle while the latch is set");
        Run(cop, cycles: 1);
        cop.SkLatch.Should().BeFalse();
        cop.Pins.SerialClockRises.Should().Be(4, "XAS clears the latch after its cycle's pulse");
        cop.SerialRegister.Should().Be(0x3, "9 shifted left with a 1 in");
        cop.Pins.SerialOutput.Should().BeTrue("SIO's top bit was set");
        Run(cop, cycles: 1);
        cop.SerialRegister.Should().Be(0x7);
        cop.Pins.SerialOutput.Should().BeFalse();
        cop.Pins.SerialClockRises.Should().Be(4);
    }

    /// <summary>
    ///  With EN0 set, SIO counts down on each SI pulse (two cycles high, two low), SO is EN3, and SK is the SK latch.
    /// </summary>
    [TestMethod]
    public void CounterCountsPulses()
    {
        Cop421Processor<Cop421TestPins> cop = Cop(
            0x33, 0x69,         // LEI 9: counter mode, SO high
            0x5A,               // AISC 10
            0x22, 0x4F,         // SC, XAS: SIO = 10, SK latch still set
            0x44, 0x44, 0x44, 0x44, 0x44, 0x44, 0x44, 0x44);

        Run(cop, cycles: 5);
        cop.Pins.SerialClock.Should().BeTrue();
        cop.Pins.SerialOutput.Should().BeTrue();
        cop.SerialRegister.Should().Be(10);

        foreach (bool level in (bool[])[true, true, false, false, true, true, false, false])
        {
            cop.Pins.SerialInput = level;
            Run(cop, cycles: 1);
        }

        cop.SerialRegister.Should().Be(8);
    }

    private static Cop421Processor<Cop421TestPins> Cop(params byte[] program)
    {
        byte[] rom = new byte[Cop421Processor<Cop421TestPins>.RomSize];
        program.CopyTo(rom, 0);
        return new(rom, new Cop421TestPins());
    }

    private static void Put(byte[] rom, int address, params byte[] bytes) => bytes.CopyTo(rom, address);

    private static void Run(Cop421Processor<Cop421TestPins> cop, int cycles)
    {
        for (int i = 0; i < cycles; i++)
        {
            cop.Step();
        }
    }
}
