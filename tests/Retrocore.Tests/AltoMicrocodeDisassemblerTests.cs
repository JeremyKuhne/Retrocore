// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  The Alto microcode disassembler, on microinstructions built from the fields the <i>Alto Hardware Manual</i>
///  (May 1979) gives them; section numbers are the manual's.
/// </summary>
[TestClass]
public class AltoMicrocodeDisassemblerTests
{
    /// <summary>
    ///  Microinstructions in the processor's and the tasks' functions, without the constant ROM's contents.
    /// </summary>
    /// <param name="task">The task that runs it.</param>
    /// <param name="r">RSELECT.</param>
    /// <param name="alu">ALUF.</param>
    /// <param name="bs">BS.</param>
    /// <param name="f1">F1.</param>
    /// <param name="f2">F2.</param>
    /// <param name="t">LOADT.</param>
    /// <param name="l">LOADL.</param>
    /// <param name="next">NEXT, in octal.</param>
    /// <param name="expected">The expected text.</param>
    [TestMethod]
    // 8.3's example, L<-MD, TASK, :LOCA with LOCA at 325B.
    [DataRow(0, 0, 0, 5, 2, 0, false, true, "325", "L<- MD, TASK, :325")]
    // 2.1: the ALU's functions take the bus; MAR<- and L<- take the ALU's output.
    [DataRow(0, 3, 7, 0, 1, 0, false, true, "0", "MAR<- L<- R3+T, :0")]
    [DataRow(0, 3, 13, 0, 0, 0, false, true, "1", "L<- R3 AND NOT T, :1")]
    [DataRow(0, 3, 9, 0, 0, 0, false, true, "1", "L<- R3-T-1, :1")]
    [DataRow(0, 3, 11, 0, 0, 0, false, true, "1", "L<- R3+SKIP, :1")]
    // T<- takes the ALU's output after 0, 2, 5, 6, 12B, 13B and 14B, otherwise the bus.
    [DataRow(0, 2, 5, 0, 0, 0, true, true, "2", "L<- T<- R2+1, :2")]
    [DataRow(0, 2, 7, 0, 0, 0, true, true, "2", "L<- R2+T, T<- R2, :2")]
    [DataRow(0, 2, 12, 0, 0, 0, true, false, "2", "T<- R2.T, :2")]
    // MD<- takes the bus; with MAR<- it is XMAR<- (appendix A).
    [DataRow(0, 4, 1, 0, 0, 6, false, true, "3", "L<- T, MD<- R4, :3")]
    [DataRow(0, 4, 0, 0, 0, 6, false, false, "3", "MD<- R4, :3")]
    [DataRow(0, 1, 0, 0, 1, 6, false, false, "3", "XMAR<- R1, :3")]
    // The R load from the shifter, on L (2.1); BS 1 puts 0 on the bus.
    [DataRow(0, 5, 0, 1, 4, 0, false, false, "4", "R5<- L LSH 1, :4")]
    [DataRow(0, 5, 0, 1, 5, 0, false, true, "4", "L<- 0, R5<- L RSH 1, :4")]
    [DataRow(0, 5, 1, 1, 6, 0, false, true, "4", "L<- T, R5<- L LCY 8, :4")]
    // A shift without an R load feeds only the SH tests.
    [DataRow(0, 0, 1, 0, 4, 2, false, false, "5", "L LSH 1, SH<0, :5")]
    [DataRow(0, 0, 1, 0, 0, 3, false, false, "5", "SH=0, :5")]
    // A bus that reaches no destination is SINK<- when it is tested or has a source other than an R register or
    // BS 1's zero (ACSOURCE, which also dispatches, counts).
    [DataRow(0, 0, 1, 5, 0, 1, false, false, "6", "SINK<- MD, BUS=0, :6")]
    [DataRow(0, 0, 1, 7, 2, 4, false, false, "6", "SINK<- DISP, TASK, BUS, :6")]
    [DataRow(0, 0, 1, 0, 0, 5, false, true, "6", "L<- T, ALUCY, :6")]
    [DataRow(0, 0, 0, 2, 3, 0, false, false, "6", "BLOCK, :6")]
    [DataRow(0, 0, 0, 6, 0, 0, false, true, "6", "L<- MOUSE, :6")]
    // The emulator's F2 (3.4): the accumulators, DNS, MAGIC, IR<-, IDISP, BUSODD.
    [DataRow(0, 0, 0, 0, 0, 14, false, true, "7", "L<- ACSOURCE, :7")]
    [DataRow(0, 0, 0, 1, 0, 11, false, false, "7", "ACDEST<- L, :7")]
    [DataRow(0, 0, 0, 2, 0, 11, false, false, "7", "ACDEST, :7")]
    [DataRow(0, 4, 0, 0, 0, 11, false, true, "7", "L<- ACDEST(R4-R7), :7")]
    [DataRow(0, 5, 6, 0, 0, 14, false, true, "7", "L<- ACSOURCE(R4-R7)-1, :7")]
    [DataRow(0, 0, 0, 1, 0, 14, false, false, "7", "ACSOURCE<- L, :7")]
    [DataRow(0, 0, 1, 0, 0, 14, false, true, "7", "L<- T, SINK<- ACSOURCE, :7")]
    [DataRow(0, 4, 0, 0, 0, 14, false, false, "7", "SINK<- ACSOURCE(R4-R7), :7")]
    [DataRow(0, 4, 0, 1, 4, 10, false, false, "7", "DNS(R4-R7)<- L LSH 1, :7")]
    [DataRow(0, 0, 0, 1, 6, 10, false, false, "7", "DNS<- L LCY 8, :7")]
    [DataRow(0, 0, 0, 2, 0, 10, false, false, "7", "DNS<- L, :7")]
    [DataRow(0, 1, 0, 1, 4, 9, false, false, "7", "R1<- L MLSH 1, :7")]
    [DataRow(0, 1, 0, 1, 5, 9, false, false, "7", "R1<- L MRSH 1, :7")]
    [DataRow(0, 1, 0, 1, 0, 9, false, false, "7", "R1<- L, MAGIC, :7")]
    [DataRow(0, 0, 0, 5, 0, 12, false, true, "10", "L<- IR<- MD, :10")]
    [DataRow(0, 0, 5, 5, 0, 12, false, true, "10", "L<- MD+1, IR<- MD, :10")]
    [DataRow(0, 0, 1, 2, 0, 13, false, true, "10", "L<- T, IDISP, :10")]
    [DataRow(0, 0, 4, 5, 0, 8, false, true, "10", "L<- MD XOR T, BUSODD, :10")]
    [DataRow(0, 0, 0, 2, 0, 15, false, false, "10", "F2=17, :10")]
    // The control RAM's functions and the S registers (8).
    [DataRow(0, 2, 0, 0, 10, 0, true, false, "11", "T<- R2, RDRAM, :11")]
    [DataRow(0, 0, 0, 2, 9, 0, false, false, "11", "WRTRAM, :11")]
    [DataRow(0, 0, 0, 2, 8, 0, false, false, "11", "SWMODE, :11")]
    [DataRow(0, 3, 0, 0, 11, 0, false, false, "11", "RMR<- R3, :11")]
    [DataRow(0, 3, 0, 0, 13, 0, false, false, "11", "ESRB<- R3, :11")]
    [DataRow(0, 5, 0, 3, 0, 0, false, true, "11", "L<- S5, :11")]
    [DataRow(0, 0, 0, 3, 0, 0, false, true, "11", "L<- M, :11")]
    [DataRow(0, 7, 1, 4, 0, 0, false, true, "11", "L<- T, S7<- M, :11")]
    // The emulator's Ethernet and I/O functions (3.4, 7).
    [DataRow(0, 0, 0, 2, 14, 0, false, true, "12", "L<- RSNF, :12")]
    [DataRow(0, 0, 3, 2, 14, 0, false, true, "12", "L<- RSNF AND T, :12")]
    [DataRow(0, 0, 1, 0, 15, 0, false, false, "12", "SINK<- R0, STARTF, :12")]
    [DataRow(0, 0, 1, 2, 14, 0, false, false, "12", "SINK<- RSNF, :12")]
    [DataRow(0, 3, 1, 0, 0, 0, false, false, "12", ":12")]
    // The disk tasks (6).
    [DataRow(4, 0, 0, 3, 0, 0, false, true, "13", "L<- KSTAT, :13")]
    [DataRow(4, 0, 1, 3, 0, 0, false, true, "13", "L<- T, SINK<- KSTAT, :13")]
    [DataRow(14, 2, 0, 0, 15, 0, false, false, "13", "KDATA<- R2, :13")]
    [DataRow(14, 0, 1, 4, 0, 0, false, true, "13", "L<- T, SINK<- KDATA, :13")]
    [DataRow(4, 0, 0, 2, 11, 10, false, false, "13", "INCRECNO, RECNO, :13")]
    [DataRow(4, 0, 0, 2, 0, 15, false, false, "13", "F2=17, :13")]
    // The Ethernet task (7).
    [DataRow(7, 0, 0, 4, 0, 0, false, true, "14", "L<- EIDFCT, :14")]
    [DataRow(7, 0, 1, 2, 13, 14, false, false, "14", "EWFCT, EISFCT, :14")]
    [DataRow(7, 0, 0, 2, 11, 0, false, true, "14", "L<- EILFCT, :14")]
    [DataRow(7, 0, 1, 2, 11, 0, false, false, "14", "SINK<- EILFCT, :14")]
    [DataRow(7, 5, 0, 1, 12, 3, false, false, "14", "R5<- L, SINK<- 0 & EPFCT, SH=0, :14")]
    [DataRow(7, 0, 0, 5, 0, 8, false, false, "14", "EODFCT<- MD, :14")]
    [DataRow(7, 0, 1, 0, 0, 12, false, false, "14", "EBFCT, :14")]
    // The display tasks (4).
    [DataRow(9, 0, 0, 5, 0, 8, false, false, "15", "DDR<- MD, :15")]
    [DataRow(10, 0, 0, 5, 0, 9, false, false, "15", "CSR<- MD, :15")]
    [DataRow(11, 0, 1, 5, 0, 9, false, false, "15", "SINK<- MD, SETMODE, :15")]
    [DataRow(12, 0, 0, 2, 0, 8, false, false, "15", "EVENFIELD, :15")]
    [DataRow(9, 0, 0, 2, 0, 9, false, false, "15", "F2=11, :15")]
    // Outside the emulator and the RAM-related tasks, F1 10B-17B and BS 3-4 are the task's.
    [DataRow(1, 0, 0, 2, 8, 0, false, false, "16", "F1=10, :16")]
    [DataRow(1, 0, 0, 3, 0, 0, false, true, "16", "L<- BS3, :16")]
    public void DisassemblesInMuNotation(
        int task,
        int r,
        int alu,
        int bs,
        int f1,
        int f2,
        bool t,
        bool l,
        string next,
        string expected)
    {
        AltoMicroinstruction instruction = AltoMicroinstruction.Create(r, alu, bs, f1, f2, t, l, O(next));
        new AltoMicrocodeDisassembler().Disassemble(instruction, task).Should().Be(expected);
    }

