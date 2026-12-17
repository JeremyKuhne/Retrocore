// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  One 32-bit Alto microinstruction, as the processor sees it once it is decoded.
/// </summary>
/// <remarks>
///  <para>
///   The fields, numbered from the most significant bit as the Alto's documents number them, are RSELECT (bits 0-4),
///   ALUF (5-8), BS (9-11), F1 (12-15), F2 (16-19), LOADT (20), LOADL (21) and NEXT (22-31) (<i>Alto Hardware
///   Manual</i>, May 1979, section 2.1 and appendix A).
///  </para>
///  <para>
///   This is the logical form. The control RAM holds F1's and F2's high-order bits and LOADL complemented, an artifact
///   of the hardware's decoding, so <c>WRTRAM</c> writes and <c>RDRAM</c> reads that form (section 8.3, appendix A);
///   <see cref="ToControlRamForm"/> and <see cref="FromControlRamForm"/> convert.
///  </para>
/// </remarks>
/// <param name="value">The microinstruction, RSELECT in the top five bits.</param>
public readonly struct AltoMicroinstruction(uint value) : IEquatable<AltoMicroinstruction>
{
    /// <summary>
    ///  The bits the control RAM holds complemented: F1's and F2's high-order bits (bits 12 and 16) and LOADL
    ///  (bit 21).
    /// </summary>
    public const uint ControlRamComplementedBits = (1u << (31 - 12)) | (1u << (31 - 16)) | (1u << (31 - 21));

    /// <summary>
    ///  Gets the 32-bit microinstruction.
    /// </summary>
    public uint Value { get; } = value;

    /// <summary>
    ///  Gets RSELECT, bits 0-4: the R or S register, and with BS the constant ROM's address.
    /// </summary>
    public int RSelect => (int)(Value >> 27);

    /// <summary>
    ///  Gets ALUF, bits 5-8: the ALU function (see <see cref="AltoAlu"/>).
    /// </summary>
    public int AluFunction => (int)(Value >> 23) & 0xF;

    /// <summary>
    ///  Gets BS, bits 9-11: the bus source (see <see cref="AltoBusSource"/>).
    /// </summary>
    public int BusSource => (int)(Value >> 20) & 0x7;

    /// <summary>
    ///  Gets F1, bits 12-15 (see <see cref="AltoFunction1"/>).
    /// </summary>
    public int Function1 => (int)(Value >> 16) & 0xF;

    /// <summary>
    ///  Gets F2, bits 16-19 (see <see cref="AltoFunction2"/>).
    /// </summary>
    public int Function2 => (int)(Value >> 12) & 0xF;

    /// <summary>
    ///  Gets LOADT, bit 20: load T.
    /// </summary>
    public bool LoadT => (Value & (1u << 11)) != 0;

    /// <summary>
    ///  Gets LOADL, bit 21: load L, and M in a RAM-related task or the emulator.
    /// </summary>
    public bool LoadL => (Value & (1u << 10)) != 0;

    /// <summary>
    ///  Gets NEXT, bits 22-31: the successor's address in the bank, before the branch conditions OR into it.
    /// </summary>
    public int Next => (int)(Value & 0x3FF);

    /// <summary>
    ///  Builds a microinstruction from its fields.
    /// </summary>
    /// <param name="rSelect">RSELECT, 0-37B.</param>
    /// <param name="aluFunction">ALUF, 0-17B.</param>
    /// <param name="busSource">BS, 0-7.</param>
    /// <param name="function1">F1, 0-17B.</param>
    /// <param name="function2">F2, 0-17B.</param>
    /// <param name="loadT">LOADT.</param>
    /// <param name="loadL">LOADL.</param>
    /// <param name="next">NEXT, 0-1777B.</param>
    /// <returns>The microinstruction.</returns>
    /// <exception cref="ArgumentOutOfRangeException">A field is out of its range.</exception>
    public static AltoMicroinstruction Create(
        int rSelect,
        int aluFunction,
        int busSource,
        int function1,
        int function2,
        bool loadT,
        bool loadL,
        int next)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)rSelect, 0x1Fu, nameof(rSelect));
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)aluFunction, 0xFu, nameof(aluFunction));
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)busSource, 0x7u, nameof(busSource));
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)function1, 0xFu, nameof(function1));
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)function2, 0xFu, nameof(function2));
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)next, 0x3FFu, nameof(next));

        return new(
            ((uint)rSelect << 27)
                | ((uint)aluFunction << 23)
                | ((uint)busSource << 20)
                | ((uint)function1 << 16)
                | ((uint)function2 << 12)
                | (loadT ? 1u << 11 : 0)
                | (loadL ? 1u << 10 : 0)
                | (uint)next);
    }

    /// <summary>
    ///  Converts a word as the control RAM holds it, with F1's and F2's high-order bits and LOADL complemented.
    /// </summary>
    /// <param name="ramWord">The control RAM's word, the high-order half in the top 16 bits.</param>
    /// <returns>The microinstruction.</returns>
    public static AltoMicroinstruction FromControlRamForm(uint ramWord) => new(ramWord ^ ControlRamComplementedBits);

    /// <summary>
    ///  Gets the word as the control RAM holds it, with F1's and F2's high-order bits and LOADL complemented.
    /// </summary>
    /// <returns>The control RAM's word, the high-order half in the top 16 bits.</returns>
    public uint ToControlRamForm() => Value ^ ControlRamComplementedBits;

    /// <inheritdoc/>
    public bool Equals(AltoMicroinstruction other) => Value == other.Value;

    /// <inheritdoc/>
    public override bool Equals(object? obj) => obj is AltoMicroinstruction other && Equals(other);

    /// <inheritdoc/>
    public override int GetHashCode() => (int)Value;

    /// <summary>
    ///  Gets the fields in octal, as the Alto's documents give them.
    /// </summary>
    /// <returns>The fields.</returns>
    public override string ToString() =>
        $"R={Octal(RSelect)} ALUF={Octal(AluFunction)} BS={BusSource} F1={Octal(Function1)} F2={Octal(Function2)}"
            + $" T={(LoadT ? 1 : 0)} L={(LoadL ? 1 : 0)} NEXT={Octal(Next)}";

    /// <summary>
    ///  Compares two microinstructions.
    /// </summary>
    /// <param name="left">The first.</param>
    /// <param name="right">The second.</param>
    /// <returns><see langword="true"/> if they are equal.</returns>
    public static bool operator ==(AltoMicroinstruction left, AltoMicroinstruction right) => left.Equals(right);

    /// <summary>
    ///  Compares two microinstructions.
    /// </summary>
    /// <param name="left">The first.</param>
    /// <param name="right">The second.</param>
    /// <returns><see langword="true"/> if they are different.</returns>
    public static bool operator !=(AltoMicroinstruction left, AltoMicroinstruction right) => !left.Equals(right);

    private static string Octal(int value) => Convert.ToString(value, 8);
}
