// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;

namespace Retrocore.Hosting;

/// <summary>
///  Copies an 8086's registers into the debugger's frames, whose program counters are 20-bit addresses.
/// </summary>
internal static class I8086Frames
{
    /// <summary>
    ///  The mask of the 20 address lines.
    /// </summary>
    internal const uint AddressMask = 0xF_FFFF;

    /// <summary>
    ///  Gets the address that a segment and an offset make.
    /// </summary>
    /// <param name="segment">The segment register's value.</param>
    /// <param name="offset">The offset.</param>
    /// <returns>The address.</returns>
    internal static uint Address(ushort segment, ushort offset) => (uint)((segment << 4) + offset) & AddressMask;

    /// <summary>
    ///  Copies the registers into a frame, in the order the instruction-set description lists them. The frame's stack
    ///  pointer is SP, the offset in the stack segment.
    /// </summary>
    /// <param name="registers">The registers.</param>
    /// <returns>The frame.</returns>
    internal static DebugFrame Of(in I8086Registers registers)
    {
        DebugFrame frame = new()
        {
            ProgramCounter = Address(registers.CS, registers.IP),
            StackPointer = registers.SP
        };

        ReadOnlySpan<ushort> values =
        [
            registers.AX, registers.BX, registers.CX, registers.DX,
            (byte)registers.AX, (byte)(registers.AX >> 8), (byte)registers.BX, (byte)(registers.BX >> 8),
            (byte)registers.CX, (byte)(registers.CX >> 8), (byte)registers.DX, (byte)(registers.DX >> 8),
            registers.SI, registers.DI, registers.BP, registers.SP,
            registers.CS, registers.DS, registers.SS, registers.ES,
            registers.IP, (ushort)registers.Flags
        ];

        for (int index = 0; index < values.Length; index++) { frame[index] = values[index]; }
        return frame;
    }

    /// <summary>
    ///  Moves the program to an address: in the code segment it runs in, when that reaches the address, or else in the
    ///  64K the address is in.
    /// </summary>
    /// <param name="registers">The registers.</param>
    /// <param name="address">The address.</param>
    /// <returns>The registers with another CS and IP.</returns>
    internal static I8086Registers MovedTo(I8086Registers registers, uint address)
    {
        address &= AddressMask;
        uint offset = (address - ((uint)registers.CS << 4)) & AddressMask;
        if (offset > ushort.MaxValue)
        {
            registers.CS = (ushort)((address >> 4) & 0xF000);
            offset = address & ushort.MaxValue;
        }

        registers.IP = (ushort)offset;
        return registers;
    }

    /// <summary>
    ///  Gets the address a register's value points to: an offset's in the segment that the CPU uses with the register, or
    ///  a segment's start.
    /// </summary>
    /// <param name="registers">The registers, whose segments give the offset its base.</param>
    /// <param name="name">The register.</param>
    /// <param name="value">Its value.</param>
    /// <returns>The address, or null for a register that holds none.</returns>
    /// <remarks>
    ///  <para>
    ///   <c>DI</c>'s segment is <c>DS</c>, which it has but in the string instructions.
    ///  </para>
    /// </remarks>
    internal static int? PointsTo(in I8086Registers registers, string name, ushort value) => name switch
    {
        "IP" => (int)Address(registers.CS, value),
        "SP" or "BP" => (int)Address(registers.SS, value),
        "BX" or "SI" or "DI" => (int)Address(registers.DS, value),
        "CS" or "DS" or "SS" or "ES" => (int)Address(value, 0),
        _ => null
    };
}
