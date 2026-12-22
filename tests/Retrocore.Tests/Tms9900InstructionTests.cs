// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Tms9900;
using static Retrocore.Cpu.Tms9900.Tms9900Status;

namespace Retrocore.Tests;

/// <summary>
///  The TMS 9900's instructions against the <i>TMS 9900 Microprocessor Data Manual</i> (May 1976): the addressing
///  modes (§3.2), the status bits (§3.4) and the instruction descriptions (§3.5).
/// </summary>
[TestClass]
public class Tms9900InstructionTests
{
    /// <summary>
    ///  A adds and sets ST0-ST4: >7FFF + 1 overflows to a negative, >FFFF + 1 carries to zero.
    /// </summary>
    /// <param name="source">R1.</param>
    /// <param name="destination">R2.</param>
    /// <param name="result">R2 after.</param>
    /// <param name="status">ST0-ST4 after.</param>
    [TestMethod]
    [DataRow(0x0001, 0x7FFF, 0x8000, LogicalGreater | Overflow)]
    [DataRow(0x0001, 0xFFFF, 0x0000, Equal | Carry)]
    [DataRow(0x0002, 0x0003, 0x0005, LogicalGreater | ArithmeticGreater)]
    [DataRow(0x8000, 0x8000, 0x0000, Equal | Carry | Overflow)]
    public void AddSetsStatus(int source, int destination, int result, int status)
    {
        Tms9900TestCore core = new(0xA081);
        core[1] = (ushort)source;
        core[2] = (ushort)destination;

        core.Step();

        core[2].Should().Be((ushort)result);
        core.Status.Should().Be((ushort)status);
    }

    /// <summary>
    ///  S subtracts the source from the destination; carry is set when no borrow is needed.
    /// </summary>
    /// <param name="source">R1.</param>
    /// <param name="destination">R2.</param>
    /// <param name="result">R2 after.</param>
    /// <param name="status">ST0-ST4 after.</param>
    [TestMethod]
    [DataRow(0x0003, 0x0005, 0x0002, LogicalGreater | ArithmeticGreater | Carry)]
    [DataRow(0x0005, 0x0003, 0xFFFE, LogicalGreater)]
    [DataRow(0x0005, 0x0005, 0x0000, Equal | Carry)]
    [DataRow(0x0001, 0x8000, 0x7FFF, LogicalGreater | ArithmeticGreater | Carry | Overflow)]
    public void SubtractSetsStatus(int source, int destination, int result, int status)
    {
        Tms9900TestCore core = new(0x6081);
        core[1] = (ushort)source;
        core[2] = (ushort)destination;

        core.Step();

        core[2].Should().Be((ushort)result);
        core.Status.Should().Be((ushort)status);
    }

    /// <summary>
    ///  C compares the source to the destination: ST0 when the source is greater unsigned, ST1 when greater signed.
    /// </summary>
    /// <param name="source">R1.</param>
    /// <param name="destination">R2.</param>
    /// <param name="status">ST0-ST2 after.</param>
    [TestMethod]
    [DataRow(0x8000, 0x0001, LogicalGreater)]
    [DataRow(0x0001, 0x8000, ArithmeticGreater)]
    [DataRow(0x0002, 0x0001, LogicalGreater | ArithmeticGreater)]
    [DataRow(0x1234, 0x1234, Equal)]
    [DataRow(0x0001, 0x0002, 0)]
    public void CompareOrdersSourceAgainstDestination(int source, int destination, int status)
    {
        Tms9900TestCore core = new(0x8081);
        core[1] = (ushort)source;
        core[2] = (ushort)destination;

        core.Step();

        core.Status.Should().Be((ushort)status);
        core[2].Should().Be((ushort)destination);
    }

    /// <summary>
    ///  CI compares the register to the immediate, the register first.
    /// </summary>
    [TestMethod]
    public void CompareImmediateOrdersRegisterAgainstImmediate()
    {
        Tms9900TestCore core = new(0x0281, 0x0001);
        core[1] = 0x8000;

        core.Step();

        core.Status.Should().Be(LogicalGreater);
    }

