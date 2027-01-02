// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

public sealed partial class M68882
{
    // The extension fields of some operations (table 4-13). Those of M68882Function have names there.
    private const uint Move = 0x00;
    private const uint Integer = 0x01;
    private const uint IntegerTowardZero = 0x03;
    private const uint SquareRoot = 0x04;
    private const uint Absolute = 0x18;
    private const uint Negate = 0x1A;
    private const uint GetExponent = 0x1E;
    private const uint GetMantissa = 0x1F;
    private const uint Divide = 0x20;
    private const uint Modulo = 0x21;
    private const uint Add = 0x22;
    private const uint Multiply = 0x23;
    private const uint SingleDivide = 0x24;
    private const uint Remainder = 0x25;
    private const uint Scale = 0x26;
    private const uint SingleMultiply = 0x27;
    private const uint Subtract = 0x28;
    private const uint SineAndCosine = 0x30;
    private const uint Compare = 0x38;
    private const uint Test = 0x3A;

    /// <summary>
    ///  Gets the operation that a command word names.
    /// </summary>
    /// <param name="command">The command word.</param>
    /// <returns>
    ///  Its extension field. One that repeats another instruction becomes that one's. The manual doesn't say which one
    ///  that is; here it is the one before.
    /// </returns>
    internal static uint GetOperation(uint command) => (command & 0x3F) switch
    {
        0x05 => SquareRoot,
        0x07 => (uint)M68882Function.NaturalLogarithmOfNext,
        0x0B => (uint)M68882Function.ArcTangent,
        0x13 => (uint)M68882Function.PowerOfTen,
        0x17 => (uint)M68882Function.BinaryLogarithm,
        0x1B => Negate,
        >= 0x29 and <= 0x2F => Subtract,
        >= 0x30 and <= 0x37 => SineAndCosine,
        0x39 => Compare,
        >= 0x3B => Test,
        uint operation => operation
    };

    /// <summary>
    ///  Gets whether an operation uses the destination's number too.
    /// </summary>
    /// <param name="operation">The operation.</param>
    /// <returns>Whether it has two operands.</returns>
    internal static bool HasTwoOperands(uint operation) => operation is (>= Divide and <= Subtract) or Compare;

    /// <summary>
    ///  Gets the data registers that an operation puts a result in.
    /// </summary>
    /// <param name="command">The command word.</param>
    /// <returns>A bit for each.</returns>
    internal static uint GetResults(uint command)
    {
        uint result = 1u << (int)((command >> 7) & 7);
        return GetOperation(command) switch
        {
            SineAndCosine => result | (1u << (int)(command & 7)),
            Compare or Test => 0,
            _ => result
        };
    }

    /// <summary>
    ///  Calculates from two data registers.
    /// </summary>
    /// <param name="command">The command word.</param>
    /// <param name="address">The instruction's address.</param>
    internal void Operate(uint command, uint address)
    {
        M68882Arithmetic arithmetic = CreateArithmetic(GetOperation(command));
        Operate(ref arithmetic, command, _registers[(int)(command >> 10) & 7], address);
    }

    /// <summary>
    ///  Calculates from an operand in memory or a register of the processor, and a data register.
    /// </summary>
    /// <param name="command">The command word.</param>
    /// <param name="address">The instruction's address.</param>
    /// <param name="first">The operand's first longword, or a byte or a word in the low bits.</param>
    /// <param name="second">The second longword, if it has one.</param>
    /// <param name="third">The third longword, if it has one.</param>
    internal void Operate(uint command, uint address, uint first, uint second, uint third)
    {
        M68882Arithmetic arithmetic = CreateArithmetic(GetOperation(command));
        ulong low = ((ulong)second << 32) | third;
        M68882Extended source = (M68882Format)((command >> 10) & 7) switch
        {
            M68882Format.Long => M68882Arithmetic.FromInteger((int)first),
            M68882Format.Word => M68882Arithmetic.FromInteger((short)first),
            M68882Format.Byte => M68882Arithmetic.FromInteger((sbyte)first),
            M68882Format.Single => M68882Arithmetic.FromSingle(first),
            M68882Format.Double => M68882Arithmetic.FromDouble(((ulong)first << 32) | second),
            M68882Format.Packed => arithmetic.FromPacked(first, low),
            _ => new((ushort)(first >> 16), low)
        };

        Operate(ref arithmetic, command, source, address);
    }

