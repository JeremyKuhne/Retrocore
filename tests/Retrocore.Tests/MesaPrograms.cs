// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  Puts small Mesa programs in an Alto's memory, ready to start as Xerox's loader starts Mesa: Nova code jumps to
///  420B in ROM1 or the control RAM with <c>JMPRAM</c>, AC0 holding the address of a process state.
/// </summary>
internal static class MesaPrograms
{
    /// <summary>
    ///  The allocation vector, the first free frame of each size.
    /// </summary>
    internal const int AllocationVector = 0x200;

    /// <summary>
    ///  Where <c>STOP</c> goes on in Nova code.
    /// </summary>
    internal const int StopCode = 0x16;

    /// <summary>
    ///  The process state: its stack from word 0, the stack's depth in word 8 and the frame to go to in word 9.
    /// </summary>
    internal const int State = 0x1000;

    /// <summary>
    ///  The global frame.
    /// </summary>
    internal const int GlobalFrame = 0x1100;

    /// <summary>
    ///  The program's local frame.
    /// </summary>
    internal const int LocalFrame = 0x1200;

    /// <summary>
    ///  The local frame that entry point 1's procedure gets.
    /// </summary>
    internal const int CalleeFrame = 0x1300;

    /// <summary>
    ///  Where the words ABCDh and 1234h are.
    /// </summary>
    internal const int Data = 0x1400;

    /// <summary>
    ///  The code segment.
    /// </summary>
    internal const int Code = 0x2000;

    /// <summary>
    ///  The program's first byte, in the code segment.
    /// </summary>
    internal const int FirstByte = 32;

    /// <summary>
    ///  The first byte of entry point 1's procedure, in the code segment.
    /// </summary>
    internal const int CalleeByte = 256;

    /// <summary>
    ///  The size index of the procedure's frame.
    /// </summary>
    internal const int FrameSizeIndex = 3;

    private const int StateWord = 0x13;
    private const int MaskTable = 0x130;
    private const int EntryVector = 2;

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
    ///  Puts a program in a new Alto's memory, its emulator about to run the loader.
    /// </summary>
    /// <param name="program">The byte codes by name, with operand bytes in hexadecimal; <c>STOP</c> is added.</param>
    /// <param name="procedure">Entry point 1's procedure, the same way.</param>
    /// <returns>The Alto.</returns>
    internal static AltoMachine Load(string program, string procedure = "LI4 LI5 ADD RET")
    {
        AltoMachine alto = new();
        Load(alto, program, procedure);
        return alto;
    }

    /// <summary>
    ///  Puts a program in an Alto's memory, its emulator about to run the loader.
    /// </summary>
    /// <param name="alto">The Alto, its memory clear.</param>
    /// <param name="program">The byte codes by name, with operand bytes in hexadecimal; <c>STOP</c> is added.</param>
    /// <param name="procedure">Entry point 1's procedure, the same way.</param>
    internal static void Load(AltoMachine alto, string program, string procedure = "LI4 LI5 ADD RET")
    {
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
        Store(memory, FirstByte, $"{program} STOP");
        Store(memory, CalleeByte, procedure);

        alto.Engine.R[6] = (ushort)start;
        alto.Engine.R[4] = 0;
        ICpuDebugView view = alto.Engine;
        view.TrySetRegister("BANK", (uint)AltoMicrocodeBank.Rom0);
        view.TrySetRegister("PC", (uint)alto.EmulatorStart);
    }

    /// <summary>
    ///  Puts ROM1's microcode, with <c>MAR_</c> for each <c>XMAR_</c>, in an Alto's control RAM, a word at a time with
    ///  <c>WRTRAM</c>, to stand in for the microcode that a program brings for the 1K RAM.
    /// </summary>
    /// <param name="alto">The Alto.</param>
    internal static void PutInControlRam(AltoMachine alto)
    {
        const ushort WriteRam = 0x620A;
        uint[] words = AltoSdkMicrocode.RomImage(AltoSdkMicrocode.AssembleRom1());
        alto.Memory.Bank(0)[LocalFrame] = WriteRam;
        ICpuDebugView view = alto.Engine;
        foreach ((int address, uint word) in words.Index())
        {
            // XMAR_ is MAR_ with 6 for F2.
            const uint ExtendedF2 = 6u << 12;
            const uint F2 = 0xFu << 12;
            bool extended = new AltoMicroinstruction(word).Function1 == AltoFunction1.LoadMar && (word & F2) == ExtendedF2;
            uint stored = new AltoMicroinstruction(extended ? word & ~F2 : word).ToControlRamForm();
            alto.Engine.R[0] = (ushort)stored;
            alto.Engine.R[2] = (ushort)address;
            alto.Engine.R[3] = (ushort)(stored >> 16);
            alto.Engine.R[4] = 0;
            alto.Engine.R[6] = LocalFrame;
            view.TrySetRegister("BANK", (uint)AltoMicrocodeBank.Rom0);
            view.TrySetRegister("PC", (uint)alto.EmulatorStart);
            do { alto.Step(); } while (alto.Engine.R[6] == LocalFrame || !AtStart());
        }

        alto.Memory.Bank(0)[LocalFrame] = 0;

        bool AtStart() => alto.Engine.InstructionTask == AltoTasks.Emulator
            && alto.Engine.InstructionBank == AltoMicrocodeBank.Rom0
            && alto.Engine.InstructionAddress == alto.EmulatorStart;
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
