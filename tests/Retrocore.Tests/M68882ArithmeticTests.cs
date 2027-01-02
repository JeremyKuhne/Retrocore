// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Cpu.M68030;

namespace Retrocore.Tests;

/// <summary>
///  The 68882's arithmetic, functions and conversions.
/// </summary>
/// <remarks>
///  <para>
///   Numbers are written as decimal ones, <c>inf</c> or the twenty digits of a register: the sign and
///   exponent, and the mantissa.
///  </para>
/// </remarks>
[TestClass]
public sealed class M68882ArithmeticTests
{
    private const string NaN = "7FFFFFFFFFFFFFFFFFFF";
    private const string SignalingNaN = "FFFFA000000000000001";
    private const string QuietedNaN = "FFFFE000000000000001";
    private const string OtherNaN = "7FFFC000000000000123";
    private const string SmallestNormal = "00008000000000000000";
    private const string Largest = "7FFEFFFFFFFFFFFFFFFF";

    private static M68882Extended Parse(string text) => text switch
    {
        "inf" => M68882Extended.Infinity(isNegative: false),
        "-inf" => M68882Extended.Infinity(isNegative: true),
        { Length: 20 } => new(
            ushort.Parse(text[..4], NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture),
            ulong.Parse(text[4..], NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture)),
        _ => M68882Arithmetic.FromDouble(
            BitConverter.DoubleToUInt64Bits(double.Parse(text, CultureInfo.InvariantCulture)))
    };

    private static string Format(M68882Extended value) => $"{value.High:X4}{value.Mantissa:X16}";

    private static M68882Extended Operate(
        ref M68882Arithmetic arithmetic,
        string operation,
        M68882Extended source,
        M68882Extended destination) => operation switch
        {
            "FMOVE" => arithmetic.Move(source),
            "FABS" => arithmetic.Absolute(source),
            "FNEG" => arithmetic.Negate(source),
            "FINT" => arithmetic.Integer(source, towardZero: false),
            "FINTRZ" => arithmetic.Integer(source, towardZero: true),
            "FGETEXP" => arithmetic.GetExponent(source),
            "FGETMAN" => arithmetic.GetMantissa(source),
            "FSQRT" => arithmetic.SquareRoot(source),
            "FADD" => arithmetic.Add(source, destination),
            "FSUB" => arithmetic.Subtract(source, destination),
            "FMUL" => arithmetic.Multiply(source, destination),
            "FDIV" => arithmetic.Divide(source, destination),
            "FCMP" => arithmetic.Compare(source, destination),
            "FMOD" => arithmetic.Remainder(source, destination, toNearest: false),
            "FREM" => arithmetic.Remainder(source, destination, toNearest: true),
            "FSCALE" => arithmetic.Scale(source, destination),
            _ => arithmetic.Calculate(Enum.Parse<M68882Function>(operation), source)
        };

    private static void Check(
        string operation,
        string source,
        string destination,
        string expected,
        string exceptions,
        string rounding = nameof(M68882Rounding.Nearest),
        string precision = nameof(M68882Precision.Extended))
    {
        M68882Arithmetic arithmetic = new(
            Enum.Parse<M68882Rounding>(rounding),
            Enum.Parse<M68882Precision>(precision));

        M68882Extended result = Operate(ref arithmetic, operation, Parse(source), Parse(destination));
        Format(result).Should().Be(Format(Parse(expected)));
        arithmetic.Exceptions.Should().Be(Enum.Parse<M68882Exceptions>(exceptions));
    }

