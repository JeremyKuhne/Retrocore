// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  The Alto's microcoded processor, on microcode written for each test from the rules and examples of the <i>Alto
///  Hardware Manual</i> (May 1979); section numbers are the manual's.
/// </summary>
[TestClass]
public class AltoEngineTests
{
    /// <summary>
    ///  Section 8.3's example: <c>L&lt;-MD, TASK, :LOCA</c> with LOCA at 325B is 132B and 100325B in the control
    ///  RAM's form, F1's and F2's high bits and LOADL complemented.
    /// </summary>
    [TestMethod]
    public void MicroinstructionHasTheControlRamForm()
    {
        AltoMicroinstruction mi = AltoMicroinstruction.Create(
            rSelect: 0,
            aluFunction: 0,
            busSource: AltoBusSource.ReadMemoryData,
            function1: AltoFunction1.Task,
            function2: 0,
            loadT: false,
            loadL: true,
            next: O("325"));

        uint ram = mi.ToControlRamForm();
        (ram >> 16).Should().Be((uint)O("132"));
        (ram & 0xFFFF).Should().Be((uint)O("100325"));
        AltoMicroinstruction.FromControlRamForm(ram).Should().Be(mi);
        mi.RSelect.Should().Be(0);
        mi.BusSource.Should().Be(AltoBusSource.ReadMemoryData);
        mi.Function1.Should().Be(AltoFunction1.Task);
        mi.LoadL.Should().BeTrue();
        mi.LoadT.Should().BeFalse();
        mi.Next.Should().Be(O("325"));
        mi.ToString().Should().Be("R=0 ALUF=0 BS=5 F1=2 F2=0 T=0 L=1 NEXT=325");
    }

    /// <summary>
    ///  Section 2.1's ALU functions and their carries: arithmetic carries out of bit 0, logic never; BUS+SKIP adds
    ///  SKIP.
    /// </summary>
    /// <param name="function">ALUF.</param>
    /// <param name="bus">The bus.</param>
    /// <param name="t">T.</param>
    /// <param name="skip">SKIP.</param>
    /// <param name="expected">The expected result.</param>
    /// <param name="expectedCarry">The carry after.</param>
    [TestMethod]
    [DataRow(0, 0x1234, 0x00FF, false, 0x1234, false)]
    [DataRow(1, 0x1234, 0x00FF, false, 0x00FF, false)]
    [DataRow(2, 0x1200, 0x00FF, false, 0x12FF, false)]
    [DataRow(3, 0x1234, 0x00FF, false, 0x0034, false)]
    [DataRow(4, 0x1234, 0x00FF, false, 0x12CB, false)]
    [DataRow(5, 0xFFFF, 0, false, 0x0000, true)]
    [DataRow(5, 0x0001, 0, false, 0x0002, false)]
    [DataRow(6, 0x0000, 0, false, 0xFFFF, false)]
    [DataRow(6, 0x0005, 0, false, 0x0004, true)]
    [DataRow(7, 0x8000, 0x8001, false, 0x0001, true)]
    [DataRow(8, 0x0005, 0x0003, false, 0x0002, true)]
    [DataRow(8, 0x0003, 0x0005, false, 0xFFFE, false)]
    [DataRow(9, 0x0005, 0x0003, false, 0x0001, true)]
    [DataRow(9, 0x0005, 0x0005, false, 0xFFFF, false)]
    [DataRow(10, 0x0001, 0x0002, false, 0x0004, false)]
    [DataRow(10, 0xFFFF, 0x0000, false, 0x0000, true)]
    [DataRow(11, 0x0010, 0, true, 0x0011, false)]
    [DataRow(11, 0x0010, 0, false, 0x0010, false)]
    [DataRow(12, 0x1234, 0x00FF, false, 0x0034, false)]
    [DataRow(13, 0x1234, 0x00FF, false, 0x1200, false)]
    public void AluComputesSectionTwoPointOnesTable(
        int function,
        int bus,
        int t,
        bool skip,
        int expected,
        bool expectedCarry)
    {
        AltoAlu.Compute(function, (ushort)bus, (ushort)t, skip, out bool carry).Should().Be((ushort)expected);
        carry.Should().Be(expectedCarry);
    }