    /// <summary>
    ///  A byte instruction's workspace register operand is its left byte, and the right byte is kept; the status
    ///  compares the byte, and ST5 gives its parity.
    /// </summary>
    [TestMethod]
    public void ByteInstructionsUseTheRegistersLeftByte()
    {
        Tms9900TestCore core = new(0xB081);
        core[1] = 0x7F11;
        core[2] = 0x0122;

        core.Step();

        core[2].Should().Be(0x8022);
        core.Status.Should().Be(LogicalGreater | Overflow | OddParity);
    }

    /// <summary>
    ///  A workspace register's byte is its left byte even when WP is odd: the bus has no A15.
    /// </summary>
    [TestMethod]
    public void OddWorkspacePointerStillUsesTheLeftByte()
    {
        Tms9900TestCore core = new(0x02E0, 0x8301, 0xD081);
        core[1] = 0x1234;
        core[2] = 0x5678;

        core.Step();
        core.Step();

        core[2].Should().Be(0x1278);
        core.Processor.Registers.WorkspacePointer.Should().Be(0x8301);
    }

    /// <summary>
    ///  MOVB to an odd address writes the word back with only its odd byte changed, after reading it; the parity is
    ///  the moved byte's.
    /// </summary>
    [TestMethod]
    public void MoveByteToOddAddressKeepsTheEvenByte()
    {
        Tms9900TestCore core = new(0xD801, 0x2001);
        core[1] = 0x0700;
        core.Bus.Load(0x2000, 0xAABB);

        core.Step();

        core.Bus.Word(0x2000).Should().Be(0xAA07);
        core.Status.Should().Be(LogicalGreater | ArithmeticGreater | OddParity);
        const Tms9900BusAccess OddRead = Tms9900BusAccess.ReadBeforeWrite | Tms9900BusAccess.OddByte;
        core.Bus.Cycles.Should().Contain((0x2000, OddRead, 0xAABB, BusOperation.Read));
        core.Bus.Cycles.Should().Contain((0x2000, Tms9900BusAccess.OddByte, 0xAA07, BusOperation.Write));
    }

    /// <summary>
    ///  Auto-increment adds 1 to the register for a byte and 2 for a word (§3.5.1 note 3).
    /// </summary>
    /// <param name="opcode">MOVB or MOV *R1+,R2.</param>
    /// <param name="step">The increment.</param>
    [TestMethod]
    [DataRow(0xD0B1, 1)]
    [DataRow(0xC0B1, 2)]
    public void AutoIncrementStepsByOperandSize(int opcode, int step)
    {
        Tms9900TestCore core = new((ushort)opcode);
        core[1] = 0x2000;

        core.Step();

        core[1].Should().Be((ushort)(0x2000 + step));
    }

    /// <summary>
    ///  Indexed addressing adds the register to the word after the instruction; symbolic uses the word alone.
    /// </summary>
    [TestMethod]
    public void IndexedAndSymbolicAddresses()
    {
        Tms9900TestCore core = new(0xC0A1, 0x2000, 0xC820, 0x2010, 0x2020);
        core[1] = 0x0010;
        core.Bus.Load(0x2010, 0x5555);

        core.Step();
        core[2].Should().Be(0x5555);

        core.Step();
        core.Bus.Word(0x2020).Should().Be(0x5555);
    }

    /// <summary>
    ///  SZC clears, SOC sets and XOR toggles the bits the source has.
    /// </summary>
    [TestMethod]
    public void LogicalInstructions()
    {
        Tms9900TestCore core = new(0x4081, 0xE0C1, 0x2901);
        core[1] = 0x00F0;
        core[2] = 0x0FFF;
        core[3] = 0x0F00;
        core[4] = 0x0FF0;

        core.Step();
        core.Step();
        core.Step();

        core[2].Should().Be(0x0F0F);
        core[3].Should().Be(0x0FF0);
        core[4].Should().Be(0x0F00);
    }

