// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  Mesa byte codes run by the SDK's ROM1 on <see cref="AltoMachine"/>, against their descriptions in Xerox's <i>Mesa
///  6.0 Bytecodes</i> and <i>Mesa Processor Principles of Operation</i>.
/// </summary>
/// <remarks>
///  <para>
///   Each program starts as Xerox's loader starts Mesa: Nova code jumps to ROM1's 420B with <c>JMPRAM</c>, AC0 holding
///   the address of a process state, whose words are the evaluation stack (0 to 7), the stack pointer (10B) and the
///   destination link (11B), here a local frame. It ends with STOP, which saves the state at the address in location
///   23B and goes on in Nova code.
///  </para>
/// </remarks>
[TestClass]
public class AltoRom1MesaTests
{
    private const int AllocationVector = 0x200;
    private const int StateWord = 0x13;
    private const int StopCode = 0x16;
    private const int MaskTable = 0x130;
    private const int State = 0x1000;
    private const int GlobalFrame = 0x1100;
    private const int LocalFrame = 0x1200;
    private const int CalleeFrame = 0x1300;
    private const int Data = 0x1400;
    private const int Code = 0x2000;
    private const int EntryVector = 2;
    private const int FirstByte = 32;
    private const int CalleeByte = 256;
    private const int FrameSizeIndex = 3;

    private const string Loader = """
        .LOC 2000
        start:  LDA 0 state
                LDA 1 mesa
                JMPRAM
        state:  10000
        mesa:   420
        """;

    private static readonly Lazy<IReadOnlyDictionary<string, int>> s_labels =
        new(() => AltoSdkMicrocode.AssembleRom1().Labels);

    /// <summary>
    ///  A program leaves the words it should on the stack.
    /// </summary>
    /// <param name="program">
    ///  The byte codes by name, with operand bytes in hexadecimal. As the Alto's alignment wants (<i>Mesa 4.0 Microcode
    ///  Update</i>), a code with two operand bytes has them in the next word, beta before alpha, and a byte after it at
    ///  an even byte is ignored; an aligned code has one in its own word; and NOOP, which works only at an odd byte,
    ///  pads for that.
    /// </param>
    /// <param name="stack">The stack at STOP, its bottom first, in hexadecimal.</param>
    [TestMethod]
    [DataRow("LI2 LI3 ADD", "5")]
    [DataRow("LIB C8 LI5 SUB", "C3")]
    [DataRow("LIW 0 34 12 LIW 0 0F FF AND", "1204")]
    [DataRow("LIB 35 LIB 53 OR LIB F0 XOR", "87")]
    [DataRow("LI5 INC NEG DBL", "FFF4")]
    [DataRow("LIW 0 34 12 LIW 0 78 56 MUL PUSH", "60 626")]
    [DataRow("LIB 64 LIB 7 DIV PUSH", "E 2")]
    [DataRow("LI5 LI1 LIB 7 LDIV PUSH", "2493 0")]
    [DataRow("LI3 LI4 SHIFT", "30")]
    [DataRow("LIB 60 LINB FC SHIFT", "6")]
    [DataRow("LI1 LI2 LI3 EXCH POP DUP", "1 3 3")]
    [DataRow("LI1 LI2 LI3 LI4 LI5 LI6 LI0 LIN1", "1 2 3 4 5 6 0 FFFF")]
    [DataRow("LI3 LI5 BNDCK", "3")]
    [DataRow("LIB 5 J2 LI1 LI2", "5 2")]
    [DataRow("LI5 J2 LI1 LI2", "5 2")]
    [DataRow("LI5 NOOP JB 2 LI1 LI2", "5 2")]
    [DataRow("LI2 LI2 JEQ2 LI1 LI6", "6")]
    [DataRow("LI2 LI3 JEQ2 LI1 LI6", "1 6")]
    [DataRow("LIN1 LI3 JLB 2 LI1 LI6", "6")]
    [DataRow("LIN1 LI3 JULB 2 LI1 LI6", "1 6")]
    [DataRow("LI0 NOOP JZEQB 2 LI1 LI6", "6")]
    [DataRow("LI6 SL2 LI1 LL2 LLB 6 ADD", "1 C")]
    [DataRow("LI4 SG1 LG1 LGB 4", "4 4")]
    [DataRow("LIW 0 00 14 R0 LIW 00 14 R1", "ABCD 1234")]
    [DataRow("LI6 LIW 00 14 WB 2 LIW 0 00 14 RB 2", "6")]
    [DataRow("LIW 0 00 14 RF 0 47 00", "BC")]
    [DataRow("LI5 LIW 00 14 WF 0 43 00 LIW 0 00 14 R0", "A5CD")]
    [DataRow("LIW 0 00 14 LI1 NOOP RSTR 0", "CD")]
    [DataRow("LIW 0 00 14 LI2 NOOP RSTR 0", "12")]
    [DataRow("LI6 LFC1 LI1", "6 9 1")]
    public void RunsByteCodes(string program, string stack)
    {
        AltoMachine alto = Run(program);
        Span<ushort> memory = alto.Memory.Bank(0);
        int depth = memory[State + 8];
        ushort[] saved = memory.Slice(State, depth).ToArray();
        string.Join(' ', saved.Select(word => word.ToString("X", CultureInfo.InvariantCulture))).Should().Be(stack);
        memory[State + 9].Should().Be(LocalFrame, "the state's destination link is the frame that stopped");
    }

