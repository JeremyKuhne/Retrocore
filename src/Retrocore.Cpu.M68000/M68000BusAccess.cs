// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68000;

/// <summary>
///  The 68000's sideband for one bus cycle: its function code, its data strobes, and whether it is part of an
///  indivisible read-modify-write.
/// </summary>
/// <remarks>
///  <para>
///   With an <see cref="ISignaledBus{TAddress, TData, TAccess}"/> of <c>&lt;uint, ushort, M68000BusAccess&gt;</c>,
///   the address is the even address on A1-A23 (A0 clear), and the value is the whole data bus: a byte read uses the
///   half its strobe selects, and a byte write drives the byte on both halves, as the chip does.
///  </para>
///  <para>
///   An interrupt acknowledge is a CPU-space read (<see cref="M68000FunctionCode.CpuSpace"/>) of the lower byte with
///   the level on A1-A3, as on the chip, so it needs no member of its own: the bus answers with the vector number,
///   <see cref="BusEnding.Peripheral"/> for the autovector, or <see cref="BusEnding.BusError"/> for a spurious
///   interrupt.
///  </para>
///  <para>
///   It is one byte: the function code in bits 0-2, the strobes in bits 3-4, and the read-modify-write flag in bit 5.
///   The <see langword="default"/> value, with function code 0 and no strobe, is no cycle the 68000 drives.
///  </para>
///  <para>
///   The 68008 has A0 and one data strobe rather than two. Its cycles are given as the 68000's byte cycles, which say
///   the same: UDS where A0 is low, LDS where it is high. <see cref="ByteAddress"/> puts A0 back.
///  </para>
///  <para>
///   It isn't the 68010's: its <c>MOVES</c> drives any function code and it has a breakpoint-acknowledge CPU-space
///   cycle, so it would bring its own sideband.
///  </para>
/// </remarks>
public readonly struct M68000BusAccess : IEquatable<M68000BusAccess>
{
    private const int StrobeShift = 3;
    private const byte FunctionCodeMask = 0b111;
    private const byte StrobeMask = 0b11 << StrobeShift;
    private const byte ReadModifyWriteFlag = 1 << 5;

    private readonly byte _bits;

    private M68000BusAccess(byte bits) => _bits = bits;

    /// <summary>
    ///  Creates the sideband for a cycle.
    /// </summary>
    /// <param name="functionCode">The function code.</param>
    /// <param name="strobes">The data strobes, at least one.</param>
    /// <param name="readModifyWrite">Whether the cycle is part of a read-modify-write, as <c>TAS</c>'s are.</param>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  <paramref name="functionCode"/> is reserved, or <paramref name="strobes"/> is none or not a strobe.
    /// </exception>
    public M68000BusAccess(M68000FunctionCode functionCode, M68000DataStrobes strobes, bool readModifyWrite = false)
    {
        // 0, 3 and 4 are reserved.
        if ((byte)functionCode is 0 or 3 or 4 or > 7)
        {
            throw new ArgumentOutOfRangeException(nameof(functionCode), functionCode, "The function code is reserved.");
        }

        if (strobes is not (M68000DataStrobes.Lower or M68000DataStrobes.Upper or M68000DataStrobes.Word))
        {
            throw new ArgumentOutOfRangeException(nameof(strobes), strobes, "A cycle drives one or both strobes.");
        }

        _bits = (byte)((byte)functionCode | ((byte)strobes << StrobeShift) | (readModifyWrite ? ReadModifyWriteFlag : 0));
    }

    /// <summary>
    ///  Gets the function code.
    /// </summary>
    public M68000FunctionCode FunctionCode => (M68000FunctionCode)(_bits & FunctionCodeMask);

    /// <summary>
    ///  Gets the data strobes.
    /// </summary>
    public M68000DataStrobes Strobes => (M68000DataStrobes)((_bits & StrobeMask) >> StrobeShift);

    /// <summary>
    ///  Gets whether the cycle is part of an indivisible read-modify-write, during which the 68000 keeps AS asserted
    ///  and grants no other bus master the bus.
    /// </summary>
    public bool IsReadModifyWrite => (_bits & ReadModifyWriteFlag) != 0;

    /// <summary>
    ///  Gets whether the cycle is in supervisor mode, or CPU space, which only supervisor mode reaches.
    /// </summary>
    public bool IsSupervisor => FunctionCode >= M68000FunctionCode.SupervisorData;

    /// <summary>
    ///  Gets whether the cycle is in program space: a fetch, a PC-relative operand, or the reset vector.
    /// </summary>
    public bool IsProgram => FunctionCode is M68000FunctionCode.UserProgram or M68000FunctionCode.SupervisorProgram;

    /// <summary>
    ///  Gets whether the cycle is an interrupt acknowledge, the 68000's only CPU-space cycle.
    /// </summary>
    public bool IsInterruptAcknowledge => FunctionCode == M68000FunctionCode.CpuSpace;

    /// <summary>
    ///  Gets whether the cycle moves one byte rather than a word.
    /// </summary>
    public bool IsByte => Strobes != M68000DataStrobes.Word;

    /// <summary>
    ///  Gets the sideband for a byte cycle at an address: UDS for an even address, LDS for an odd one.
    /// </summary>
    /// <param name="functionCode">The function code.</param>
    /// <param name="address">The byte's address; only bit 0 is used.</param>
    /// <param name="readModifyWrite">Whether the cycle is part of a read-modify-write.</param>
    /// <returns>The sideband.</returns>
    public static M68000BusAccess ForByte(M68000FunctionCode functionCode, uint address, bool readModifyWrite = false) =>
        new(functionCode, (address & 1) == 0 ? M68000DataStrobes.Upper : M68000DataStrobes.Lower, readModifyWrite);

    /// <summary>
    ///  Gets the sideband for a word cycle.
    /// </summary>
    /// <param name="functionCode">The function code.</param>
    /// <returns>The sideband.</returns>
    public static M68000BusAccess ForWord(M68000FunctionCode functionCode) => new(functionCode, M68000DataStrobes.Word);

    /// <summary>
    ///  Creates a byte-cycle sideband without range validation when <paramref name="functionCode"/> is known valid.
    /// </summary>
    /// <param name="functionCode">A valid 68000 function code.</param>
    /// <param name="address">The byte's address; only bit 0 is used.</param>
    /// <param name="readModifyWrite">Whether the cycle is part of a read-modify-write.</param>
    /// <returns>The sideband.</returns>
    internal static M68000BusAccess CreateByteUnchecked(
        M68000FunctionCode functionCode,
        uint address,
        bool readModifyWrite = false)
    {
        M68000DataStrobes strobe = (address & 1) == 0 ? M68000DataStrobes.Upper : M68000DataStrobes.Lower;
        return new((byte)((byte)functionCode | ((byte)strobe << StrobeShift) | (readModifyWrite ? ReadModifyWriteFlag : 0)));
    }

    /// <summary>
    ///  Creates a word-cycle sideband without range validation when <paramref name="functionCode"/> is known valid.
    /// </summary>
    /// <param name="functionCode">A valid 68000 function code.</param>
    /// <returns>The sideband.</returns>
    internal static M68000BusAccess CreateWordUnchecked(M68000FunctionCode functionCode) =>
        new((byte)((byte)functionCode | ((byte)M68000DataStrobes.Word << StrobeShift)));

    /// <summary>
    ///  Gets the byte a cycle moved on a data bus value: the upper half for UDS, the lower for LDS.
    /// </summary>
    /// <param name="value">The data bus value.</param>
    /// <returns>The byte; for a word cycle, the lower byte.</returns>
    public byte ByteOf(ushort value) => Strobes == M68000DataStrobes.Upper ? (byte)(value >> 8) : (byte)value;

    /// <summary>
    ///  Gets the address of the byte that a byte cycle moves, as a 68008 has it on its pins with A0.
    /// </summary>
    /// <param name="address">The even address the bus was given.</param>
    /// <returns>The address; for a word cycle, the even one.</returns>
    public uint ByteAddress(uint address) => Strobes == M68000DataStrobes.Lower ? address | 1 : address;

    /// <inheritdoc/>
    public bool Equals(M68000BusAccess other) => _bits == other._bits;

    /// <inheritdoc/>
    public override bool Equals(object? obj) => obj is M68000BusAccess other && Equals(other);

    /// <inheritdoc/>
    public override int GetHashCode() => _bits;

    /// <inheritdoc/>
    public override string ToString() =>
        $"{FunctionCode} {Strobes}{(IsReadModifyWrite ? " RMW" : "")}";

    /// <summary>
    ///  Gets whether two sidebands are the same.
    /// </summary>
    /// <param name="left">The first.</param>
    /// <param name="right">The second.</param>
    /// <returns>Whether they are equal.</returns>
    public static bool operator ==(M68000BusAccess left, M68000BusAccess right) => left.Equals(right);

    /// <summary>
    ///  Gets whether two sidebands differ.
    /// </summary>
    /// <param name="left">The first.</param>
    /// <param name="right">The second.</param>
    /// <returns>Whether they differ.</returns>
    public static bool operator !=(M68000BusAccess left, M68000BusAccess right) => !left.Equals(right);
}