    /// <summary>
    ///  COC sets ST2 when the destination has ones wherever the source does; CZC when it has zeros there.
    /// </summary>
    /// <param name="opcode">COC or CZC R1,R2.</param>
    /// <param name="destination">R2.</param>
    /// <param name="equal">Whether ST2 is set.</param>
    [TestMethod]
    [DataRow(0x2081, 0x0F0F, true)]
    [DataRow(0x2081, 0x0F00, false)]
    [DataRow(0x2481, 0xF0F0, true)]
    [DataRow(0x2481, 0xF0F1, false)]
    public void CompareOnesAndZerosCorresponding(int opcode, int destination, bool equal)
    {
        Tms9900TestCore core = new((ushort)opcode);
        core[1] = 0x0F01;
        core[2] = (ushort)destination;

        core.Step();

        (core.Status == Equal).Should().Be(equal);
    }

    /// <summary>
    ///  MPY puts the unsigned product in D and D+1; with D = R15 the low word goes to the word after the workspace.
    /// </summary>
    [TestMethod]
    public void MultiplyFillsTwoRegisters()
    {
        Tms9900TestCore core = new(0x3BC1);
        core[1] = 0xFFFF;
        core[15] = 0xFFFF;

        core.Step();

        core[15].Should().Be(0xFFFE);
        core.Bus.Word(Tms9900TestCore.Workspace + 32).Should().Be(0x0001);
        core.Status.Should().Be(0);
    }

    /// <summary>
    ///  DIV leaves the quotient in D and the remainder in D+1; a divisor no more than D sets only ST4.
    /// </summary>
    [TestMethod]
    public void DivideOrOverflow()
    {
        Tms9900TestCore core = new(0x3C81, 0x3C81);
        core[1] = 0x0100;
        core[2] = 0x0012;
        core[3] = 0x3456;

        core.Step();

        core[2].Should().Be((ushort)(0x123456 / 0x100));
        core[3].Should().Be((ushort)(0x123456 % 0x100));
        core.Status.Should().Be(0);

        core.Step();

        core[2].Should().Be(0x1234);
        core.Status.Should().Be(Overflow);
    }

    /// <summary>
    ///  The single operand instructions and their status bits.
    /// </summary>
    /// <param name="opcode">The instruction on R1.</param>
    /// <param name="value">R1 before.</param>
    /// <param name="result">R1 after.</param>
    /// <param name="status">The status after.</param>
    [TestMethod]
    [DataRow(0x04C1, 0x1234, 0x0000, 0, DisplayName = "CLR")]
    [DataRow(0x0701, 0x1234, 0xFFFF, 0, DisplayName = "SETO")]
    [DataRow(0x0541, 0x00FF, 0xFF00, LogicalGreater, DisplayName = "INV")]
    [DataRow(0x0501, 0x0001, 0xFFFF, LogicalGreater, DisplayName = "NEG 1")]
    [DataRow(0x0501, 0x0000, 0x0000, Equal | Carry, DisplayName = "NEG 0")]
    [DataRow(0x0501, 0x8000, 0x8000, LogicalGreater | Overflow, DisplayName = "NEG >8000")]
    [DataRow(0x0741, 0xFFFE, 0x0002, LogicalGreater, DisplayName = "ABS -2")]
    [DataRow(0x0741, 0x0002, 0x0002, LogicalGreater | ArithmeticGreater, DisplayName = "ABS 2")]
    [DataRow(0x0741, 0x8000, 0x8000, LogicalGreater | Overflow, DisplayName = "ABS >8000")]
    [DataRow(0x0581, 0x7FFF, 0x8000, LogicalGreater | Overflow, DisplayName = "INC")]
    [DataRow(0x05C1, 0xFFFF, 0x0001, LogicalGreater | ArithmeticGreater | Carry, DisplayName = "INCT")]
    [DataRow(0x0601, 0x0000, 0xFFFF, LogicalGreater, DisplayName = "DEC 0")]
    [DataRow(0x0601, 0x8000, 0x7FFF, LogicalGreater | ArithmeticGreater | Carry | Overflow, DisplayName = "DEC >8000")]
    [DataRow(0x0641, 0x0002, 0x0000, Equal | Carry, DisplayName = "DECT")]
    [DataRow(0x06C1, 0x1234, 0x3412, 0, DisplayName = "SWPB")]
    public void SingleOperandInstructions(int opcode, int value, int result, int status)
    {
        Tms9900TestCore core = new((ushort)opcode);
        core[1] = (ushort)value;

        core.Step();

        core[1].Should().Be((ushort)result);
        core.Status.Should().Be((ushort)status);
    }

