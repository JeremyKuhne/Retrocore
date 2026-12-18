// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers;

namespace Retrocore.Assembler;

/// <summary>
///  Postfix programs recorded while interpreting layout expressions, replayed by later passes and emission.
/// </summary>
/// <remarks>
///  <para>
///   One compilation's programs share a pooled buffer, and each statement keeps only its program's start and
///   length, so recording allocates nothing per expression.
///  </para>
///  <para>
///   Only text that has already been interpreted without error is kept, so a program reports no syntax errors.
///   Operands run in the interpreter's order, and an unresolved symbol suppresses every later binary operation
///   exactly as the interpreter's shared resolution flag does. Value errors such as division by zero therefore
///   surface under the same conditions.
///  </para>
/// </remarks>
internal sealed class ExpressionPrograms
{
    private const int InitialCapacity = 256;

    private const int StackBufferSize = 32;

    private const int IntegerBitCount = sizeof(long) * InstructionEncoding.BitsPerByte;

    private ExpressionOperation[] _operations = [];

    /// <summary>
    ///  Gets the number of recorded steps, which is where the next program starts.
    /// </summary>
    internal int Count { get; private set; }

    /// <summary>
    ///  Tests whether the expression has an explicitly byte-sized result even if its value is not known.
    /// </summary>
    /// <param name="start">The program's first step.</param>
    /// <param name="length">The number of steps in the program.</param>
    /// <returns>Whether the last step extracts a byte.</returns>
    internal bool ProducesByte(int start, int length) =>
        length > 0 && _operations[start + length - 1].Kind is
            ExpressionOperationKind.LowByte or ExpressionOperationKind.HighByte or ExpressionOperationKind.BankByte;

    /// <summary>
    ///  Appends one step to the program being recorded.
    /// </summary>
    /// <param name="operation">The step.</param>
    internal void Add(ExpressionOperation operation)
    {
        if (Count == _operations.Length)
        {
            ExpressionOperation[] larger = ArrayPool<ExpressionOperation>.Shared.Rent(Math.Max(InitialCapacity, Count * 2));
            Array.Copy(_operations, larger, Count);
            Release();
            _operations = larger;
        }

        _operations[Count++] = operation;
    }

    /// <summary>
    ///  Discards steps recorded after the given position, such as a literal that needs no program.
    /// </summary>
    /// <param name="count">The position to rewind to.</param>
    internal void Truncate(int count) => Count = count;

    /// <summary>
    ///  Tests whether an expression reads only literals and proven layout-independent equates.
    /// </summary>
    /// <param name="start">The program's first step.</param>
    /// <param name="length">The program's step count.</param>
    /// <param name="symbols">The constants known independently of layout.</param>
    /// <returns>Whether the value can be used without waiting for layout to settle.</returns>
    internal bool IsLayoutIndependent(int start, int length, AssemblySymbols symbols)
    {
        foreach (ExpressionOperation operation in _operations.AsSpan(start, length))
        {
            if (operation.Kind == ExpressionOperationKind.Address
                || (operation.Kind == ExpressionOperationKind.Symbol && !symbols.IsLayoutConstant((int)operation.Value)))
            {
                return false;
            }
        }

        return true;
    }

    /// <summary>
    ///  Returns the pooled buffer once the compilation no longer replays programs.
    /// </summary>
    internal void Release()
    {
        if (_operations.Length != 0) { ArrayPool<ExpressionOperation>.Shared.Return(_operations); }
        _operations = [];
    }

