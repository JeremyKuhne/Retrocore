// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  The TMS 9900's clocks and memory cycles against Table 3 and address modification tables A and B of the
///  <i>TMS 9900 Microprocessor Data Manual</i> (May 1976, §3.6).
/// </summary>
[TestClass]
public class Tms9900TimingTests
{
    /// <summary>
    ///  Each machine cycle comes where the <i>9900 Family Systems Design and Data Book</i>'s "Complete Listing of Machine
    ///  Cycles" (1978, pp. 4-89 to 4-105) puts it, with Table 3's one or two cycles more in <c>STCR</c>. The workspace
    ///  is at >8300; R0 is 3, R1 >2000 and R2 >0010.
    /// </summary>
    /// <param name="opcode">The instruction word.</param>
    /// <param name="operand">The word after it.</param>
    /// <param name="expected">
    ///  The cycles after the instruction's fetch and decoding, two clocks each: a memory cycle's direction and address,
    ///  <c>C</c> for a CRU bit, <c>X</c> for an external instruction's pulse, both in their cycle's second clock, and
    ///  <c>.</c> for an internal one, with a count for a run of them.
    /// </param>
    [TestMethod]
    [DataRow(0xA081, 0, "R8302 . R8304 . W8304", DisplayName = "A R1,R2")]
    [DataRow(0xC091, 0, "R8302 . R2000 . R8304 . W8304", DisplayName = "MOV *R1,R2")]
    [DataRow(0xC0B1, 0, "R8302 .2 W8302 R2000 . R8304 . W8304", DisplayName = "MOV *R1+,R2")]
    [DataRow(0xD0B1, 0, "R8302 . W8302 R2000 . R8304 . W8304", DisplayName = "MOVB *R1+,R2")]
    [DataRow(0xC0A0, 0x3000, ".2 R1002 . R3000 . R8304 . W8304", DisplayName = "MOV @>3000,R2")]
    [DataRow(0xC0A1, 0x3000, "R8302 . R1002 . R5000 . R8304 . W8304", DisplayName = "MOV @>3000(R1),R2")]
    [DataRow(0x8081, 0, "R8302 . R8304 .2", DisplayName = "C R1,R2")]
    [DataRow(0x2081, 0, "R8302 . R8304 .2", DisplayName = "COC R1,R2")]
    [DataRow(0x2881, 0, "R8302 . R8304 . W8304", DisplayName = "XOR R1,R2")]
    [DataRow(0x3881, 0, "R8302 . R8304 .18 W8304 . W8306", DisplayName = "MPY R1,R2")]
    [DataRow(0x3C81, 0, "R8302 . R8304 .2 R8306 .43 W8304 . W8306", DisplayName = "DIV R1,R2")]
    [DataRow(0x2C41, 0, "R8302 .3 R0044 . W0016 . W001E . W001C . W001A . R0046 .", DisplayName = "XOP R1,1")]
    [DataRow(0x04C1, 0, "R8302 . W8302", DisplayName = "CLR R1")]
    [DataRow(0x0741, 0, "R8302 .3", DisplayName = "ABS R1")]
    [DataRow(0x0451, 0, "R8302 . R2000 .", DisplayName = "B *R1")]
    [DataRow(0x0691, 0, "R8302 . R2000 .2 W8316", DisplayName = "BL *R1")]
    [DataRow(0x0411, 0, "R8302 . R2000 .2 W001E . W001C . W001A . R2002 .", DisplayName = "BLWP *R1")]
    [DataRow(0x0481, 0, "R8302 .3", DisplayName = "X R1, of a jump not taken")]
    [DataRow(0x30C1, 0, "R8302 .4 R8318 . C C C .", DisplayName = "LDCR R1,3")]
    [DataRow(0x34C1, 0, "R8302 . R8318 .2 C C C .10 W8302", DisplayName = "STCR R1,3")]
    [DataRow(0x1D05, 0, ". R8318 . C", DisplayName = "SBO")]
    [DataRow(0x1F05, 0, ". R8318 . C", DisplayName = "TB")]
    [DataRow(0x1001, 0, ".3", DisplayName = "JMP")]
    [DataRow(0x1301, 0, ".2", DisplayName = "JEQ, not taken")]
    [DataRow(0x0A21, 0, "R8302 .3 W8302 .", DisplayName = "SLA R1,2")]
    [DataRow(0x0A01, 0, "R8302 .2 R8300 .5 W8302 .", DisplayName = "SLA R1,0")]
    [DataRow(0x0221, 0, ". R8302 R1002 . W8302", DisplayName = "AI")]
    [DataRow(0x0281, 0, "R8302 . R1002 .2", DisplayName = "CI")]
    [DataRow(0x0201, 0, ". R1002 . W8302", DisplayName = "LI")]
    [DataRow(0x02E0, 0, ". R1002 .", DisplayName = "LWPI")]
    [DataRow(0x02A1, 0, ". W8302", DisplayName = "STWP")]
    [DataRow(0x03A0, 0, ". X .2", DisplayName = "CKON")]
    [DataRow(0x0380, 0, ". R831E R831C R831A .", DisplayName = "RTWP")]
    public void MachineCyclesComeWhereTheListingPutsThem(int opcode, int operand, string expected)
    {
        Tms9900TestCore core = new((ushort)opcode, (ushort)operand)
        {
            [0] = 3,
            [1] = 0x2000,
            [2] = 0x0010
        };

        // X runs >1301, a jump that ST2 clear doesn't take.
        if (opcode == 0x0481) { core[1] = 0x1301; }
        Cycles(core).Should().Equal(Expand($"R1000 . {expected}"));
    }