    /// <summary>
    ///  The manual's operation tables (4.6): zeros, infinities and the operands without a result.
    /// </summary>
    /// <param name="operation">The instruction or the function.</param>
    /// <param name="source">The source.</param>
    /// <param name="destination">The register's number before.</param>
    /// <param name="expected">The register's number after.</param>
    /// <param name="exceptions">What went wrong.</param>
    [TestMethod]
    [DataRow("FADD", "1", "2", "3", "None")]
    [DataRow("FADD", "0", "-0", "0", "None")]
    [DataRow("FADD", "-0", "-0", "-0", "None")]
    [DataRow("FADD", "-inf", "5", "-inf", "None")]
    [DataRow("FADD", "-inf", "inf", NaN, "OperandError")]
    [DataRow("FSUB", "2", "1", "-1", "None")]
    [DataRow("FSUB", "-inf", "inf", "inf", "None")]
    [DataRow("FSUB", "inf", "inf", NaN, "OperandError")]
    [DataRow("FMUL", "-0", "3", "-0", "None")]
    [DataRow("FMUL", "inf", "-3", "-inf", "None")]
    [DataRow("FMUL", "0", "inf", NaN, "OperandError")]
    [DataRow("FDIV", "-4", "1", "-0.25", "None")]
    [DataRow("FDIV", "-0", "1", "-inf", "DivideByZero")]
    [DataRow("FDIV", "0", "0", NaN, "OperandError")]
    [DataRow("FDIV", "0", "inf", "inf", "None")]
    [DataRow("FDIV", "inf", "-1", "-0", "None")]
    [DataRow("FDIV", "inf", "inf", NaN, "OperandError")]
    [DataRow("FSQRT", "-0", "0", "-0", "None")]
    [DataRow("FSQRT", "6.25", "0", "2.5", "None")]
    [DataRow("FSQRT", "-1", "0", NaN, "OperandError")]
    [DataRow("FMOVE", "7FFF8000000000000000", "0", "inf", "None")]
    [DataRow("FABS", "-inf", "0", "inf", "None")]
    [DataRow("FNEG", "0", "0", "-0", "None")]
    [DataRow("FINT", "-0.25", "0", "-0", "Inexact")]
    [DataRow("FINT", "2.5", "0", "2", "Inexact")]
    [DataRow("FINT", "3.5", "0", "4", "Inexact")]
    [DataRow("FINTRZ", "-3.75", "0", "-3", "Inexact")]
    [DataRow("FGETEXP", "-0", "0", "-0", "None")]
    [DataRow("FGETEXP", "0.1", "0", "-4", "None")]
    [DataRow("FGETEXP", "inf", "0", NaN, "OperandError")]
    [DataRow("FGETEXP", "00000000000000000001", "0", "-16446", "None")]
    [DataRow("FGETMAN", "-12", "0", "-1.5", "None")]
    [DataRow("FGETMAN", "-inf", "0", NaN, "OperandError")]
    [DataRow("FCMP", "1", "2", "1", "None")]
    [DataRow("FCMP", "3", "2", "-1", "None")]
    [DataRow("FCMP", "-3", "-3", "-0", "None")]
    [DataRow("FCMP", "0", "-0", "-0", "None")]
    [DataRow("FCMP", "-inf", "-inf", "-0", "None")]
    [DataRow("FCMP", "inf", "1", "-1", "None")]
    [DataRow("FCMP", "1", "-inf", "-1", "None")]
    [DataRow("FSCALE", "3.99", "-1.5", "-12", "None")]
    [DataRow("FSCALE", "-0.5", "-1.5", "-1.5", "None")]
    [DataRow("FSCALE", "3", "-inf", "-inf", "None")]
    [DataRow("FSCALE", "inf", "0", NaN, "OperandError")]
    [DataRow("FMOD", "0", "1", NaN, "OperandError")]
    [DataRow("FMOD", "1", "-inf", NaN, "OperandError")]
    [DataRow("FMOD", "-inf", "-1.5", "-1.5", "None")]
    [DataRow("FREM", "3", "-0", "-0", "None")]
    [DataRow("HyperbolicSine", "-inf", "0", "-inf", "None")]
    [DataRow("HyperbolicCosine", "-inf", "0", "inf", "None")]
    [DataRow("HyperbolicCosine", "-0", "0", "1", "None")]
    [DataRow("HyperbolicTangent", "-inf", "0", "-1", "None")]
    [DataRow("HyperbolicTangent", "-0", "0", "-0", "None")]
    [DataRow("HyperbolicArcTangent", "inf", "0", NaN, "OperandError")]
    [DataRow("HyperbolicArcTangent", "1.5", "0", NaN, "OperandError")]
    [DataRow("HyperbolicArcTangent", "1", "0", "-inf", "DivideByZero")]
    [DataRow("ArcSine", "-1.25", "0", NaN, "OperandError")]
    [DataRow("ArcCosine", "1", "0", "0", "None")]
    [DataRow("ArcCosine", "0", "0", "3FFFC90FDAA22168C235", "Inexact")]
    [DataRow("ArcTangent", "-inf", "0", "BFFFC90FDAA22168C235", "Inexact")]
    [DataRow("Sine", "inf", "0", NaN, "OperandError")]
    [DataRow("Sine", "-0", "0", "-0", "None")]
    [DataRow("Cosine", "-0", "0", "1", "None")]
    [DataRow("Tangent", "-inf", "0", NaN, "OperandError")]
    [DataRow("Exponential", "-inf", "0", "0", "None")]
    [DataRow("Exponential", "inf", "0", "inf", "None")]
    [DataRow("PowerOfTen", "-0", "0", "1", "None")]
    [DataRow("ExponentialMinusOne", "-inf", "0", "-1", "None")]
    [DataRow("ExponentialMinusOne", "-0", "0", "-0", "None")]
    [DataRow("NaturalLogarithm", "-0", "0", "-inf", "DivideByZero")]
    [DataRow("NaturalLogarithm", "-1", "0", NaN, "OperandError")]
    [DataRow("DecimalLogarithm", "-inf", "0", NaN, "OperandError")]
    [DataRow("BinaryLogarithm", "inf", "0", "inf", "None")]
    [DataRow("BinaryLogarithm", "1", "0", "0", "None")]
    [DataRow("NaturalLogarithmOfNext", "-1", "0", "-inf", "DivideByZero")]
    [DataRow("NaturalLogarithmOfNext", "-1.5", "0", NaN, "OperandError")]
    public void SpecialOperandsHaveTheManualsResults(
        string operation,
        string source,
        string destination,
        string expected,
        string exceptions) => Check(operation, source, destination, expected, exceptions);

