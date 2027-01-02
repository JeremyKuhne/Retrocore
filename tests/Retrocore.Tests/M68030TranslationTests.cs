// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Cpu.M68030;

namespace Retrocore.Tests;

/// <summary>
///  The 68030's memory management unit, against section 9 and 11.7 of its manual.
/// </summary>
[TestClass]
public sealed class M68030TranslationTests
{
    private const uint Program = M68030TestMachine.Program;
    private const uint Stack = M68030TestMachine.Stack;

    // Two levels of short tables for 4 KB pages: 10 bits, then 10.
    private const uint Control = 0x80C0_AA00;
    private const uint Tables = 0x20000;
    private const uint Pages = 0x21000;
    private const uint Page = 0x30000;
    private const uint Moved = 0x50000;
    private const uint Invalid = 0;
    private const uint Used = 8;
    private const uint Modified = 0x10;

    /// <summary>
    ///  A page's addresses go to its physical ones. Only the first use of the page reads the tables, and marks them.
    /// </summary>
    [TestMethod]
    public void PageMoves()
    {
        M68030TestMachine machine = Mapped("MOVE.L [A0],D0", "MOVE.L [4,A0],D1");
        machine.WriteLong(Descriptor(Page), Moved | 1);
        machine.WriteLong(Moved + 0x120, 0x12345678);
        machine.WriteLong(Moved + 0x124, 0x9ABCDEF0);
        machine.Registers = machine.Registers with { A0 = Page + 0x120 };
        machine.Step(2);
        machine.Registers.D0.Should().Be(0x12345678);
        machine.Registers.D1.Should().Be(0x9ABCDEF0);
        machine.ReadLong(Descriptor(Page)).Should().Be(Moved | Used | 1);
        machine.ReadLong(Tables).Should().Be(Pages | Used | 2);
        machine.Bus.Cycles.Count(cycle => cycle.Address == Descriptor(Page) && !cycle.IsWrite).Should().Be(1);

        M68030BusAccess access = machine.Bus.Cycles.First(cycle => cycle.Address == Tables).Access;
        access.FunctionCode.Should().Be(M68000FunctionCode.SupervisorData);
        access.IsReadModifyWrite.Should().BeTrue();
    }

    /// <summary>
    ///  The first write to a page searches again to mark it as modified, and the next one doesn't.
    /// </summary>
    [TestMethod]
    public void FirstWriteMarksThePage()
    {
        M68030TestMachine machine = Mapped("MOVE.L [A0],D0", "MOVE.L D0,[A0]", "MOVE.L D0,[A0]", "TAS [A1]");
        machine.Registers = machine.Registers with { A0 = Page, A1 = Page + 0x1000 };
        machine.Step();
        machine.ReadLong(Descriptor(Page)).Should().Be(Page | Used | 1);
        machine.Step();
        machine.ReadLong(Descriptor(Page)).Should().Be(Page | Modified | Used | 1);
        int searches = Searches(machine);
        machine.Step();
        Searches(machine).Should().Be(searches);

        // A read-modify-write is a write from its first cycle on.
        machine.Step();
        machine.ReadLong(Descriptor(Page + 0x1000)).Should().Be((Page + 0x1000) | Modified | Used | 1);
        Searches(machine).Should().Be(searches + 1);
    }

    /// <summary>
    ///  A page that isn't there, or can't be written, takes the bus error exception with its logical address. After the
    ///  handler has changed the tables, RTE runs the cycle again.
    /// </summary>
    /// <param name="descriptor">The page's descriptor.</param>
    /// <param name="instruction">What uses the page.</param>
    /// <param name="status">The special status word.</param>
    [TestMethod]
    [DataRow(Invalid, "MOVE.L [A0],D0", 0x0145)]
    [DataRow(Invalid, "MOVE.L D0,[A0]", 0x0105)]
    [DataRow(Page | 4 | 1, "MOVE.L D0,[A0]", 0x0105)]
    [DataRow(Page | 4 | 1, "TAS [A0]", 0x01D5)]
    public void PageFault(uint descriptor, string instruction, int status)
    {
        M68030TestMachine machine = Mapped(instruction, "NOP");
        machine.Load(M68030TestMachine.Handler(2), "PFLUSHA", "RTE");
        machine.WriteLong(Descriptor(Page), descriptor);
        machine.Registers = machine.Registers with { A0 = Page };
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(2));
        uint frame = Stack - 92;
        machine.ReadWord(frame + 0x0A).Should().Be((ushort)status);
        machine.ReadLong(frame + 0x10).Should().Be(Page);
        machine.Bus.Cycles.Should().NotContain(cycle => cycle.Address == Page);
        machine.ReadLong(Descriptor(Page)).Should().Be(descriptor == Invalid ? descriptor : descriptor | Used);

