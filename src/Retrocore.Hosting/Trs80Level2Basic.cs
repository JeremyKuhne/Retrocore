// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Cpu.Z80;

namespace Retrocore.Hosting;

/// <summary>
///  What the Model I's and the Model III's Level II BASIC share, as their ROMs have the same work area.
/// </summary>
internal static class Trs80Level2Basic
{
    private const int SavedStack = 0x40E8;
    private const int TempPointer = 0x40B3;
    private const int FirstTemporary = 0x40B5;
    private const int ErrorCode = 0x409A;
    private const int CurrentLine = 0x40A2;

    /// <summary>
    ///  Puts BASIC at its prompt: a fresh stack, no strings in use, and no line running.
    /// </summary>
    /// <param name="memory">The machine's memory.</param>
    /// <param name="registers">The CPU's registers.</param>
    /// <param name="rom">The ROM's addresses.</param>
    /// <returns>The registers to go on with.</returns>
    internal static Z80Registers EnterPrompt(IBasicMemory memory, Z80Registers registers, BasicRom rom)
    {
        int top = memory.Read(Level2Dialect.StackTop) | (memory.Read(Level2Dialect.StackTop + 1) << 8);
        int stack = (top - 2) & 0xFFFF;
        SetWord(stack, 0);
        SetWord(SavedStack, stack);
        SetWord(TempPointer, FirstTemporary);
        memory.Write(ErrorCode, 0);
        SetWord(CurrentLine, 0xFFFF);
        registers.SP = (ushort)stack;
        registers.PC = rom.Prompt;
        return registers;

        void SetWord(int address, int value)
        {
            memory.Write(address, (byte)value);
            memory.Write((address + 1) & 0xFFFF, (byte)(value >> 8));
        }
    }
}
