// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Isa;
using System.Globalization;
using System.Text.RegularExpressions;

namespace Retrocore.Debug;

/// <summary>
///  Evaluates debugger arithmetic, labels, register names, and side-effect-free memory expressions.
/// </summary>
internal sealed partial class ExpressionEvaluator
{
    private readonly IDebugTarget _machine;
    private readonly IDebugProcessor _processor;
    private readonly DebugInfo _symbols;
    private readonly DebugFrame _registers;
    private readonly string[] _tokens;
    private readonly Func<IReadOnlyList<DebugLocal>>? _locals;
    private int _position;

    // The hints file's space names are looked for in: the bank a reference or brackets name, else the frame's own.
    private string _space;

    /// <summary>
    ///  Creates an evaluator.
    /// </summary>
    /// <param name="machine">The stopped machine, whose banks a prefix names and whose CPU <c>cpu:</c> names.</param>
    /// <param name="processor">The processor whose registers, memory and labels the expression reads.</param>
    /// <param name="symbols">The session's debug modules, for labels.</param>
    /// <param name="expression">The expression.</param>
    /// <param name="registers">Optional suspended caller registers.</param>
    /// <param name="bank">The bank a reference named before the expression, whose hint names it reads first.</param>
    /// <param name="locals">Gives the call's local variables: a name is the word there, without a sign.</param>
    internal ExpressionEvaluator(
        IDebugTarget machine,
        IDebugProcessor processor,
        DebugInfo symbols,
        string expression,
        DebugFrame? registers = null,
        DebugMemoryBank? bank = null,
        Func<IReadOnlyList<DebugLocal>>? locals = null)
        : this(machine, processor, symbols, Tokenize(expression), registers, bank, locals)
    {
    }

    /// <summary>
    ///  Creates an evaluator for an expression already split by <see cref="Tokenize(string)"/>, so an expression
    ///  evaluated again and again, such as a breakpoint's condition, is split once.
    /// </summary>
    /// <param name="machine">The stopped machine, whose banks a prefix names and whose CPU <c>cpu:</c> names.</param>
    /// <param name="processor">The processor whose registers, memory and labels the expression reads.</param>
    /// <param name="symbols">The session's debug modules, for labels.</param>
    /// <param name="tokens">The expression's tokens, which the evaluator does not change.</param>
    /// <param name="registers">Optional suspended caller registers.</param>
    /// <param name="bank">The bank a reference named before the expression, whose hint names it reads first.</param>
    /// <param name="locals">Gives the call's local variables: a name is the word there, without a sign.</param>
    internal ExpressionEvaluator(
        IDebugTarget machine,
        IDebugProcessor processor,
        DebugInfo symbols,
        string[] tokens,
        DebugFrame? registers = null,
        DebugMemoryBank? bank = null,
        Func<IReadOnlyList<DebugLocal>>? locals = null)
    {
        _machine = machine;
        _processor = processor;
        _symbols = symbols;
        _registers = registers ?? processor.Frame;
        _space = bank?.Name ?? OwnSpace(processor);
        _tokens = tokens;
        _locals = locals;
    }

    /// <summary>
    ///  Splits an expression into its tokens.
    /// </summary>
    /// <param name="expression">The expression.</param>
    /// <returns>The tokens.</returns>
    /// <exception cref="FormatException">The expression has an invalid token or none.</exception>
    internal static string[] Tokenize(string expression)
    {
        List<string> tokens = [];
        int consumed = 0;
        foreach (Match match in ExpressionTokens().Matches(expression))
        {
            if (match.Index != consumed) { throw new FormatException("Invalid expression token."); }
            tokens.Add(match.Groups[1].Value);
            consumed += match.Length;
        }

        if (expression[consumed..].Trim().Length != 0 || tokens.Count == 0)
        {
            throw new FormatException("Invalid or empty expression.");
        }

        return [.. tokens];
    }

    /// <summary>
    ///  Evaluates the complete expression.
    /// </summary>
    /// <returns>The integer result.</returns>
    internal long Evaluate()
    {
        long value = Parse(minimum: 0);
        return _position != _tokens.Length ? throw new FormatException("Unexpected expression suffix.") : value;
    }

    /// <summary>
    ///  The prefix that names memory as the machine's own CPU maps it now, as no prefix does except in a
    ///  coprocessor's frame, where no prefix is the coprocessor's memory.
    /// </summary>
    internal const string CpuPrefix = "cpu";