    /// <summary>
    ///  RESET, LOAD and the interrupts store the context from R15 down and read the new PC last.
    /// </summary>
    [TestMethod]
    public void SequencesReadThePcAfterStoringTheContext()
    {
        const string Store = "W001E . W001C . W001A .";
        Tms9900TestCore core = new();
        core.Processor.Reset();
        Cycles(core).Should().Equal(Expand($".3 R0000 . {Store} R0002 ."));

        core = new();
        core.Processor.Load();
        Cycles(core).Should().Equal(Expand($". RFFFC . {Store} RFFFE ."));

        core = new() { Status = 0xF };
        core.Processor.InterruptLevel = 2;
        Cycles(core).Should().Equal(Expand($". R0008 . {Store} R000A ."));
    }

    // The notation above with its runs of internal cycles spelled out.
    private static IEnumerable<string> Expand(string cycles) => cycles.Split(' ').SelectMany(static cycle =>
        cycle.Length > 1 && cycle[0] == '.' ? Enumerable.Repeat(".", int.Parse(cycle.AsSpan(1))) : [cycle]);

    // A step's machine cycles, one string each.
    private static List<string> Cycles(Tms9900TestCore core)
    {
        List<string> cycles = [];
        ulong reached = core.Processor.Clocks;
        core.Bus.Observe = access =>
        {
            ulong clock = core.Processor.Clocks;
            Idle(clock & ~1UL);
            (clock & 1).Should().Be(access is "C" or "X" ? 1UL : 0UL);
            cycles.Add(access);
            reached = (clock & ~1UL) + 2;
        };

        core.Processor.Step();
        Idle(core.Processor.Clocks);
        return cycles;

        void Idle(ulong until) => cycles.AddRange(Enumerable.Repeat(".", (int)(until - reached) / 2));
    }

