// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68030;

namespace Retrocore.Tests;

/// <summary>
///  The 68882 beside the 68030: its instructions, exceptions, state frames and clocks.
/// </summary>
[TestClass]
public sealed class M68882Tests
{
    private const uint Program = M68030TestMachine.Program;
    private const uint Stack = M68030TestMachine.Stack;
    private const uint Data = 0x4000;

    private static readonly M68882Extended s_one = new(0x3FFF, 1ul << 63);
    private static readonly M68882Extended s_two = new(0x4000, 1ul << 63);
    private static readonly M68882Extended s_three = new(0x4000, 3ul << 62);
    private static readonly M68882Extended s_zero = new(0, 0);
    private static readonly M68882Extended s_nan = new(0x7FFF, ulong.MaxValue);
    private static readonly M68882Extended s_signaling = new(0x7FFF, 0xA000_0000_0000_0000);

    // Runs some instructions. One that waits for the coprocessor takes several steps.
    private static void Run(M68030TestMachine machine, int count = 1)
    {
        for (int i = 0; i < count; i++)
        {
            uint instruction = machine.Registers.ProgramCounter;
            while (machine.Registers.ProgramCounter == instruction) { machine.Step(); }
        }
    }

    /// <summary>
    ///  Operands in every format, and the operation's result.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    /// <param name="first">The operand in memory and D1.</param>
    /// <param name="second">Its second longword.</param>
    /// <param name="status">FPSR after it.</param>
    [TestMethod]
    [DataRow("FADD.L [A0],FP0", 0x0000_0001u, 0u, 0u)]
    [DataRow("FADD.W [A0],FP0", 0x0001_FFFFu, 0u, 0u)]
    [DataRow("FADD.B [A0],FP0", 0x01FF_FFFFu, 0u, 0u)]
    [DataRow("FADD.S [A0],FP0", 0x3F80_0000u, 0u, 0u)]
    [DataRow("FADD.D [A0],FP0", 0x3FF0_0000u, 0u, 0u)]
    [DataRow("FADD.X [A0],FP0", 0x3FFF_0000u, 0x8000_0000u, 0u)]
    [DataRow("FADD.P [A0],FP0", 0x0000_0001u, 0u, 0u)]
    [DataRow("FADD.L D1,FP0", 0x0000_0001u, 0u, 0u)]
    [DataRow("FADD.W D1,FP0", 0xFFFF_0001u, 0u, 0u)]
    [DataRow("FADD.B D1,FP0", 0xFFFF_FF01u, 0u, 0u)]
    [DataRow("FADD.S D1,FP0", 0x3F80_0000u, 0u, 0u)]
    [DataRow("FADD.S #1,FP0", 0u, 0u, 0u)]
    [DataRow("FADD.P #1,FP0", 0u, 0u, 0u)]
    [DataRow("FADD.X FP1,FP0", 0u, 0u, 0u)]
    public void Operands(string instruction, uint first, uint second, uint status)
    {
        var machine = new M68030TestMachine(instruction);
        machine.Registers = machine.Registers with { A0 = Data, D1 = first };
        machine.WriteLong(Data, first);
        machine.WriteLong(Data + 4, second);
        machine.Coprocessor[0] = s_two;
        machine.Coprocessor[1] = s_one;
        machine.Step();
        machine.Registers.ProgramCounter.Should().BeLessThan(Program + 20);
        machine.Coprocessor[0].Should().Be(s_three);
        machine.Coprocessor.Status.Should().Be(status);
    }

    /// <summary>
    ///  FMOVE stores a number in every format, and leaves the condition codes alone.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    /// <param name="value">The first longword that it changes.</param>
    [TestMethod]
    [DataRow("FMOVE.L FP0,[A0]", 0x0000_0003u)]
    [DataRow("FMOVE.W FP0,[A0]", 0x0003_5555u)]
    [DataRow("FMOVE.B FP0,[A0]", 0x0355_5555u)]
    [DataRow("FMOVE.S FP0,[A0]", 0x4040_0000u)]
    [DataRow("FMOVE.D FP0,[A0]", 0x4008_0000u)]
    [DataRow("FMOVE.X FP0,[A0]", 0x4000_0000u)]
    [DataRow("FMOVE.P FP0,[A0]{1}", 0x0000_0003u)]
    [DataRow("FMOVE.P FP0,[A0]{D2}", 0x0000_0003u)]
    public void Stores(string instruction, uint value)
    {
        var machine = new M68030TestMachine(instruction);
        machine.Registers = machine.Registers with { A0 = Data, D2 = 0xFFFF_FF01 };
        machine.WriteLong(Data, 0x5555_5555);
        machine.Coprocessor[0] = s_three;
        machine.Coprocessor.Status = 0x0100_0000;
        machine.Step();
        machine.ReadLong(Data).Should().Be(value);
        machine.Coprocessor.Status.Should().Be(0x0100_0000);
    }