    /// <summary>
    ///  A call takes a frame from its size's free list and links it to its caller, and the return puts it back.
    /// </summary>
    [TestMethod]
    public void CallsTakeAndFreeFrames()
    {
        AltoMachine alto = Run("LFC1");
        Span<ushort> memory = alto.Memory.Bank(0);
        memory[CalleeFrame + 2].Should().Be(LocalFrame, "the callee's return link");
        memory[AllocationVector + FrameSizeIndex].Should().Be(CalleeFrame, "the frame is back on its list");
        memory[Code].Should().Be(1, "the code segment is marked used");
        alto.Engine.GetS(0, 0xC).Should().Be(0x8001, "ROM1 leaves its version in the code segment's register");
    }

    private static AltoMachine Run(string program)
    {
        AltoMachine alto = new();
        Span<ushort> memory = alto.Memory.Bank(0);
        AltoEmulatorAssembly loader = AltoEmulatorAssembler.Assemble(Loader, "test.asm");
        loader.Succeeded.Should().BeTrue(string.Join("\n", loader.Diagnostics));
        int start = loader.Labels["start"];
        for (int address = start; address <= loader.Labels["mesa"]; address++)
        {
            memory[address] = loader.Words[address];
        }

        // JMP . where STOP goes.
        memory[StopCode] = 0x0100;
        memory[StateWord] = State;

        // The state: an empty stack and the frame to go to.
        memory[State + 9] = LocalFrame;

        // A local frame starts with its global frame and its PC in the code segment, here at an even byte. A global
        // frame's second and third words are the code segment's address, low word first.
        memory[LocalFrame] = GlobalFrame;
        memory[LocalFrame + 1] = FirstByte / 2;
        memory[GlobalFrame + 1] = Code;

        // Entry point 1's pair in the entry vector, its PC and its frame size, and the one free frame of that size.
        memory[Code + EntryVector + 2] = CalleeByte / 2;
        memory[Code + EntryVector + 3] = FrameSizeIndex;
        memory[AllocationVector + FrameSizeIndex] = CalleeFrame;
        memory[CalleeFrame - 1] = FrameSizeIndex;
        memory[CalleeFrame] = 1;

        // MASKTAB, the masks of 1 to 16 bits that the operating system puts in page 1.
        for (int bits = 1; bits <= 16; bits++)
        {
            memory[MaskTable + bits - 1] = (ushort)((1 << bits) - 1);
        }

        ((ushort[])[0xABCD, 0x1234]).CopyTo(memory[Data..]);
        Store(memory, FirstByte, program + " STOP");
        Store(memory, CalleeByte, "LI4 LI5 ADD RET");

        alto.Engine.R[6] = (ushort)start;
        alto.Engine.R[4] = 0;
        ICpuDebugView view = alto.Engine;
        view.TrySetRegister("BANK", (uint)AltoMicrocodeBank.Rom0);
        view.TrySetRegister("PC", (uint)AltoMachine.EmulatorStart);
        for (int cycle = 0; cycle < 100_000; cycle++)
        {
            alto.Step();
            if (alto.Engine.InstructionTask == AltoTasks.Emulator
                && alto.Engine.InstructionBank == AltoMicrocodeBank.Rom0
                && alto.Engine.InstructionAddress == AltoMachine.EmulatorStart
                && alto.Engine.R[6] == StopCode)
            {
                return alto;
            }
        }

        throw new AssertFailedException($"'{program}' doesn't reach STOP.");
    }

    // Puts a program's bytes in the code segment. The even byte of each word, which runs first, is its right half.
    private static void Store(Span<ushort> memory, int at, string program)
    {
        foreach (string word in program.Split(' '))
        {
            // A byte code's place in ROM1's table, from 1400B, is its value.
            bool isCode = s_labels.Value.TryGetValue("Mesa" + word, out int address) && address >= 0x300;
            int value = isCode ? address - 0x300 : Convert.ToInt32(word, 16);
            memory[Code + (at >> 1)] |= (ushort)((at & 1) == 0 ? value : value << 8);
            at++;
        }
    }
}