    /// <summary>
    ///  Each instruction in its simplest form, with any general operands in workspace registers, takes Table 3's
    ///  clocks (C) and memory cycles (M). R1 holds the value given, R2 >0010 and the other registers zero.
    /// </summary>
    /// <param name="opcode">The instruction word.</param>
    /// <param name="operand">The word after it, or -1 for none.</param>
    /// <param name="r1">R1's value.</param>
    /// <param name="clocks">Table 3's C.</param>
    /// <param name="cycles">Table 3's M.</param>
    [TestMethod]
    [DataRow(0xA081, -1, 0x2000, 14, 4, DisplayName = "A")]
    [DataRow(0xB081, -1, 0x2000, 14, 4, DisplayName = "AB")]
    [DataRow(0x0741, -1, 0x2000, 12, 2, DisplayName = "ABS (MSB = 0)")]
    [DataRow(0x0741, -1, 0x8001, 14, 3, DisplayName = "ABS (MSB = 1)")]
    [DataRow(0x0221, 0x1234, 0x2000, 14, 4, DisplayName = "AI")]
    [DataRow(0x0241, 0x1234, 0x2000, 14, 4, DisplayName = "ANDI")]
    [DataRow(0x0441, -1, 0x2000, 8, 2, DisplayName = "B")]
    [DataRow(0x0681, -1, 0x2000, 12, 3, DisplayName = "BL")]
    [DataRow(0x0401, -1, 0x2000, 26, 6, DisplayName = "BLWP")]
    [DataRow(0x8081, -1, 0x2000, 14, 3, DisplayName = "C")]
    [DataRow(0x9081, -1, 0x2000, 14, 3, DisplayName = "CB")]
    [DataRow(0x0281, 0x1234, 0x2000, 14, 3, DisplayName = "CI")]
    [DataRow(0x03C0, -1, 0x2000, 12, 1, DisplayName = "CKOF")]
    [DataRow(0x03A0, -1, 0x2000, 12, 1, DisplayName = "CKON")]
    [DataRow(0x04C1, -1, 0x2000, 10, 3, DisplayName = "CLR")]
    [DataRow(0x2081, -1, 0x2000, 14, 3, DisplayName = "COC")]
    [DataRow(0x2481, -1, 0x2000, 14, 3, DisplayName = "CZC")]
    [DataRow(0x0601, -1, 0x2000, 10, 3, DisplayName = "DEC")]
    [DataRow(0x0641, -1, 0x2000, 10, 3, DisplayName = "DECT")]
    [DataRow(0x3C81, -1, 0x0001, 16, 3, DisplayName = "DIV (ST4 is set)")]
    [DataRow(0x0340, -1, 0x2000, 12, 1, DisplayName = "IDLE")]
    [DataRow(0x0581, -1, 0x2000, 10, 3, DisplayName = "INC")]
    [DataRow(0x05C1, -1, 0x2000, 10, 3, DisplayName = "INCT")]
    [DataRow(0x0541, -1, 0x2000, 10, 3, DisplayName = "INV")]
    [DataRow(0x1001, -1, 0x2000, 10, 1, DisplayName = "Jump (PC is changed)")]
    [DataRow(0x1301, -1, 0x2000, 8, 1, DisplayName = "Jump (PC is not changed)")]
    [DataRow(0x3001, -1, 0x2000, 52, 3, DisplayName = "LDCR (C = 0)")]
    [DataRow(0x3201, -1, 0x2000, 36, 3, DisplayName = "LDCR (C = 8)")]
    [DataRow(0x3241, -1, 0x2000, 38, 3, DisplayName = "LDCR (C = 9)")]
    [DataRow(0x0201, 0x1234, 0x2000, 12, 3, DisplayName = "LI")]
    [DataRow(0x0300, 0x0002, 0x2000, 16, 2, DisplayName = "LIMI")]
    [DataRow(0x03E0, -1, 0x2000, 12, 1, DisplayName = "LREX")]
    [DataRow(0x02E0, 0x8300, 0x2000, 10, 2, DisplayName = "LWPI")]
    [DataRow(0xC081, -1, 0x2000, 14, 4, DisplayName = "MOV")]
    [DataRow(0xD081, -1, 0x2000, 14, 4, DisplayName = "MOVB")]
    [DataRow(0x3881, -1, 0x2000, 52, 5, DisplayName = "MPY")]
    [DataRow(0x0501, -1, 0x2000, 12, 3, DisplayName = "NEG")]
    [DataRow(0x0261, 0x1234, 0x2000, 14, 4, DisplayName = "ORI")]
    [DataRow(0x0360, -1, 0x2000, 12, 1, DisplayName = "RSET")]
    [DataRow(0x0380, -1, 0x2000, 14, 4, DisplayName = "RTWP")]
    [DataRow(0x6081, -1, 0x2000, 14, 4, DisplayName = "S")]
    [DataRow(0x7081, -1, 0x2000, 14, 4, DisplayName = "SB")]
    [DataRow(0x1D05, -1, 0x2000, 12, 2, DisplayName = "SBO")]
    [DataRow(0x1E05, -1, 0x2000, 12, 2, DisplayName = "SBZ")]
    [DataRow(0x0701, -1, 0x2000, 10, 3, DisplayName = "SETO")]
    [DataRow(0x0A31, -1, 0x2000, 18, 3, DisplayName = "Shift (C = 3)")]
    [DataRow(0x0801, -1, 0x2000, 52, 4, DisplayName = "Shift (C = 0, R0 bits 12-15 = 0)")]
    [DataRow(0xE081, -1, 0x2000, 14, 4, DisplayName = "SOC")]
    [DataRow(0xF081, -1, 0x2000, 14, 4, DisplayName = "SOCB")]
    [DataRow(0x3401, -1, 0x2000, 60, 4, DisplayName = "STCR (C = 0)")]
    [DataRow(0x35C1, -1, 0x2000, 42, 4, DisplayName = "STCR (C = 7)")]
    [DataRow(0x3601, -1, 0x2000, 44, 4, DisplayName = "STCR (C = 8)")]
    [DataRow(0x3641, -1, 0x2000, 58, 4, DisplayName = "STCR (C = 9)")]
    [DataRow(0x02C1, -1, 0x2000, 8, 2, DisplayName = "STST")]
    [DataRow(0x02A1, -1, 0x2000, 8, 2, DisplayName = "STWP")]
    [DataRow(0x06C1, -1, 0x2000, 10, 3, DisplayName = "SWPB")]
    [DataRow(0x4081, -1, 0x2000, 14, 4, DisplayName = "SZC")]
    [DataRow(0x5081, -1, 0x2000, 14, 4, DisplayName = "SZCB")]
    [DataRow(0x1F05, -1, 0x2000, 12, 2, DisplayName = "TB")]
    [DataRow(0x2C41, -1, 0x2000, 36, 8, DisplayName = "XOP")]
    [DataRow(0x2881, -1, 0x2000, 14, 4, DisplayName = "XOR")]
    [DataRow(0x0000, -1, 0x2000, 6, 1, DisplayName = "Undefined >0000")]
    [DataRow(0x01FF, -1, 0x2000, 6, 1, DisplayName = "Undefined >01FF")]
    [DataRow(0x0320, -1, 0x2000, 6, 1, DisplayName = "Undefined >0320")]
    [DataRow(0x033F, -1, 0x2000, 6, 1, DisplayName = "Undefined >033F")]
    [DataRow(0x0780, -1, 0x2000, 6, 1, DisplayName = "Undefined >0780")]
    [DataRow(0x0C00, -1, 0x2000, 6, 1, DisplayName = "Undefined >0C00")]
    [DataRow(0x0FFF, -1, 0x2000, 6, 1, DisplayName = "Undefined >0FFF")]
    public void InstructionTakesTableThreeTime(int opcode, int operand, int r1, int clocks, int cycles)
    {
        Tms9900TestCore core = operand < 0 ? new((ushort)opcode) : new((ushort)opcode, (ushort)operand);
        core[1] = (ushort)r1;
        core[2] = 0x0010;

        core.Step().Should().Be((clocks, cycles));
    }

