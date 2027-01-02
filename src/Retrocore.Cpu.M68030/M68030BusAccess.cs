// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  What the 68030 drives beside the address in a bus cycle: the function code, the bytes still to move, and whether
///  the cycle is part of an indivisible read-modify-write or asks for a burst.
/// </summary>
public readonly struct M68030BusAccess : IEquatable<M68030BusAccess>
{
    private const int SizeShift = 3;
    private const byte LockedFlag = 1 << 6;
    private const byte BurstFlag = 1 << 7;

    private readonly byte _bits;

    /// <summary>
    ///  Creates the sideband for a cycle.
    /// </summary>
    /// <param name="functionCode">The function code, 0 to 7.</param>
    /// <param name="size">The bytes still to move, 1 to 4, as the SIZ pins have them.</param>
    /// <param name="locked">Whether the cycle is part of an indivisible read-modify-write, with RMC asserted.</param>
    /// <param name="burst">Whether the processor asks to fill a whole cache line, with CBREQ asserted.</param>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  <paramref name="functionCode"/> or <paramref name="size"/> is outside its range.
    /// </exception>
    public M68030BusAccess(int functionCode, int size, bool locked = false, bool burst = false)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(functionCode);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(functionCode, 7);
        ArgumentOutOfRangeException.ThrowIfLessThan(size, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(size, 4);
        _bits = Pack(functionCode, size, locked, burst);
    }

    private M68030BusAccess(byte bits) => _bits = bits;

    /// <summary>
    ///  Gets the function code. The 68000's five are <see cref="M68000FunctionCode"/>'s; <c>MOVES</c> can drive the
    ///  other three too.
    /// </summary>
    public M68000FunctionCode FunctionCode => (M68000FunctionCode)(_bits & 7);

    /// <summary>
    ///  Gets the bytes still to move, 1 to 4. A cycle moves as many of them as lie in the device's port from the
    ///  address on.
    /// </summary>
    public int Size => ((_bits >> SizeShift) & 3) + 1;

    /// <summary>
    ///  Gets whether the cycle is part of an indivisible read-modify-write, with RMC asserted.
    /// </summary>
    public bool IsReadModifyWrite => (_bits & LockedFlag) != 0;

    /// <summary>
    ///  Gets whether the processor asks to fill a whole cache line, with CBREQ asserted. Each of the line's other
    ///  longwords then has a read of its own here, if the first one's response has
    ///  <see cref="M68030BusResponse.IsBurst"/>.
    /// </summary>
    public bool IsBurstRequest => (_bits & BurstFlag) != 0;

    /// <summary>
    ///  Gets whether the cycle is in supervisor mode, or CPU space.
    /// </summary>
    public bool IsSupervisor => (_bits & 4) != 0;

    /// <summary>
    ///  Gets whether the cycle is in CPU space: an interrupt acknowledge, a breakpoint or a coprocessor's.
    /// </summary>
    public bool IsCpuSpace => (_bits & 7) == 7;

    /// <summary>
    ///  Creates a sideband whose parts are known to be in range.
    /// </summary>
    /// <param name="functionCode">The function code.</param>
    /// <param name="size">The bytes still to move.</param>
    /// <param name="locked">Whether the cycle is part of a read-modify-write.</param>
    /// <param name="burst">Whether the processor asks for a burst.</param>
    /// <returns>The sideband.</returns>
    internal static M68030BusAccess CreateUnchecked(
        int functionCode,
        int size,
        bool locked = false,
        bool burst = false) => new(Pack(functionCode, size, locked, burst));

    /// <inheritdoc/>
    public bool Equals(M68030BusAccess other) => _bits == other._bits;

    /// <inheritdoc/>
    public override bool Equals(object? obj) => obj is M68030BusAccess other && Equals(other);

    /// <inheritdoc/>
    public override int GetHashCode() => _bits;

    /// <inheritdoc/>
    public override string ToString() =>
        $"{FunctionCode} {Size}{(IsReadModifyWrite ? " RMW" : "")}{(IsBurstRequest ? " burst" : "")}";

    /// <summary>
    ///  Gets whether two sidebands are the same.
    /// </summary>
    /// <param name="left">The first.</param>
    /// <param name="right">The second.</param>
    /// <returns>Whether they are equal.</returns>
    public static bool operator ==(M68030BusAccess left, M68030BusAccess right) => left.Equals(right);

    /// <summary>
    ///  Gets whether two sidebands differ.
    /// </summary>
    /// <param name="left">The first.</param>
    /// <param name="right">The second.</param>
    /// <returns>Whether they differ.</returns>
    public static bool operator !=(M68030BusAccess left, M68030BusAccess right) => !left.Equals(right);

    private static byte Pack(int functionCode, int size, bool locked, bool burst) =>
        (byte)(functionCode | ((size - 1) << SizeShift) | (locked ? LockedFlag : 0) | (burst ? BurstFlag : 0));
}