    /// <summary>
    ///  A NaN goes through an operation, the destination's before the source's, and a signaling one is reported and
    ///  becomes a quiet one (4.5.4).
    /// </summary>
    /// <param name="operation">The instruction or the function.</param>
    /// <param name="source">The source.</param>
    /// <param name="destination">The register's number before.</param>
    /// <param name="expected">The register's number after.</param>
    /// <param name="exceptions">What went wrong.</param>
    [TestMethod]
    [DataRow("FADD", OtherNaN, "1", OtherNaN, "None")]
    [DataRow("FMUL", OtherNaN, NaN, NaN, "None")]
    [DataRow("FDIV", SignalingNaN, OtherNaN, OtherNaN, "SignalingNaN")]
    [DataRow("FSUB", "1", SignalingNaN, QuietedNaN, "SignalingNaN")]
    [DataRow("FSUB", SignalingNaN, "1", QuietedNaN, "SignalingNaN")]
    [DataRow("FMOVE", SignalingNaN, "0", QuietedNaN, "SignalingNaN")]
    [DataRow("FNEG", OtherNaN, "0", OtherNaN, "None")]
    [DataRow("FABS", QuietedNaN, "0", QuietedNaN, "None")]
    [DataRow("FSQRT", QuietedNaN, "0", QuietedNaN, "None")]
    [DataRow("FCMP", "1", OtherNaN, OtherNaN, "None")]
    [DataRow("FMOD", "0", OtherNaN, OtherNaN, "None")]
    [DataRow("Sine", SignalingNaN, "0", QuietedNaN, "SignalingNaN")]
    public void NaNsGoThrough(string operation, string source, string destination, string expected, string exceptions) =>
        Check(operation, source, destination, expected, exceptions);

    /// <summary>
    ///  Results are rounded in each mode to each precision, with its range of exponents (6.1.4 to 6.1.7).
    /// </summary>
    /// <param name="operation">The instruction.</param>
    /// <param name="source">The source.</param>
    /// <param name="destination">The register's number before.</param>
    /// <param name="expected">The register's number after.</param>
    /// <param name="exceptions">What went wrong.</param>
    /// <param name="rounding">The rounding mode.</param>
    /// <param name="precision">The precision.</param>
    [TestMethod]
    [DataRow("FDIV", "3", "1", "3FFDAAAAAAAAAAAAAAAB", "Inexact", "Nearest", "Extended")]
    [DataRow("FDIV", "3", "1", "3FFDAAAAAAAAAAAAAAAA", "Inexact", "Zero", "Extended")]
    [DataRow("FDIV", "3", "1", "3FFDAAAAAAAAAAAAAAAA", "Inexact", "Minus", "Extended")]
    [DataRow("FDIV", "3", "1", "3FFDAAAAAAAAAAAAAAAB", "Inexact", "Plus", "Extended")]
    [DataRow("FDIV", "-3", "1", "BFFDAAAAAAAAAAAAAAAB", "Inexact", "Minus", "Extended")]
    [DataRow("FDIV", "-3", "1", "BFFDAAAAAAAAAAAAAAAA", "Inexact", "Plus", "Extended")]
    [DataRow("FDIV", "3", "1", "3FFDAAAAAB0000000000", "Inexact", "Nearest", "Single")]
    [DataRow("FDIV", "3", "1", "3FFDAAAAAAAAAAAAA800", "Inexact", "Nearest", "Double")]

    // A half goes to the even number, and something barely above it up.
    [DataRow("FADD", "3FBF8000000000000000", "1", "1", "Inexact", "Nearest", "Extended")]
    [DataRow("FADD", "3FBF8000000000000001", "1", "3FFF8000000000000001", "Inexact", "Nearest", "Extended")]
    [DataRow("FADD", "3FBF8000000000000000", "3FFF8000000000000001", "3FFF8000000000000002", "Inexact", "Nearest", "Extended")]
    [DataRow("FADD", "BF008000000000000000", "1", "3FFEFFFFFFFFFFFFFFFF", "Inexact", "Zero", "Extended")]
    [DataRow("FADD", "00000000000000000001", "1", "3FFF8000000000000001", "Inexact", "Plus", "Extended")]
    [DataRow("FADD", "-1", "1", "-0", "None", "Minus", "Extended")]
    [DataRow("FSQRT", "2", "0", "3FFFB504F333F9DE6484", "Inexact", "Nearest", "Extended")]
    [DataRow("FSQRT", "2", "0", "3FFFB504F333F9DE6485", "Inexact", "Plus", "Extended")]
    [DataRow("FSQRT", "8", "0", "4000B504F333F9DE6484", "Inexact", "Nearest", "Extended")]

    // A carry out of the mantissa.
    [DataRow("FMOVE", "3FFEFFFFFF8000000000", "0", "1", "Inexact", "Nearest", "Single")]