    /// <summary>
    ///  Replays a program against the current symbol values and location counter.
    /// </summary>
    /// <param name="start">The program's first step.</param>
    /// <param name="length">The program's step count.</param>
    /// <param name="symbols">The currently available symbol values.</param>
    /// <param name="address">The value of the location counter.</param>
    /// <param name="line">The input-model statement index for diagnostics.</param>
    /// <param name="value">The result, meaningful only when every referenced symbol resolved.</param>
    /// <param name="addressKind">The result's address provenance.</param>
    /// <returns>Whether every symbol is currently known.</returns>
    /// <exception cref="AssemblyError">A division by zero or invalid shift count.</exception>
    /// <exception cref="OverflowException">Checked arithmetic overflowed.</exception>
    internal bool TryEvaluate(
        int start,
        int length,
        AssemblySymbols symbols,
        int address,
        int line,
        out long value,
        out ExpressionAddressKind addressKind)
    {
        // A program never holds more values than it has steps.
        Span<long> stack = length <= StackBufferSize ? stackalloc long[StackBufferSize] : new long[length];
        bool banked = symbols.BankPcWidth.HasValue;
        bool nativeBanked = banked && !symbols.Ca65OperandSizes;
        Span<ExpressionAddressKind> kinds = !banked ? []
            : length <= StackBufferSize ? stackalloc ExpressionAddressKind[StackBufferSize] : new ExpressionAddressKind[length];

        Span<bool> resolved = !banked ? [] : length <= StackBufferSize ? stackalloc bool[StackBufferSize] : new bool[length];
        Span<bool> contextual = !nativeBanked ? [] : length <= StackBufferSize ? stackalloc bool[StackBufferSize] : new bool[length];
        int top = 0;
        bool known = true;
        foreach (ExpressionOperation operation in _operations.AsSpan(start, length))
        {
            switch (operation.Kind)
            {
                case ExpressionOperationKind.Constant:
                    if (banked) { kinds[top] = operation.AddressKind; }
                    if (banked) { resolved[top] = true; }
                    if (nativeBanked) { contextual[top] = false; }
                    stack[top++] = operation.Value;
                    break;
                case ExpressionOperationKind.Address:
                    if (banked) { kinds[top] = symbols.LocationKind; }
                    if (banked) { resolved[top] = true; }
                    if (nativeBanked) { contextual[top] = true; }
                    stack[top++] = address;
                    break;
                case ExpressionOperationKind.Symbol:
                    // Zero is a placeholder for an unresolved symbol, as in the interpreter.
                    int id = (int)operation.Value;
                    bool found = symbols.TryGetValue(id, out long symbol);
                    known &= found;
                    if (banked) { kinds[top] = symbols.AddressKind(id); }
                    if (banked) { resolved[top] = found; }
                    if (nativeBanked) { contextual[top] = !symbols.IsLayoutConstant(id); }
                    stack[top++] = symbol;
                    break;
                case ExpressionOperationKind.Negate:
                case ExpressionOperationKind.Complement:
                case ExpressionOperationKind.LowByte:
                case ExpressionOperationKind.HighByte:
                case ExpressionOperationKind.BankByte:
                case ExpressionOperationKind.LogicalNot:
                    if (banked) { kinds[top - 1] = default; }
                    stack[top - 1] = Unary(operation.Kind, stack[top - 1]);
                    break;
                default:
                    long right = stack[--top];
                    bool provisionalLeft = nativeBanked && contextual[top - 1];
                    bool provisionalRight = nativeBanked && contextual[top];
                    bool provisional = provisionalLeft || provisionalRight;
                    if (nativeBanked) { contextual[top - 1] = provisional; }
                    if (banked && (!resolved[top - 1] || !resolved[top] || (!known && provisional)))
                    {
                        kinds[top - 1] = OffsetKind(
                            operation.Kind,
                            kinds[top - 1],
                            kinds[top],
                            resolved[top - 1] && !provisionalLeft ? stack[top - 1] : null,
                            resolved[top] && !provisionalRight ? right : null);

                        resolved[top - 1] = false;
                        stack[top - 1] = 0;
                        break;
                    }

                    if (!banked && !known)
                    {
                        stack[top - 1] = 0;
                        break;
                    }

                    stack[top - 1] = banked
                        ? BankedBinary(operation.Kind, stack[top - 1], right, line, ref kinds[top - 1], kinds[top])
                        : Binary(operation.Kind, stack[top - 1], right, line);

                    break;
            }
        }

        value = stack[0];
        addressKind = banked && (known || kinds[0].Ca65Size != 0) ? kinds[0] : default;
        return known;
    }

    /// <summary>
    ///  Sizes a ca65 address with a known scalar offset, even when its placement is still unresolved.
    /// </summary>
    /// <param name="operation">The binary operator.</param>
    /// <param name="left">The left operand's provenance.</param>
    /// <param name="right">The right operand's provenance.</param>
    /// <param name="leftValue">The left value, if available.</param>
    /// <param name="rightValue">The right value, if available.</param>
    /// <returns>The address kind, or no known declaration size.</returns>
    internal static ExpressionAddressKind OffsetKind(
        ExpressionOperationKind operation,
        ExpressionAddressKind left,
        ExpressionAddressKind right,
        long? leftValue,
        long? rightValue) => operation switch
        {
            ExpressionOperationKind.Add or ExpressionOperationKind.Subtract
                when rightValue is long offset && IsUnsizedOffset(right) && left.Ca65Size != 0 => OffsetSize(left, offset),
            ExpressionOperationKind.Add
                when leftValue is long offset && IsUnsizedOffset(left) && right.Ca65Size != 0 => OffsetSize(right, offset),
            _ => default
        };

    private static bool IsUnsizedOffset(ExpressionAddressKind kind) => kind.BankSize <= 0 && kind.Ca65Size == 0;

    private static ExpressionAddressKind OffsetSize(ExpressionAddressKind address, long offset)
    {
        byte size = offset switch
        {
            >= sbyte.MinValue and <= byte.MaxValue => 1,
            >= short.MinValue and <= ushort.MaxValue => 2,
            _ => 3
        };

        return address with { Ca65Size = Math.Max(address.Ca65Size, size) };
    }

