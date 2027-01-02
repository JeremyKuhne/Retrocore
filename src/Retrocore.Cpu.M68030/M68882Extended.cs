// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  A number in extended precision, as the floating-point coprocessor's registers hold it.
/// </summary>
/// <param name="High">The sign in the high bit, and the exponent with a bias of 16383.</param>
/// <param name="Mantissa">The mantissa with its integer bit, which is the high one.</param>
public readonly record struct M68882Extended(ushort High, ulong Mantissa)
{
    /// <summary>
    ///  What is added to an exponent.
    /// </summary>
    internal const int Bias = 16383;

    /// <summary>
    ///  The exponent of infinities and NaNs.
    /// </summary>
    internal const int SpecialExponent = 0x7FFF;

    /// <summary>
    ///  The sign's bit of <see cref="High"/>.
    /// </summary>
    internal const ushort SignBit = 0x8000;

    /// <summary>
    ///  The mantissa's integer bit.
    /// </summary>
    internal const ulong IntegerBit = 1ul << 63;

    /// <summary>
    ///  The mantissa's bit that is clear in a signaling NaN.
    /// </summary>
    internal const ulong QuietBit = 1ul << 62;

    /// <summary>
    ///  The NaN that the coprocessor makes, for an operation without a result and at a reset.
    /// </summary>
    internal static M68882Extended NaN => new(SpecialExponent, ulong.MaxValue);

    /// <summary>
    ///  Gets a zero.
    /// </summary>
    /// <param name="isNegative">Whether it is negative.</param>
    /// <returns>The zero.</returns>
    internal static M68882Extended Zero(bool isNegative) => new(isNegative ? SignBit : (ushort)0, 0);

    /// <summary>
    ///  Gets an infinity.
    /// </summary>
    /// <param name="isNegative">Whether it is negative.</param>
    /// <returns>The infinity.</returns>
    internal static M68882Extended Infinity(bool isNegative) =>
        new((ushort)(SpecialExponent | (isNegative ? SignBit : 0)), 0);

    /// <summary>
    ///  Gets whether the sign is minus, a zero's or a NaN's too.
    /// </summary>
    internal bool IsNegative => (High & SignBit) != 0;

    /// <summary>
    ///  Gets the exponent with its bias.
    /// </summary>
    internal int Exponent => High & SpecialExponent;

    /// <summary>
    ///  Gets whether this is an infinity. Its integer bit doesn't matter.
    /// </summary>
    internal bool IsInfinity => Exponent == SpecialExponent && (Mantissa & ~IntegerBit) == 0;

    /// <summary>
    ///  Gets whether this is a NaN. Its integer bit doesn't matter.
    /// </summary>
    internal bool IsNaN => Exponent == SpecialExponent && (Mantissa & ~IntegerBit) != 0;

    /// <summary>
    ///  Gets whether this is a NaN that an operation reports.
    /// </summary>
    internal bool IsSignaling => IsNaN && (Mantissa & QuietBit) == 0;

    /// <summary>
    ///  Gets whether this is a zero, with any exponent but that of infinities.
    /// </summary>
    internal bool IsZero => Mantissa == 0 && Exponent != SpecialExponent;

    /// <summary>
    ///  Gets whether this is a zero, an infinity, or a number whose integer bit is set.
    /// </summary>
    internal bool IsOrdinary => !IsNaN && (IsZero || IsInfinity || (Mantissa & IntegerBit) != 0);

    /// <summary>
    ///  Gets the number with the other sign.
    /// </summary>
    internal M68882Extended Negated => new((ushort)(High ^ SignBit), Mantissa);

    /// <summary>
    ///  Gets the number without its sign.
    /// </summary>
    internal M68882Extended Absolute => new((ushort)(High & ~SignBit), Mantissa);
}
