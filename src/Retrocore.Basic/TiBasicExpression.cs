// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.RegularExpressions;

namespace Retrocore.Basic;

/// <summary>
///  Evaluates a TI BASIC or Extended BASIC expression against a machine's variables, as the debugger's watches,
///  conditions and Debug Console take them.
/// </summary>
/// <remarks>
///  <para>
///   As the console's parser: an operator takes what binds tighter than itself to its right, from ^ by way of * and /,
///   + and -, the six comparisons, which give -1 and 0, to &amp;, the loosest. A sign takes everything tighter than -
///   or, for +, than +: -2^2 is -4. A comparison of strings takes a character above 127 as negative. RND and EOF,
///   which need the machine to run, are refused. Each result is rounded to a number TI BASIC can have, and one too big
///   is the biggest, as after TI BASIC's NUMBER TOO BIG.
///  </para>
///  <para>
///   Extended BASIC's OR, AND, XOR and NOT are between &amp; and the comparisons, in that order, and work on the bits of
///   16-bit integers. Its REC is refused as EOF is.
///  </para>
/// </remarks>
internal sealed partial class TiBasicExpression
{
    private const int MaximumDepth = 32;
    private const int AutomaticSubscript = 10;
    private const int LongestString = 255;
    private const double MostQuadrants = 1E10;

    // The tokens of the operators, which are their precedences too, but for those that share one.
    private const byte Concatenate = 0xB8;
    private const byte Or = 0xBA;
    private const byte And = 0xBB;
    private const byte ExclusiveOr = 0xBC;
    private const byte Not = 0xBD;
    private const byte Equal = 0xBE;
    private const byte Less = 0xBF;
    private const byte Greater = 0xC0;
    private const byte Multiply = 0xC3;
    private const byte Divide = 0xC4;
    private const byte Power = 0xC5;

    // PI as the cartridge has it.
    private const double Pi = 3.14159265359;

    private readonly TiBasicDialect _dialect;
    private readonly BasicVariables _variables;
    private readonly Func<string, (string Parameter, string Body)?>? _functions;
    private readonly Dictionary<string, BasicValue> _bound = [with(StringComparer.Ordinal)];
    private byte[] _tokens = [];
    private int _at;
    private int _depth;

    /// <summary>
    ///  Creates an evaluator.
    /// </summary>
    /// <param name="dialect">The dialect, TI BASIC or Extended BASIC.</param>
    /// <param name="variables">The machine's variables.</param>
    /// <param name="functions">
    ///  Finds a DEF function's parameter, empty for none, and body by its name; null for none.
    /// </param>
    internal TiBasicExpression(
        TiBasicDialect dialect,
        BasicVariables variables,
        Func<string, (string Parameter, string Body)?>? functions)
    {
        _dialect = dialect;
        _variables = variables;
        _functions = functions;
    }

    // The token here, or 0 at the end.
    private byte Token => _at < _tokens.Length ? _tokens[_at] : (byte)0;

    /// <summary>
    ///  Evaluates an expression.
    /// </summary>
    /// <param name="expression">The expression.</param>
    /// <returns>The result.</returns>
    /// <exception cref="FormatException">The expression is not TI BASIC's, or is refused.</exception>
    internal BasicResult Evaluate(string expression)
    {
        (byte[] tokens, int at) = (_tokens, _at);
        if (++_depth > MaximumDepth) { throw new FormatException("MEMORY FULL: the expression is too deep."); }
        try
        {
            // The words of a statement are those of an expression after one that takes one.
            _tokens = _dialect.Tokenize($"PRINT {expression}")[1..];
            _at = 0;
            BasicValue value = Parse(0);

            // A DEF's line can have a remark after it.
            bool ended = _at >= _tokens.Length
                || (_dialect is TiExtendedBasicDialect && Token == TiBasicDialect.TailRemark);

            return ended ? new(value) : throw Incorrect();
        }
        catch (BasicSyntaxException exception)
        {
            throw new FormatException(exception.Message, exception);
        }
        finally
        {
            _depth--;
            (_tokens, _at) = (tokens, at);
        }
    }

    /// <summary>
    ///  Writes a result as STR$ does; a string is quoted, each quotation mark in it doubled.
    /// </summary>
    /// <param name="value">The value.</param>
    /// <returns>The text.</returns>
    internal static string Format(BasicValue value)
    {
        if (value.Text is not { } text) { return TiBasicNumbers.Format(value.Number); }
        StringBuilder builder = new("\"");
        foreach (byte character in text)
        {
            if (character == '"') { builder.Append('"'); }
            BasicText.AppendCharacter(builder, character);
        }

        return builder.Append('"').ToString();
    }