    // Overflow, which rounding away from zero makes an infinity.
    [DataRow("FMUL", "2", Largest, "inf", "Overflow", "Nearest", "Extended")]
    [DataRow("FMUL", "2", Largest, Largest, "Overflow", "Zero", "Extended")]
    [DataRow("FMUL", "-2", Largest, "FFFEFFFFFFFFFFFFFFFF", "Overflow", "Plus", "Extended")]
    [DataRow("FMUL", "-2", Largest, "-inf", "Overflow", "Minus", "Extended")]
    [DataRow("FMOVE", "1E39", "0", "407EFFFFFF0000000000", "Overflow, Inexact", "Minus", "Single")]
    [DataRow("FMOVE", "1E39", "0", "inf", "Overflow, Inexact", "Nearest", "Single")]
    [DataRow("FMUL", "1E30", "1E30", "40C69F4F2726179A240E", "Inexact", "Nearest", "Extended")]
    [DataRow("FMUL", "1E30", "1E30", "40C69F4F260000000000", "Inexact", "Nearest", "SingleMantissa")]
    [DataRow("FMUL", "2", "7FFEFFFFFF0000000000", Largest, "Overflow", "Zero", "SingleMantissa")]
    [DataRow("FSCALE", "16384", "1E-30", "inf", "Overflow", "Nearest", "Extended")]
    [DataRow("FSCALE", "16383", "0.5", "7FFD8000000000000000", "None", "Nearest", "Extended")]
    [DataRow("FSCALE", "16384", "1", "inf", "Overflow", "Nearest", "Extended")]

    // Underflow, which is reported for an exact result too. Extended precision's lowest exponent is still a normal one.
    [DataRow("FMOVE", SmallestNormal, "0", SmallestNormal, "None", "Nearest", "Extended")]
    [DataRow("FDIV", "2", SmallestNormal, "00004000000000000000", "Underflow", "Nearest", "Extended")]
    [DataRow("FMOVE", "00000000000000000001", "0", "00000000000000000001", "Underflow", "Nearest", "Extended")]
    [DataRow("FDIV", "4", "00000000000000000001", "0", "Underflow, Inexact", "Nearest", "Extended")]
    [DataRow("FDIV", "4", "00000000000000000001", "00000000000000000001", "Underflow, Inexact", "Plus", "Extended")]
    [DataRow("FDIV", "-4", "00000000000000000001", "-0", "Underflow, Inexact", "Plus", "Extended")]
    [DataRow("FMOVE", "1E-40", "0", "3F7A8B61000000000000", "Underflow, Inexact", "Nearest", "Single")]
    [DataRow("FMOVE", "1E-50", "0", "0", "Underflow, Inexact", "Nearest", "Single")]
    [DataRow("FDIV", "4", "00000000000000000001", "00000000000000000001", "Underflow, Inexact", "Plus", "SingleMantissa")]
    [DataRow("FDIV", "3", SmallestNormal, "00002AAAAAAAAAAAAAAB", "Underflow, Inexact", "Nearest", "SingleMantissa")]
    [DataRow("FSCALE", "-16384", "1E30", "0", "Underflow, Inexact", "Nearest", "Extended")]
    [DataRow("FSCALE", "-16384", "-1", "-0", "Underflow, Inexact", "Nearest", "Extended")]
    [DataRow("FSCALE", "16384", "-0", "-0", "None", "Nearest", "Extended")]

    // FSGLMUL and FSGLDIV drop the operands' lower bits, without a word about it.
    [DataRow("FMUL", "3FFF8000008000000001", "1", "1", "None", "Nearest", "SingleMantissa")]
    [DataRow("FDIV", "1", "3FFF800001FFFFFFFFFF", "3FFF8000010000000000", "None", "Plus", "SingleMantissa")]
    public void ResultsAreRounded(
        string operation,
        string source,
        string destination,
        string expected,
        string exceptions,
        string rounding,
        string precision) => Check(operation, source, destination, expected, exceptions, rounding, precision);

    /// <summary>
    ///  FTST keeps the number as it is, out of the precision's range too.
    /// </summary>
    /// <param name="source">The number.</param>
    /// <param name="expected">What the condition codes are for.</param>
    /// <param name="exceptions">What went wrong.</param>
    [TestMethod]
    [DataRow("1E39", "1E39", "None")]
    [DataRow("00000000000000000001", "00000000000000000001", "None")]
    [DataRow("-inf", "-inf", "None")]
    [DataRow(SignalingNaN, QuietedNaN, "SignalingNaN")]
    public void TestedNumbersAreNotRounded(string source, string expected, string exceptions)
    {
        M68882Arithmetic arithmetic = new(M68882Rounding.Nearest, M68882Precision.Single);
        Format(arithmetic.Test(Parse(source))).Should().Be(Format(Parse(expected)));
        arithmetic.Exceptions.Should().Be(Enum.Parse<M68882Exceptions>(exceptions));
    }