    /// <summary>
    ///  A constant (F1 or F2 = 7) is the constant ROM's word at RSELECT and BS (2.2): by address without the ROM, by
    ///  value with it. BS 4-7 gate the ROM too, normally all ones; a word that isn't joins the bus.
    /// </summary>
    [TestMethod]
    public void WritesConstantsByAddressOrValue()
    {
        AltoMicroinstruction loadConstant = Mi(1, 0, 0, 0, 7, loadL: true);
        AltoMicroinstruction addConstant = Mi(1, 7, 2, 7, 0, loadL: true);
        AltoMicroinstruction fetch = Mi(2, 7, 5, 0, 0, loadL: true);
        AltoMicroinstruction sink = Mi(3, 1, 1, 7, 0);

        AltoMicrocodeDisassembler withoutRom = new();
        withoutRom.Disassemble(loadConstant, 0).Should().Be("L<- CONST[10], :0");
        withoutRom.Disassemble(addConstant, 0).Should().Be("L<- CONST[12]+T, :0");
        withoutRom.Disassemble(fetch, 0).Should().Be("L<- MD+T, :0");

        ushort[] constants = new ushort[AltoEngine<AltoTestHost>.ConstantRomSize];
        constants.AsSpan().Fill(0xFFFF);
        constants[O("10")] = (ushort)O("20");
        constants[O("12")] = 0xFFFF;
        constants[O("25")] = (ushort)O("377");
        constants[O("31")] = 1;
        constants[O("41")] = 0;
        constants[O("45")] = 0;

        AltoMicrocodeDisassembler withRom = new(constants: constants);
        withRom.Disassemble(loadConstant, 0).Should().Be("L<- 20, :0");
        withRom.Disassemble(addConstant, 0).Should().Be("L<- 177777+T, :0");
        withRom.Disassemble(fetch, 0).Should().Be("L<- (377 & MD)+T, :0");

        // A constant that reaches no destination is still written, and the R load doesn't happen.
        withRom.Disassemble(sink, 0).Should().Be("SINK<- 1, :0");
        withRom.Disassemble(Mi(4, 1, 1, 7, 0), 0).Should().Be("SINK<- 0, :0");

        // BS 4-7's word joins the bus whenever it isn't all ones, even when the bus reaches no destination.
        withRom.Disassemble(Mi(4, 0, 5, 0, 0), 0).Should().Be("SINK<- 0 & MD, :0");
    }

