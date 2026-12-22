// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug.Project;
using System.Globalization;

namespace Retrocore.Debug;

/// <summary>
///  Watches a project program's writes for the memory its target's map keeps: the reserved areas it does not mark
///  writable. The zero page is not watched: a program sets the system's parameters there, as the Apple II Monitor's
///  prompt character and text window, which the maps leave the system's, not the program's own.
/// </summary>
/// <remarks>
///  <para>
///   Only a write the program's own code makes counts: one by an instruction that starts in the bytes the build loaded.
///   The ROM's and the system's routines write their own workspace as they run, for the program too. Writes near the
///   stack pointer, from 16 bytes below it to 8 above, count as the stack's, whatever area the stack is in, but only in
///   page 1 on the 6502 and on a 65C816 in emulation mode: a call's return address, a push, and the registers an
///   interrupt saves, which several systems' stacks put in a reserved area (Level II's, Color BASIC's). An area the map
///   marks <c>writable</c>, as the screen, the I/O chips and the stack, is the program's to write, and so is any area
///   the target's <c>memoryMap</c> frees. A TMS 9900 has no stack, and all the program's writes count, its workspace
///   registers' too, which are in memory. Each area is reported at its first write, once until the debugger resets the
///   machine.
///  </para>
/// </remarks>
internal sealed class MemoryGuard
{
    // The bytes below the stack pointer a write counts as the stack's in, as a 6809's interrupt saves 12, and above
    // it, as the Z80's EX (SP),HL and the 6809's STD 2,S write.
    private const int StackBelow = 16;
    private const int StackAbove = 8;

    private readonly ushort[] _area = new ushort[0x10000];
    private readonly bool[] _program = new bool[0x10000];
    private readonly List<(MemoryArea Area, string Why)> _areas = [];
    private readonly bool[] _reported;
    private readonly bool _stackPage;
    private readonly bool _hasStack;

    /// <summary>
    ///  Creates the guard for a build.
    /// </summary>
    /// <param name="map">The target's memory map, as its <c>memoryMap</c> leaves it.</param>
    /// <param name="segments">The program's bytes, by address.</param>
    /// <param name="stackPage">
    ///  Whether the stack pointer is an offset in page 1, as the 6502's is, rather than an address.
    /// </param>
    /// <param name="hasStack">Whether the CPU has a stack, whose writes don't count.</param>
    internal MemoryGuard(
        MemoryMap map,
        IEnumerable<(int Address, ReadOnlyMemory<byte> Bytes)> segments,
        bool stackPage,
        bool hasStack = true)
    {
        _hasStack = hasStack;
        _stackPage = stackPage;
        foreach (MemoryArea area in map.Reserved)
        {
            if (area.Writable) { continue; }
            Guard(area, area.Why ?? "an area the map keeps");
        }

        foreach ((int address, ReadOnlyMemory<byte> bytes) in segments)
        {
            // Code above $FFFF, which a 65C816's target can have, is not in the map.
            int end = Math.Min(address + bytes.Length, 0x1_0000);
            for (int index = address; index < end; index++) { _program[index] = true; }
        }

        _reported = new bool[_areas.Count];
    }

    /// <summary>
    ///  Gets whether the guard has an address to watch.
    /// </summary>
    internal bool Watches => _areas.Count != 0;

    /// <summary>
    ///  Checks a write.
    /// </summary>
    /// <param name="instruction">Where the instruction that made it starts.</param>
    /// <param name="stack">The stack pointer as the instruction started.</param>
    /// <param name="address">The address written.</param>
    /// <param name="value">The value written.</param>
    /// <param name="isWord">
    ///  Whether it is a word, written to the address and the one after it; the warning names the first of them kept.
    /// </param>
    /// <param name="inPageOne">Whether the stack is in page 1 for now, as a 65C816's in emulation mode.</param>
    /// <returns>The warning, the first time the program writes an area; otherwise null.</returns>
    internal string? Check(
        uint instruction,
        int stack,
        uint address,
        int value,
        bool isWord = false,
        bool inPageOne = false)
    {
        if (isWord)
        {
            return Check(instruction, stack, address, value >> 8, inPageOne: inPageOne)
                ?? Check(instruction, stack, address + 1, value & 0xFF, inPageOne: inPageOne);
        }

        if (address > 0xFFFF || _area[address] == 0 || instruction > 0xFFFF || !_program[instruction])
        {
            return null;
        }

        // The window wraps as the stack pointer does: the 6502's, and a 65C816's in emulation mode, within page 1, out of
        // the zero page, and another CPU's around 64K, as a Z80's first push from SP $0000 writes $FFFF.
        inPageOne |= _stackPage;
        int size = inPageOne ? 0x100 : 0x10000;
        if (_hasStack && (!inPageOne || address >> 8 == 1))
        {
            int offset = ((int)address - stack) & (size - 1);
            if (offset <= StackAbove || offset >= size - StackBelow) { return null; }
        }

        int index = _area[address] - 1;
        if (_reported[index]) { return null; }
        _reported[index] = true;
        (MemoryArea area, string why) = _areas[index];
        return string.Create(
            CultureInfo.InvariantCulture,
            $"The program wrote ${value:X2} to ${address:X4}, in {why} ({area}), which its memory map keeps, at ${instruction:X4}. Free the area in the target's 'memoryMap' if the program means to use it.");
    }

    /// <summary>
    ///  Forgets which areas were reported, for a new run.
    /// </summary>
    internal void Reset() => Array.Clear(_reported);

    private void Guard(MemoryArea area, string why)
    {
        if (area.Start > 0xFFFF) { return; }
        _areas.Add((area, why));
        ushort index = (ushort)_areas.Count;
        for (int address = area.Start; address <= Math.Min(area.End, 0xFFFF); address++) { _area[address] = index; }
    }
}