    /// <summary>
    ///  Applies a scalar-producing unary operator.
    /// </summary>
    /// <param name="kind">The operator.</param>
    /// <param name="value">The operand.</param>
    /// <returns>The result.</returns>
    internal static long Unary(ExpressionOperationKind kind, long value) => kind switch
    {
        ExpressionOperationKind.Negate => checked(-value),
        ExpressionOperationKind.Complement => ~value,
        ExpressionOperationKind.LowByte => value & byte.MaxValue,
        ExpressionOperationKind.HighByte => (value >> InstructionEncoding.BitsPerByte) & byte.MaxValue,
        ExpressionOperationKind.BankByte => (value >> (2 * InstructionEncoding.BitsPerByte)) & byte.MaxValue,
        ExpressionOperationKind.LogicalNot => value == 0 ? 1 : 0,
        _ => throw new InvalidOperationException("The recorded step is not a unary operator.")
    };

    /// <summary>
    ///  Applies an operator; only address +/- scalar (or scalar + address) retains the address's arithmetic.
    /// </summary>
    /// <param name="kind">The operator.</param>
    /// <param name="left">The left value.</param>
    /// <param name="right">The right value.</param>
    /// <param name="line">The input-model statement index for diagnostics.</param>
    /// <param name="leftKind">The left operand's address kind, replaced with the result's kind.</param>
    /// <param name="rightKind">The right operand's address kind.</param>
    /// <returns>The result, wrapped only for offsets from placed bank-local addresses.</returns>
    internal static long BankedBinary(
        ExpressionOperationKind kind,
        long left,
        long right,
        int line,
        ref ExpressionAddressKind leftKind,
        ExpressionAddressKind rightKind)
    {
        long value = Binary(kind, left, right, line);
        long basis = left;
        byte ca65Size = OffsetKind(kind, leftKind, rightKind, left, right).Ca65Size;
        int bankSize = leftKind.BankSize;
        if (kind == ExpressionOperationKind.Add && bankSize == 0)
        {
            basis = right;
            bankSize = rightKind.BankSize;
        }
        else if (kind is not (ExpressionOperationKind.Add or ExpressionOperationKind.Subtract)
            || rightKind.BankSize != 0)
        {
            bankSize = 0;
        }

        leftKind = new(bankSize, ca65Size);
        if (bankSize <= 0) { return value; }
        long mask = bankSize - 1L;
        return (basis & ~mask) | (value & mask);
    }

    /// <summary>
    ///  Applies a binary operator with the interpreter's checks.
    /// </summary>
    /// <param name="kind">The operator.</param>
    /// <param name="left">The left operand.</param>
    /// <param name="right">The right operand.</param>
    /// <param name="line">The input-model statement index for diagnostics.</param>
    /// <returns>The result.</returns>
    internal static long Binary(ExpressionOperationKind kind, long left, long right, int line) => kind switch
    {
        ExpressionOperationKind.Add => checked(left + right),
        ExpressionOperationKind.Subtract => checked(left - right),
        ExpressionOperationKind.Multiply => checked(left * right),
        ExpressionOperationKind.Divide => right == 0 ? throw new AssemblyError(line, "Division by zero.") : checked(left / right),
        ExpressionOperationKind.Modulo => right == 0 ? throw new AssemblyError(line, "Division by zero.") : checked(left % right),
        ExpressionOperationKind.LogicalAnd => left != 0 && right != 0 ? 1 : 0,
        ExpressionOperationKind.LogicalOr => left != 0 || right != 0 ? 1 : 0,
        ExpressionOperationKind.LogicalXor => (left != 0) != (right != 0) ? 1 : 0,
        ExpressionOperationKind.ShiftLeft => right is < 0 or >= IntegerBitCount
            ? throw new AssemblyError(line, "Invalid shift count.") : left << (int)right,
        ExpressionOperationKind.ShiftRight => right is < 0 or >= IntegerBitCount
            ? throw new AssemblyError(line, "Invalid shift count.") : left >> (int)right,
        ExpressionOperationKind.And => left & right,
        ExpressionOperationKind.Or => left | right,
        ExpressionOperationKind.Xor => left ^ right,
        ExpressionOperationKind.Equal => left == right ? 1 : 0,
        ExpressionOperationKind.NotEqual => left != right ? 1 : 0,
        ExpressionOperationKind.Less => left < right ? 1 : 0,
        ExpressionOperationKind.Greater => left > right ? 1 : 0,
        ExpressionOperationKind.LessOrEqual => left <= right ? 1 : 0,
        ExpressionOperationKind.GreaterOrEqual => left >= right ? 1 : 0,
        _ => throw new AssemblyError(line, "Unsupported expression operator.")
    };
}