    // PARSE: a value, and the operators after it that bind tighter than a level.
    private BasicValue Parse(byte level)
    {
        BasicValue left = Value();
        while (Token > level && Token is >= Concatenate and <= Power)
        {
            byte operation = Token;
            _at++;
            left = operation switch
            {
                Concatenate => Join(left, Parse(Concatenate)),
                Or => new((short)(Integer(left) | Integer(Parse(Or)))),
                And => new((short)(Integer(left) & Integer(Parse(And)))),
                ExclusiveOr => new((short)(Integer(left) ^ Integer(Parse(ExclusiveOr)))),
                Equal or Less or Greater => Compare(left, operation),
                TiBasicDialect.Plus => Result(Number(left) + Number(Parse(TiBasicDialect.Minus))),
                TiBasicDialect.Minus => Result(Number(left) - Number(Parse(TiBasicDialect.Minus))),
                Multiply => Result(Number(left) * Number(Parse(Divide))),
                Divide => Quotient(Number(left), Number(Parse(Divide))),
                Power => Raise(Number(left), Number(Parse(Power))),
                _ => throw Incorrect()
            };
        }

        return left;
    }

    private BasicValue Value()
    {
        byte token = Token;
        switch (token)
        {
            case TiBasicDialect.Quoted:
                return BasicValue.Of(Text());
            case TiBasicDialect.Unquoted:
                return Converted(Encoding.ASCII.GetString(Text())) is { } number ? new(number) : throw Incorrect();
            case TiBasicDialect.LeftParenthesis:
                _at++;
                BasicValue inner = Parse(TiBasicDialect.LeftParenthesis);
                Expect(TiBasicDialect.RightParenthesis);
                return inner;
            case TiBasicDialect.Minus:
                _at++;

                // 0 has no sign.
                return new(0 - Number(Parse(TiBasicDialect.Minus)));
            case TiBasicDialect.Plus:
                _at++;
                return new(Number(Parse(TiBasicDialect.Plus)));
            case Not when _dialect is TiExtendedBasicDialect:
                _at++;
                return new((short)~Integer(Parse(Not)));
            case 0:
                throw Incorrect();
            case < 0x80:
                return Variable();
        }

        string word = _dialect.Keywords[token - 0x80];
        _at++;
        return Function(word);
    }

    private BasicValue Variable()
    {
        int start = _at;
        while (Token is > 0 and < 0x80) { _at++; }
        string name = Encoding.ASCII.GetString(_tokens, start, _at - start);
        List<BasicValue>? subscripts = Token == TiBasicDialect.LeftParenthesis ? Arguments() : null;
        if (subscripts is null && _bound.TryGetValue(name, out BasicValue bound)) { return bound; }
        if (_variables.Find(name) is { } variable)
        {
            if (variable.Kind == BasicVariableKind.Function) { return Defined(name, subscripts); }
            return subscripts is null ? _variables.Read(variable.Kind, variable.ValueAddress) : throw Conflict(name);
        }

        if (_variables.FindArray(name) is { } array)
        {
            if (subscripts is null) { throw Conflict(name); }
            try
            {
                int[] places = [.. subscripts.Select(Integer)];
                return _variables.Read(array.Kind, array.ElementAddress(places));
            }
            catch (ArgumentOutOfRangeException exception)
            {
                throw new FormatException("BAD SUBSCRIPT.", exception);
            }
        }

        // A name the program doesn't have would be a new variable, or an array for subscripts to 10.
        if (subscripts?.Any(subscript => Integer(subscript) is < 0 or > AutomaticSubscript) == true)
        {
            throw new FormatException("BAD SUBSCRIPT.");
        }

        return name.EndsWith('$') ? BasicValue.Of([]) : new(0);
    }