    /// <summary>
    ///  Evaluates an address that may name a memory bank first, such as <c>aux:$0400</c>.
    /// </summary>
    /// <param name="bank">The bank it names, or null for memory as the CPU maps it now.</param>
    /// <returns>The address.</returns>
    /// <exception cref="FormatException">The expression or the bank is not valid.</exception>
    internal long EvaluateReference(out DebugMemoryBank? bank) => EvaluateReference(out bank, out _);

    /// <summary>
    ///  Evaluates an address that may name a memory bank first, such as <c>aux:$0400</c>, or the machine's CPU, as
    ///  <c>cpu:$0400</c> does.
    /// </summary>
    /// <param name="bank">The bank it names, or null for memory as a CPU maps it now.</param>
    /// <param name="cpu">Whether it names the machine's own CPU with <c>cpu:</c>.</param>
    /// <returns>The address.</returns>
    /// <exception cref="FormatException">The expression or the bank is not valid.</exception>
    internal long EvaluateReference(out DebugMemoryBank? bank, out bool cpu)
    {
        bank = BankPrefix(out cpu);
        _space = Space(bank, cpu, _space);
        return Evaluate();
    }

    // A coprocessor's memory is its bank's space in the hints file; the machine CPU's is the empty one.
    private static string OwnSpace(IDebugProcessor processor) => processor.Memory is DebugMemoryBank bank ? bank.Name : "";

    private static string Space(DebugMemoryBank? bank, bool cpu, string outer) => bank?.Name ?? (cpu ? "" : outer);

    /// <summary>
    ///  Splits a bank prefix from a memory reference, such as <c>aux</c> from <c>aux:$0400</c>.
    /// </summary>
    /// <param name="machine">The machine, whose banks the prefix names.</param>
    /// <param name="reference">The reference.</param>
    /// <param name="bank">The bank, or null when the reference names none.</param>
    /// <returns>The rest of the reference.</returns>
    /// <exception cref="FormatException">The prefix names no bank of this machine.</exception>
    internal static string SplitBank(IDebugTarget machine, string reference, out DebugMemoryBank? bank)
    {
        bank = null;
        Match match = BankReference().Match(reference);
        if (!match.Success) { return reference; }

        // A memory reference with no bank is already the machine's CPU's.
        if (IsCpu(match.Groups[1].Value)) { return match.Groups[2].Value; }
        bank = FindBank(machine, match.Groups[1].Value);
        return match.Groups[2].Value;
    }

    private static bool IsCpu(string name) => string.Equals(name, CpuPrefix, StringComparison.OrdinalIgnoreCase);

    private DebugMemoryBank? BankPrefix(out bool cpu)
    {
        cpu = false;
        if (_position == _tokens.Length || !_tokens[_position].EndsWith(':')) { return null; }
        string name = _tokens[_position++][..^1];
        if (IsCpu(name))
        {
            cpu = true;
            return null;
        }

        return FindBank(_machine, name);
    }

    private static DebugMemoryBank FindBank(IDebugTarget machine, string name) =>
        machine.Banks.FirstOrDefault(bank => string.Equals(bank.Name, name, StringComparison.OrdinalIgnoreCase))
            ?? throw new FormatException(machine.Banks.Count == 0
                ? $"This machine has no memory banks; '{name}:' names none."
                : $"Unknown memory bank '{name}'; this machine has {string.Join(", ", machine.Banks.Select(bank => bank.Name))}.");

    private byte Peek(DebugMemoryBank? bank, bool cpu, uint address) => bank is null
        ? (cpu ? _machine.Processor : _processor).Peek(address)
        : bank.PeekByte(address) ?? throw new FormatException($"{bank.Label} has no byte at ${address:X4}.");

    private long Parse(int minimum)
    {
        long left = Primary();
        while (_position < _tokens.Length)
        {
            string operation = _tokens[_position];
            int precedence = Precedence(operation);
            if (precedence < minimum) { break; }
            _position++;
            long right = Parse(precedence + 1);
            left = operation switch
            {
                "+" => left + right, "-" => left - right, "*" => left * right,
                "/" => right != 0 ? left / right : throw new DivideByZeroException(),
                "%" => right != 0 ? left % right : throw new DivideByZeroException(),
                "&" => left & right, "|" => left | right, "^" => left ^ right,
                "<<" => left << (int)right, ">>" => left >> (int)right,
                "==" => left == right ? 1 : 0, "!=" => left != right ? 1 : 0,
                "<" => left < right ? 1 : 0, ">" => left > right ? 1 : 0,
                "<=" => left <= right ? 1 : 0, ">=" => left >= right ? 1 : 0,
                "&&" => left != 0 && right != 0 ? 1 : 0, "||" => left != 0 || right != 0 ? 1 : 0,
                _ => throw new FormatException("Unsupported expression operator.")
            };
        }

        return left;
    }