    /// <summary>
    ///  The shifts: carry is the last bit shifted out, SLA sets overflow if the sign changes at any point, and a
    ///  count of zero takes R0's low four bits, or 16 when those are zero.
    /// </summary>
    /// <param name="opcode">The shift of R1.</param>
    /// <param name="value">R1 before.</param>
    /// <param name="r0">R0.</param>
    /// <param name="result">R1 after.</param>
    /// <param name="status">The status after.</param>
    [TestMethod]
    [DataRow(0x0821, 0x8003, 0, 0xE000, LogicalGreater | Carry, DisplayName = "SRA 2")]
    [DataRow(0x0921, 0x8003, 0, 0x2000, LogicalGreater | ArithmeticGreater | Carry, DisplayName = "SRL 2")]
    [DataRow(0x0B11, 0x0001, 0, 0x8000, LogicalGreater | Carry, DisplayName = "SRC 1")]
    [DataRow(0x0A21, 0x2000, 0, 0x8000, LogicalGreater | Overflow, DisplayName = "SLA 2")]
    [DataRow(0x0A21, 0xC000, 0, 0x0000, Equal | Carry | Overflow, DisplayName = "SLA overflow on the way")]
    [DataRow(0x0A11, 0xC000, 0, 0x8000, LogicalGreater | Carry, DisplayName = "SLA keeps sign")]
    [DataRow(0x0901, 0x8000, 0x0003, 0x1000, LogicalGreater | ArithmeticGreater, DisplayName = "SRL by R0")]
    [DataRow(0x0B01, 0x1234, 0x0000, 0x1234, LogicalGreater | ArithmeticGreater, DisplayName = "SRC 16")]
    public void ShiftInstructions(int opcode, int value, int r0, int result, int status)
    {
        Tms9900TestCore core = new((ushort)opcode);
        core[0] = (ushort)r0;
        core[1] = (ushort)value;

        core.Step();

        core[1].Should().Be((ushort)result);
        core.Status.Should().Be((ushort)status);
    }

    /// <summary>
    ///  The immediate instructions; LI writes without reading the register.
    /// </summary>
    [TestMethod]
    public void ImmediateInstructions()
    {
        Tms9900TestCore core = new(0x0201, 0x8001, 0x0221, 0x7FFF, 0x0241, 0x00FF, 0x0261, 0x1200);

        core.Step();
        core[1].Should().Be(0x8001);
        core.Status.Should().Be(LogicalGreater);
        core.Bus.Cycles.Should().NotContain(cycle => cycle.Operation == BusOperation.Read && cycle.Address == 0x8302);

        core.Step();
        core[1].Should().Be(0x0000);
        core.Status.Should().Be(Equal | Carry);

        core[1] = 0x1234;
        core.Step();
        core[1].Should().Be(0x0034);

        core.Step();
        core[1].Should().Be(0x1234);
        core.Status.Should().Be(LogicalGreater | ArithmeticGreater | Carry, "ORI leaves the carry AI set");
    }