    // A function of DEF, whose parameter has the argument while its expression is evaluated, and the parameter of one
    // that evaluates it has none. Other names are the symbol table's.
    private BasicValue Defined(string name, List<BasicValue>? arguments)
    {
        if (_functions?.Invoke(name) is not { } function)
        {
            throw new FormatException($"{name} has no DEF in the program.");
        }

        if ((arguments?.Count ?? 0) != (function.Parameter.Length == 0 ? 0 : 1)) { throw Incorrect(); }
        KeyValuePair<string, BasicValue>[] saved = [.. _bound];
        _bound.Clear();
        if (arguments is not null)
        {
            if (arguments[0].IsString != function.Parameter.EndsWith('$')) { throw Mismatch(); }
            _bound[function.Parameter] = arguments[0];
        }

        try
        {
            BasicValue value = Evaluate(function.Body).Value;
            return value.IsString == name.EndsWith('$') ? value : throw Mismatch();
        }
        finally
        {
            _bound.Clear();
            foreach ((string parameter, BasicValue value) in saved) { _bound[parameter] = value; }
        }
    }

    private BasicValue Function(string word)
    {
        if (word == "PI") { return new(Pi); }
        if (word is "RND" or "EOF" or "REC")
        {
            throw new FormatException($"{word} cannot be evaluated without running BASIC.");
        }

        if (Token != TiBasicDialect.LeftParenthesis) { throw Incorrect(); }
        List<BasicValue> arguments = Arguments();
        int count = word switch
        {
            "SEG$" or "POS" => 3,
            "MAX" or "MIN" or "RPT$" => 2,
            _ => 1
        };

        if (arguments.Count != count) { throw Incorrect(); }
        BasicValue first = arguments[0];
        return word switch
        {
            "ABS" => new(Math.Abs(Number(first))),
            "ATN" => Result(Math.Atan(Number(first))),
            "COS" => Result(Math.Cos(Angle(first, Math.PI / 2))),
            "EXP" => Result(Math.Exp(Number(first))),
            "INT" => new(Math.Floor(Number(first))),
            "LOG" => Number(first) > 0 ? Result(Math.Log(Number(first))) : throw BadArgument(),
            "MAX" => new(Math.Max(Number(first), Number(arguments[1]))),
            "MIN" => new(Math.Min(Number(first), Number(arguments[1]))),
            "RPT$" => Repeat(Characters(first), Limited(arguments[1], 0)),
            "SGN" => new(Math.Sign(Number(first))),
            "SIN" => Result(Math.Sin(Angle(first, 0))),
            "SQR" => Number(first) >= 0 ? Result(Math.Sqrt(Number(first))) : throw BadArgument(),
            "TAN" => Result(Math.Tan(Angle(new(Angle(first, 0)), Math.PI / 2))),
            "LEN" => new(Characters(first).Length),
            "ASC" => Characters(first) is [byte character, ..] ? new(character) : throw BadArgument(),
            "CHR$" => BasicValue.Of([(byte)Limited(first, 0)]),
            "STR$" => BasicValue.Of(Encoding.ASCII.GetBytes(TiBasicNumbers.Format(Number(first)))),
            "VAL" => ValueOf(Characters(first)),
            "SEG$" => Part(Characters(first), Limited(arguments[1], 1), Limited(arguments[2], 0)),
            "POS" => new(Position(Characters(first), Characters(arguments[1]), Limited(arguments[2], 1))),
            _ => throw Incorrect()
        };
    }

    // The values in parentheses, with commas between them.
    private List<BasicValue> Arguments()
    {
        List<BasicValue> arguments = [];
        do
        {
            _at++;
            arguments.Add(Parse(TiBasicDialect.LeftParenthesis));
        }
        while (Token == TiBasicDialect.Comma);

        Expect(TiBasicDialect.RightParenthesis);
        return arguments;
    }

    // The text after a token of one, and its length.
    private byte[] Text()
    {
        int start = _at + 2;
        if (start > _tokens.Length || start + _tokens[_at + 1] > _tokens.Length) { throw Incorrect(); }
        _at = start + _tokens[_at + 1];
        return _tokens[start.._at];
    }

    // OperatorLess, whose signs may be two: <>, <=, >=.
    private BasicValue Compare(BasicValue left, byte operation)
    {
        bool less = operation == Less;
        bool greater = operation == Greater;
        bool equal = operation == Equal;
        if (less && Token == Greater)
        {
            greater = true;
            _at++;
        }
        else if (!equal && Token == Equal)
        {
            equal = true;
            _at++;
        }

        BasicValue right = Parse(Greater);
        if (left.IsString != right.IsString) { throw Mismatch(); }
        int order = left.IsString
            ? Order(Characters(left), Characters(right))
            : Number(left).CompareTo(Number(right));

        return new((less && order < 0) || (equal && order == 0) || (greater && order > 0) ? -1 : 0);
    }