    private long Primary()
    {
        if (_position == _tokens.Length) { throw new FormatException("Missing expression operand."); }
        string token = _tokens[_position++];
        if (token == "(")
        {
            long value = Parse(minimum: 0);
            Expect(")");
            return value;
        }

        if (token == "[")
        {
            DebugMemoryBank? bank = BankPrefix(out bool cpu);
            string outer = _space;
            _space = Space(bank, cpu, outer);
            // A bank has its own addresses, 16-bit in most; memory as a CPU maps it has as many as that CPU's.
            InstructionSet isa = bank?.InstructionSet ?? (cpu ? _machine.Processor : _processor).InstructionSet;
            uint mask = bank is null ? isa.AddressMask : bank.AddressMask;
            long at = Parse(minimum: 0);
            if (at < 0 || at > mask)
            {
                throw new OverflowException($"${at:X} is outside the addresses, $0-${mask:X}.");
            }

            uint address = (uint)at;
            _space = outer;
            Expect("]");
            int size = _position < _tokens.Length ? _tokens[_position] switch { ".w" => 2, ".l" => 4, _ => 1 } : 1;
            if (size > 1) { _position++; }

            // A word or long in its CPU's byte order: low byte first, except on the big-endian ones, such as the
            // 6809, the 68000 and the TMS 9900.
            long value = 0;
            for (int index = 0; index < size; index++)
            {
                long next = Peek(bank, cpu, (address + (uint)index) & mask);
                value = isa.Endianness == Endianness.Big ? (value << 8) | next : value | (next << (8 * index));
            }

            return value;
        }

        if (token.EndsWith(':'))
        {
            throw new FormatException($"A memory bank such as '{token}' goes inside brackets, as [{token}$0400].");
        }

        if (token is "-" or "+" or "~" or "!")
        {
            long value = Primary();
            return token switch { "-" => -value, "+" => value, "~" => ~value, _ => value == 0 ? 1 : 0 };
        }

        if (token.StartsWith('$') || token.StartsWith("0x", StringComparison.OrdinalIgnoreCase))
        {
            return long.Parse(token.AsSpan(token[0] == '$' ? 1 : 2), NumberStyles.HexNumber, CultureInfo.InvariantCulture);
        }

        if (char.IsDigit(token[0])) { return long.Parse(token, CultureInfo.InvariantCulture); }
        return _processor.Registers.Value(_registers, token) ?? Local(token) ?? _symbols.Resolve(token, _processor, _space);
    }

    private long? Local(string name)
    {
        foreach (DebugLocal local in _locals?.Invoke() ?? [])
        {
            if (local.Name == name) { return local.Value; }
        }

        return null;
    }

    private void Expect(string token)
    {
        if (_position == _tokens.Length || _tokens[_position++] != token)
        {
            throw new FormatException($"Expected '{token}'.");
        }
    }

    private static int Precedence(string operation) => operation switch
    {
        "||" => 0, "&&" => 1, "|" => 2, "^" => 3, "&" => 4,
        "==" or "!=" => 5, "<" or ">" or "<=" or ">=" => 6,
        "<<" or ">>" => 7, "+" or "-" => 8, "*" or "/" or "%" => 9, _ => -1
    };

    [GeneratedRegex(@"^\s*([a-zA-Z][a-zA-Z0-9]*):(?!:)(.*)$", RegexOptions.Singleline)]
    private static partial Regex BankReference();

    [GeneratedRegex("""\s*(\$[0-9a-fA-F]+|0x[0-9a-fA-F]+|\d+|[a-zA-Z][a-zA-Z0-9]*:(?!:)|[a-zA-Z_@][\w@]*(?:::[a-zA-Z_@][\w@]*)*|\.[wl]|==|!=|<=|>=|&&|\|\||<<|>>|[+\-*/%&|^!~()<>\[\]])""")]
    private static partial Regex ExpressionTokens();
}