    /// <summary>
    ///  T loads from the ALU's output after ALUF 0, 2, 5, 6, 12B, 13B and 14B, and from the bus after the rest.
    /// </summary>
    [TestMethod]
    public void TLoadsFromTheAluAfterTheStarredFunctions()
    {
        Enumerable.Range(0, 16).Where(AltoAlu.LoadsTFromAlu).Should().Equal(0, 2, 5, 6, 10, 11, 12);

        // BUS+1 loads T from the ALU, BUS+T from the bus.
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, r: 4, alu: 5, t: true)),
            (1, I(2, bs: AltoBusSource.ReadR, r: 4, alu: 7, t: true)));

        alto.R[4] = 0x0100;
        alto.Step();
        alto.T.Should().Be(0x0101);
        alto.Step();
        alto.T.Should().Be(0x0100);
    }

    /// <summary>
    ///  A reset starts each task at the address of its number, in ROM0 or RAM0 as the reset mode register says, and
    ///  sets that register to all ones; the emulator runs first (sections 2.4 and 8.4).
    /// </summary>
    [TestMethod]
    public void ResetStartsEachTaskAtItsNumber()
    {
        AltoEngine<AltoTestHost> alto = Engine((0, I(1)), (1, I(1)));

        alto.InstructionAddress.Should().Be(0);
        alto.InstructionBank.Should().Be(AltoMicrocodeBank.Rom0);
        alto.GetMicroProgramCounter(AltoTasks.DiskWord).Should().Be(AltoTasks.DiskWord);
        alto.ResetMode.Should().Be(0xFFFF);

        // RMR<- 177776B starts the emulator in RAM0 at the next reset.
        AltoEngine<AltoTestHost> rmr = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, r: 7, f1: AltoFunction1.LoadResetMode)),
            (1, I(1)));

        rmr.R[7] = 0xFFFE;
        rmr.Ram(0)[0] = I(5);
        rmr.Step();
        rmr.ResetMode.Should().Be(0xFFFE);
        rmr.Reset();
        rmr.InstructionBank.Should().Be(AltoMicrocodeBank.Ram0);
        rmr.InstructionAddress.Should().Be(0);
        rmr.GetMicrocodeBank(AltoTasks.Ethernet).Should().Be(AltoMicrocodeBank.Rom0);
        rmr.ResetMode.Should().Be(0xFFFF);
        rmr.GetMicroProgramCounter(0).Should().Be(5);

        // RMR<- is the emulator's even if it is not wired as RAM-related (appendix A).
        AltoEngine<AltoTestHost> unwired = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, r: 7, f1: AltoFunction1.LoadResetMode)),
            (1, I(1)));

        unwired.RamRelatedTasks = 0;
        unwired.R[7] = 0x1234;
        unwired.Step();
        unwired.ResetMode.Should().Be(0x1234);
        unwired.Host.Executed.Should().BeEmpty();
    }

    /// <summary>
    ///  Section 2.4's example: the processor fetches one ahead, so SH&lt;0 at 100B modifies the NEXT of 101B, the
    ///  instruction already fetched: 100B, 101B, 102B if L is not negative, and 100B, 101B, 103B if it is.
    /// </summary>
    /// <param name="l">L as the instruction begins.</param>
    /// <param name="expected">The expected result.</param>
    [TestMethod]
    [DataRow(0x0001, 0x42)]
    [DataRow(0x8000, 0x43)]
    public void BranchConditionModifiesTheInstructionAfterNext(int l, int expected)
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(0x40)),
            (0x40, I(0x41, f2: AltoFunction2.ShifterIsNegative)),
            (0x41, I(0x42)));

        alto.L = (ushort)l;
        alto.Step();
        alto.InstructionAddress.Should().Be(0x40);
        alto.Step();
        alto.InstructionAddress.Should().Be(0x41);
        alto.Step();
        alto.InstructionAddress.Should().Be(expected);
    }

    /// <summary>
    ///  Section 2.4's task switching table: TASK in C lets D run in its own task before the new task's J; J's device
    ///  drops its wakeup (BLOCK), and TASK in K returns to the emulator after L.
    /// </summary>
    [TestMethod]
    public void TaskSwitchTakesEffectOneInstructionLater()
    {
        const int a = 0x20;
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(a)),
            (a, I(a + 1)),
            (a + 1, I(a + 2)),
            (a + 2, I(a + 3, f1: AltoFunction1.Task)),
            (a + 3, I(a + 4)),
            (a + 4, I(a + 5)),
            (a + 5, I(a + 6)),
            (AltoTasks.DiskSector, I(0x40, f1: AltoFunction1.Block)),
            (0x40, I(0x41, f1: AltoFunction1.Task)),
            (0x41, I(0x42)));

        alto.Host.WakeupRequests = 1 << AltoTasks.DiskSector;
        alto.Host.TaskExecute = (functions, _) =>
        {
            if (functions.Function1 == AltoFunction1.Block)
            {
                alto.Host.WakeupRequests = 0;
            }
        };

        List<(int Address, int Task)> run = [];
        for (int i = 0; i < 11; i++)
        {
            run.Add((alto.InstructionAddress, alto.InstructionTask));
            alto.Step();
        }

        run.Should().Equal(
            (0, 0),
            (a, 0),
            (a + 1, 0),
            (a + 2, 0),
            (a + 3, 0),
            (AltoTasks.DiskSector, AltoTasks.DiskSector),
            (0x40, AltoTasks.DiskSector),
            (0x41, AltoTasks.DiskSector),
            (a + 4, 0),
            (a + 5, 0),
            (a + 6, 0));

        alto.Host.Executed.Should().ContainSingle()
            .Which.Functions.Should().Be(new AltoTaskFunctions(AltoTasks.DiskSector, 0, AltoFunction1.Block, 0));
    }

    /// <summary>
    ///  Section 2.3's Alto II simple fetch: MAR&lt;-, one required instruction, then &lt;-MD suspends for two cycles
    ///  and takes the word in cycle 5.
    /// </summary>
    [TestMethod]
    public void FetchSuspendsUntilCycleFive()
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, r: 1, f1: AltoFunction1.LoadMar)),
            (1, I(2)),
            (2, I(3, bs: AltoBusSource.ReadMemoryData, l: true)),
            (3, I(3)));

        alto.R[1] = 0x1234;
        alto.Host.Memory[0x1234] = 0xBEEF;

        bool[] suspended = new bool[5];
        for (int i = 0; i < suspended.Length; i++)
        {
            alto.Step();
            suspended[i] = alto.Suspended;
        }

        suspended.Should().Equal(false, false, true, true, false);
        alto.L.Should().Be(0xBEEF);
        alto.Mar.Should().Be(0x1234);
        alto.Cycles.Should().Be(5);
    }

    /// <summary>
    ///  Section 2.3's Alto II double-word store: MD&lt;- in cycles 3 and 4 store at the address and the address XOR 1.
    ///  The next MAR&lt;- waits for cycle 6, as section 2.3's single-store examples show; the manual gives no example
    ///  after a double-word store, so this is this engine's reading.
    /// </summary>
    [TestMethod]
    public void DoubleWordStoreThenMarSuspends()
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, r: 1, f1: AltoFunction1.LoadMar)),
            (1, I(2)),
            (2, I(3, bs: AltoBusSource.ReadR, r: 2, f2: AltoFunction2.StoreMemoryData)),
            (3, I(4, bs: AltoBusSource.ReadR, r: 3, f2: AltoFunction2.StoreMemoryData)),
            (4, I(5, bs: AltoBusSource.ReadR, r: 1, f1: AltoFunction1.LoadMar)),
            (5, I(5)));

        alto.R[1] = 0x0101;
        alto.R[2] = 0x1111;
        alto.R[3] = 0x2222;

        List<bool> suspended = [];
        for (int i = 0; i < 6; i++)
        {
            alto.Step();
            suspended.Add(alto.Suspended);
        }

        suspended.Should().Equal(false, false, false, false, true, false);
        alto.Host.Writes.Should().Equal((0, (ushort)0x0101, false, (ushort)0x1111), (0, (ushort)0x0100, false, (ushort)0x2222));
    }

    /// <summary>
    ///  A store before cycle 3, which section 2.3 forbids, suspends here.
    /// </summary>
    [TestMethod]
    public void EarlyStoreSuspends()
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, r: 1, f1: AltoFunction1.LoadMar)),
            (1, I(2, bs: AltoBusSource.ReadR, r: 2, f2: AltoFunction2.StoreMemoryData)),
            (2, I(2)));

        alto.R[1] = 0x0010;
        alto.R[2] = 0x5555;
        alto.Step();
        alto.Step();
        alto.Suspended.Should().BeTrue();
        alto.Host.Writes.Should().BeEmpty();
        alto.Step();
        alto.Suspended.Should().BeFalse();
        alto.Host.Memory[0x10].Should().Be(0x5555);
    }

    /// <summary>
    ///  Section 2.3's Alto II double-word exchange: two stores, then two fetches that return the old contents of the
    ///  address and of the address XOR 1.
    /// </summary>
    [TestMethod]
    public void DoubleWordExchangeReturnsTheOldContents()
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, r: 1, f1: AltoFunction1.LoadMar)),
            (1, I(2)),
            (2, I(3, bs: AltoBusSource.ReadR, r: 2, f2: AltoFunction2.StoreMemoryData)),
            (3, I(4, bs: AltoBusSource.ReadR, r: 3, f2: AltoFunction2.StoreMemoryData)),
            (4, I(5, bs: AltoBusSource.ReadMemoryData, l: true)),
            (5, I(6, bs: AltoBusSource.ReadMemoryData, alu: 0, t: true)),
            (6, I(6)));

        alto.R[1] = 0x0201;
        alto.R[2] = 0x1111;
        alto.R[3] = 0x2222;
        alto.Host.Memory[0x0201] = 0xAAAA;
        alto.Host.Memory[0x0200] = 0xBBBB;

        for (int i = 0; i < 6; i++)
        {
            alto.Step();
            alto.Suspended.Should().BeFalse();
        }

        alto.L.Should().Be(0xAAAA);
        alto.T.Should().Be(0xBBBB);
        alto.Host.Memory[0x0201].Should().Be(0x1111);
        alto.Host.Memory[0x0200].Should().Be(0x2222);
    }

    /// <summary>
    ///  Section 2.3's double-word store/fetch: a store at the address, then a fetch from the address XOR 1.
    /// </summary>
    [TestMethod]
    public void DoubleWordStoreThenFetchReadsTheOtherWord()
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, r: 1, f1: AltoFunction1.LoadMar)),
            (1, I(2)),
            (2, I(3, bs: AltoBusSource.ReadR, r: 2, f2: AltoFunction2.StoreMemoryData)),
            (3, I(4, bs: AltoBusSource.ReadMemoryData, l: true)),
            (4, I(4)));

        alto.R[1] = 0x0200;
        alto.R[2] = 0x1111;
        alto.Host.Memory[0x0200] = 0xAAAA;
        alto.Host.Memory[0x0201] = 0xBBBB;

        for (int i = 0; i < 6; i++)
        {
            alto.Step();
        }

        alto.L.Should().Be(0xBBBB);
        alto.Host.Memory[0x0200].Should().Be(0x1111);
        alto.Host.Memory[0x0201].Should().Be(0xBBBB);
    }

    /// <summary>
    ///  A store after cycle 4, which section 2.3 forbids, comes too late to change either word.
    /// </summary>
    [TestMethod]
    public void LateStoreChangesNothing()
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, r: 1, f1: AltoFunction1.LoadMar)),
            (1, I(2)),
            (2, I(3, bs: AltoBusSource.ReadMemoryData, l: true)),
            (3, I(4)),
            (4, I(5)),
            (5, I(5, bs: AltoBusSource.ReadR, r: 2, f2: AltoFunction2.StoreMemoryData)));

        alto.R[1] = 0x0200;
        alto.R[2] = 0x1111;
        alto.Host.Memory[0x0200] = 0xAAAA;
        alto.Host.Memory[0x0201] = 0xBBBB;

        for (int i = 0; i < 10; i++)
        {
            alto.Step();
        }

        alto.L.Should().Be(0xAAAA);
        alto.Host.Memory[0x0200].Should().Be(0xAAAA);
        alto.Host.Memory[0x0201].Should().Be(0xBBBB);
    }

    /// <summary>
    ///  XMAR&lt;- (MAR&lt;- with MD&lt;-) is an extended reference and stores nothing; MAR&lt;- with RSELECT 37B is a
    ///  refresh and reads nothing; the I/O page is read at the fetch (section 2.3).
    /// </summary>
    [TestMethod]
    public void ExtendedRefreshAndIoReferences()
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, r: 1, f1: AltoFunction1.LoadMar, f2: AltoFunction2.StoreMemoryData)),
            (1, I(2)),
            (2, I(3, bs: AltoBusSource.ReadMemoryData, l: true)),
            (3, I(4, bs: AltoBusSource.ReadR, r: 0x1F, f1: AltoFunction1.LoadMar)),
            (4, I(5)),
            (5, I(6)),
            (6, I(7)),
            (7, I(8)),
            (8, I(9, bs: AltoBusSource.ReadR, r: 2, f1: AltoFunction1.LoadMar)),
            (9, I(10)),
            (10, I(11)),
            (11, I(12)),
            (12, I(13, bs: AltoBusSource.ReadMemoryData, l: true)),
            (13, I(13)));

        alto.R[1] = 0x0300;
        alto.R[2] = 0xFE1C;
        alto.R[0x1F] = 0x0400;
        alto.Host.Memory[0x0300] = 0x4321;
        alto.Host.Memory[0xFE1C] = 0x0077;

        Run(alto, 5);
        alto.L.Should().Be(0x4321);
        alto.Host.Writes.Should().BeEmpty();
        alto.Host.Reads.Should().Equal((0, (ushort)0x0300, true), (0, (ushort)0x0301, true));

        alto.Host.Reads.Clear();
        Run(alto, 1);
        alto.Mar.Should().Be(0x0400, "the refresh loaded MAR");
        while (alto.InstructionAddress != 13)
        {
            alto.Step();
        }

        alto.L.Should().Be(0x0077);
        alto.Host.Reads.Should().Equal((0, (ushort)0xFE1C, false));
    }

    /// <summary>
    ///  The bus ANDs its sources: a constant masks &lt;-MOUSE when BS is 4 or more, F1 = 7 takes BS as part of the
    ///  constant's address, and loading R puts 0 on the bus (sections 2.1 and 2.2).
    /// </summary>
    [TestMethod]
    public void BusAndsItsSources()
    {
        ushort[] constants = Ones();
        constants[(3 << 3) | AltoBusSource.ReadMouse] = 0xFFF5;
        constants[(4 << 3) | AltoBusSource.ReadR] = 0x0F0F;
        AltoEngine<AltoTestHost> alto = Engine(
            constants,
            (0, I(1, bs: AltoBusSource.ReadMouse, r: 3, l: true)),
            (1, I(2, bs: AltoBusSource.ReadR, r: 4, f1: AltoFunction1.Constant, l: true)),
            (2, I(3, bs: AltoBusSource.LoadR, r: 5, alu: 1, l: true)),
            (3, I(4, bs: AltoBusSource.LoadR, r: 6, alu: 0, l: true)),
            (4, I(4)));

        alto.Host.MouseBits = 0xE;
        alto.R[4] = 0x1234;
        alto.T = 0x7777;

        alto.Step();
        alto.L.Should().Be(0xFFF4);
        alto.Step();
        alto.L.Should().Be(0x0F0F, "F1 = 7 does not decode BS, so R4 is not on the bus");
        alto.Step();
        alto.R[5].Should().Be(0x0F0F, "R loads from the shifter, which is L as the instruction began");
        alto.L.Should().Be(0x7777);
        alto.Step();
        alto.L.Should().Be(0, "loading R puts 0 on the bus");
    }

    /// <summary>
    ///  The branch conditions of F2 1-5 (section 2.1): BUS=0, SH=0, BUS's low ten bits, and ALUCY, the carry of the
    ///  last instruction that loaded L.
    /// </summary>
    [TestMethod]
    public void BranchConditionsOrIntoNext()
    {
        Next(alto => alto.R[1] = 0, I(0, bs: AltoBusSource.ReadR, r: 1, f2: AltoFunction2.BusIsZero)).Should().Be(1);
        Next(alto => alto.R[1] = 4, I(0, bs: AltoBusSource.ReadR, r: 1, f2: AltoFunction2.BusIsZero)).Should().Be(0);
        Next(alto => alto.L = 0, I(0, f2: AltoFunction2.ShifterIsZero)).Should().Be(1);
        Next(alto => alto.L = 0x8000, I(0, f1: AltoFunction1.LeftShift1, f2: AltoFunction2.ShifterIsZero))
            .Should().Be(1);

        Next(alto => alto.R[1] = 0xFD23, I(0, bs: AltoBusSource.ReadR, r: 1, f2: AltoFunction2.Bus)).Should().Be(0x123);

        // L<- BUS+1 of 177777B carries; ALUCY in the next instruction sees it.
        AltoEngine<AltoTestHost> carry = Engine(
            (0, I(1, bs: AltoBusSource.None, alu: 5, l: true)),
            (1, I(2, f2: AltoFunction2.AluCarry)),
            (2, I(0x10)));

        Run(carry, 3);
        carry.AluCarry.Should().BeTrue();
        carry.InstructionAddress.Should().Be(0x11);
    }

    /// <summary>
    ///  The shifter (section 2.1) and MAGIC's double-length shifts (section 3.4), into R.
    /// </summary>
    /// <param name="function1">F1, the shift.</param>
    /// <param name="function2">F2: none or MAGIC.</param>
    /// <param name="l">L as the instruction begins.</param>
    /// <param name="t">T.</param>
    /// <param name="expected">The expected result.</param>
    [TestMethod]
    [DataRow(AltoFunction1.LeftShift1, 0, 0x8001, 0x0000, 0x0002)]
    [DataRow(AltoFunction1.RightShift1, 0, 0x8001, 0x0000, 0x4000)]
    [DataRow(AltoFunction1.LeftCycle8, 0, 0x1234, 0x0000, 0x3412)]
    [DataRow(AltoFunction1.LeftShift1, AltoFunction2.Magic, 0x4000, 0x8000, 0x8001)]
    [DataRow(AltoFunction1.RightShift1, AltoFunction2.Magic, 0x0002, 0x0001, 0x8001)]
    public void ShifterShifts(int function1, int function2, int l, int t, int expected)
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, bs: AltoBusSource.LoadR, r: 7, f1: function1, f2: function2)),
            (1, I(1)));

        alto.L = (ushort)l;
        alto.T = (ushort)t;
        alto.Step();
        alto.R[7].Should().Be((ushort)expected);
    }

    /// <summary>
    ///  Section 3.1's arithmetic group by the emulator's hardware: the ALU result loads L in one instruction, and DNS
    ///  in the next shifts it with the carry, stores it in the destination AC, and sets SKIP.
    /// </summary>
    /// <param name="instruction">The emulated instruction in IR.</param>
    /// <param name="aluFunction">ALUF of the instruction that loads L.</param>
    /// <param name="destination">The destination AC.</param>
    /// <param name="source">The source AC, in T.</param>
    /// <param name="carry">CARRY before.</param>
    /// <param name="shift">F1 with DNS: the SH field's shift.</param>
    /// <param name="expectedDestination">The destination AC after.</param>
    /// <param name="expectedCarry">The carry after.</param>
    /// <param name="expectedSkip">SKIP after.</param>
    /// <param name="loads">Whether the instruction loads (NL clear).</param>
    [TestMethod]
    // SUBZL 1 1 sets AC1 to 1.
    [DataRow(0xAD50, 8, 0x1234, 0x1234, false, AltoFunction1.LeftShift1, 0x0001, false, false, true)]
    // ADC 0 0 sets AC0 to 177777B, the carry passed through.
    [DataRow(0x8400, 9, 0x5A5A, 0x5A5A, true, 0, 0xFFFF, true, false, true)]
    // SUB# 2 3 SNR skips if AC2 and AC3 are unequal, changing neither.
    [DataRow(0xDD0D, 8, 0x0003, 0x0001, true, 0, 0x0003, true, true, false)]
    // SUB# 2 3 SNR doesn't skip if they are equal.
    [DataRow(0xDD0D, 8, 0x0003, 0x0003, false, 0, 0x0003, false, false, false)]
    // ADDR 1 0: 140000B + 40000B carries, complementing C (0) to 1, which rotates into bit 0: 100000B, C 0.
    [DataRow(0xA680, 7, 0xC000, 0x4000, false, AltoFunction1.RightShift1, 0x8000, false, false, true)]
    // MOVS 0 0 swaps the bytes and leaves the carry.
    [DataRow(0x82C0, 1, 0x1234, 0x1234, true, AltoFunction1.LeftCycle8, 0x3412, true, false, true)]
    public void DoNovaShiftComputesTheArithmeticGroup(
        int instruction,
        int aluFunction,
        int destination,
        int source,
        bool carry,
        int shift,
        int expectedDestination,
        bool expectedCarry,
        bool expectedSkip,
        bool loads)
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, alu: aluFunction, l: true, f2: AltoFunction2.AcDestination)),
            (1, I(2, bs: AltoBusSource.LoadR, f1: shift, f2: AltoFunction2.DoNovaShift)),
            (2, I(2)));

        int destinationR = 3 - ((instruction >> 11) & 3);
        alto.IR = (ushort)instruction;
        alto.R[destinationR] = (ushort)destination;
        alto.T = (ushort)source;
        alto.Carry = carry;

        alto.Step();
        alto.Step();
        alto.R[destinationR].Should().Be((ushort)expectedDestination);
        alto.Carry.Should().Be(expectedCarry);
        alto.Skip.Should().Be(expectedSkip);
        if (!loads)
        {
            alto.R[destinationR].Should().Be((ushort)destination);
        }
    }

    /// <summary>
    ///  DNS "causes a store into R unless IR[12] is set" (section 3.4) without BS = 1: the store comes from DNS
    ///  itself, whatever the instruction's bus source.
    /// </summary>
    /// <param name="instruction">The emulated instruction in IR.</param>
    /// <param name="expectedDestination">The destination AC after.</param>
    [TestMethod]
    // SUBZL 1 1 stores 1 in AC1.
    [DataRow(0xAD50, 0x0001)]
    // SUBZL# 1 1 (IR[12] set) leaves AC1.
    [DataRow(0xAD58, 0x1234)]
    public void DoNovaShiftStoresRWithoutLoadR(int instruction, int expectedDestination)
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, alu: 8, l: true, f2: AltoFunction2.AcDestination)),
            (1, I(2, f1: AltoFunction1.LeftShift1, f2: AltoFunction2.DoNovaShift)),
            (2, I(2)));

        alto.IR = (ushort)instruction;
        alto.R[2] = 0x1234;
        alto.T = 0x1234;

        alto.Step();
        alto.Step();
        alto.R[2].Should().Be((ushort)expectedDestination);
    }

    /// <summary>
    ///  BS 4 also selects the constant ROM (section 2.2's "four bus sources"; section 9: "DISP is a bus source
    ///  &gt;3"): in the emulator it puts nothing else on the bus, so L takes the constant addressed by RSELECT and BS.
    /// </summary>
    [TestMethod]
    public void BusSourceFourReadsTheConstantRom()
    {
        ushort[] constants = Ones();
        constants[(1 << 3) | AltoBusSource.TaskSpecific4] = 0x00FF;
        AltoEngine<AltoTestHost> alto = Engine(
            constants,
            (0, I(1, bs: AltoBusSource.TaskSpecific4, r: 1, l: true)),
            (1, I(1)));

        alto.Step();
        alto.L.Should().Be(0x00FF);
    }

    /// <summary>
    ///  IR&lt;- loads IR, clears SKIP, and dispatches on bus bits 0 and 5-7 (section 3.4).
    /// </summary>
    [TestMethod]
    public void LoadIrClearsSkipAndDispatches()
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, r: 1, f2: AltoFunction2.LoadIr)),
            (1, I(0x20)),
            (0x20, I(0x20)));

        alto.R[1] = 0xAD50;
        alto.Skip = true;
        alto.Step();
        alto.IR.Should().Be(0xAD50);
        alto.Skip.Should().BeFalse();
        alto.Step();
        alto.InstructionAddress.Should().Be(0x20 | 0xD, "SUB is the arithmetic group's function 5");
    }

    /// <summary>
    ///  IDISP's dispatch table (section 3.4).
    /// </summary>
    /// <param name="instruction">The emulated instruction in IR.</param>
    /// <param name="expected">The expected result.</param>
    [TestMethod]
    [DataRow("004000", 1)] // JSR
    [DataRow("014000", 3)] // DSZ
    [DataRow("020000", 4)] // LDA
    [DataRow("040000", 5)] // STA
    [DataRow("100200", 1)] // An arithmetic instruction with SH = 2: 3 - 2.
    [DataRow("060000", 1)] // IR[4-7] = 0.
    [DataRow("061000", 2)] // IR[4-7] = 2.
    [DataRow("070400", 0)] // IR[4-7] = 1.
    [DataRow("063000", 0xE)] // IR[4-7] = 6.
    [DataRow("067000", 6)] // CONVERT, IR[4-7] = 16B.
    public void IrDispatchFollowsTheTable(string instruction, int expected) =>
        Dispatch(instruction, AltoFunction2.IrDispatch).Should().Be(expected);

    /// <summary>
    ///  ACSOURCE's dispatch table (section 3.4), as the dispatch PROM gives it (<see cref="AltoControlProms"/>).
    /// </summary>
    /// <param name="instruction">The emulated instruction in IR.</param>
    /// <param name="expected">The expected result.</param>
    [TestMethod]
    [DataRow("100000", 3)] // An arithmetic instruction, no shift.
    [DataRow("002000", 1)] // JMP @: the indirect bit.
    [DataRow("040000", 0)] // STA, direct.
    [DataRow("060000", 2)] // CYCLE
    [DataRow("060400", 0xE)] // RAM trap: the table's 5, the dispatch PROM's 16B.
    [DataRow("061000", 3)] // The parameterless group.
    [DataRow("061400", 0xE)] // The table's 6.
    [DataRow("062000", 0xE)] // The table's 7.
    [DataRow("064400", 4)] // JSRII
    [DataRow("065000", 4)] // JSRIS
    [DataRow("067000", 1)] // CONVERT
    [DataRow("077400", 0xF)] // The ROM trap, for Swat.
    [DataRow("070000", 0xE)] // RAM trap
    public void AcSourceDispatchFollowsTheTable(string instruction, int expected) =>
        Dispatch(instruction, AltoFunction2.AcSource).Should().Be(expected);

    /// <summary>
    ///  ACSOURCE and ACDEST address the accumulators, AC N in R(3 - N), only for R; &lt;-DISP sign extends the
    ///  displacement when the index field is nonzero (section 3.4).
    /// </summary>
    [TestMethod]
    public void AccumulatorsAndDisplacement()
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, r: 0x10, f2: AltoFunction2.AcSource, l: true)),
            (1, I(2, bs: AltoBusSource.ReadR, r: 0x10, f2: AltoFunction2.AcDestination, l: true)),
            (2, I(3, bs: AltoBusSource.ReadDisplacement, l: true)),
            (3, I(3)));

        // An arithmetic instruction from AC1 to AC2 (R2 to R1).
        alto.IR = 0xB000;
        alto.R[0x12] = 0x1111;
        alto.R[0x11] = 0x2222;
        alto.Step();
        alto.L.Should().Be(0x1111);
        alto.Step();
        alto.L.Should().Be(0x2222);

        Displacement("000200").Should().Be(0x0080, "page 0 is not sign extended");
        Displacement("000600").Should().Be(0xFF80, "PC-relative is");
        Displacement("000577").Should().Be(0x007F);

        static ushort Displacement(string instruction)
        {
            AltoEngine<AltoTestHost> alto = Engine(
                (0, I(1, bs: AltoBusSource.ReadDisplacement, l: true)),
                (1, I(1)));

            alto.IR = (ushort)O(instruction);
            alto.Step();
            return alto.L;
        }
    }

    /// <summary>
    ///  SWMODE in the 1K RAM configuration goes from ROM0 to RAM0 after the next instruction; JMPRAM's
    ///  <c>T&lt;-AC1, BUS, SWMODE; :NOVEM</c> takes the address from the bus (sections 8.4 and 8.5).
    /// </summary>
    [TestMethod]
    public void SwitchModeGoesToRam()
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, r: 2, f1: AltoFunction1.SwitchMode, f2: AltoFunction2.Bus)),
            (1, I(0)));

        alto.R[2] = (ushort)O("123");
        alto.Ram(0)[O("123")] = I(O("124"));
        alto.Step();
        alto.InstructionBank.Should().Be(AltoMicrocodeBank.Rom0);
        alto.Step();
        alto.InstructionBank.Should().Be(AltoMicrocodeBank.Ram0);
        alto.InstructionAddress.Should().Be(O("123"));
        alto.GetMicroProgramCounter(0).Should().Be(O("124"));
    }

    /// <summary>
    ///  Section 8.4's tables for the 2K ROM and 3K RAM, by NEXT bits 1 and 2.
    /// </summary>
    /// <param name="configuration">The control store's configuration.</param>
    /// <param name="address">The address, octal, that SWMODE goes to.</param>
    /// <param name="expected">The expected result.</param>
    [TestMethod]
    [DataRow(AltoControlStoreConfiguration.TwoKRom, "0123", AltoMicrocodeBank.Ram0)]
    [DataRow(AltoControlStoreConfiguration.TwoKRom, "0423", AltoMicrocodeBank.Rom1)]
    [DataRow(AltoControlStoreConfiguration.ThreeKRam, "0023", AltoMicrocodeBank.Ram0)]
    [DataRow(AltoControlStoreConfiguration.ThreeKRam, "0223", AltoMicrocodeBank.Ram2)]
    [DataRow(AltoControlStoreConfiguration.ThreeKRam, "0423", AltoMicrocodeBank.Ram1)]
    [DataRow(AltoControlStoreConfiguration.ThreeKRam, "0623", AltoMicrocodeBank.Ram0)]
    public void SwitchModeFollowsTheTables(
        AltoControlStoreConfiguration configuration,
        string address,
        AltoMicrocodeBank expected)
    {
        uint[] rom = new uint[AltoEngine<AltoTestHost>.BankSize];
        rom[0] = I(1, bs: AltoBusSource.ReadR, r: 2, f1: AltoFunction1.SwitchMode, f2: AltoFunction2.Bus);
        rom[1] = I(0);
        AltoEngine<AltoTestHost> alto = new(
            configuration,
            rom,
            configuration == AltoControlStoreConfiguration.TwoKRom ? new uint[AltoEngine<AltoTestHost>.BankSize] : [],
            Ones(),
            new AltoTestHost());

        alto.R[2] = (ushort)O(address);
        Run(alto, 2);
        alto.InstructionBank.Should().Be(expected);
        alto.InstructionAddress.Should().Be(O(address));
    }

    /// <summary>
    ///  SWMODE switches only the emulator's bank: the bank switch PROM keeps another RAM-related task in its bank
    ///  (section 8.4, <see cref="AltoControlProms"/>).
    /// </summary>
    [TestMethod]
    public void SwitchModeLeavesOtherTasksInTheirBank()
    {
        const int Task = 4;
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, f1: AltoFunction1.Task)),
            (1, I(1)),
            (Task, I(0x40, f1: AltoFunction1.SwitchMode)),
            (0x40, I(0x41)),
            (0x41, I(0x41)));

        alto.RamRelatedTasks = 1 << Task;
        alto.Host.WakeupRequests = 1 << Task;
        Run(alto, 4);
        alto.InstructionAddress.Should().Be(0x41);
        alto.InstructionBank.Should().Be(AltoMicrocodeBank.Rom0);
    }

    /// <summary>
    ///  WRTRAM writes M into the high half and the next instruction's ALU output into the low half, in the control
    ///  RAM's form; RDRAM reads a half back onto the next instruction's bus, and the ROM at the address being fetched
    ///  (sections 8.2, 8.3 and 8.8).
    /// </summary>
    /// <param name="wired">Whether the emulator is wired as RAM-related; its functions are its own either way.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void WriteAndReadTheControlRam(bool wired)
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, r: 1, t: true)),
            (1, I(2, bs: AltoBusSource.ReadR, r: 2, l: true, f1: AltoFunction1.WriteRam)),
            (2, I(3, bs: AltoBusSource.ReadR, r: 3, l: true)),
            (3, I(4, bs: AltoBusSource.ReadR, r: 4, t: true, f1: AltoFunction1.ReadRam)),
            (4, I(5, bs: AltoBusSource.None, l: true)),
            (5, I(6, bs: AltoBusSource.ReadR, r: 5, t: true, f1: AltoFunction1.ReadRam)),
            (6, I(7, bs: AltoBusSource.None, l: true)),
            (7, I(7)));

        alto.R[1] = (ushort)O("40");
        alto.R[2] = (ushort)O("132");
        alto.R[3] = (ushort)O("100325");
        alto.R[4] = (ushort)(O("40") | 0x0400);
        alto.R[5] = 0x0800;
        alto.RamRelatedTasks = (ushort)(wired ? 1 : 0);

        Run(alto, 3);
        alto.Ram(0)[O("40")].Should().Be(I(O("325"), bs: AltoBusSource.ReadMemoryData, f1: AltoFunction1.Task, l: true));

        // The clock stops for the first cycle of each of these runs.
        Run(alto, 3);
        alto.L.Should().Be((ushort)O("132"));

        Run(alto, 3);
        uint rom6 = alto.Rom0[6] ^ AltoMicroinstruction.ControlRamComplementedBits;
        alto.L.Should().Be((ushort)rom6, "the ROM's word at 6, the address fetched as RDRAM ran, low half");
    }

    /// <summary>
    ///  RDRAM and WRTRAM stop the clock for a cycle in the instruction after them (section 8.8). The memory's cycles go on,
    ///  and an instruction that waits for them anyway waits no longer; one that loads MAR starts them after the stop.
    /// </summary>
    /// <param name="function">The function of the instruction before the one the clock stops in.</param>
    /// <param name="next">Whether that one loads MAR, or fetches from a reference the first one started.</param>
    /// <param name="suspended">The cycles, from 1, in which nothing runs.</param>
    [TestMethod]
    [DataRow(AltoFunction1.WriteRam, "none", new[] { 4 })]
    [DataRow(AltoFunction1.ReadRam, "none", new[] { 4 })]
    [DataRow(AltoFunction1.None, "none", new int[0])]
    [DataRow(AltoFunction1.ReadRam, "fetch", new[] { 3, 4 })]
    [DataRow(AltoFunction1.None, "fetch", new[] { 3, 4 })]
    [DataRow(AltoFunction1.ReadRam, "load", new[] { 4, 5, 6, 7 })]
    [DataRow(AltoFunction1.None, "load", new[] { 4, 5, 6 })]
    public void ControlRamFunctionsStopTheClock(int function, string next, int[] suspended)
    {
        int first = next == "fetch" ? AltoFunction1.LoadMar : AltoFunction1.None;
        int third = next == "load" ? AltoFunction1.LoadMar : AltoFunction1.None;
        int source = next == "fetch" ? AltoBusSource.ReadMemoryData : AltoBusSource.ReadR;
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, r: 1, f1: first)),
            (1, I(2, bs: AltoBusSource.ReadR, r: 1, f1: function)),
            (2, I(3, bs: source, r: 1, l: true, f1: third)),
            (3, I(4, bs: next == "load" ? AltoBusSource.ReadMemoryData : AltoBusSource.ReadR, r: 1)),
            (4, I(4)));

        List<int> found = [];
        for (int cycle = 1; cycle <= 12; cycle++)
        {
            alto.Step();
            if (alto.Suspended) { found.Add(cycle); }
        }

        found.Should().Equal(suspended);
    }

    /// <summary>
    ///  Two functions in a row stop the clock once each, and an instruction with TASK ends, so looks at the wakeups, in the
    ///  cycle in which the clock is stopped (sections 2.4 and 8.8). A reset ends a stop.
    /// </summary>
    [TestMethod]
    public void TheStoppedInstructionEndsWithTheStop()
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, bs: AltoBusSource.ReadR, r: 1, f1: AltoFunction1.WriteRam)),
            (1, I(2, bs: AltoBusSource.ReadR, r: 1, f1: AltoFunction1.ReadRam)),
            (2, I(3, bs: AltoBusSource.ReadR, r: 1, f1: AltoFunction1.Task)),
            (3, I(3)));

        List<bool> suspended = [];
        for (int cycle = 0; cycle < 4; cycle++)
        {
            alto.Step();
            suspended.Add(alto.Suspended);
        }

        suspended.Should().Equal(false, false, true, false);
        alto.IsClockStopped.Should().BeTrue();
        alto.CurrentTask.Should().Be(AltoTasks.Emulator);
        alto.Host.WakeupRequests = 1 << AltoTasks.DiskWord;
        alto.Step();
        alto.Suspended.Should().BeTrue();
        alto.CurrentTask.Should().Be(AltoTasks.DiskWord);

        alto.Reset();
        Run(alto, 2);
        alto.IsClockStopped.Should().BeTrue();
        alto.Reset();
        alto.IsClockStopped.Should().BeFalse();
    }

    /// <summary>
    ///  In a RAM-related task L loads M too, SLOCATION&lt;- loads an S register from M as the instruction began, and
    ///  &lt;-SLOCATION with RSELECT 0 reads M; ESRB&lt;- picks the emulator's S bank in the 3K RAM (section 8.7).
    /// </summary>
    [TestMethod]
    public void SRegistersLoadFromM()
    {
        uint[] rom = new uint[AltoEngine<AltoTestHost>.BankSize];
        rom[0] = I(1, bs: AltoBusSource.ReadR, r: 1, l: true);
        rom[1] = I(2, bs: AltoBusSource.TaskSpecific4, r: 5, alu: 1, l: true);
        rom[2] = I(3, bs: AltoBusSource.TaskSpecific3, r: 5, t: true);
        rom[3] = I(4, bs: AltoBusSource.TaskSpecific3, r: 0, l: true);
        rom[4] = I(5, bs: AltoBusSource.ReadR, r: 2, f1: AltoFunction1.LoadEmulatorSBank);
        rom[5] = I(6, bs: AltoBusSource.TaskSpecific4, r: 5);
        rom[6] = I(6);
        AltoEngine<AltoTestHost> alto = new(AltoControlStoreConfiguration.ThreeKRam, rom, [], Ones(), new AltoTestHost());
        alto.R[1] = 0x1357;
        alto.R[2] = 3 << 1;

        Run(alto, 1);
        alto.M.Should().Be(0x1357);
        alto.T = 0x2468;
        Run(alto, 1);
        alto.GetS(0, 5).Should().Be(0x1357);
        alto.M.Should().Be(0x2468);
        Run(alto, 1);
        alto.T.Should().Be(0x1357);
        Run(alto, 1);
        alto.L.Should().Be(0x2468);
        Run(alto, 2);
        alto.GetSRegisterBank(0).Should().Be(3);
        alto.GetS(3, 5).Should().Be(0x2468);
        alto.GetS(0, 5).Should().Be(0x1357);
        alto.Host.Executed.Should().BeEmpty();

        Action noBank = () => Engine((0, I(0))).GetS(1, 5);
        noBank.Should().Throw<ArgumentOutOfRangeException>("the 1K RAM has one bank of S registers");
        Action noRegister = () => alto.SetS(0, 0, 1);
        noRegister.Should().Throw<ArgumentOutOfRangeException>("S register 0 is M");
    }

    /// <summary>
    ///  A device's task-specific functions go to the host: its bus sources AND onto the bus, its NEXT bits OR into the
    ///  next NEXT, and it carries them out with the bus. The emulator hands over only RSNF and STARTF.
    /// </summary>
    [TestMethod]
    public void TaskSpecificFunctionsGoToTheHost()
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, f1: AltoFunction1.Task)),
            (1, I(2)),
            (2, I(2, bs: AltoBusSource.ReadR, r: 1, f1: AltoFunction1.StartFunction)),
            (AltoTasks.DiskWord, I(0x40, bs: AltoBusSource.TaskSpecific4, f1: 0xE, f2: 0x9, l: true)),
            (0x40, I(0x41, f1: AltoFunction1.Task)),
            (0x43, I(0x43)));

        alto.R[1] = 0x8000;
        alto.Host.WakeupRequests = 1 << AltoTasks.DiskWord;
        alto.Host.TaskBus = _ => 0x0FF0;
        alto.Host.TaskNext = (_, _) => 3;
        alto.Host.TaskExecute = (_, _) => alto.Host.WakeupRequests = 0;

        Run(alto, 3);
        alto.L.Should().Be(0x0FF0);
        alto.InstructionAddress.Should().Be(0x40);
        alto.GetMicroProgramCounter(AltoTasks.DiskWord).Should().Be(0x43);
        alto.Host.Executed.Should().Equal((new AltoTaskFunctions(AltoTasks.DiskWord, 4, 0xE, 0x9), (ushort)0x0FF0));

        // STARTF with bus bit 0 boots: the host's Reset() takes effect at the end of the cycle.
        alto.Host.TaskExecute = (_, _) => alto.Reset();
        alto.Host.TaskBus = null;
        alto.Host.TaskNext = null;
        Run(alto, 2);
        alto.InstructionAddress.Should().Be(2);
        alto.InstructionTask.Should().Be(0);
        Run(alto, 1);
        alto.Host.Executed[^1].Should().Be((new AltoTaskFunctions(0, 0, AltoFunction1.StartFunction, 0), (ushort)0x8000));
        alto.InstructionAddress.Should().Be(0);
        alto.InstructionTask.Should().Be(0);
        alto.GetMicroProgramCounter(AltoTasks.DiskWord).Should().Be(AltoTasks.DiskWord);
    }

    private static int Dispatch(string instruction, int function2)
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, I(1, f2: function2)),
            (1, I(0x20)),
            (0x20, I(0x20)));

        alto.IR = (ushort)O(instruction);
        Run(alto, 2);
        return alto.InstructionAddress - 0x20;
    }

    private static int Next(Action<AltoEngine<AltoTestHost>> setUp, uint instruction)
    {
        AltoEngine<AltoTestHost> alto = Engine(
            (0, instruction & ~0x3FFu | 1),
            (1, I(0x200)));

        setUp(alto);
        Run(alto, 2);
        return alto.InstructionAddress - 0x200;
    }

    private static void Run(AltoEngine<AltoTestHost> alto, int cycles)
    {
        for (int i = 0; i < cycles; i++)
        {
            alto.Step();
        }
    }

    private static AltoEngine<AltoTestHost> Engine(params (int Address, uint Instruction)[] microcode) =>
        Engine(Ones(), microcode);

    private static AltoEngine<AltoTestHost> Engine(ushort[] constants, params (int Address, uint Instruction)[] microcode)
    {
        uint[] rom = new uint[AltoEngine<AltoTestHost>.BankSize];
        foreach ((int address, uint instruction) in microcode)
        {
            rom[address] = instruction;
        }

        return new(AltoControlStoreConfiguration.OneKRam, rom, [], constants, new AltoTestHost());
    }

    private static ushort[] Ones() => Enumerable.Repeat((ushort)0xFFFF, AltoEngine<AltoTestHost>.ConstantRomSize).ToArray();

    /// <summary>
    ///  A microinstruction; BS defaults to no source (all ones on the bus) and ALUF to BUS.
    /// </summary>
    private static uint I(
        int next,
        int bs = AltoBusSource.None,
        int r = 0,
        int alu = 0,
        int f1 = 0,
        int f2 = 0,
        bool t = false,
        bool l = false) =>
            AltoMicroinstruction.Create(r, alu, bs, f1, f2, t, l, next).Value;

    private static int O(string octal) => Convert.ToInt32(octal, 8);
}
