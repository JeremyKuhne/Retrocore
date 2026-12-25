// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;

namespace Retrocore.Hosting;

/// <summary>
///  An 80286's registers with its segments' first addresses, which in protected mode the selectors don't give.
/// </summary>
/// <param name="Registers">The registers.</param>
/// <param name="Status">The machine status word.</param>
/// <param name="CodeBase">CS's base.</param>
/// <param name="StackBase">SS's base.</param>
/// <param name="DataBase">DS's base.</param>
/// <param name="ExtraBase">ES's base.</param>
internal readonly record struct I80286Context(
    I80286Registers Registers,
    I80286MachineStatus Status,
    uint CodeBase,
    uint StackBase,
    uint DataBase,
    uint ExtraBase)
{
    /// <summary>
    ///  The mask of the 24 address lines.
    /// </summary>
    internal const uint AddressMask = 0xFF_FFFF;

    /// <summary>
    ///  Copies a processor's registers.
    /// </summary>
    /// <typeparam name="TBus">Its bus.</typeparam>
    /// <param name="processor">The processor.</param>
    /// <returns>The registers.</returns>
    internal static I80286Context Of<TBus>(I80286Processor<TBus> processor)
        where TBus : ISignaledBus<uint, ushort, I80286BusAccess> => new(
            processor.Registers,
            processor.MachineStatus,
            processor.GetSegment(I80286Segment.Code).Base,
            processor.GetSegment(I80286Segment.Stack).Base,
            processor.GetSegment(I80286Segment.Data).Base,
            processor.GetSegment(I80286Segment.Extra).Base);

    /// <summary>
    ///  Gets whether the processor is in protected mode, where a segment register holds a selector of a descriptor.
    /// </summary>
    internal bool IsProtected => (Status & I80286MachineStatus.ProtectionEnable) != 0;

    /// <summary>
    ///  Gets the address of the next instruction.
    /// </summary>
    internal uint ProgramCounter => Address(CodeBase, Registers.IP);

    /// <summary>
    ///  Copies the registers into a debugger's frame, in the order the instruction-set description lists them. The
    ///  frame's stack pointer is SP, the offset in the stack segment.
    /// </summary>
    /// <returns>The frame.</returns>
    internal DebugFrame ToFrame()
    {
        I80286Registers registers = Registers;
        DebugFrame frame = new() { ProgramCounter = ProgramCounter, StackPointer = registers.SP };
        ReadOnlySpan<ushort> values =
        [
            registers.AX, registers.BX, registers.CX, registers.DX,
            (byte)registers.AX, (byte)(registers.AX >> 8), (byte)registers.BX, (byte)(registers.BX >> 8),
            (byte)registers.CX, (byte)(registers.CX >> 8), (byte)registers.DX, (byte)(registers.DX >> 8),
            registers.SI, registers.DI, registers.BP, registers.SP,
            registers.CS, registers.DS, registers.SS, registers.ES,
            registers.IP, (ushort)registers.Flags, (ushort)Status
        ];

        for (int index = 0; index < values.Length; index++) { frame[index] = values[index]; }
        return frame;
    }

    /// <summary>
    ///  Moves the program to an address: in the code segment it runs in, when that reaches the address, or else, in
    ///  real mode, in the 64K the address is in.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The registers with another CS and IP.</returns>
    /// <exception cref="ArgumentException">No code segment that can be loaded here reaches the address.</exception>
    internal I80286Registers MovedTo(uint address)
    {
        I80286Registers registers = Registers;
        uint offset = (address - CodeBase) & AddressMask;
        if (offset > ushort.MaxValue)
        {
            if (IsProtected)
            {
                throw new ArgumentException(
                    $"${address:X6} is outside the code segment, and in protected mode only the program can load another.");
            }

            // The last segment reaches 64K less 16 bytes past the first megabyte.
            const uint Highest = 0xF_FFF0;
            registers.CS = address < Highest ? (ushort)((address >> 4) & 0xF000) : (ushort)0xFFFF;
            offset = address - ((uint)registers.CS << 4);
            if (offset > ushort.MaxValue)
            {
                throw new ArgumentException($"${address:X6} is past what real mode's segments reach.");
            }
        }

        registers.IP = (ushort)offset;
        return registers;
    }

    /// <summary>
    ///  Gets the address a register's value points to: an offset's in the segment that the processor uses with the
    ///  register, or a segment's start.
    /// </summary>
    /// <param name="name">The register.</param>
    /// <param name="value">Its value.</param>
    /// <returns>
    ///  The address, or null for a register that holds none, or for a selector that no segment register holds in
    ///  protected mode.
    /// </returns>
    /// <remarks>
    ///  <para>
    ///   <c>DI</c>'s segment is <c>DS</c>, which it has but in the string instructions.
    ///  </para>
    /// </remarks>
    internal int? PointsTo(string name, ushort value) => name switch
    {
        "IP" => (int)Address(CodeBase, value),
        "SP" or "BP" => (int)Address(StackBase, value),
        "BX" or "SI" or "DI" => (int)Address(DataBase, value),
        "CS" or "DS" or "SS" or "ES" => (int?)BaseOf(value),
        _ => null
    };

    /// <summary>
    ///  Gets the address of an offset in a segment.
    /// </summary>
    /// <param name="segmentBase">The segment's first address.</param>
    /// <param name="offset">The offset.</param>
    /// <returns>The address.</returns>
    internal static uint Address(uint segmentBase, ushort offset) => (segmentBase + offset) & AddressMask;

    private uint? BaseOf(ushort selector)
    {
        if (selector == Registers.CS) { return CodeBase; }
        if (selector == Registers.SS) { return StackBase; }
        if (selector == Registers.DS) { return DataBase; }
        if (selector == Registers.ES) { return ExtraBase; }
        return IsProtected ? null : (uint)selector << 4;
    }
}
