// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu.M68030;
using Retrocore.Isa;

namespace Retrocore.Tests;

/// <summary>
///  The 68030's instructions that the comparison with another emulator left out, and the decoder.
/// </summary>
[TestClass]
public sealed class M68030ProcessorTests
{
    private const uint Program = M68030TestMachine.Program;
    private const uint Data = 0x4000;

    /// <summary>
    ///  The processor takes the illegal instruction exception for the opcode words that the instruction set doesn't
    ///  have, and for no other.
    /// </summary>
    [TestMethod]
    public void DecoderAgreesWithTheInstructionSet()
    {
        InstructionSet set = M68030Isa.Description.InstructionSets[M68030Isa.Name];
        var machine = new M68030TestMachine("NOP");
        M68030Registers registers = machine.Registers;
        List<string> wrong = [];
        for (int opcode = 0; opcode < 0xF000; opcode++)
        {
            // Line A has an exception of its own, as line F above has; BKPT and ILLEGAL take this one by design.
            if (opcode >> 12 == 10 || opcode == 0x4AFC || (opcode & 0xFFF8) == 0x4848) { continue; }

            // Extension words of zero, or the ones that an instruction needs.
            bool known = false;
            foreach (ushort extension in (ushort[])[0, 0x0800, 0x8000])
            {
                byte[] code = new byte[24];
                BinaryPrimitives.WriteUInt16BigEndian(code, (ushort)opcode);
                BinaryPrimitives.WriteUInt16BigEndian(code.AsSpan(2), extension);
                known |= set.TryDecode(code, state: default, out _, out _);
            }

            machine.WriteLong(Program, (uint)opcode << 16);
            machine.Registers = registers;
            machine.Step();
            bool illegal = machine.Registers.ProgramCounter == M68030TestMachine.Handler(4);
            if (illegal == known) { wrong.Add($"{opcode:X4}"); }
        }

        wrong.Should().BeEmpty();
    }

    /// <summary>
    ///  The decimal instructions, with digits from every corner of the addition and its borrow.
    /// </summary>
    /// <param name="instruction">The instruction, on D0 and D1.</param>
    /// <param name="source">D0's byte.</param>
    /// <param name="destination">D1's byte.</param>
    /// <param name="extend">Whether X is set.</param>
    /// <param name="result">The result.</param>
    /// <param name="carry">Whether C and X are set after.</param>
    [TestMethod]
    [DataRow("ABCD D0,D1", 0x19, 0x28, true, 0x48, false)]
    [DataRow("ABCD D0,D1", 0x99, 0x01, false, 0x00, true)]
    [DataRow("SBCD D0,D1", 0x01, 0x00, false, 0x99, true)]
    [DataRow("SBCD D0,D1", 0x19, 0x42, true, 0x22, false)]
    [DataRow("NBCD D1", 0x00, 0x25, false, 0x75, true)]
    [DataRow("NBCD D1", 0x00, 0x00, false, 0x00, false)]
    public void Decimal(string instruction, int source, int destination, bool extend, int result, bool carry)
    {
        var machine = new M68030TestMachine(instruction);
        machine.Registers = machine.Registers with
        {
            D0 = (uint)source,
            D1 = (uint)destination,
            StatusRegister = (ushort)(extend ? 0x2714 : 0x2704)
        };

        machine.Step();
        machine.Registers.D1.Should().Be((uint)result);
        (machine.Registers.StatusRegister & 0x15).Should().Be((carry ? 0x11 : 0) | (result == 0 ? 4 : 0));
    }

    /// <summary>
    ///  Decimal numbers in memory, added a byte at a time from their ends. Z stays clear once a byte isn't zero.
    /// </summary>
    [TestMethod]
    public void DecimalInMemory()
    {
        var machine = new M68030TestMachine("ABCD -[A0],-[A1]", "ABCD -[A0],-[A1]", "NBCD [A1]");
        machine.WriteLong(Data, 0x12990000);
        machine.WriteLong(Data + 0x10, 0x34010000);
        machine.Registers = machine.Registers with { A0 = Data + 2, A1 = Data + 0x12, StatusRegister = 0x2704 };
        machine.Step();
        (machine.Registers.StatusRegister & 0x15).Should().Be(0x15);
        machine.Step();
        (machine.Registers.StatusRegister & 0x15).Should().Be(0);
        machine.ReadWord(Data + 0x10).Should().Be(0x4700);
        machine.Step();
        machine.Bus.Memory[Data + 0x10].Should().Be(0x53);
    }