    /// <summary>
    ///  A shift whose count comes from R0's bits 12-15 takes 20 + 2N clocks and 4 cycles.
    /// </summary>
    [TestMethod]
    public void ShiftByRegisterZeroCountTakesTwentyPlusTwiceTheCount()
    {
        Tms9900TestCore core = new(0x0801);
        core[0] = 0xFFF5;

        core.Step().Should().Be((30, 4));
    }

    /// <summary>
    ///  DIV that does not overflow takes 6 cycles and, until the data manual's dependence on the partial quotient is
    ///  settled, the middle of Table 3's 92-124 clocks.
    /// </summary>
    [TestMethod]
    public void DivideTakesSixCyclesWithinTableThreeRange()
    {
        Tms9900TestCore core = new(0x3C81);
        core[1] = 0x2000;
        core[2] = 0x0010;

        (int clocks, int cycles) = core.Step();
        cycles.Should().Be(6);
        clocks.Should().BeInRange(92, 124);
    }

    /// <summary>
    ///  <c>X</c> adds its 8 clocks and 2 cycles to the executed instruction's, less that instruction's 4 clocks and
    ///  acquisition (Table 3, note **): X of a register holding <c>MOV R2,R3</c> takes 8 + 14 - 4 clocks and 2 + 4 - 1
    ///  cycles.
    /// </summary>
    [TestMethod]
    public void ExecuteAddsTheExecutedInstructionLessItsAcquisition()
    {
        Tms9900TestCore core = new(0x0481);
        core[1] = 0xC0C2;

        core.Step().Should().Be((18, 5));
    }