    /// <summary>
    ///  A data register gets only the bytes of the format.
    /// </summary>
    [TestMethod]
    public void StoreToADataRegister()
    {
        var machine = new M68030TestMachine("FMOVE.B FP0,D0", "FMOVE.W FP0,D1", "FMOVE.S FP0,D2");
        machine.Registers = machine.Registers with { D0 = 0xAAAA_AAAA, D1 = 0xAAAA_AAAA };
        machine.Coprocessor[0] = s_three;
        machine.Step(3);
        M68030Registers registers = machine.Registers;
        (registers.D0, registers.D1, registers.D2).Should().Be((0xAAAA_AA03u, 0xAAAA_0003u, 0x4040_0000u));
    }

    /// <summary>
    ///  FMOVEM keeps FP0 at the lowest address, whichever way the address goes, with a fixed list and one in a data register.
    /// </summary>
    /// <param name="store">The store.</param>
    /// <param name="load">The load.</param>
    /// <param name="list">What D2 has for the store, and for the load in its upper half.</param>
    [TestMethod]
    [DataRow("FMOVEM.X FP0/FP1/FP7,-[A0]", "FMOVEM.X [A0]+,FP0/FP1/FP7", 0u)]
    [DataRow("FMOVEM.X FP0/FP1/FP7,[-36,A0]", "FMOVEM.X [-36,A0],FP0/FP1/FP7", 0u)]
    [DataRow("FMOVEM.X D2,-[A0]", "FMOVEM.X [A0]+,D2", 0x00C1_0083u)]
    public void MoveMultiple(string store, string load, uint list)
    {
        var machine = new M68030TestMachine(store, "SWAP D2", load);
        machine.Registers = machine.Registers with { A0 = Data, D2 = list };
        M68882 chip = machine.Coprocessor;
        (chip[0], chip[1], chip[2], chip[7]) = (s_one, s_signaling, s_zero, s_three);
        machine.Step();
        machine.ReadLong(Data - 36).Should().Be(0x3FFF_0000);
        machine.ReadLong(Data - 24).Should().Be(0x7FFF_0000);
        machine.ReadLong(Data - 20).Should().Be(0xA000_0000);
        machine.ReadLong(Data - 12).Should().Be(0x4000_0000);
        machine.ReadLong(Data - 8).Should().Be(0xC000_0000);
        (chip[0], chip[1], chip[2], chip[7]) = (s_two, s_two, s_two, s_two);
        machine.Step(2);
        (chip[0], chip[1], chip[2], chip[7]).Should().Be((s_one, s_signaling, s_two, s_three));
        machine.Registers.A0.Should().Be(Data);
        chip.Status.Should().Be(0);
    }

    /// <summary>
    ///  The control registers are in one order in memory. Their unused bits are zero.
    /// </summary>
    [TestMethod]
    public void MoveControlRegisters()
    {
        var machine = new M68030TestMachine(
            "FMOVEM.L #$FFFFFFFF,#$FFFFFFFF,#$12345678,FPCR/FPSR/FPIAR",
            "FMOVEM.L FPCR/FPSR/FPIAR,-[A0]",
            "FMOVE.L FPIAR,A1",
            "FMOVE.L D0,FPSR",
            "FMOVEM.L [A0]+,FPCR/FPSR");

        machine.Registers = machine.Registers with { A0 = Data };
        machine.Step(4);
        machine.ReadLong(Data - 12).Should().Be(0x0000_FFF0);
        machine.ReadLong(Data - 8).Should().Be(0x0FFF_FFF8);
        machine.ReadLong(Data - 4).Should().Be(0x1234_5678);
        machine.Registers.A1.Should().Be(0x1234_5678);
        machine.Coprocessor.Status.Should().Be(0);
        machine.Step();
        machine.Coprocessor.Status.Should().Be(0x0FFF_FFF8);
        machine.Registers.A0.Should().Be(Data - 4);
    }