    /// <summary>
    ///  Remainders have the quotient's sign and seven lowest bits.
    /// </summary>
    /// <param name="operation">The instruction.</param>
    /// <param name="source">The divisor.</param>
    /// <param name="destination">The dividend.</param>
    /// <param name="expected">The remainder.</param>
    /// <param name="quotient">The quotient byte.</param>
    [TestMethod]
    [DataRow("FMOD", "3", "17", "2", 5)]
    [DataRow("FREM", "3", "17", "-1", 6)]
    [DataRow("FMOD", "3", "-17", "-2", 0x85)]
    [DataRow("FREM", "-3", "17", "-1", 0x86)]
    [DataRow("FMOD", "2", "1.5", "1.5", 0)]
    [DataRow("FREM", "2", "1.5", "-0.5", 1)]
    [DataRow("FREM", "2", "1", "1", 0)]
    [DataRow("FREM", "2", "3", "-1", 2)]
    [DataRow("FREM", "2", "-5", "-1", 0x82)]
    [DataRow("FREM", "2", "0.25", "0.25", 0)]
    [DataRow("FMOD", "4", "-12", "-0", 0x83)]
    [DataRow("FMOD", "1", "1023.5", "0.5", 0x7F)]

    // The quotients of 10^22 and 2^200 by 7 both end in $24.
    [DataRow("FMOD", "7", "1E22", "4", 0x24)]
    [DataRow("FMOD", "7", "40C78000000000000000", "4", 0x24)]
    public void RemaindersHaveTheirQuotient(
        string operation,
        string source,
        string destination,
        string expected,
        int quotient)
    {
        M68882Arithmetic arithmetic = new(M68882Rounding.Nearest, M68882Precision.Extended);
        M68882Extended result = Operate(ref arithmetic, operation, Parse(source), Parse(destination));
        Format(result).Should().Be(Format(Parse(expected)));
        arithmetic.Quotient.Should().Be((byte)quotient);
        arithmetic.Exceptions.Should().Be(M68882Exceptions.None);
    }

    /// <summary>
    ///  Functions have the value nearest to the exact one, which mpmath calculated.
    /// </summary>
    /// <param name="function">The function.</param>
    /// <param name="operand">Its operand.</param>
    /// <param name="expected">The result.</param>
    [TestMethod]
    [DataRow("HyperbolicSine", "0.5", "3FFE8566807F31DCB652")]
    [DataRow("HyperbolicSine", "-20", "C01AE758445B47401FCA")]
    [DataRow("NaturalLogarithmOfNext", "0.125", "3FFBF1383B7157972F4F")]
    [DataRow("NaturalLogarithmOfNext", "-0.75", "BFFFB17217F7D1CF79AC")]
    [DataRow("NaturalLogarithmOfNext", "1000", "4001DD1484E727C32182")]
    [DataRow("ExponentialMinusOne", "0.0625", "3FFB8415ABBE9A76BEAE")]
    [DataRow("ExponentialMinusOne", "-0.0625", "BFFAF82A021C7EAE18D1")]
    [DataRow("ExponentialMinusOne", "-3", "BFFEF341279998A7A89B")]
    [DataRow("HyperbolicTangent", "0.25", "3FFCFACBF534D0E42F8A")]
    [DataRow("HyperbolicTangent", "-4", "BFFEFFD40B84505A10B4")]
    [DataRow("ArcTangent", "0.03125", "3FF9FFEAADDD4BB12542")]
    [DataRow("ArcTangent", "-0.7", "BFFE9C58896BDEA5699E")]
    [DataRow("ArcTangent", "100", "3FFFC7C82F596F790C5F")]
    [DataRow("ArcSine", "0.5", "3FFE860A91C16B9B2C23")]
    [DataRow("ArcSine", "-1", "BFFFC90FDAA22168C235")]
    [DataRow("HyperbolicArcTangent", "0.0625", "3FFB802AC4569BAD66E6")]
    [DataRow("HyperbolicArcTangent", "-0.75", "BFFEF913957192D2BAA3")]
    [DataRow("Sine", "1", "3FFED76AA47848677021")]
    [DataRow("Sine", "3", "3FFC9081C36DB6AADA79")]
    [DataRow("Sine", "-4", "3FFEC1BDCEEEE0F57386")]
    [DataRow("Sine", "6", "BFFD8F0F8C55851601D3")]
    [DataRow("Sine", "9223372036854775808", "3FFEFFFB6FEA16E2A218")]
    [DataRow("Tangent", "1", "3FFFC75922E5F71D2DC5")]
    [DataRow("Tangent", "2", "C0008BD7B1704A87C1DB")]
    [DataRow("Exponential", "1", "4000ADF85458A2BB4A9B")]
    [DataRow("Exponential", "-1000.5", "3A5BBFD1FF221B495311")]
    [DataRow("PowerOfTwo", "0.5", "3FFFB504F333F9DE6484")]
    [DataRow("PowerOfTen", "-1.5", "3FFA8186E27501D39248")]
    [DataRow("NaturalLogarithm", "10", "4000935D8DDDAAA8AC17")]
    [DataRow("NaturalLogarithm", "0.99", "BFF8A4AA29F37EA5DDFF")]
    [DataRow("DecimalLogarithm", "2", "3FFD9A209A84FBCFF799")]
    [DataRow("BinaryLogarithm", "3", "3FFFCAE00D1CFDEB43D0")]
    [DataRow("HyperbolicCosine", "1.5", "4000968DE10F11011218")]
    [DataRow("ArcCosine", "0.5", "3FFF860A91C16B9B2C23")]
    [DataRow("ArcCosine", "-1", "4000C90FDAA22168C235")]
    [DataRow("Cosine", "1", "3FFE8A51407DA8345C92")]
    [DataRow("Cosine", "2", "BFFDD51132BA9B902522")]
    [DataRow("Cosine", "1E15", "BFFE8360AA304E99F42B")]
    [DataRow("PowerOfTwo", "-16000", "017F8000000000000000")]
    [DataRow("PowerOfTen", "3", "4008FA00000000000000")]