    /// <summary>
    ///  The source and destination modes add table A's clocks and cycles to a word instruction's.
    /// </summary>
    /// <param name="opcode">A <c>MOV</c> with the modes.</param>
    /// <param name="operand">The address word, or -1 for none.</param>
    /// <param name="clocks">14 plus table A's clocks.</param>
    /// <param name="cycles">4 plus table A's cycles.</param>
    [TestMethod]
    [DataRow(0xC091, -1, 18, 5, DisplayName = "MOV *R1,R2")]
    [DataRow(0xC0B1, -1, 22, 6, DisplayName = "MOV *R1+,R2")]
    [DataRow(0xC0A0, 0x2000, 22, 5, DisplayName = "MOV @>2000,R2")]
    [DataRow(0xC0A1, 0x2000, 22, 6, DisplayName = "MOV @>2000(R1),R2")]
    [DataRow(0xC481, -1, 18, 5, DisplayName = "MOV R1,*R2")]
    [DataRow(0xCC81, -1, 22, 6, DisplayName = "MOV R1,*R2+")]
    [DataRow(0xC801, 0x2000, 22, 5, DisplayName = "MOV R1,@>2000")]
    [DataRow(0xC881, 0x2000, 22, 6, DisplayName = "MOV R1,@>2000(R2)")]
    public void WordAddressModesAddTableA(int opcode, int operand, int clocks, int cycles)
    {
        Tms9900TestCore core = operand < 0 ? new((ushort)opcode) : new((ushort)opcode, (ushort)operand);
        core[1] = 0x2000;
        core[2] = 0x2100;

        core.Step().Should().Be((clocks, cycles));
    }

    /// <summary>
    ///  A byte instruction's auto-increment takes table B's 6 clocks, not table A's 8, which a word-sized LDCR keeps.
    /// </summary>
    /// <param name="opcode">A <c>MOVB</c> or <c>LDCR</c> with an auto-increment source.</param>
    /// <param name="clocks">The instruction's clocks plus 6 (8 for a count above 8, table A).</param>
    /// <param name="cycles">Its cycles plus 2.</param>
    [TestMethod]
    [DataRow(0xD0B1, 20, 6, DisplayName = "MOVB *R1+,R2")]
    [DataRow(0x3231, 42, 5, DisplayName = "LDCR *R1+,8")]
    [DataRow(0x3271, 46, 5, DisplayName = "LDCR *R1+,9 (table A)")]
    public void ByteAutoIncrementTakesTableB(int opcode, int clocks, int cycles)
    {
        Tms9900TestCore core = new((ushort)opcode);
        core[1] = 0x2000;

        core.Step().Should().Be((clocks, cycles));
    }

    /// <summary>
    ///  Wait states add W clocks to each memory cycle: the data manual's example, <c>MOVB</c> with a symbolic source
    ///  and two wait states, takes 22 + 2 × 5 = 32 clocks.
    /// </summary>
    [TestMethod]
    public void WaitStatesAddToEachMemoryCycle()
    {
        Tms9900TestCore core = new(0xD0A0, 0x2000);
        core.Bus.Respond = (_, _) => BusResponse.AcknowledgedAfter(2);

        core.Step().Should().Be((32, 5));
    }

    /// <summary>
    ///  The RESET sequence takes 26 clocks and 5 cycles; LOAD and an interrupt take 22 and 5.
    /// </summary>
    [TestMethod]
    public void SequencesTakeTableThreeTime()
    {
        Tms9900TestCore core = new(0x1000, 0x1000);
        core.Processor.Reset();
        core.Step().Should().Be((26, 5));

        core.Processor.Load();
        core.Step().Should().Be((22, 5));

        core.Status = 0x000F;
        core.Step();
        core.Processor.InterruptLevel = 1;
        core.Step().Should().Be((22, 5));
    }
}