        machine.WriteLong(Descriptor(Page), Moved | 1);
        machine.Step(2);
        machine.Registers.ProgramCounter.Should().Be(Program + 2);
        machine.Registers.A7.Should().Be(Stack);
        machine.Bus.Cycles.Should().Contain(cycle => cycle.Address == Moved);
    }

    /// <summary>
    ///  An operand in two pages goes on in the second one after the fault there.
    /// </summary>
    [TestMethod]
    public void OperandInTwoPages()
    {
        M68030TestMachine machine = Mapped("MOVE.L D0,[A0]", "MOVE.L [A0],D1");
        machine.Load(M68030TestMachine.Handler(2), "PFLUSHA", "RTE");
        machine.WriteLong(Descriptor(Page), Moved | 1);
        machine.WriteLong(Descriptor(Page + 0x1000), Invalid);
        machine.Registers = machine.Registers with { A0 = Page + 0xFFE, D0 = 0x11223344 };
        machine.Step();
        machine.ReadLong(Stack - 92 + 0x10).Should().Be(Page + 0x1000);
        machine.ReadWord(Stack - 92 + 0x0A).Should().Be(0x0125);
        machine.WriteLong(Descriptor(Page + 0x1000), (Moved + 0x3000) | 1);
        machine.Step(3);
        machine.Registers.D1.Should().Be(0x11223344);
        machine.ReadWord(Moved + 0xFFE).Should().Be(0x1122);
        machine.ReadWord(Moved + 0x3000).Should().Be(0x3344);
    }

    /// <summary>
    ///  A missing page of instructions takes the exception only when one of them is needed.
    /// </summary>
    [TestMethod]
    public void MissingInstructions()
    {
        const uint End = Page + 0xFFC;
        M68030TestMachine machine = Mapped("JMP [A0]");
        machine.Load(M68030TestMachine.Handler(2), "PFLUSHA", "RTE");
        machine.Load(End, "MOVEQ #1,D0", "MOVEQ #2,D1", "MOVEQ #3,D2");
        machine.WriteLong(Descriptor(Page + 0x1000), Invalid);
        machine.Registers = machine.Registers with { A0 = End };
        machine.Step(3);
        machine.Registers.D1.Should().Be(2);
        machine.Registers.ProgramCounter.Should().Be(Page + 0x1000);
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(2));
        (machine.ReadWord(Stack - 92 + 0x0A) & 0xF000).Should().Be(0xB000);
        machine.WriteLong(Descriptor(Page + 0x1000), (Page + 0x1000) | 1);
        machine.Step(2);
        machine.Registers.D2.Should().Be(3);
    }

    /// <summary>
    ///  A long descriptor can keep user programs out, and limit the next index from above or below.
    /// </summary>
    /// <param name="upper">The long table descriptor's first longword.</param>
    /// <param name="user">Whether the program is in user mode.</param>
    /// <param name="status">What PTEST finds.</param>
    [TestMethod]
    [DataRow(0x7FFF_FC02u, false, 0x0002)]
    [DataRow(0x7FFF_FD02u, false, 0x0002)]
    [DataRow(0x7FFF_FD02u, true, 0x2002)]
    [DataRow(0x0030_FC02u, false, 0x0002)]
    [DataRow(0x002F_FC02u, false, 0x4401)]
    [DataRow(0x8030_FC02u, false, 0x0002)]
    [DataRow(0x8031_FC02u, false, 0x4401)]
    public void LongTableDescriptor(uint upper, bool user, int status)
    {
        M68030TestMachine machine = Mapped("PTESTR D1,[A0],#7", "MOVES.L [A0],D0");
        machine.WriteLong(Tables + 32, upper);
        machine.WriteLong(Tables + 36, Pages);
        machine.Registers = machine.Registers with
        {
            CpuRootPointer = 0x7FFF_0003_0000_0000 | Tables,
            TransparentTranslation0 = ProgramIsTransparent,
            TransparentTranslation1 = StackIsTransparent,
            A0 = 0x0100_0000 | Page,
            D1 = user ? 1u : 5,
            SourceFunctionCode = (byte)(user ? 1 : 5)
        };

        machine.Step();
        machine.Registers.TranslationStatus.Should().Be((ushort)status);
        machine.Step();
        bool fails = status != 2;
        machine.Registers.ProgramCounter.Should().Be(fails ? M68030TestMachine.Handler(2) : Program + 8);
    }

    /// <summary>
    ///  A page descriptor in a table above the last one maps everything under it, and address bits over the initial
    ///  shift don't count. Nor do the bits of the descriptor's address that are under the page size.
    /// </summary>
    [TestMethod]
    public void EarlyTerminationAndInitialShift()
    {
        // 24 bits of address: 4, 8 and a 4 KB page.
        M68030TestMachine machine = Mapped("MOVE.L [A0],D0", "PTESTR #5,[A0],#7,A1");
        machine.WriteLong(Tables, 1);
        machine.WriteLong(Tables + 4, 0x40F00 | 1);
        machine.WriteLong(0x45678, 0xCAFEF00D);
        machine.Registers = machine.Registers with { TranslationControl = 0x80C8_4800, A0 = 0xFF10_5678 };
        machine.Step(2);
        machine.Registers.D0.Should().Be(0xCAFEF00D);
        machine.Registers.A1.Should().Be(Tables + 4);
        machine.Registers.TranslationStatus.Should().Be(1);
    }

    /// <summary>
    ///  A root pointer with a page descriptor adds its address to every other, with no table.
    /// </summary>
    [TestMethod]
    public void RootPointerWithoutTables()
    {
        M68030TestMachine machine = Mapped();
        machine.Load(0x10000 + Program, "MOVE.L [A0],D0", "PTESTR #5,[A0],#7,A1", "MOVE.L D0,[4,A0]");
        machine.WriteLong(0x10000 + 0x3000, 0x1234);
        machine.Registers = machine.Registers with { CpuRootPointer = 0x7FFF_0001_0001_0000, A0 = 0x3000, A1 = 1 };
        machine.Step(2);
        machine.Registers.D0.Should().Be(0x1234);
        machine.Registers.A1.Should().Be(0);
        machine.Registers.TranslationStatus.Should().Be(0);
        machine.Step();
        machine.ReadLong(0x10000 + 0x3004).Should().Be(0x1234);
        machine.Bus.Cycles.Should().NotContain(cycle => cycle.Access.IsReadModifyWrite);
    }

    /// <summary>
    ///  A descriptor in the last table can point to the page's own one, in either format.
    /// </summary>
    /// <param name="isLong">Whether the page's descriptor is long.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void IndirectDescriptor(bool isLong)
    {
        const uint Shared = 0x22000;
        M68030TestMachine machine = Mapped("MOVE.L D0,[A0]", "PTESTR #5,[A0],#7,A1");
        machine.WriteLong(Descriptor(Page), Shared | (isLong ? 3u : 2));
        machine.WriteLong(Shared, isLong ? 0xFC01 : Moved | 1);
        machine.WriteLong(Shared + 4, Moved);
        machine.Registers = machine.Registers with { A0 = Page, D0 = 0x77 };
        machine.Step(2);
        machine.ReadLong(Moved).Should().Be(0x77);
        machine.ReadLong(Descriptor(Page)).Should().Be(Shared | (isLong ? 3u : 2));
        machine.ReadLong(Shared).Should().Be((isLong ? 0xFC01 : Moved | 1) | Modified | Used);
        machine.Registers.A1.Should().Be(Shared);
        machine.Registers.TranslationStatus.Should().Be(0x0203);
    }

    /// <summary>
    ///  The supervisor's tree, and a tree whose first table the function code indexes.
    /// </summary>
    [TestMethod]
    public void TreesByFunctionCode()
    {
        const uint Spaces = 0x22000;
        const uint Others = 0x23000;
        M68030TestMachine machine = Mapped("MOVES.L [A0],D0", "MOVE.L [A0],D1", "MOVES.L [A0],D2");
        machine.WriteLong(Moved, 0xAAAA);
        machine.WriteLong(Page, 0xBBBB);
        machine.WriteLong(Others, Moved | 1);
        machine.Registers = machine.Registers with
        {
            // User data has a tree that is all one table descriptor, for the same page at another place.
            CpuRootPointer = 0x7FFF_0001_0000_0000 | (Moved - Page),
            SupervisorRootPointer = 0x7FFF_0002_0000_0000 | Tables,
            TranslationControl = Control | (1 << 25),
            SourceFunctionCode = 1,
            A0 = Page
        };

        machine.Step(2);
        machine.Registers.D0.Should().Be(0xAAAA);
        machine.Registers.D1.Should().Be(0xBBBB);

        for (uint space = 0; space < 8; space++) { machine.WriteLong(Spaces + (space * 4), Tables | 2); }

        machine.WriteLong(Spaces + 4, (Moved - Page) | 1);
        machine.Registers = machine.Registers with
        {
            CpuRootPointer = 0x0000_0002_0000_0000 | Spaces,
            TranslationControl = Control | (1 << 24)
        };

        machine.Step();
        machine.Registers.D2.Should().Be(0xAAAA);
    }

    private const uint ProgramIsTransparent = 0x00FF_8160;
    private const uint StackIsTransparent = 0x0000_8150;

    /// <summary>
    ///  A transparent translation register passes the addresses and kinds of access that it names.
    /// </summary>
    /// <param name="register">The register.</param>
    /// <param name="instruction">What uses the page, which the tables don't have.</param>
    /// <param name="passes">Whether the register passes it.</param>
    [TestMethod]
    [DataRow(0x0000_8150u, "MOVE.L [A0],D0", true)]
    [DataRow(0x0000_8150u, "MOVE.L D0,[A0]", true)]
    [DataRow(0x0000_8250u, "MOVE.L [A0],D0", true)]
    [DataRow(0x0000_8250u, "MOVE.L D0,[A0]", false)]
    [DataRow(0x0000_8050u, "MOVE.L [A0],D0", false)]
    [DataRow(0x0000_8050u, "MOVE.L D0,[A0]", true)]
    [DataRow(0x0000_8150u, "TAS [A0]", true)]
    [DataRow(0x0000_8250u, "TAS [A0]", false)]
    [DataRow(0x0000_0150u, "MOVE.L [A0],D0", false)]
    [DataRow(0x0100_8150u, "MOVE.L [A0],D0", false)]
    [DataRow(0x0101_8150u, "MOVE.L [A0],D0", true)]
    [DataRow(0x0000_8110u, "MOVE.L [A0],D0", false)]
    [DataRow(0x0000_8114u, "MOVE.L [A0],D0", true)]
    public void TransparentTranslation(uint register, string instruction, bool passes)
    {
        M68030TestMachine machine = Mapped(instruction);
        machine.WriteLong(Descriptor(Page), Invalid);
        machine.Registers = machine.Registers with { A0 = Page, TransparentTranslation1 = register };
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(passes ? Program + 2 : M68030TestMachine.Handler(2));
    }

    /// <summary>
    ///  Neither cache keeps a page whose descriptor or transparent translation register inhibits it.
    /// </summary>
    /// <param name="transparent">Whether a register does it.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void InhibitedPage(bool transparent)
    {
        M68030TestMachine machine = Mapped("MOVE.L [A0],D0", "MOVE.L [A0],D0", "MOVE.L [A1],D0", "MOVE.L [A1],D0");
        machine.WriteLong(Descriptor(Page), Page | 0x40 | 1);
        machine.Registers = machine.Registers with
        {
            A0 = transparent ? 0x0100_0000 | Page : Page,
            A1 = Page + 0x1000,
            CacheControl = 0x100,
            TransparentTranslation0 = transparent ? 0x0100_8553u : 0
        };

        machine.Step(4);
        uint inhibited = machine.Registers.A0;
        machine.Bus.Cycles.Count(cycle => cycle.Address == inhibited).Should().Be(2);
        machine.Bus.Cycles.Count(cycle => cycle.Address == Page + 0x1000).Should().Be(1);

        // The same for instructions: a loop in the page is read each time around.
        machine.Load(Page + 0x100, "MOVEQ #1,D0", "JMP [A0]");
        uint loop = inhibited + 0x100;
        machine.Registers = machine.Registers with { ProgramCounter = loop, A0 = loop, CacheControl = 1 };
        machine.Step(6);
        machine.Bus.Cycles.Count(cycle => cycle.Address == loop).Should().Be(4);
    }

    /// <summary>
    ///  PTEST stops at the level asked for, gives the last descriptor's address, and changes nothing. Level 0 looks at
    ///  the translation cache.
    /// </summary>
    [TestMethod]
    public void Test()
    {
        M68030TestMachine machine = Mapped(
            "PTESTR #5,[A0],#1,A1",
            "PTESTW #5,[A0],#7,A2",
            "PTESTR #5,[A0],#0",
            "MOVE.L D0,[A0]",
            "PTESTR #5,[A0],#0",
            "PTESTR #5,[A3],#7");

        machine.WriteLong(Descriptor(Page + 0x1000), Invalid);
        machine.Registers = machine.Registers with { A0 = Page, A3 = Page + 0x1000 };
        List<int> status = [];
        for (int i = 0; i < 3; i++)
        {
            machine.Step();
            status.Add(machine.Registers.TranslationStatus);
        }

        machine.ReadLong(Descriptor(Page)).Should().Be(Page | 1);
        machine.Step(2);
        status.Add(machine.Registers.TranslationStatus);
        machine.Step();
        status.Add(machine.Registers.TranslationStatus);
        status.Should().Equal(1, 2, 0x0400, 0x0200, 0x0402);
        machine.Registers.A1.Should().Be(Tables);
        machine.Registers.A2.Should().Be(Descriptor(Page));
    }

    /// <summary>
    ///  A bus error in the tables is in MMUSR for PTEST, and takes the exception for an access.
    /// </summary>
    [TestMethod]
    public void BusErrorInTheTables()
    {
        M68030TestMachine machine = Mapped("PTESTR #5,[A0],#7,A1", "MOVE.L [A0],D0");
        machine.Bus.Respond = cycle => cycle.Address == Descriptor(Page) ? M68030BusResponse.BusError : null;
        machine.Registers = machine.Registers with { A0 = Page };
        machine.Step();
        machine.Registers.TranslationStatus.Should().Be(0x8401);
        machine.Registers.A1.Should().Be(Tables);
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(2));
        machine.ReadLong(Stack - 92 + 0x10).Should().Be(Page);
    }

    /// <summary>
    ///  PMOVE loads and stores each register, and drops the translations unless it is PMOVEFD.
    /// </summary>
    [TestMethod]
    public void MoveRegisters()
    {
        M68030TestMachine machine = Mapped(
            "PMOVE [A0],SRP",
            "PMOVE SRP,[A1]",
            "PMOVE [8,A0],TT1",
            "PMOVE TT1,[8,A1]",
            "PMOVE [12,A0],MMUSR",
            "PMOVE MMUSR,[12,A1]",
            "PMOVE CRP,[16,A1]",
            "PMOVE TC,[24,A1]",
            "PMOVEFD [24,A1],TC",
            "PMOVE [24,A1],TC");

        machine.WriteLong(Page, 0x8123_FFFF);
        machine.WriteLong(Page + 4, 0x0004_567F);
        machine.WriteLong(Page + 8, 0x1200_7FFF);
        machine.WriteLong(Page + 12, 0xFFFF_0000);
        machine.Registers = machine.Registers with { A0 = Page, A1 = Page + 0x100 };
        machine.Step(8);
        machine.ReadLong(Page + 0x100).Should().Be(0x8123_0003);
        machine.ReadLong(Page + 0x104).Should().Be(0x0004_5670);
        machine.ReadLong(Page + 0x108).Should().Be(0x1200_0777);
        machine.ReadWord(Page + 0x10C).Should().Be(0xEE47);
        machine.ReadLong(Page + 0x110).Should().Be(0x7FFF_0002);
        machine.ReadLong(Page + 0x114).Should().Be(Tables);
        machine.ReadLong(Page + 0x118).Should().Be(Control);

        int searches = Searches(machine);
        machine.Step();
        Searches(machine).Should().Be(searches);
        machine.Step();
        Searches(machine).Should().Be(searches + 1);
    }

    /// <summary>
    ///  Values that make no sense take the configuration exception after the instruction.
    /// </summary>
    /// <param name="register">The register.</param>
    /// <param name="value">Its value's first longword.</param>
    /// <param name="isValid">Whether it makes sense.</param>
    [TestMethod]
    [DataRow("TC", 0x80C0_AA00u, true)]
    [DataRow("TC", 0x80C0_AA0Fu, true)]
    [DataRow("TC", 0x80C0_AB00u, false)]
    [DataRow("TC", 0x8070_FA00u, false)]
    [DataRow("TC", 0x0070_0000u, true)]
    [DataRow("CRP", 0x7FFF_0002u, true)]
    [DataRow("CRP", 0x7FFF_0000u, false)]
    public void ConfigurationException(string register, uint value, bool isValid)
    {
        M68030TestMachine machine = Mapped($"PMOVE [A0],{register}");
        machine.WriteLong(Page, value);
        machine.WriteLong(Page + 4, Tables);
        machine.Registers = machine.Registers with { A0 = Page };
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(isValid ? Program + 4 : M68030TestMachine.Handler(56));
        if (register == "TC")
        {
            machine.Registers.TranslationControl.Should().Be(isValid ? value : value & 0x7FFF_FFFF);
        }

        if (!isValid)
        {
            machine.ReadWord(Stack - 12 + 6).Should().Be(0x20E0);
            machine.ReadLong(Stack - 12 + 2).Should().Be(Program + 4);
            machine.ReadLong(Stack - 4).Should().Be(Program);
        }
    }

    /// <summary>
    ///  PLOAD puts a page in the translation cache and PFLUSH takes it out, by function code and by address.
    /// </summary>
    /// <param name="flush">The flush.</param>
    /// <param name="first">Whether the first page goes.</param>
    /// <param name="second">Whether the second one does.</param>
    /// <param name="user">Whether the user's first page does.</param>
    [TestMethod]
    [DataRow("PFLUSHA", true, true, true)]
    [DataRow("PFLUSH #5,#7", true, true, false)]
    [DataRow("PFLUSH #1,#4", false, false, true)]
    [DataRow("PFLUSH #1,#3", true, true, true)]
    [DataRow("PFLUSH #5,#7,[A0]", true, false, false)]
    [DataRow("PFLUSH #5,#3,[A0]", true, false, true)]
    public void LoadAndFlush(string flush, bool first, bool second, bool user)
    {
        M68030TestMachine machine = Mapped(
            "PLOADW #5,[A0]",
            "PLOADR #5,[A1]",
            "PLOADR #1,[A0]",
            flush,
            "PTESTR #5,[A0],#0",
            "PTESTR #5,[A1],#0",
            "PTESTR #1,[A0],#0");

        machine.Registers = machine.Registers with { A0 = Page, A1 = Page + 0x1000 };
        machine.Step(4);
        machine.ReadLong(Descriptor(Page)).Should().Be(Page | Modified | Used | 1);
        machine.ReadLong(Descriptor(Page + 0x1000)).Should().Be((Page + 0x1000) | Used | 1);
        foreach ((bool gone, int there) in new[] { (first, 0x200), (second, 0), (user, 0x200) })
        {
            machine.Step();
            machine.Registers.TranslationStatus.Should().Be((ushort)(gone ? 0x400 : there));
        }
    }

    /// <summary>
    ///  The translation cache has 22 entries, one of which is the program's.
    /// </summary>
    /// <param name="pages">How many pages a loop goes through.</param>
    /// <param name="fits">Whether the second round finds them all.</param>
    [TestMethod]
    [DataRow(21, true)]
    [DataRow(22, false)]
    public void TwentyTwoEntries(int pages, bool fits)
    {
        M68030TestMachine machine = Mapped("Loop: TST.B [A0]", "ADDA.L D0,A0", "BRA Loop");
        machine.Registers = machine.Registers with { A0 = Page, D0 = 0x1000 };
        machine.Step(pages * 3);
        Searches(machine).Should().Be(pages + 1);
        machine.Registers = machine.Registers with { A0 = Page };
        machine.Step(pages * 3);
        (Searches(machine) == pages + 1).Should().Be(fits);
    }

    /// <summary>
    ///  The manual's sample times for a table search (11.7).
    /// </summary>
    /// <param name="tables">
    ///  The tables' formats, as the manual has them: short, long or none, first the function code's.
    /// </param>
    /// <param name="all">The clocks when every descriptor has to be marked.</param>
    /// <param name="page">When only the page's has to.</param>
    /// <param name="none">When none has to.</param>
    [TestMethod]
    [DataRow("LLxxx", 41, 37, 35)]
    [DataRow("LLLxx", 53, 45, 43)]
    [DataRow("LLLLx", 65, 53, 51)]
    [DataRow("LLLLL", 77, 61, 59)]
    [DataRow("SSxxx", 37, 33, 31)]
    [DataRow("SSSSS", 64, 48, 46)]
    [DataRow("xSSxx", 39, 35, 33)]
    [DataRow("xSLxx", 40, 36, 34)]
    [DataRow("xLSxx", 42, 38, 36)]
    [DataRow("xLLxx", 43, 39, 37)]
    [DataRow("xSLSx", 51, 43, 41)]
    [DataRow("xLLLx", 55, 47, 45)]
    public void SampleSearchTimes(string tables, int all, int page, int none)
    {
        string formats = tables.Trim('x');
        int[] times = [SearchTime(formats, 2), SearchTime(formats, 1), SearchTime(formats, 0)];

        // PLOAD's own 8 clocks, 4 for its address, and 4 for its words to come from memory.
        times.Should().Equal(all + 16, page + 16, none + 16);

        int SearchTime(string formats, int cleared)
        {
            bool looksUpSpace = tables[0] != 'x';
            uint control = (formats.Length - (looksUpSpace ? 1 : 0)) switch
            {
                1 => 0x80FE_3000,
                2 => 0x80F0_8900,
                3 => 0x80F0_6650,
                _ => 0x80F0_4445u
            };

            // The address is 0, so each table's first descriptor counts, and the function code's sixth.
            M68030TestMachine machine = Mapped("PLOADW #5,[A0]");
            for (int level = 0; level < formats.Length; level++)
            {
                uint table = Tables + ((uint)level * 0x1000);
                bool isPage = level == formats.Length - 1;
                uint type = isPage ? 1u : formats[level + 1] == 'L' ? 3u : 2;
                bool isMarked = cleared == 0 || (cleared == 1 && !isPage);
                uint bits = type | (isMarked ? isPage ? 0x18u : 8 : 0);
                uint target = isPage ? 0 : table + 0x1000;
                uint index = level == 0 && looksUpSpace ? 5u : 0;
                if (formats[level] == 'L')
                {
                    machine.WriteLong(table + (index * 8), 0x7FFF_FC00 | bits);
                    machine.WriteLong(table + (index * 8) + 4, target);
                }
                else
                {
                    machine.WriteLong(table + (index * 4), target | bits);
                }
            }

            machine.Registers = machine.Registers with
            {
                CpuRootPointer = 0x7FFF_0000_0000_0000 | (formats[0] == 'L' ? 3ul << 32 : 2ul << 32) | Tables,
                TranslationControl = control | (looksUpSpace ? 1u << 24 : 0),
                TransparentTranslation0 = ProgramIsTransparent
            };

            return machine.Step();
        }
    }

    /// <summary>
    ///  The addresses of this unit's instructions have clocks of their own (11.7.1), here with the 22 of the PTEST.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="clocks">The address's clocks.</param>
    [TestMethod]
    [DataRow("[A0]", 4)]
    [DataRow("[4,A0]", 4)]
    [DataRow("[$12345678]", 6)]
    [DataRow("[4,A0,D0]", 4)]
    [DataRow("[$1000.W,A0,D0]", 8)]
    [DataRow("[[$1000.W,A0]]", 12)]
    [DataRow("[[$1000.W,A0],$10000.L]", 14)]
    [DataRow("[$12345678.L,A0]", 16)]
    [DataRow("[[$12345678,A0,D0],4]", 20)]
    public void AddressTimes(string address, int clocks)
    {
        var machine = new M68030TestMachine("NOP", $"PTESTR #5,{address},#0");
        M68030Registers registers = machine.Registers with { CacheControl = 1, A0 = 0x4000 };

        // The first time through fills the instruction cache.
        machine.Registers = registers;
        machine.Step(2);
        machine.Registers = registers;
        machine.Step();
        machine.Step().Should().Be(clocks + 22);
    }

    /// <summary>
    ///  The instruction words that came by an old translation come again after an instruction that changes it.
    /// </summary>
    /// <param name="flush">The instruction.</param>
    [TestMethod]
    [DataRow("PFLUSHA")]
    [DataRow("PFLUSH #6,#7")]
    [DataRow("PFLUSH #6,#7,[A1]")]
    [DataRow("PLOADR #6,[A1]")]
    public void InstructionsComeAgain(string flush)
    {
        const uint Next = Page + 0x1000;
        M68030TestMachine machine = Mapped("MOVE.L [A1],D0", "JMP [A0]");
        machine.Load(Next - 6, "MOVE.L D1,[A2]", flush);
        machine.Load(Next, "MOVEQ #1,D2");
        machine.Load(Moved, "MOVEQ #2,D2");
        machine.Registers = machine.Registers with { A0 = Next - 6, A1 = Next, A2 = Descriptor(Next), D1 = Moved | 1 };
        machine.Step(5);
        machine.Registers.D2.Should().Be(2);
    }

    /// <summary>
    ///  A PMOVE that goes on after a bus fault writes the value from before it, whatever the handler's PTEST left in
    ///  the register.
    /// </summary>
    [TestMethod]
    public void MovedStatusOutlivesTheHandler()
    {
        M68030TestMachine machine = Mapped("PMOVE MMUSR,[A0]");
        machine.Load(M68030TestMachine.Handler(2), "PTESTR #5,[A1],#7", "MOVE.L D1,[A2]", "PFLUSHA", "RTE");
        machine.WriteLong(Descriptor(Page), Invalid);
        M68030Registers registers = machine.Registers with { TranslationStatus = 0x0A01 };
        machine.Registers = registers with { A0 = Page, A1 = Moved, A2 = Descriptor(Page), D1 = Page | 1 };
        machine.Step(5);
        machine.Registers.TranslationStatus.Should().Be(2);
        machine.Step();
        machine.ReadWord(Page).Should().Be(0x0A01);
    }

    /// <summary>
    ///  MOVES goes on in the space it was in, whatever the handler left in SFC and DFC.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    [TestMethod]
    [DataRow("MOVES.L [A0],D0")]
    [DataRow("MOVES.L D0,[A0]")]
    public void SpaceOutlivesTheHandler(string instruction)
    {
        M68030TestMachine machine = Mapped(instruction);
        machine.Load(M68030TestMachine.Handler(2), "MOVE.L D1,[A2]", "PFLUSHA", "MOVEC D2,SFC", "MOVEC D2,DFC", "RTE");
        machine.WriteLong(Descriptor(Page), Invalid);
        M68030Registers registers = machine.Registers with { SourceFunctionCode = 1, DestinationFunctionCode = 1 };
        machine.Registers = registers with { A0 = Page, A2 = Descriptor(Page), D1 = Page | 1, D2 = 5 };
        machine.Step(7);
        machine.Bus.Cycles
            .Where(cycle => cycle.Address == Page)
            .Select(cycle => cycle.Access.FunctionCode)
            .Should().Equal(M68000FunctionCode.UserData);
    }

    /// <summary>
    ///  What follows an operand's read doesn't overlap its table search, and a search that ends in a bus error takes
    ///  that cycle's clocks.
    /// </summary>
    [TestMethod]
    public void SearchesStopTheProcessor()
    {
        // 23 clocks and two short descriptors, with no bits to set.
        (Time("A0", failure: null) - Time("A2", failure: null)).Should().Be(33);
        (Time("A0", 50) - Time("A0", 0)).Should().Be(50);

        static int Time(string flushed, int? failure)
        {
            M68030TestMachine machine = Mapped($"PFLUSH #5,#7,[{flushed}]", "NOP", "MOVE.L [A0],[4,A1,D0]");
            M68030Registers registers = machine.Registers with { A0 = Page, A1 = Moved, A2 = 0x3000, CacheControl = 1 };

            // The first time through fills the instruction cache and marks the pages.
            machine.Registers = registers;
            machine.Step(3);
            machine.Registers = registers;
            machine.Step(2);
            if (failure is int waits)
            {
                machine.Bus.Respond = cycle =>
                    cycle.Address == Descriptor(Page) ? new(waits, ending: BusEnding.BusError) : null;
            }

            return machine.Step();
        }
    }

    /// <summary>
    ///  Tables behind a 16-bit port take two cycles a longword.
    /// </summary>
    [TestMethod]
    public void TablesInNarrowMemory()
    {
        M68030TestMachine machine = Mapped("MOVE.L D0,[A0]");
        machine.Bus.Port = M68030PortSize.Word;
        machine.WriteLong(Descriptor(Page), Moved | 1);
        machine.Registers = machine.Registers with { A0 = Page, D0 = 0x13579BDF };
        machine.Step();
        machine.ReadLong(Moved).Should().Be(0x13579BDF);
        machine.ReadLong(Descriptor(Page)).Should().Be(Moved | Modified | Used | 1);
        machine.Bus.Cycles
            .Where(cycle => cycle.Address >> 2 == Descriptor(Page) >> 2)
            .Select(cycle => (cycle.Address & 3, cycle.IsWrite))
            .Should().Equal((0, false), (2, false), (0, true), (2, true));
    }

    /// <summary>
    ///  The 68851's other instructions take the F-line exception, and in user mode any of them is a privilege
    ///  violation.
    /// </summary>
    /// <param name="code">The instruction's words.</param>
    /// <param name="user">Whether the program is in user mode.</param>
    /// <param name="vector">The exception, or 0.</param>
    [TestMethod]
    [DataRow(0xF000_2400, false, 0)]
    [DataRow(0xF000_2400, true, 8)]
    [DataRow(0xF000_2800, false, 11)]
    [DataRow(0xF000_2800, true, 8)]
    [DataRow(0xF010_8100, false, 11)]
    [DataRow(0xF010_6300, false, 11)]
    [DataRow(0xF018_4200, false, 11)]
    [DataRow(0xF080_0000, false, 11)]
    [DataRow(0xF200_0000, false, 11)]
    [DataRow(0xF200_0000, true, 11)]
    public void UnsupportedInstructions(uint code, bool user, int vector)
    {
        M68030TestMachine machine = Mapped("NOP", "NOP");
        machine.WriteLong(Program, code);
        machine.Registers = machine.Registers with { StatusRegister = (ushort)(user ? 0 : 0x2700) };
        machine.Step();
        machine.Registers.ProgramCounter
            .Should().Be(vector == 0 ? Program + 4 : M68030TestMachine.Handler((uint)vector));
    }

    /// <summary>
    ///  Reset turns translation off and keeps the registers' other bits.
    /// </summary>
    [TestMethod]
    public void ResetTurnsTranslationOff()
    {
        M68030TestMachine machine = Mapped("NOP");
        machine.Registers = machine.Registers with { TransparentTranslation0 = ProgramIsTransparent };
        machine.WriteLong(0, 0x8000);
        machine.WriteLong(4, Program);
        machine.Cpu.Reset();
        machine.Step(2);
        M68030Registers registers = machine.Registers;
        registers.TranslationControl.Should().Be(Control & 0x7FFF_FFFF);
        registers.TransparentTranslation0.Should().Be(ProgramIsTransparent & ~0x8000u);
        registers.CpuRootPointer.Should().Be(0x7FFF_0002_0000_0000 | Tables);
        Searches(machine).Should().Be(0);
    }

    private static uint Descriptor(uint page) => Pages + (page >> 12 << 2);

    private static int Searches(M68030TestMachine machine) =>
        machine.Bus.Cycles.Count(cycle => cycle.Address == Tables && !cycle.IsWrite);

    // A machine whose first megabyte is mapped to itself, with its pages unused.
    private static M68030TestMachine Mapped(params string[] lines)
    {
        var machine = new M68030TestMachine(lines);
        machine.WriteLong(Tables, Pages | 2);
        for (uint page = 0; page < 0x100000; page += 0x1000) { machine.WriteLong(Descriptor(page), page | 1); }

        machine.Registers = machine.Registers with
        {
            CpuRootPointer = 0x7FFF_0002_0000_0000 | Tables,
            TranslationControl = Control
        };

        return machine;
    }
}