    /// <summary>
    ///  Every condition, by the four kinds of result that they tell apart (4.4).
    /// </summary>
    /// <param name="conditions">The condition codes: N, Z, I and NAN.</param>
    /// <param name="expected">A bit for each of the sixteen conditions that is true.</param>
    [TestMethod]
    [DataRow(0x0u, 0xCCCC)]
    [DataRow(0x8u, 0xF0F0)]
    [DataRow(0x4u, 0xAAAA)]
    [DataRow(0xCu, 0xAAAA)]
    [DataRow(0x1u, 0xFF00)]
    public void Conditions(uint conditions, int expected)
    {
        int result = 0;
        for (uint predicate = 0; predicate < 32; predicate++)
        {
            var machine = new M68030TestMachine("FSF D0");
            machine.WriteLong(Program, 0xF240_0000 | predicate);
            machine.Coprocessor.Status = conditions << 24;
            machine.Step();
            bool isTrue = (machine.Registers.D0 & 0xFF) == 0xFF;
            if (predicate < 16) { result |= isTrue ? 1 << (int)predicate : 0; }
            isTrue.Should().Be((result & (1 << (int)(predicate & 15))) != 0);

            // Only the upper sixteen set BSUN and IOP, for a NaN.
            uint raised = predicate >= 16 && conditions == 1 ? 0x8080u : 0;
            machine.Coprocessor.Status.Should().Be((conditions << 24) | raised);
        }

        // The table in the manual has GT, OGT and so on; this is its sixteen, from F at bit 0 to T at bit 15.
        int table = conditions switch
        {
            0x0 => 0b1100_1100_1100_1100,
            0x8 => 0b1111_0000_1111_0000,
            0x1 => 0b1111_1111_0000_0000,
            _ => 0b1010_1010_1010_1010
        };

        result.Should().Be(table);
        result.Should().Be(expected);
    }