    /// <summary>
    ///  LWPI, LIMI, STWP and STST: LIMI changes only the mask, and the status register's unused bits read as zero.
    /// </summary>
    [TestMethod]
    public void InternalRegisterInstructions()
    {
        Tms9900TestCore core = new(0x0300, 0xFFF5, 0x02C1, 0x02E0, 0x8400, 0x02A1);
        core.Status = 0xFFFF;

        core.Step();
        core.Status.Should().Be(0xFE05);

        core.Step();
        core[1].Should().Be(0xFE05);

        core.Step();
        core.Step();
        core.Bus.Word(0x8402).Should().Be(0x8400);
    }

    /// <summary>
    ///  The jumps take the PC-relative displacement, a word count from the next instruction, when the status bits
    ///  match their conditions.
    /// </summary>
    /// <param name="opcode">The jump's high byte.</param>
    /// <param name="status">The status before.</param>
    /// <param name="taken">Whether it jumps.</param>
    [TestMethod]
    [DataRow(0x10, 0, true, DisplayName = "JMP")]
    [DataRow(0x11, 0, true, DisplayName = "JLT taken")]
    [DataRow(0x11, ArithmeticGreater, false, DisplayName = "JLT not taken")]
    [DataRow(0x12, LogicalGreater | Equal, true, DisplayName = "JLE equal")]
    [DataRow(0x12, LogicalGreater, false, DisplayName = "JLE greater")]
    [DataRow(0x13, Equal, true, DisplayName = "JEQ")]
    [DataRow(0x14, LogicalGreater, true, DisplayName = "JHE")]
    [DataRow(0x14, 0, false, DisplayName = "JHE low")]
    [DataRow(0x15, ArithmeticGreater, true, DisplayName = "JGT")]
    [DataRow(0x16, Equal, false, DisplayName = "JNE")]
    [DataRow(0x17, Carry, false, DisplayName = "JNC")]
    [DataRow(0x18, Carry, true, DisplayName = "JOC")]
    [DataRow(0x19, Overflow, false, DisplayName = "JNO")]
    [DataRow(0x1A, 0, true, DisplayName = "JL")]
    [DataRow(0x1A, Equal, false, DisplayName = "JL equal")]
    [DataRow(0x1B, LogicalGreater, true, DisplayName = "JH")]
    [DataRow(0x1B, LogicalGreater | Equal, false, DisplayName = "JH equal")]
    [DataRow(0x1C, OddParity, true, DisplayName = "JOP")]
    public void JumpConditions(int opcode, int status, bool taken)
    {
        Tms9900TestCore core = new((ushort)((opcode << 8) | 0xFE));
        core.Status = (ushort)status;

        core.Step();

        ushort target = (ushort)(taken ? Tms9900TestCore.Program - 2 : Tms9900TestCore.Program + 2);
        core.Processor.Registers.ProgramCounter.Should().Be(target);
    }

    /// <summary>
    ///  B branches to the operand's address, BL also saves the return address in R11.
    /// </summary>
    [TestMethod]
    public void BranchAndLink()
    {
        Tms9900TestCore core = new(0x06A0, 0x2000);
        core.Bus.Load(0x2000, 0x0451);
        core[1] = 0x3000;

        core.Step();
        core.Processor.Registers.ProgramCounter.Should().Be(0x2000);
        core[11].Should().Be(0x1004);

        core.Step();
        core.Processor.Registers.ProgramCounter.Should().Be(0x3000);
    }

    /// <summary>
    ///  BLWP takes the new WP and PC from the vector and keeps the old WP, PC and ST in the new R13-R15; RTWP
    ///  restores them.
    /// </summary>
    [TestMethod]
    public void BranchAndLoadWorkspaceAndReturn()
    {
        Tms9900TestCore core = new(0x0420, 0x2000);
        core.Bus.Load(0x2000, 0x8400, 0x3000);
        core.Bus.Load(0x3000, 0x0380);
        core.Status = 0xC003;

        core.Step();
        Tms9900Registers registers = core.Processor.Registers;
        registers.WorkspacePointer.Should().Be(0x8400);
        registers.ProgramCounter.Should().Be(0x3000);
        core.Bus.Word(0x841A).Should().Be(0x8300);
        core.Bus.Word(0x841C).Should().Be(0x1004);
        core.Bus.Word(0x841E).Should().Be(0xC003);

        core.Step();
        Tms9900Registers returned = new() { ProgramCounter = 0x1004, WorkspacePointer = 0x8300, Status = 0xC003 };
        core.Processor.Registers.Should().Be(returned);
    }