    // Small operands, for which the function is the operand or 1, but for the side of it that the result is on.
    [DataRow("Tangent", "3F308000000000000001", "3F308000000000000001")]
    [DataRow("Cosine", "3F308000000000000001", "1")]
    public void FunctionsAreRight(string function, string operand, string expected) =>
        Check(function, operand, "0", expected, "Inexact");

    /// <summary>
    ///  The result for an operand near zero is on the right side of the operand, which shows in the directed modes.
    /// </summary>
    /// <param name="function">The function.</param>
    /// <param name="isNegative">Whether the operand is negative.</param>
    /// <param name="rounding">The rounding mode.</param>
    /// <param name="mantissa">The low digit of the result's mantissa, where the operand's is 1.</param>
    [TestMethod]
    [DataRow("Sine", false, "Zero", 0)]
    [DataRow("Sine", false, "Plus", 1)]
    [DataRow("Tangent", false, "Zero", 1)]
    [DataRow("Tangent", true, "Minus", 2)]
    [DataRow("HyperbolicSine", false, "Plus", 2)]
    [DataRow("HyperbolicTangent", false, "Minus", 0)]
    [DataRow("ArcSine", false, "Plus", 2)]
    [DataRow("ArcTangent", true, "Plus", 0)]
    [DataRow("HyperbolicArcTangent", false, "Plus", 2)]
    [DataRow("ExponentialMinusOne", false, "Plus", 2)]
    [DataRow("ExponentialMinusOne", true, "Zero", 0)]
    [DataRow("NaturalLogarithmOfNext", false, "Zero", 0)]
    [DataRow("NaturalLogarithmOfNext", true, "Minus", 2)]
    public void SmallOperandsRoundToTheRightSide(string function, bool isNegative, string rounding, int mantissa)
    {
        string sign = isNegative ? "B" : "3";
        Check(function, $"{sign}F308000000000000001", "0", $"{sign}F30800000000000000{mantissa}", "Inexact", rounding);
    }

    /// <summary>
    ///  The sine and the cosine at once are those of the separate instructions.
    /// </summary>
    [TestMethod]
    public void SineAndCosineAreTheSeparateOnes()
    {
        foreach (string operand in (string[])["1", "-4", "1E10", "3F308000000000000001", "0", "-inf", SignalingNaN])
        {
            M68882Arithmetic together = new(M68882Rounding.Zero, M68882Precision.Extended);
            M68882Arithmetic apart = new(M68882Rounding.Zero, M68882Precision.Extended);
            M68882Extended source = Parse(operand);
            (M68882Extended sine, M68882Extended cosine) = together.SineAndCosine(source);
            Format(sine).Should().Be(Format(apart.Calculate(M68882Function.Sine, source)), operand);
            Format(cosine).Should().Be(Format(apart.Calculate(M68882Function.Cosine, source)), operand);
            together.Exceptions.Should().Be(apart.Exceptions, operand);
        }
    }

    /// <summary>
    ///  The constant ROM's numbers (4-71).
    /// </summary>
    /// <param name="offset">The offset.</param>
    /// <param name="expected">The number.</param>
    [TestMethod]
    [DataRow(0x00, "4000C90FDAA22168C235")]
    [DataRow(0x0B, "3FFD9A209A84FBCFF799")]
    [DataRow(0x0C, "4000ADF85458A2BB4A9B")]
    [DataRow(0x0D, "3FFFB8AA3B295C17F0BC")]
    [DataRow(0x0E, "3FFDDE5BD8A937287195")]
    [DataRow(0x30, "3FFEB17217F7D1CF79AC")]
    [DataRow(0x31, "4000935D8DDDAAA8AC17")]
    [DataRow(0x32, "3FFF8000000000000000")]
    [DataRow(0x33, "4002A000000000000000")]
    [DataRow(0x37, "40348E1BC9BF04000000")]
    [DataRow(0x38, "40699DC5ADA82B70B59E")]
    [DataRow(0x3F, "7525C46052028A20979B")]
    [DataRow(0x0F, "00000000000000000000")]
    public void ConstantsAreRight(int offset, string expected)
    {
        M68882Arithmetic arithmetic = new(M68882Rounding.Nearest, M68882Precision.Extended);
        Format(arithmetic.Constant(offset)).Should().Be(expected);
        arithmetic.Exceptions.Should().Be(
            (M68882Constants.FromRom(offset).Mantissa & ulong.MaxValue) == 0
                ? M68882Exceptions.None
                : M68882Exceptions.Inexact);
    }

