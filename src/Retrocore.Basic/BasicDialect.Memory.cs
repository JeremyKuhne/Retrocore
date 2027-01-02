// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

public abstract partial class BasicDialect
{
    /// <summary>
    ///  Gets the address a program written into memory must end by.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <returns>The first address past the room for the program.</returns>
    internal virtual int WriteLimit(IBasicMemory memory) => BasicProgram.Word(memory, Pointers.MemoryTop);

    /// <summary>
    ///  Gets where the program lies in memory, as addresses <see cref="Text"/> reads.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <returns>The program's first byte and the first byte past it.</returns>
    internal virtual (int Start, int End) ProgramBounds(IBasicMemory memory) =>
        (BasicProgram.Word(memory, Pointers.ProgramStart), BasicProgram.Word(memory, Pointers.Variables));

    /// <summary>
    ///  Tests whether the program's lines are all where its pointers say, as they aren't while BASIC moves or loads it.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <returns>False for a program in pieces; true for a BASIC that doesn't tell.</returns>
    internal virtual bool IsProgramWhole(IBasicMemory memory) => true;

    /// <summary>
    ///  Gets memory read by the addresses this BASIC's program and text pointers hold: the CPU's own addresses, or a
    ///  wider space for a BASIC that reaches banked memory.
    /// </summary>
    /// <param name="memory">The memory as the CPU maps it.</param>
    /// <returns>The memory by program addresses.</returns>
    internal virtual IBasicMemory Text(IBasicMemory memory) => memory;

    /// <summary>
    ///  Gets a program's bytes as they lie in memory from its start, the bytes <see cref="ProgramBounds"/> spans.
    /// </summary>
    /// <param name="program">The program.</param>
    /// <param name="start">Where it starts.</param>
    /// <returns>The bytes.</returns>
    internal virtual byte[] MemoryImage(BasicProgram program, int start) => program.ToImage(start);

    /// <summary>
    ///  Gets where each line of the program in memory starts, by number, for a BASIC whose lines are not laid out one
    ///  after another in order from <see cref="ProgramBounds"/>'s start.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <returns>The addresses, or null when the lines follow one another in order.</returns>
    internal virtual IReadOnlyDictionary<int, int>? LineAddresses(IBasicMemory memory) => null;

    /// <summary>
    ///  Gets memory read by the addresses this BASIC's variable, array and string pointers hold: the program's own
    ///  memory, or for BASIC 7.0 RAM bank 1.
    /// </summary>
    /// <param name="memory">The memory BASIC's program and page zero are in.</param>
    /// <returns>The memory its variables are in.</returns>
    internal virtual IBasicMemory VariableMemory(IBasicMemory memory) => memory;

    /// <summary>
    ///  Gets whether the simple variables start right after the program, so that writing a program sets where they
    ///  start; BASIC 7.0 keeps them in another bank.
    /// </summary>
    internal virtual bool VariablesFollowProgram => true;

    /// <summary>
    ///  Gets the address the variables and arrays must end by, below the strings or the stack.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <returns>The first address past their room.</returns>
    internal virtual int VariableLimit(IBasicMemory memory) => BasicProgram.Word(memory, Pointers.StringBottom);

    /// <summary>
    ///  Gets the lowest address a new string may take.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <returns>The address.</returns>
    internal virtual int StringFloorOf(IBasicMemory memory) => BasicProgram.Word(memory, Pointers.FreeStart);

    /// <summary>
    ///  Tests whether BASIC is at its prompt or running a typed command, rather than running a program.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <returns>Whether the current line is the direct-mode line.</returns>
    public virtual bool InDirectMode(IBasicMemory memory) => BasicProgram.Word(memory, Pointers.CurrentLine) == 0xFFFF;

    /// <summary>
    ///  Clears the variables, arrays and strings, and resets the DATA pointer and CONT, as the ROM's <c>CLEARC</c>
    ///  does after a line is typed. Leaves the stack alone.
    /// </summary>
    /// <param name="memory">The memory.</param>
    internal virtual void Clear(IBasicMemory memory)
    {
        BasicPointers pointers = Pointers;
        int variables = BasicProgram.Word(memory, pointers.Variables);
        BasicProgram.WriteWord(memory, pointers.StringBottom, BasicProgram.Word(memory, pointers.MemoryTop));
        BasicProgram.WriteWord(memory, pointers.Arrays, variables);
        BasicProgram.WriteWord(memory, pointers.FreeStart, variables);
        BasicProgram.WriteWord(memory, pointers.DataPointer, BasicProgram.Word(memory, pointers.ProgramStart) - 1);
        BasicProgram.WriteWord(memory, pointers.ContinueText, 0);
    }
}