    /// <summary>
    ///  XOP n takes vector >0040 + 4n, puts the source's address in the new R11 and sets ST6, after saving the old
    ///  status in R15.
    /// </summary>
    [TestMethod]
    public void ExtendedOperation()
    {
        Tms9900TestCore core = new(0x2CA0, 0x2468);
        core.Bus.Load(0x0048, 0x8400, 0x3000);
        core.Status = 0x8002;

        core.Step();

        Tms9900Registers expected = new() { ProgramCounter = 0x3000, WorkspacePointer = 0x8400, Status = 0x8202 };
        core.Processor.Registers.Should().Be(expected);
        core.Bus.Word(0x8416).Should().Be(0x2468);
        core.Bus.Word(0x841E).Should().Be(0x8002);
    }

    /// <summary>
    ///  X runs the word at its operand as an instruction, without IAQ, taking that instruction's operand words from
    ///  after the X.
    /// </summary>
    [TestMethod]
    public void ExecuteRunsTheOperandAsAnInstruction()
    {
        Tms9900TestCore core = new(0x0481, 0x5678);
        core[1] = 0x0202;

        core.Step();

        core[2].Should().Be(0x5678);
        core.Processor.Registers.ProgramCounter.Should().Be(0x1004);
        core.Bus.Cycles.Count(cycle => (cycle.Access & Tms9900BusAccess.InstructionAcquisition) != 0).Should().Be(1);
        core.Bus.Cycles[0].Access.Should().Be(Tms9900BusAccess.InstructionAcquisition);
    }

    /// <summary>
    ///  SBO, SBZ and TB address R12's bits 3-14 plus the signed displacement; TB puts CRUIN in ST2.
    /// </summary>
    [TestMethod]
    public void SingleBitCruInstructions()
    {
        Tms9900TestCore core = new(0x1DFF, 0x1E02, 0x1F00);
        core[12] = 0x1100;
        core.Bus.CruInputs[0x880] = true;

        core.Step();
        core.Step();
        core.Step();

        core.Bus.CruWrites.Should().BeEmpty();
        core.Bus.CruReads.Should().Equal(0x880);
        core.Status.Should().Be(Equal);
    }

    /// <summary>
    ///  SBO with a negative displacement, and SBZ.
    /// </summary>
    [TestMethod]
    public void SingleBitCruOutputs()
    {
        Tms9900TestCore core = new(0x1DFF, 0x1E02);
        core[12] = 0x1100;

        core.Step();
        List<(ushort, bool)> first = [.. core.Bus.CruWrites];
        core.Step();

        first.Should().Equal((0x87F, true));
        core.Bus.CruWrites.Should().Equal((0x882, false));
    }

    /// <summary>
    ///  LDCR sends the source's low bits, least significant first, to ascending CRU bits; eight or fewer come from
    ///  the addressed byte, here R1's left byte, and set the parity.
    /// </summary>
    [TestMethod]
    public void LoadCommunicationRegisterByte()
    {
        Tms9900TestCore core = new(0x3101);
        core[1] = 0x0AFF;
        core[12] = 0x0040;

        core.Step();

        core.Bus.CruWrites.Should().Equal((0x20, false), (0x21, true), (0x22, false), (0x23, true));
        core.Status.Should().Be(LogicalGreater | ArithmeticGreater);
    }

