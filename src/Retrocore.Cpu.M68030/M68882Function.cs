// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  The floating-point coprocessor's functions of one operand, in the values of its instructions (table 4-13).
/// </summary>
internal enum M68882Function : byte
{
    /// <summary>
    ///  The hyperbolic sine, FSINH.
    /// </summary>
    HyperbolicSine = 0x02,

    /// <summary>
    ///  The natural logarithm of the operand and 1, FLOGNP1.
    /// </summary>
    NaturalLogarithmOfNext = 0x06,

    /// <summary>
    ///  e to the operand, less 1, FETOXM1.
    /// </summary>
    ExponentialMinusOne = 0x08,

    /// <summary>
    ///  The hyperbolic tangent, FTANH.
    /// </summary>
    HyperbolicTangent = 0x09,

    /// <summary>
    ///  The arc tangent, FATAN.
    /// </summary>
    ArcTangent = 0x0A,

    /// <summary>
    ///  The arc sine, FASIN.
    /// </summary>
    ArcSine = 0x0C,

    /// <summary>
    ///  The hyperbolic arc tangent, FATANH.
    /// </summary>
    HyperbolicArcTangent = 0x0D,

    /// <summary>
    ///  The sine, FSIN.
    /// </summary>
    Sine = 0x0E,

    /// <summary>
    ///  The tangent, FTAN.
    /// </summary>
    Tangent = 0x0F,

    /// <summary>
    ///  e to the operand, FETOX.
    /// </summary>
    Exponential = 0x10,

    /// <summary>
    ///  2 to the operand, FTWOTOX.
    /// </summary>
    PowerOfTwo = 0x11,

    /// <summary>
    ///  10 to the operand, FTENTOX.
    /// </summary>
    PowerOfTen = 0x12,

    /// <summary>
    ///  The natural logarithm, FLOGN.
    /// </summary>
    NaturalLogarithm = 0x14,

    /// <summary>
    ///  The logarithm to base 10, FLOG10.
    /// </summary>
    DecimalLogarithm = 0x15,

    /// <summary>
    ///  The logarithm to base 2, FLOG2.
    /// </summary>
    BinaryLogarithm = 0x16,

    /// <summary>
    ///  The hyperbolic cosine, FCOSH.
    /// </summary>
    HyperbolicCosine = 0x19,

    /// <summary>
    ///  The arc cosine, FACOS.
    /// </summary>
    ArcCosine = 0x1C,

    /// <summary>
    ///  The cosine, FCOS.
    /// </summary>
    Cosine = 0x1D
}