    /// <summary>
    ///  Puts a number of the constant ROM in a data register, FMOVECR.
    /// </summary>
    /// <param name="command">The command word.</param>
    /// <param name="address">The instruction's address.</param>
    internal void LoadConstant(uint command, uint address)
    {
        M68882Arithmetic arithmetic = CreateArithmetic(Move);
        M68882Extended result = arithmetic.Constant((int)command & 0x7F);
        Finish(ref arithmetic, command, result, source: result, address);
    }

    private M68882Arithmetic CreateArithmetic(uint operation) => new(
        (M68882Rounding)((_control >> 4) & 3),
        operation is SingleMultiply or SingleDivide
            ? M68882Precision.SingleMantissa
            : (M68882Precision)((_control >> 6) & 3));

    private void Operate(ref M68882Arithmetic arithmetic, uint command, M68882Extended source, uint address)
    {
        M68882Extended destination = _registers[(int)(command >> 7) & 7];
        M68882Extended cosine = default;
        uint operation = GetOperation(command);
        M68882Extended result;
        switch (operation)
        {
            case Move:
                result = arithmetic.Move(source);
                break;
            case Integer:
            case IntegerTowardZero:
                result = arithmetic.Integer(source, towardZero: operation == IntegerTowardZero);
                break;
            case SquareRoot:
                result = arithmetic.SquareRoot(source);
                break;
            case Absolute:
                result = arithmetic.Absolute(source);
                break;
            case Negate:
                result = arithmetic.Negate(source);
                break;
            case GetExponent:
                result = arithmetic.GetExponent(source);
                break;
            case GetMantissa:
                result = arithmetic.GetMantissa(source);
                break;
            case Divide:
            case SingleDivide:
                result = arithmetic.Divide(source, destination);
                break;
            case Modulo:
            case Remainder:
                result = arithmetic.Remainder(source, destination, toNearest: operation == Remainder);
                break;
            case Add:
                result = arithmetic.Add(source, destination);
                break;
            case Multiply:
            case SingleMultiply:
                result = arithmetic.Multiply(source, destination);
                break;
            case Scale:
                result = arithmetic.Scale(source, destination);
                break;
            case Subtract:
                result = arithmetic.Subtract(source, destination);
                break;
            case SineAndCosine:
                (result, cosine) = arithmetic.SineAndCosine(source);
                break;
            case Compare:
                result = arithmetic.Compare(source, destination);
                break;
            case Test:
                result = arithmetic.Test(source);
                break;
            default:
                result = arithmetic.Calculate((M68882Function)operation, source);
                break;
        }

        if (!Finish(ref arithmetic, command, result, source, address)) { return; }

        // The quotient is set when the remainder is complete, which one of a NaN never is.
        if (operation is Modulo or Remainder && !result.IsNaN)
        {
            _status = (_status & 0xFF00_FFFF) | ((uint)arithmetic.Quotient << 16);
        }

        // Both results in one register leave the sine there.
        if (operation == SineAndCosine && (command & 7) != ((command >> 7) & 7))
        {
            _registers[(int)command & 7] = cosine;
        }
    }