    /// <summary>
    ///  LDCR with a count of zero sends all sixteen bits of the word.
    /// </summary>
    [TestMethod]
    public void LoadCommunicationRegisterWord()
    {
        Tms9900TestCore core = new(0x3001);
        core[1] = 0x8001;

        core.Step();

        core.Bus.CruWrites.Should().HaveCount(16);
        core.Bus.CruWrites[0].Should().Be((0, true));
        core.Bus.CruWrites[15].Should().Be((15, true));
        core.Bus.CruWrites.Skip(1).Take(14).Should().OnlyContain(write => !write.Value);
        core.Status.Should().Be(LogicalGreater);
    }

    /// <summary>
    ///  STCR stores ascending CRU bits right-justified, the first in the least significant bit; a byte goes to the
    ///  addressed byte, the other kept, with the unfilled bits cleared.
    /// </summary>
    [TestMethod]
    public void StoreCommunicationRegister()
    {
        Tms9900TestCore core = new(0x3501, 0x3401);
        core[1] = 0xFF55;
        core[12] = 0x0020;
        core.Bus.CruInputs[0x10] = true;
        core.Bus.CruInputs[0x12] = true;
        core.Bus.CruInputs[0x1F] = true;

        core.Step();
        core[1].Should().Be(0x0555);
        core.Status.Should().Be(LogicalGreater | ArithmeticGreater);

        core.Step();
        core[1].Should().Be(0x8005);
        core.Status.Should().Be(LogicalGreater);
    }

    /// <summary>
    ///  The external instructions pulse their code; RSET also clears the interrupt mask.
    /// </summary>
    [TestMethod]
    public void ExternalInstructions()
    {
        Tms9900TestCore core = new(0x0360, 0x03A0, 0x03C0, 0x03E0);
        core.Status = 0x800F;

        core.Step();
        core.Status.Should().Be(0x8000);
        core.Step();
        core.Step();
        core.Step();

        core.Status.Should().Be(0x8000);
        core.Processor.Registers.ProgramCounter.Should().Be(0x1008);
    }

    /// <summary>
    ///  Each external instruction's code is the A0-A2 levels the data manual gives (§2.6).
    /// </summary>
    /// <param name="opcode">The instruction.</param>
    /// <param name="code">The code on A0-A2.</param>
    [TestMethod]
    [DataRow(0x0340, 0b010, DisplayName = "IDLE")]
    [DataRow(0x0360, 0b011, DisplayName = "RSET")]
    [DataRow(0x03A0, 0b101, DisplayName = "CKON")]
    [DataRow(0x03C0, 0b110, DisplayName = "CKOF")]
    [DataRow(0x03E0, 0b111, DisplayName = "LREX")]
    public void ExternalInstructionCodes(int opcode, int code)
    {
        Tms9900TestCore core = new((ushort)opcode);

        core.Step();

        core.Bus.Externals.Should().Equal((Tms9900ExternalInstruction)code);
    }

    /// <summary>
    ///  The instruction word is read with IAQ, a destination is read before it is written, and the undefined
    ///  opcodes do nothing but advance the PC.
    /// </summary>
    [TestMethod]
    public void CyclesCarryTheirSideband()
    {
        Tms9900TestCore core = new(0xC081, 0x0C00);
        core[1] = 0x1111;

        core.Step();
        core.Bus.Cycles.Select(cycle => (cycle.Address, cycle.Access, cycle.Operation)).Should().Equal(
            (Tms9900TestCore.Program, Tms9900BusAccess.InstructionAcquisition, BusOperation.Read),
            ((ushort)0x8302, Tms9900BusAccess.None, BusOperation.Read),
            ((ushort)0x8304, Tms9900BusAccess.ReadBeforeWrite, BusOperation.Read),
            ((ushort)0x8304, Tms9900BusAccess.None, BusOperation.Write));

        Tms9900Registers before = core.Processor.Registers;
        core.Step();
        core.Processor.Registers.Should().Be(before with { ProgramCounter = 0x1004 });
    }
}