    /// <summary>
    ///  A constant is rounded to the precision, and is an infinity out of its range (6.1.7).
    /// </summary>
    [TestMethod]
    public void ConstantsHaveThePrecision()
    {
        M68882Arithmetic arithmetic = new(M68882Rounding.Nearest, M68882Precision.Single);
        Format(arithmetic.Constant(0x00)).Should().Be("4000C90FDB0000000000");
        arithmetic.Exceptions.Should().Be(M68882Exceptions.Inexact);
        arithmetic = new(M68882Rounding.Nearest, M68882Precision.Single);
        Format(arithmetic.Constant(0x39)).Should().Be(Format(Parse("inf")));
        arithmetic.Exceptions.Should().HaveFlag(M68882Exceptions.Overflow);
    }

    /// <summary>
    ///  Integers are rounded, and ones out of range are an operand error (6.1.3).
    /// </summary>
    /// <param name="source">The number.</param>
    /// <param name="bits">The integer's size.</param>
    /// <param name="expected">Its bits.</param>
    /// <param name="exceptions">What went wrong.</param>
    [TestMethod]
    [DataRow("2.5", 8, 2u, "Inexact")]
    [DataRow("-1.75", 8, 0xFEu, "Inexact")]
    [DataRow("127.5", 8, 0x7Fu, "OperandError, Inexact")]
    [DataRow("-128.5", 8, 0x80u, "Inexact")]
    [DataRow("-129", 8, 0x80u, "OperandError")]
    [DataRow("32767", 16, 0x7FFFu, "None")]
    [DataRow("-2147483648", 32, 0x80000000u, "None")]
    [DataRow("2147483648", 32, 0x7FFFFFFFu, "OperandError")]
    [DataRow("1E300", 32, 0x7FFFFFFFu, "OperandError")]
    [DataRow("-inf", 16, 0x8000u, "OperandError")]
    [DataRow("1E-30", 16, 0u, "Inexact")]
    [DataRow(OtherNaN, 16, 0xC000u, "OperandError")]
    [DataRow(SignalingNaN, 8, 0xE0u, "SignalingNaN")]
    public void IntegersAreConverted(string source, int bits, uint expected, string exceptions)
    {
        M68882Arithmetic arithmetic = new(M68882Rounding.Nearest, M68882Precision.Extended);
        arithmetic.ToInteger(Parse(source), bits).Should().Be(expected);
        arithmetic.Exceptions.Should().Be(Enum.Parse<M68882Exceptions>(exceptions));
    }

    /// <summary>
    ///  Integers from memory are exact.
    /// </summary>
    [TestMethod]
    public void IntegersFromMemoryAreExact()
    {
        foreach (int value in (int[])[0, 1, -1, 127, -32768, int.MaxValue, int.MinValue])
        {
            Format(M68882Arithmetic.FromInteger(value))
                .Should().Be(Format(M68882Arithmetic.FromDouble(BitConverter.DoubleToUInt64Bits(value))));
        }
    }

    /// <summary>
    ///  Single and double precision keep a number that fits, and round one that doesn't.
    /// </summary>
    /// <param name="source">The number.</param>
    /// <param name="single">Its bits in single precision.</param>
    /// <param name="singleExceptions">What went wrong there.</param>
    /// <param name="real">Its bits in double precision.</param>
    /// <param name="realExceptions">What went wrong there.</param>
    [TestMethod]
    [DataRow("-1.5", 0xBFC00000u, "None", 0xBFF8000000000000ul, "None")]
    [DataRow("-0", 0x80000000u, "None", 0x8000000000000000ul, "None")]
    [DataRow("0.1", 0x3DCCCCCDu, "Inexact", 0x3FB999999999999Aul, "None")]
    [DataRow("1E-40", 0x000116C2u, "Underflow, Inexact", 0x37A16C262777579Cul, "None")]
    [DataRow("1E39", 0x7F800000u, "Overflow, Inexact", 0x48078287F49C4A1Dul, "None")]
    [DataRow("5E-324", 0u, "Underflow, Inexact", 1ul, "Underflow")]
    [DataRow("-inf", 0xFF800000u, "None", 0xFFF0000000000000ul, "None")]
    [DataRow(NaN, 0x7FFFFFFFu, "None", 0x7FFFFFFFFFFFFFFFul, "None")]
    [DataRow(SignalingNaN, 0xFFE00000u, "SignalingNaN", 0xFFFC000000000000ul, "SignalingNaN")]
    public void RealNumbersAreConverted(
        string source,
        uint single,
        string singleExceptions,
        ulong real,
        string realExceptions)
    {
        // The precision of registers doesn't matter in memory.
        M68882Arithmetic arithmetic = new(M68882Rounding.Nearest, M68882Precision.Single);
        arithmetic.ToSingle(Parse(source)).Should().Be(single);
        arithmetic.Exceptions.Should().Be(Enum.Parse<M68882Exceptions>(singleExceptions));
        arithmetic = new(M68882Rounding.Nearest, M68882Precision.Single);
        arithmetic.ToDouble(Parse(source)).Should().Be(real);
        arithmetic.Exceptions.Should().Be(Enum.Parse<M68882Exceptions>(realExceptions));
    }