    // Ends an operation with a result in a register. Returns whether it is there: with some exceptions enabled, the
    // handler puts one there instead.
    private bool Finish(
        ref M68882Arithmetic arithmetic,
        uint command,
        M68882Extended result,
        M68882Extended source,
        uint address)
    {
        const M68882Exceptions NoResult = M68882Exceptions.SignalingNaN
            | M68882Exceptions.OperandError
            | M68882Exceptions.DivideByZero;

        // What the handler gets has the exponent wrapped around by this much (6.1.4 and 6.1.5).
        const int Wrap = 0x6000;
        M68882Exceptions exceptions = arithmetic.Exceptions;
        M68882Extended exceptional = source;
        if ((exceptions & NoResult) == 0)
        {
            if ((exceptions & M68882Exceptions.Overflow) != 0)
            {
                exceptional = arithmetic.GetExceptional(bits: 64, -Wrap);
            }
            else if ((exceptions & M68882Exceptions.Underflow) != 0)
            {
                exceptional = arithmetic.GetExceptional(bits: 64, Wrap);
            }
        }

        Raise(exceptions, exceptional, command, address);
        if ((exceptions & Enabled & NoResult) != 0) { return false; }

        _status = (_status & ~ConditionCodes)
            | (result.IsNegative ? Negative : 0)
            | (result.IsNaN ? NotANumber : result.IsInfinity ? Infinite : result.IsZero ? Zero : 0);

        if (GetOperation(command) is not (Compare or Test) || IsConstant(command))
        {
            _registers[(int)(command >> 7) & 7] = result;
        }

        return true;
    }

    private static bool IsConstant(uint command) => (command & 0xFC00) == 0x5C00;

    // Sets the exception byte, and what follows from it.
    private void Raise(M68882Exceptions exceptions, M68882Extended exceptional, uint command, uint address)
    {
        _isUsed = true;
        _command = command;
        _status = (_status & 0xFFFF_00FF) | ((uint)exceptions << 8);
        Accrue();

        // The processor gives its program counter only if it can be asked for (2.4).
        if ((Enabled & ~M68882Exceptions.UnorderedCondition) != 0) { _instructionAddress = address; }

        _isPending = GetVector() != 0;
        if (_isPending) { _exceptional = exceptional; }
    }

    /// <summary>
    ///  Converts a data register's number for FMOVE to store. Changes nothing until <see cref="FinishStore"/>.
    /// </summary>
    /// <param name="command">The command word.</param>
    /// <param name="factor">A packed number's k-factor.</param>
    /// <returns>The number.</returns>
    internal M68882Result Convert(uint command, int factor)
    {
        M68882Arithmetic arithmetic = CreateArithmetic(Move);
        M68882Extended source = _registers[(int)(command >> 7) & 7];
        uint first;
        uint second = 0;
        uint third = 0;
        int bits = 64;
        switch ((M68882Format)((command >> 10) & 7))
        {
            case M68882Format.Long:
                first = arithmetic.ToInteger(source, bits: 32);
                break;
            case M68882Format.Word:
                first = arithmetic.ToInteger(source, bits: 16);
                break;
            case M68882Format.Byte:
                first = arithmetic.ToInteger(source, bits: 8);
                break;
            case M68882Format.Single:
                first = arithmetic.ToSingle(source);
                bits = 24;
                break;
            case M68882Format.Double:
            {
                ulong value = arithmetic.ToDouble(source);
                first = (uint)(value >> 32);
                second = (uint)value;
                bits = 53;
                break;
            }

            case M68882Format.Extended:
            {
                M68882Extended value = arithmetic.ToExtended(source);
                first = GetLong(value, part: 0);
                second = GetLong(value, part: 1);
                third = GetLong(value, part: 2);
                break;
            }

            default:
            {
                (first, ulong fraction) = arithmetic.ToPacked(source, factor);
                second = (uint)(fraction >> 32);
                third = (uint)fraction;
                break;
            }
        }

        const M68882Exceptions OutOfRange = M68882Exceptions.Overflow | M68882Exceptions.Underflow;
        M68882Extended exceptional = (arithmetic.Exceptions & OutOfRange) != 0
            ? arithmetic.GetExceptional(bits, wrap: 0)
            : source;

        return new(first, second, third, arithmetic.Exceptions, exceptional);
    }

    /// <summary>
    ///  Ends an FMOVE that has stored its number.
    /// </summary>
    /// <param name="result">The number.</param>
    /// <param name="command">The command word.</param>
    /// <param name="address">The instruction's address.</param>
    internal void FinishStore(in M68882Result result, uint command, uint address) =>
        Raise(result.Exceptions, result.Exceptional, command, address);
}