    /// <summary>
    ///  The branches count from their displacement, and FDBcc ends at a true condition or a count of -1.
    /// </summary>
    [TestMethod]
    public void Branches()
    {
        var machine = new M68030TestMachine("FBEQ.W $00002000");
        machine.Load(0x2000, "FBNE.L $00003000", "FDBNE D0,$00003000", "FDBEQ D0,$00003000", "NOP");
        machine.Load(0x3000, "FDBNE D0,$00003000", "FTRAPNE.W #1", "FTRAPEQ.L #1");
        machine.Coprocessor.Status = 1 << 26;
        machine.Registers = machine.Registers with { D0 = 0xAAAA_0001 };
        machine.Step(2);
        machine.Registers.ProgramCounter.Should().Be(0x2006);
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(0x3000);
        machine.Registers.D0.Should().Be(0xAAAA_0000);
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(0x3006);
        machine.Registers.D0.Should().Be(0xAAAA_FFFF);
        machine.Step(2);
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(7));
        machine.ReadLong(Stack - 10).Should().Be(0x3014);
        machine.ReadWord(Stack - 6).Should().Be(0x201C);
        machine.ReadLong(Stack - 4).Should().Be(0x300C);
    }

    /// <summary>
    ///  Instructions that the 68030 or the 68882 doesn't have take the F-line exception, and leave A0 alone.
    /// </summary>
    /// <param name="code">The first longword of the instruction.</param>
    /// <param name="next">The one after it.</param>
    [TestMethod]
    [DataRow(0xF200_0040u)]
    [DataRow(0xF200_2000u)]
    [DataRow(0xF200_4800u)]
    [DataRow(0xF208_4000u)]
    [DataRow(0xF23C_6400u)]
    [DataRow(0xF23A_6400u)]
    [DataRow(0xF220_D001u)]
    [DataRow(0xF218_F001u)]
    [DataRow(0xF201_9800u)]
    [DataRow(0xF209_9000u)]
    [DataRow(0xF27D_0000u)]
    [DataRow(0xF27A_FFFFu, 0x4E71_0000u)]
    [DataRow(0xF310_4E71u, 0u)]
    [DataRow(0xF380_0000u)]
    [DataRow(0xF400_0000u)]
    [DataRow(0xF318_0000u)]
    [DataRow(0xF360_0000u)]
    public void Unimplemented(uint code, uint next = 0)
    {
        var machine = new M68030TestMachine("NOP");
        machine.WriteLong(Program, code);
        machine.WriteLong(Program + 4, next);
        machine.Registers = machine.Registers with { A0 = Data, A1 = Data };
        machine.Step();
        bool isValid = code is 0xF27A_FFFF or 0xF310_4E71;
        if (isValid)
        {
            machine.Registers.ProgramCounter.Should().NotBe(M68030TestMachine.Handler(11));
            return;
        }

        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(11));
        machine.ReadLong(Stack - 6).Should().Be(Program);
        machine.ReadWord(Stack - 2).Should().Be(0x002C);
        machine.Registers.A0.Should().Be(Data);
    }

    /// <summary>
    ///  Without a coprocessor its instructions take the F-line exception, but FSAVE is privileged all the same.
    /// </summary>
    [TestMethod]
    public void NoCoprocessor()
    {
        var bus = new M68030TestBus();
        var processor = new M68030Processor<M68030TestBus>(bus);
        uint[] code = [0xF200_0022, 0xF327_0000];
        foreach (bool isUser in (bool[])[false, true])
        {
            for (int i = 0; i < code.Length; i++)
            {
                new byte[] { (byte)(code[i] >> 24), (byte)(code[i] >> 16) }.CopyTo(bus.Memory, (int)Program);
                processor.Registers = new()
                {
                    ProgramCounter = Program,
                    StatusRegister = (ushort)(isUser ? 0 : 0x2000),
                    InterruptStackPointer = Stack
                };

                processor.Step();
                (bus.Memory[Stack - 1] >> 2).Should().Be(isUser && i == 1 ? 8 : 11);
            }
        }
    }

    /// <summary>
    ///  An enabled exception of an operation is taken by the next floating-point instruction that can have one, with
    ///  that one's address in the frame, and the other one's in FPIAR.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    /// <param name="enable">FPCR.</param>
    /// <param name="vector">The vector.</param>
    /// <param name="status">FPSR.</param>
    /// <param name="stays">Whether the destination stays as it is.</param>
    [TestMethod]
    [DataRow("FDIV.X FP1,FP0", 0x0400, 50, 0x0000_0410u, true)]
    [DataRow("FDIV.X FP1,FP1", 0x2000, 52, 0x0000_2080u, true)]
    [DataRow("FADD.X FP2,FP0", 0x4000, 54, 0x0000_4080u, true)]
    [DataRow("FDIV.X FP3,FP0", 0x0200, 49, 0x0000_0208u, false)]
    [DataRow("FMUL.X FP4,FP4", 0x1000, 53, 0x0200_1048u, false)]
    [DataRow("FMUL.X FP5,FP5", 0x0800, 51, 0x0400_0A28u, false)]
    [DataRow("FMOVE.P #0.1,FP0", 0x0100, 49, 0x0000_0108u, false)]
    public void Traps(string instruction, int enable, int vector, uint status, bool stays)
    {
        var machine = new M68030TestMachine(instruction, "NOP", "FMOVE.L FPSR,D0", "FNOP");
        M68882 chip = machine.Coprocessor;
        (chip[0], chip[1], chip[2], chip[3]) = (s_one, s_zero, s_signaling, s_three);
        (chip[4], chip[5]) = (new(0x7000, 1ul << 63), new(0x0100, 0x8000_0000_0000_0001));
        M68882Extended before = chip[instruction[^1] - '0'];
        chip.Control = (uint)enable;
        Run(machine, 3);
        machine.Registers.D0.Should().Be(status);
        chip[instruction[^1] - '0'].Equals(before).Should().Be(stays);
        uint next = machine.Registers.ProgramCounter;
        Run(machine);
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler((uint)vector));
        machine.ReadLong(Stack - 6).Should().Be(next);
        machine.ReadWord(Stack - 2).Should().Be((ushort)(vector * 4));
        chip.InstructionAddress.Should().Be(Program);
    }

    /// <summary>
    ///  A handler as the manual has it (5.2.2) saves the coprocessor's state, sets the flag for no exception, and
    ///  returns to the instruction. Without that the exception comes again.
    /// </summary>
    /// <param name="clears">Whether the handler sets the flag.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void HandlerClearsTheException(bool clears)
    {
        var machine = new M68030TestMachine("FDIV.X FP1,FP0", "FADD.X FP2,FP2", "NOP");
        machine.Load(
            M68030TestMachine.Handler(50),
            "FSAVE -[A7]",
            clears ? "BSET #3,[$38,A7]" : "TST.B [$38,A7]",
            "FRESTORE [A7]+",
            "RTE");

        M68882 chip = machine.Coprocessor;
        (chip[0], chip[1], chip[2]) = (s_three, s_zero, s_one);
        chip.Control = 0x0400;
        Run(machine, 3);

        // The state frame has the operand as the exceptional one, and the exception, which the chip itself has no more.
        uint frame = machine.Registers.A7;
        frame.Should().Be(Stack - 8 - 60);
        (machine.ReadLong(frame) >> 16).Should().Be(0x1F38);
        machine.ReadLong(frame + 0x28).Should().Be(0);
        (machine.ReadLong(frame + 0x38) >> 24).Should().Be(0x74);
        Run(machine, 4);
        if (!clears)
        {
            machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(50));
            return;
        }

        machine.Registers.ProgramCounter.Should().Be(Program + 8);
        machine.Registers.A7.Should().Be(Stack);
        chip[2].Should().Be(s_two);
    }

    /// <summary>
    ///  The exceptional operand of an overflow and an underflow has its exponent wrapped around (6.1.4 and 6.1.5).
    /// </summary>
    /// <param name="exponent">The exponent of the number that is squared.</param>
    /// <param name="enable">FPCR.</param>
    /// <param name="expected">The exceptional operand's exponent.</param>
    [TestMethod]
    [DataRow(0x7000, 0x1000, 0x6001 + 0x3FFF - 0x6000 + 1)]
    [DataRow(0x0100, 0x0800, 0x3FFF + 0x6000 - 0x7DFE)]
    public void ExceptionalOperand(int exponent, int enable, int expected)
    {
        var machine = new M68030TestMachine("FMUL.X FP0,FP0", "FSAVE -[A7]");
        machine.Coprocessor[0] = new((ushort)exponent, 1ul << 63);
        machine.Coprocessor.Control = (uint)enable;
        machine.Step(2);
        uint frame = machine.Registers.A7;
        machine.ReadLong(frame + 0x28).Should().Be((uint)expected << 16);
        machine.ReadLong(frame + 0x2C).Should().Be(0x8000_0000);
    }

    /// <summary>
    ///  A store's exception comes after it, with the frame for an interrupted instruction, and RTE goes on behind it.
    /// </summary>
    [TestMethod]
    public void TrapOfAStore()
    {
        var machine = new M68030TestMachine("FMOVE.W FP0,-[A0]", "NOP");
        machine.Load(M68030TestMachine.Handler(52), "FSAVE -[A7]", "BSET #3,[$38,A7]", "FRESTORE [A7]+", "RTE");
        machine.Registers = machine.Registers with { A0 = Data + 2 };
        machine.Coprocessor[0] = new(0x4010, 1ul << 63);
        machine.Coprocessor.Control = 0x2000;
        machine.Step();
        uint frame = Stack - 20;
        machine.Registers.A7.Should().Be(frame);
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(52));
        machine.ReadWord(Data).Should().Be(0x7FFF);
        machine.ReadWord(frame).Should().Be(0x2700);
        machine.ReadLong(frame + 2).Should().Be(Program + 4);
        machine.ReadWord(frame + 6).Should().Be(0x90D0);
        machine.ReadLong(frame + 8).Should().Be(Program);
        machine.ReadWord(frame + 0x0E).Should().Be(0xF220);
        machine.ReadLong(frame + 0x10).Should().Be(Data);
        machine.Coprocessor.Status.Should().Be(0x2080);
        machine.Step(4);
        machine.Registers.A7.Should().Be(Stack);
        machine.Registers.ProgramCounter.Should().Be(Program + 4);
    }

    /// <summary>
    ///  RTE takes the same exception again if the handler has left it waiting.
    /// </summary>
    [TestMethod]
    public void TrapOfAStoreComesAgain()
    {
        var machine = new M68030TestMachine("FMOVE.W FP0,[A0]", "NOP");
        machine.Load(M68030TestMachine.Handler(52), "RTE");
        machine.Registers = machine.Registers with { A0 = Data };
        machine.Coprocessor[0] = new(0x4010, 1ul << 63);
        machine.Coprocessor.Control = 0x2000;
        machine.Step(2);
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(52));
        machine.Registers.A7.Should().Be(Stack - 20);
        machine.ReadLong(Stack - 20 + 8).Should().Be(Program);
        machine.ReadLong(Stack - 4).Should().Be(Data);
    }

    /// <summary>
    ///  A condition that doesn't expect a NaN takes its exception before the instruction, which then runs again.
    /// </summary>
    [TestMethod]
    public void UnorderedCondition()
    {
        var machine = new M68030TestMachine("FBGT.W $00002000", "NOP");
        machine.Load(
            M68030TestMachine.Handler(48),
            "FSAVE -[A7]",
            "BSET #3,[$38,A7]",
            "FMOVE.L #0,FPSR",
            "FRESTORE [A7]+",
            "RTE");

        // The division by zero of an earlier operation, which the program has cleared from the accrued ones.
        machine.Coprocessor.Control = 0x8000;
        machine.Coprocessor.Status = 0x0100_0400;
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(48));
        machine.ReadLong(Stack - 6).Should().Be(Program);
        machine.Coprocessor.Status.Should().Be(0x0100_8480);
        machine.Coprocessor.InstructionAddress.Should().Be(Program);
        machine.Step();
        machine.ReadWord(Stack - 8 - 4).Should().Be(0x7400, "the exception waits until the handler clears it");
        machine.Step(5);
        machine.Registers.ProgramCounter.Should().Be(0x2000);
    }

    /// <summary>
    ///  FSAVE of a coprocessor that nothing has used stores an empty frame, and FRESTORE of one resets the registers.
    /// </summary>
    [TestMethod]
    public void EmptyFrame()
    {
        var machine = new M68030TestMachine("FSAVE -[A7]", "FMOVE.L #16,FPCR", "FMOVE.L D0,FP0", "FRESTORE [A7]+", "FSAVE [A0]");
        machine.Registers = machine.Registers with { A0 = Data };
        machine.WriteLong(Data, uint.MaxValue);
        machine.Step();
        machine.Registers.A7.Should().Be(Stack - 4);
        machine.ReadWord(Stack - 4).Should().Be(0);
        machine.Step(3);
        machine.Registers.A7.Should().Be(Stack);
        machine.Coprocessor[0].Should().Be(s_nan);
        machine.Coprocessor.Control.Should().Be(0);
        machine.Step();
        machine.ReadWord(Data).Should().Be(0);
    }

    /// <summary>
    ///  FRESTORE refuses the frame of another chip, RESET leaves the coprocessor alone, and a reset resets it.
    /// </summary>
    [TestMethod]
    public void WrongFrame()
    {
        var machine = new M68030TestMachine("FRESTORE [A0]+", "NOP");
        machine.Load(M68030TestMachine.Handler(14), "RESET");
        machine.WriteLong(Data, 0x1F18_0000);
        machine.Registers = machine.Registers with { A0 = Data };
        machine.Coprocessor[0] = s_one;
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(14));
        machine.Registers.A0.Should().Be(Data);
        machine.ReadLong(Stack - 6).Should().Be(Program);
        machine.Step();
        machine.Coprocessor[0].Should().Be(s_one);
        machine.Cpu.Reset();
        machine.Coprocessor[0].Should().Be(s_nan);
    }

    /// <summary>
    ///  A coprocessor whose registers were only stored has been used, so its frame isn't empty.
    /// </summary>
    /// <param name="instruction">The store.</param>
    [TestMethod]
    [DataRow("FMOVEM.X FP0-FP1,[A0]")]
    [DataRow("FMOVE.L FPCR,D0")]
    public void StoresUseTheCoprocessor(string instruction)
    {
        var machine = new M68030TestMachine(instruction, "FSAVE -[A7]");
        machine.Registers = machine.Registers with { A0 = Data };
        machine.Step(2);
        machine.Registers.A7.Should().Be(Stack - 60);
    }

    /// <summary>
    ///  Instructions with many operand cycles go on after each of them has failed, on the stack that the handler uses
    ///  too, and do none of them twice.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    /// <param name="longs">The longwords that it moves.</param>
    [TestMethod]
    [DataRow("FMOVEM.X FP0-FP7,-[A7]", 24)]
    [DataRow("FMOVEM.X [A7]+,FP0-FP7", 24)]
    [DataRow("FMOVE.X FP1,-[A7]", 3)]
    [DataRow("FADD.X [A7]+,FP1", 3)]
    [DataRow("FMOVEM.L FPCR/FPSR/FPIAR,-[A7]", 3)]
    [DataRow("FMOVEM.L [A7]+,FPCR/FPSR", 2)]
    [DataRow("FSAVE -[A7]", 15)]
    [DataRow("FRESTORE [A7]+", 15)]
    [DataRow("FSGT -[A7]", 1)]
    public void GoesOnAfterFaults(string instruction, int longs)
    {
        const uint Top = 0x6000;
        string[] states = new string[2];
        for (int run = 0; run < 2; run++)
        {
            var machine = new M68030TestMachine(instruction, "NOP");

            // A handler that uses the coprocessor too.
            machine.Load(
                M68030TestMachine.Handler(2),
                "FSAVE -[A7]",
                "FMOVEM.X FP0-FP7,[$5000].W",
                "FMOVEM.L FPCR/FPSR/FPIAR,-[A7]");

            machine.Load(0x3000, "FMOVEM.L [A7]+,FPCR/FPSR/FPIAR", "FMOVEM.X [$5000].W,FP0-FP7", "FRESTORE [A7]+", "RTE");
            M68882 chip = machine.Coprocessor;
            for (int i = 0; i < 8; i++) { chip[i] = new((ushort)(0x3FFF + i), (ulong)(i + 1) << 60 | 1ul << 63); }

            (chip.Status, chip.InstructionAddress) = (0x0800_0000, 0x1234);
            machine.Registers = machine.Registers with { InterruptStackPointer = Top };
            for (uint i = 0; i < 24; i++) { machine.WriteLong(Top + (i * 4), 0x4000_0001 + (i * 0x0001_0000)); }

            if (instruction.StartsWith("FRESTORE", StringComparison.Ordinal)) { machine.WriteLong(Top, 0x1F38_0000); }

            int faults = 0;
            bool hasFailed = false;
            HashSet<uint> failed = [];
            HashSet<uint> done = [];
            int repeated = 0;
            if (run == 1)
            {
                machine.Bus.Respond = cycle =>
                {
                    bool isInstruction = ((int)cycle.Access.FunctionCode & 3) == 2;
                    bool isOperand = cycle.Address is >= Top - 96 and < Top + 96;
                    uint pc = machine.Registers.ProgramCounter;
                    bool isHandler = pc is < Program or > Program + 16;

                    // The cycles of the exception itself are in the same step.
                    if (isInstruction || !isOperand || isHandler || hasFailed) { return null; }

                    if (!failed.Add(cycle.Address))
                    {
                        if (!done.Add(cycle.Address)) { repeated++; }
                        return null;
                    }

                    faults++;
                    hasFailed = true;
                    return M68030BusResponse.BusError;
                };
            }

            // The handler in two parts changes all that it has saved in between.
            for (int steps = 0; machine.Registers.ProgramCounter != Program + 4 && steps < 2000; steps++)
            {
                hasFailed = false;
                machine.Step();
                if (machine.Registers.ProgramCounter != M68030TestMachine.Handler(2) + 12) { continue; }

                for (int i = 0; i < 8; i++) { chip[i] = s_nan; }

                (chip.Control, chip.Status) = (0x10, 0x1000_0000);
                machine.Registers = machine.Registers with { ProgramCounter = 0x3000 };
            }

            machine.Registers.ProgramCounter.Should().Be(Program + 4);
            if (run == 1) { faults.Should().Be(longs); }
            repeated.Should().Be(0);

            uint top = machine.Registers.A7;
            states[run] = $"{top:X} {chip.Control:X} {chip.Status:X} {chip.InstructionAddress:X} "
                + string.Join(' ', Enumerable.Range(0, 8).Select(i => chip[i]))
                + Convert.ToHexString(machine.Bus.Memory.AsSpan((int)top, (int)(Top + 96 - top)));
        }

        states[1].Should().Be(states[0]);
    }

    /// <summary>
    ///  The manual's own example (table 8-5), on a bus like the one that it is for, with the instructions in the cache:
    ///  331 clocks, less one for each of the four writes, for which the 68030 doesn't wait. FNOP waits for the last
    ///  addition, which the manual's sum includes, and takes 18 clocks, six of them during the wait.
    /// </summary>
    [TestMethod]
    public void TimingExample()
    {
        string[] example =
        [
            "FMUL.D [A0]+,FP1",
            "FMOVE.D FP2,[A1]+",
            "FADD.D [A0]+,FP1",
            "FMOVE.X FP0,FP2",
            "FMUL.D [A0]+,FP2",
            "FMOVE.D FP1,[A1]+",
            "FADD.D [A0]+,FP2",
            "FMOVE.X FP0,FP1",
            "FNOP"
        ];

        var machine = new M68030TestMachine([.. example, "MOVEA.L D0,A0", "JMP [$1000].W"]);
        machine.Bus.WaitClocks = 1;
        machine.Registers = machine.Registers with { D0 = Data, A0 = Data, A1 = Data + 0x100, CacheControl = 1 };
        for (int i = 0; i < 8; i++) { machine.Coprocessor[i] = s_one; }

        machine.Step(example.Length + 2);
        const int NopClocks = 18 - 6;
        int clocks = machine.Step(example.Length);
        clocks.Should().Be(331 - 4 + NopClocks);
    }

    /// <summary>
    ///  The processor goes on while the coprocessor calculates, the next operation waits, and interrupts are taken in
    ///  a long wait.
    /// </summary>
    [TestMethod]
    public void RunsBesideTheProcessor()
    {
        var machine = new M68030TestMachine("FSIN.X FP0,FP1", "MOVEQ #1,D0", "FMOVE.X FP2,FP3", "FADD.X FP1,FP2", "NOP");
        M68882 chip = machine.Coprocessor;
        (chip[0], chip[2]) = (s_one, s_one);
        machine.Registers = machine.Registers with { StatusRegister = 0x2000 };
        int start = machine.Step();
        start.Should().BeLessThan(30);
        machine.Step(2).Should().BeLessThan(40);
        uint waiting = machine.Registers.ProgramCounter;
        machine.Step().Should().BeLessThanOrEqualTo(40);
        machine.Registers.ProgramCounter.Should().Be(waiting);
        machine.Cpu.InterruptLevel = 1;
        machine.Step();
        machine.ReadLong(Stack - 6).Should().Be(waiting);
        machine.Cpu.InterruptLevel = 0;
        machine.Registers = machine.Registers with
        {
            ProgramCounter = waiting,
            InterruptStackPointer = Stack,
            StatusRegister = 0x2000
        };

        ulong before = machine.Cpu.Clocks;
        int steps = 0;
        while (machine.Registers.ProgramCounter == waiting)
        {
            machine.Step();
            steps++;
        }

        steps.Should().BeInRange(2, 12);
        (machine.Cpu.Clocks - before).Should().BeInRange(200, 400);
        chip[2].Should().NotBe(s_one);
    }

    /// <summary>
    ///  An FMOVE between registers runs beside another operation, if it has nothing to round and no special number.
    /// </summary>
    /// <param name="control">FPCR.</param>
    /// <param name="isNaN">Whether it moves a NaN.</param>
    /// <param name="waits">Whether it waits for the operation.</param>
    [TestMethod]
    [DataRow(0u, false, false)]
    [DataRow(0x40u, false, true)]
    [DataRow(0x80u, false, true)]
    [DataRow(0u, true, true)]
    public void MoveBesideAnOperation(uint control, bool isNaN, bool waits)
    {
        var machine = new M68030TestMachine("FMUL.X FP0,FP1", "FMOVE.X FP2,FP3", "NOP");
        (machine.Coprocessor[0], machine.Coprocessor[1]) = (s_one, s_one);
        machine.Coprocessor[2] = isNaN ? s_nan : s_one;
        machine.Coprocessor.Control = control;
        machine.Step();
        int clocks = machine.Step();
        (clocks > 50).Should().Be(waits, $"it took {clocks} clocks");
    }

    /// <summary>
    ///  With the trace of changes of flow, the processor doesn't wait for the coprocessor.
    /// </summary>
    [TestMethod]
    public void FlowTrace()
    {
        var machine = new M68030TestMachine("FSQRT.X FP0,FP1", "NOP");
        machine.Coprocessor[0] = s_one;
        machine.Registers = machine.Registers with { StatusRegister = 0x6000 };
        machine.Step().Should().BeLessThan(50);
        machine.Registers.ProgramCounter.Should().Be(Program + 4);
    }

    /// <summary>
    ///  A traced store whose exception frame can't be written at first still gets its trace exception.
    /// </summary>
    [TestMethod]
    public void TraceAfterFaultOfFrame()
    {
        var machine = new M68030TestMachine("FMOVE.W FP2,[A0]", "NOP");
        machine.Load(M68030TestMachine.Handler(2), "RTE");
        machine.Coprocessor[2] = new(0x4010, 1ul << 63);
        machine.Coprocessor.Control = 0x2000;
        machine.Registers = machine.Registers with { A0 = Data, StatusRegister = 0xA000 };
        bool hasFailed = false;
        machine.Bus.Respond = cycle =>
        {
            if (hasFailed || cycle.Address is < Stack - 20 or >= Stack) { return null; }

            hasFailed = true;
            return M68030BusResponse.BusError;
        };

        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(2));
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(9));
        machine.ReadLong(Stack - 4).Should().Be(Program);
    }

    /// <summary>
    ///  With trace on, the processor waits for the coprocessor, and the trace exception of a store comes after its own.
    /// </summary>
    [TestMethod]
    public void Trace()
    {
        var machine = new M68030TestMachine("FSQRT.X FP0,FP1", "FMOVE.W FP2,[A0]", "NOP");
        machine.Load(M68030TestMachine.Handler(9), "RTE");
        machine.Load(M68030TestMachine.Handler(52), "FSAVE -[A7]", "BSET #3,[$38,A7]", "FRESTORE [A7]+", "RTE");
        machine.Coprocessor[0] = s_one;
        machine.Coprocessor[2] = new(0x4010, 1ul << 63);
        machine.Coprocessor.Control = 0x2000;
        machine.Registers = machine.Registers with { A0 = Data, StatusRegister = 0xA000 };
        machine.Step().Should().BeGreaterThan(110);
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(9));
        machine.Step();
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(52));
        machine.Step(4);
        machine.Registers.ProgramCounter.Should().Be(M68030TestMachine.Handler(9));
        machine.ReadLong(Stack - 4).Should().Be(Program + 4);
        machine.Step();
        machine.Registers.ProgramCounter.Should().Be(Program + 8);
    }
}