    /// <summary>
    ///  A RAM-related task other than the emulator has the control RAM's F1 functions, 13B being
    ///  <c>SRB&lt;-</c> with the 3K RAM and <c>RMR&lt;-</c> otherwise, and the S registers for BS 3 and 4 (8.1).
    /// </summary>
    [TestMethod]
    public void RamRelatedTasksHaveTheControlRamsFunctions()
    {
        AltoMicroinstruction loadBank = Mi(3, 0, 0, 11, 0);
        AltoMicroinstruction readS = Mi(5, 0, 3, 10, 0, loadL: true);

        AltoMicrocodeDisassembler threeK = new(AltoControlStoreConfiguration.ThreeKRam) { RamRelatedTasks = 0b11 };
        threeK.Disassemble(loadBank, 1).Should().Be("SRB<- R3, :0");
        threeK.Disassemble(loadBank, 0).Should().Be("RMR<- R3, :0");
        threeK.Disassemble(readS, 1).Should().Be("L<- S5, RDRAM, :0");
        threeK.Disassemble(readS, 2).Should().Be("L<- BS3, F1=12, :0");

        AltoMicrocodeDisassembler oneK = new(AltoControlStoreConfiguration.OneKRam) { RamRelatedTasks = 0b11 };
        oneK.Disassemble(loadBank, 1).Should().Be("RMR<- R3, :0");
    }

    /// <summary>
    ///  The arguments are checked.
    /// </summary>
    [TestMethod]
    public void ChecksItsArguments()
    {
        AltoMicroinstruction instruction = default;
        AltoMicrocodeDisassembler disassembler = new();

        disassembler.Invoking(d => d.Disassemble(instruction, 16)).Should().Throw<ArgumentOutOfRangeException>();
        disassembler.Invoking(d => d.Disassemble(instruction, -1)).Should().Throw<ArgumentOutOfRangeException>();
        FluentActions.Invoking(() => new AltoMicrocodeDisassembler(constants: new ushort[10]))
            .Should().Throw<ArgumentException>();

        FluentActions.Invoking(() => new AltoMicrocodeDisassembler((AltoControlStoreConfiguration)7))
            .Should().Throw<ArgumentOutOfRangeException>();
    }

    private static AltoMicroinstruction Mi(int r, int alu, int bs, int f1, int f2, bool loadL = false) =>
        AltoMicroinstruction.Create(r, alu, bs, f1, f2, loadT: false, loadL, next: 0);

    private static int O(string octal) => Convert.ToInt32(octal, 8);
}