    // CompareStrings, whose CB is for signed bytes, the lengths' too.
    private static int Order(byte[] left, byte[] right)
    {
        int count = (sbyte)left.Length < (sbyte)right.Length ? left.Length : right.Length;
        for (int index = 0; index < Math.Min(count, Math.Min(left.Length, right.Length)); index++)
        {
            int order = ((sbyte)left[index]).CompareTo((sbyte)right[index]);
            if (order != 0) { return order; }
        }

        return ((sbyte)left.Length).CompareTo((sbyte)right.Length);
    }

    private static BasicValue Join(BasicValue left, BasicValue right)
    {
        byte[] joined = [.. Characters(left), .. Characters(right)];
        return BasicValue.Of(joined.Length > LongestString ? joined[..LongestString] : joined);
    }

    // RPT$, cut to a string's length as & cuts.
    private static BasicValue Repeat(byte[] text, int count)
    {
        byte[] repeated = new byte[Math.Min(text.Length * count, LongestString)];
        for (int index = 0; index < repeated.Length; index++) { repeated[index] = text[index % text.Length]; }
        return BasicValue.Of(repeated);
    }

    // A division by 0 gives the biggest number, with the dividend's sign.
    private static BasicValue Quotient(double dividend, double divisor)
    {
        if (divisor != 0) { return Result(dividend / divisor); }
        return Result(dividend < 0 ? double.NegativeInfinity : double.PositiveInfinity);
    }

    private static BasicValue Raise(double left, double right)
    {
        double power = Math.Pow(left, right);
        return double.IsNaN(power) ? throw new FormatException("BAD VALUE.") : Result(power);
    }

    // A number as TI BASIC has it, so that .1+.2 is .3.
    private static BasicValue Result(double value) => new(TiBasicNumbers.Rounded(value));

    // VAL, for which a sign or an exponent alone is 0.
    private static BasicValue ValueOf(byte[] text)
    {
        string digits = Encoding.ASCII.GetString(text).Trim(' ');
        if (digits.Length > 0 && NoDigits().IsMatch(digits)) { return new(0); }
        return Converted(digits) is { } number ? new(number) : throw BadArgument();
    }

    // An angle, refused where its quadrant has more than ten digits; COS takes that of a sum, and TAN both.
    private static double Angle(BasicValue value, double added)
    {
        double angle = Number(value);
        return Math.Abs((angle + added) * 2 / Math.PI) < MostQuadrants ? angle : throw BadArgument();
    }

    private static double? Converted(string text) => NumberText().IsMatch(text)
        ? TiBasicNumbers.Parse(text)
        : null;

    private static BasicValue Part(byte[] text, int start, int length) =>
        BasicValue.Of([.. text.Skip(start - 1).Take(length)]);

    // POS: 0 for an empty string or a start past its end; an empty one is found where the search starts.
    private static int Position(byte[] text, byte[] find, int start)
    {
        if (start > text.Length) { return 0; }
        int found = text.AsSpan(start - 1).IndexOf(find);
        return found < 0 ? 0 : found + start;
    }

    private static int Limited(BasicValue value, int least)
    {
        int integer = Integer(value);
        return integer >= least ? integer : throw new FormatException("BAD VALUE.");
    }

    // A number as an integer, a half up.
    private static int Integer(BasicValue value)
    {
        double rounded = Math.Floor(Number(value) + 0.5);
        if (rounded is not (>= short.MinValue and <= short.MaxValue)) { throw new FormatException("BAD VALUE."); }
        return (int)rounded;
    }

    private void Expect(byte token)
    {
        if (Token != token) { throw Incorrect(); }
        _at++;
    }

    private static double Number(BasicValue value) => value.IsString ? throw Mismatch() : value.Number;

    private static byte[] Characters(BasicValue value) => value.Text ?? throw Mismatch();

    private static FormatException Incorrect() => new("INCORRECT STATEMENT.");

    private static FormatException Mismatch() => new("STRING-NUMBER MISMATCH.");

    private static FormatException BadArgument() => new("BAD ARGUMENT.");

    private static FormatException Conflict(string name) => new($"NAME CONFLICT: {name}.");

    [GeneratedRegex(@"^[-+]?(\d+\.?\d*|\.\d+)(E[-+]?\d+)?\z", RegexOptions.CultureInvariant)]
    private static partial Regex NumberText();

    [GeneratedRegex(@"^[-+]?(E[-+]?\d+)?\z", RegexOptions.CultureInvariant)]
    private static partial Regex NoDigits();
}