    /// <summary>
    ///  Single and double precision in memory become the same numbers, and a signaling NaN stays one.
    /// </summary>
    [TestMethod]
    public void RealNumbersFromMemoryAreExact()
    {
        Format(M68882Arithmetic.FromSingle(0xC0490FDB)).Should().Be("C000C90FDB0000000000");
        Format(M68882Arithmetic.FromSingle(0x00000001)).Should().Be("3F6A8000000000000000");
        Format(M68882Arithmetic.FromSingle(0x7FA00000)).Should().Be("7FFFA000000000000000");
        Format(M68882Arithmetic.FromSingle(0xFF800000)).Should().Be("FFFF0000000000000000");
        Format(M68882Arithmetic.FromDouble(0x000FFFFFFFFFFFFF)).Should().Be("3C00FFFFFFFFFFFFF000");
        Format(M68882Arithmetic.FromDouble(0xFFF0000000000001)).Should().Be("FFFF8000000000000800");
    }

    /// <summary>
    ///  Packed decimal numbers are rounded to the number of digits, with the manual's examples of a k-factor (4-67).
    /// </summary>
    /// <param name="source">The number.</param>
    /// <param name="factor">The k-factor.</param>
    /// <param name="expected">The twelve bytes.</param>
    /// <param name="exceptions">What went wrong.</param>
    [TestMethod]
    [DataRow("12345.678765", -5, "000400012345678770000000", "Inexact")]
    [DataRow("12345.678765", -3, "000400012345679000000000", "Inexact")]
    [DataRow("12345.678765", -1, "000400012345700000000000", "Inexact")]
    [DataRow("12345.678765", 0, "000400012346000000000000", "Inexact")]
    [DataRow("12345.678765", 1, "000400010000000000000000", "Inexact")]
    [DataRow("12345.678765", 3, "000400012300000000000000", "Inexact")]
    [DataRow("12345.678765", 5, "000400012346000000000000", "Inexact")]
    [DataRow("-0.001953125", 17, "C00300019531250000000000", "None")]
    [DataRow("-0.001953125", 18, "C00300019531250000000000", "OperandError")]
    [DataRow("9.96", -1, "000100010000000000000000", "Inexact")]
    [DataRow("0.001", 0, "400300010000000000000000", "Inexact")]
    [DataRow("-0", 5, "800000000000000000000000", "None")]
    [DataRow("-inf", 18, "FFFF00000000000000000000", "OperandError")]
    [DataRow("-inf", 5, "FFFF00000000000000000000", "None")]
    [DataRow(NaN, 5, "7FFF0000FFFFFFFFFFFFFFFF", "None")]
    [DataRow(SignalingNaN, 5, "FFFF0000E000000000000001", "SignalingNaN")]
    [DataRow(Largest, 3, "093240011900000000000000", "OperandError, Inexact")]
    public void PackedNumbersAreWritten(string source, int factor, string expected, string exceptions)
    {
        M68882Arithmetic arithmetic = new(M68882Rounding.Nearest, M68882Precision.Extended);
        (uint high, ulong fraction) = arithmetic.ToPacked(Parse(source), factor);
        $"{high:X8}{fraction:X16}".Should().Be(expected);
        arithmetic.Exceptions.Should().Be(Enum.Parse<M68882Exceptions>(exceptions));
    }

    /// <summary>
    ///  Packed decimal numbers from memory are rounded to extended precision, which has an exception of its own.
    /// </summary>
    /// <param name="high">The signs, the exponent and the first digit.</param>
    /// <param name="fraction">The other digits.</param>
    /// <param name="expected">The number.</param>
    /// <param name="exceptions">What went wrong.</param>
    [TestMethod]
    [DataRow(0x00040001u, 0x2345678765000000ul, "400CC0E6B70E2C12AD82", "InexactDecimal")]
    [DataRow(0x80010001u, 0x2500000000000000ul, "-12.5", "None")]
    [DataRow(0x40010001u, 0ul, "3FFBCCCCCCCCCCCCCCCD", "InexactDecimal")]
    [DataRow(0x09990009u, 0x9999999999999999ul, "4CF8F38DB1F9DD3DAB56", "InexactDecimal")]
    [DataRow(0xC9990000u, 0ul, "-0", "None")]
    [DataRow(0xFFFF0000u, 0ul, "-inf", "None")]
    [DataRow(0x7FFF0000u, 0xA000000000000001ul, "7FFFA000000000000001", "None")]
    public void PackedNumbersAreRead(uint high, ulong fraction, string expected, string exceptions)
    {
        M68882Arithmetic arithmetic = new(M68882Rounding.Nearest, M68882Precision.Single);
        Format(arithmetic.FromPacked(high, fraction)).Should().Be(Format(Parse(expected)));
        arithmetic.Exceptions.Should().Be(Enum.Parse<M68882Exceptions>(exceptions));
    }
}