    /// <summary>
    ///  PACK and UNPK, in registers and in memory, where each goes down by the size it reads or writes.
    /// </summary>
    [TestMethod]
    public void PackAndUnpack()
    {
        var machine = new M68030TestMachine(
            "PACK D0,D1,#$0000",
            "UNPK D1,D2,#$3030",
            "PACK -[A0],-[A1],#$0000",
            "UNPK -[A1],-[A2],#$3030");

        machine.WriteLong(Data, 0x00003934);
        machine.Registers = machine.Registers with
        {
            D0 = 0x3235,
            D1 = 0xFFFFFF00,
            A0 = Data + 4,
            A1 = Data + 0x11,
            A2 = Data + 0x20
        };

        machine.Step(3);
        machine.Bus.Memory[Data + 0x10].Should().Be(0x94);
        machine.Registers = machine.Registers with { A1 = Data + 0x11 };
        machine.Step();
        M68030Registers registers = machine.Registers;
        registers.D1.Should().Be(0xFFFFFF25);
        registers.D2.Should().Be(0x3235);
        (registers.A0, registers.A1, registers.A2).Should().Be((Data + 2, Data + 0x10, Data + 0x1E));
        machine.ReadWord(Data + 0x1E).Should().Be(0x3934);
    }

    /// <summary>
    ///  CMP2 sets C outside the bounds and Z on one of them. An address register is compared whole, with the bounds
    ///  sign-extended, and bounds the other way around hold for the values outside them.
    /// </summary>
    /// <param name="register">The register compared.</param>
    /// <param name="bounds">The two words, lower first.</param>
    /// <param name="value">The register's value.</param>
    /// <param name="flags">Z as 4 and C as 1.</param>
    [TestMethod]
    [DataRow("D0", 0x00100020u, 0x0010u, 4)]
    [DataRow("D0", 0x00100020u, 0x0020u, 4)]
    [DataRow("D0", 0x00100020u, 0xFFFF0018u, 0)]
    [DataRow("D0", 0x00100020u, 0x0021u, 1)]
    [DataRow("D0", 0xFFF00010u, 0x0000u, 0)]
    [DataRow("D0", 0xFFF00010u, 0xFFEFu, 1)]
    [DataRow("A1", 0xFFF00010u, 0xFFFFFFF0u, 4)]
    [DataRow("A1", 0xFFF00010u, 0x0000FFF0u, 1)]
    public void CompareWithBounds(string register, uint bounds, uint value, int flags)
    {
        var machine = new M68030TestMachine($"CMP2.W [A0],{register}", $"CHK2.W [A0],{register}");
        machine.WriteLong(Data, bounds);
        machine.Registers = machine.Registers with { A0 = Data, A1 = value, D0 = value };
        machine.Step();
        (machine.Registers.StatusRegister & 5).Should().Be(flags);
        machine.Step();
        (machine.Registers.ProgramCounter == M68030TestMachine.Handler(6)).Should().Be(flags == 1);
    }

    /// <summary>
    ///  CAS2 writes both operands only if both compare equal.
    /// </summary>
    /// <param name="second">The second operand in memory.</param>
    /// <param name="swapped">Whether the operands change.</param>
    [TestMethod]
    [DataRow(2u, true)]
    [DataRow(3u, false)]
    public void CompareAndSwapPair(uint second, bool swapped)
    {
        var machine = new M68030TestMachine("CAS2.L D0:D1,D2:D3,[A0]:[A1]");
        machine.WriteLong(Data, 1);
        machine.WriteLong(Data + 16, second);
        machine.Registers = machine.Registers with { D0 = 1, D1 = 2, D2 = 0x11, D3 = 0x22, A0 = Data, A1 = Data + 16 };
        machine.Step();
        machine.ReadLong(Data).Should().Be(swapped ? 0x11u : 1);
        machine.ReadLong(Data + 16).Should().Be(swapped ? 0x22u : second);
        machine.Registers.D1.Should().Be(swapped ? 2 : second);
        ((machine.Registers.StatusRegister & 4) != 0).Should().Be(swapped);
    }

    /// <summary>
    ///  Registers come back as they were set, and an odd program counter is refused.
    /// </summary>
    [TestMethod]
    public void RegistersRoundTrip()
    {
        var machine = new M68030TestMachine("NOP");
        M68030Registers registers = machine.Registers with
        {
            StatusRegister = 0x301F,
            D7 = 7,
            A6 = 6,
            CacheControl = 0x3313,
            CacheAddress = 0xFC,
            SourceFunctionCode = 5
        };

        machine.Registers = registers;
        machine.Registers.Should().Be(registers);
        Action odd = () => machine.Registers = registers with { ProgramCounter = 1 };
        odd.Should().Throw<ArgumentException>();
    }
}
