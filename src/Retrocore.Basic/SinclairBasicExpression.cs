// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Touki.Text;

namespace Retrocore.Basic;

/// <summary>
///  Evaluates Spectrum BASIC's and ZX81 BASIC's expressions against a machine's variables, as the ROM's <c>Evaluate</c>
///  does.
/// </summary>
/// <remarks>
///  <para>
///   The arithmetic is the ROM's, to the last bit (<see cref="SpectrumNumber"/>). The functions that the ROM works out
///   from a series, from <c>SIN</c> to <c>SQR</c> and <c>^</c> or <c>**</c>, give the nearest number here, which can differ from the
///   ROM's in the last places. A sum of exactly -65536 can come out of the Spectrum's ROM in a form that some of its other
///   operations take for another number, as <c>INT</c> does for -1; here it is always -65536.
///  </para>
///  <para>
///   <c>FN</c> finds its <c>DEF FN</c> in the program, and gives it its arguments without writing them there.
///   <c>RND</c>, <c>INKEY$</c>, <c>IN</c> and <c>USR</c> are refused, as they change the machine or read its devices, and
///   so are <c>POINT</c>, <c>SCREEN$</c> and <c>ATTR</c>.
///  </para>
/// </remarks>
internal sealed class SinclairBasicExpression
{
    private const int MaximumDepth = 32;
    private const string InvalidArgument = "A Invalid argument:";
    private const string OutOfRange = "B Integer out of range:";
    private const string WrongSubscript = "3 Subscript wrong.";
    private const string WrongParameter = "Q Parameter error.";

    // The operators' priorities, as the ROM's table has them, and those of what comes before an operand.
    private const int NotPriority = 4;
    private const int NegatePriority = 9;
    private const int FunctionPriority = 16;

    // The functions of one operand, besides NOT.
    private static readonly HashSet<string> s_functions =
    [
        "CODE", "VAL", "VAL$", "LEN", "SIN", "COS", "TAN", "ASN", "ACS", "ATN", "LN", "EXP", "INT", "SQR", "SGN", "ABS",
        "PEEK", "STR$", "CHR$"
    ];

    private readonly SinclairBasicDialect _dialect;
    private readonly BasicVariables _variables;
    private readonly IBasicMemory _memory;

    // The values in the DEF FNs, by line and place, and the arguments of the FN that is being worked out, with its line.
    private readonly Dictionary<(byte[] Line, int Place), BasicValue> _values = [];
    private List<(string Name, int Place)> _parameters = [];
    private byte[] _parametersLine = [];

    // The program's lines, once an FN has looked for its DEF FN.
    private byte[][]? _lines;
    private byte[] _bytes = [];
    private int _at;
    private int _depth;

    /// <summary>
    ///  Creates an evaluator.
    /// </summary>
    /// <param name="dialect">The dialect.</param>
    /// <param name="variables">The machine's variables.</param>
    /// <param name="memory">The memory, for PEEK and for the program's functions.</param>
    internal SinclairBasicExpression(SinclairBasicDialect dialect, BasicVariables variables, IBasicMemory memory)
    {
        _dialect = dialect;
        _variables = variables;
        _memory = memory;
    }

    /// <summary>
    ///  Evaluates an expression.
    /// </summary>
    /// <param name="expression">The expression.</param>
    /// <returns>The result.</returns>
    /// <exception cref="FormatException">The expression is not the dialect's, or is refused.</exception>
    internal BasicResult Evaluate(string expression)
    {
        try
        {
            return new(Whole(_dialect.Tokenize(expression)));
        }
        catch (OverflowException exception)
        {
            throw new FormatException($"{exception.Message}.", exception);
        }
    }

    /// <summary>
    ///  Writes a result as the dialect prints it; a string is quoted.
    /// </summary>
    /// <param name="dialect">The dialect.</param>
    /// <param name="value">The value.</param>
    /// <returns>The text.</returns>
    internal static string Format(SinclairBasicDialect dialect, BasicValue value)
    {
        if (value.Text is not { } text) { return dialect.FormatNumber(value.Number); }
        StringBuilder builder = new("\"");
        foreach (byte character in text)
        {
            if (character == dialect.QuoteToken) { builder.Append("\"\""); }
            else { dialect.AppendCharacter(builder, character); }
        }

        return builder.Append('"').ToString();
    }

    // Works out a whole text, for the expression, VAL and a function's body, and goes back to the one that has it.
    private BasicValue Whole(byte[] bytes)
    {
        (byte[] saved, int at) = (_bytes, _at);
        (_bytes, _at) = (bytes, 0);
        try
        {
            BasicValue value = Expression(0);
            byte next = Peek();
            return _at >= _bytes.Length || next == SinclairBasicDialect.Enter ? value : throw Error("something is left over");
        }
        finally
        {
            (_bytes, _at) = (saved, at);
        }
    }

    // An expression up to an operator of this priority or a lower one.
    private BasicValue Expression(int priority)
    {
        if (++_depth > MaximumDepth) { throw Error("the expression is nested too deeply"); }
        try
        {
            BasicValue left = Operand();
            while (Operator() is { } operation && operation.Priority > priority)
            {
                _at++;
                left = Apply(operation.Name, left, Expression(operation.Priority));
            }

            return left;
        }
        finally
        {
            _depth--;
        }
    }

    // The operator that comes next, by its character or word, or null.
    private (string Name, int Priority)? Operator()
    {
        byte value = Peek();
        if (value == '^' && !_dialect.HasArrow) { return null; }
        string name = _dialect.Keyword(value) ?? ((char)value).ToString();
        int priority = name switch
        {
            "OR" => 2,
            "AND" => 3,
            "=" or "<" or ">" or "<=" or ">=" or "<>" => 5,
            "+" or "-" => 6,
            "*" or "/" => 8,
            "^" or "**" => 10,
            _ => 0
        };

        return priority == 0 ? null : (name, priority);
    }

    private BasicValue Apply(string operation, BasicValue left, BasicValue right)
    {
        if (left.Text is { } text)
        {
            if (operation == "AND") { return Number(right) == 0 ? BasicValue.Of([]) : left; }
            byte[] other = Text(right);
            if (operation == "+") { return BasicValue.Of([.. text, .. other]); }
            return Compare(operation, _dialect.ToMachineText(text).AsSpan().SequenceCompareTo(_dialect.ToMachineText(other))) ?? throw Error($"{operation} isn't for strings");
        }

        double first = left.Number;
        double second = Number(right);
        SpectrumNumber number = SpectrumNumber.FromDouble(first);
        SpectrumNumber by = SpectrumNumber.FromDouble(second);
        return operation switch
        {
            "OR" => second == 0 ? left : new(1),
            "AND" => second == 0 ? new(0) : left,
            "+" => new((number + by).Value),
            "-" => new((number - by).Value),
            "*" => new((number * by).Value),
            "/" => new((number / by).Value),
            "^" or "**" => Power(first, second),

            // The ROM compares by the sign of the difference.
            _ => Compare(operation, (number - by).Value.CompareTo(0)) ?? throw Error($"{operation} isn't an operator")
        };
    }

    private static BasicValue? Compare(string operation, int order) => operation switch
    {
        "=" => Truth(order == 0),
        "<" => Truth(order < 0),
        ">" => Truth(order > 0),
        "<=" => Truth(order <= 0),
        ">=" => Truth(order >= 0),
        "<>" => Truth(order != 0),
        _ => null
    };

    // The ROM takes the logarithm of the first number, unless it is 0.
    private static BasicValue Power(double number, double power)
    {
        if (number == 0 && power < 0) { throw new OverflowException("6 Number too big"); }
        if (number == 0) { return Truth(power == 0); }
        return Near(Math.Pow(Within(number, number > 0), power));
    }

    // The parts taken from a string in quotes, a variable, an expression in brackets or an FN.
    private BasicValue Parts(BasicValue value)
    {
        while (value.Text is { } text && Peek() == '(') { value = BasicValue.Of(Slice(text)); }
        return value;
    }

    private BasicValue Operand()
    {
        byte value = Peek();
        while (value == '+' && _dialect.HasPlusSign)
        {
            _at++;
            value = Peek();
        }

        if (value == '-')
        {
            _at++;
            return new(-Number(Expression(NegatePriority)));
        }

        if (value == '(')
        {
            _at++;
            BasicValue inner = Expression(0);
            Expect(')');
            return Parts(inner);
        }

        if (value == '"') { return Parts(Quoted()); }
        if (value == '.' || value == _dialect.BinaryToken || char.IsAsciiDigit((char)value))
        {
            // The value comes after the digits.
            _at = Array.IndexOf(_bytes, SinclairBasicDialect.NumberMark, _at);
            if (_at < 0 || _at + SpectrumNumber.Size >= _bytes.Length)
            {
                throw Error("a number has no value");
            }

            SpectrumNumber number = _dialect.ReadNumber(_bytes.AsSpan(_at + 1, SpectrumNumber.Size));
            _at += 1 + SpectrumNumber.Size;
            return new(number.Value);
        }

        if (_dialect.IsLetter(value)) { return Parts(Variable()); }
        if (_dialect.Keyword(value) is not { } word) { throw Error("an operand is missing"); }
        _at++;
        return Function(word);
    }

    private BasicValue Function(string word)
    {
        switch (word)
        {
            case "NOT": return Truth(Number(Expression(NotPriority)) == 0);
            case "PI": return new(SpectrumNumber.FromDouble(Math.PI).Value);
            case "FN": return Parts(UserFunction());
            case "RND" or "INKEY$" or "IN" or "USR" or "POINT" or "SCREEN$" or "ATTR":
                throw new FormatException($"{word} reads or changes the machine, so it is not evaluated here.");
        }

        if (!s_functions.Contains(word))
        {
            throw Error($"{word} is not a function");
        }

        BasicValue argument = Expression(FunctionPriority);
        if (word is "CODE" or "VAL" or "VAL$" or "LEN")
        {
            byte[] text = Text(argument);
            return word switch
            {
                "CODE" => new(text.Length == 0 ? 0 : _dialect.ToMachine(text[0])),
                "LEN" => new(text.Length),
                _ => Value(text, isString: word == "VAL$")
            };
        }

        double number = Number(argument);
        return word switch
        {
            "SIN" => Near(Math.Sin(number)),
            "COS" => Near(Math.Cos(number)),
            "TAN" => Near(Math.Tan(number)),
            "ASN" => Near(Math.Asin(Within(number, number is >= -1 and <= 1))),
            "ACS" => Near(Math.Acos(Within(number, number is >= -1 and <= 1))),
            "ATN" => Near(Math.Atan(number)),
            "LN" => Near(Math.Log(Within(number, number > 0))),
            "EXP" => Near(Math.Exp(number)),
            "INT" => new(Math.Floor(number)),
            "SQR" => Near(Math.Sqrt(Within(number, number >= 0))),
            "SGN" => new(Math.Sign(number)),
            "ABS" => new(Math.Abs(number)),
            "PEEK" => new(_memory.Read(Integer(number, 0xFFFF))),
            "CHR$" => BasicValue.Of([_dialect.FromMachine((byte)Integer(number, 0xFF))]),
            _ => BasicValue.Of(Encoding.ASCII.GetBytes(_dialect.FormatNumber(number)))
        };
    }

    // VAL and VAL$: the text as it is, so that a word in letters is a name.
    private BasicValue Value(byte[] text, bool isString)
    {
        BasicValue result = Whole(_dialect.WithNumbers(text));
        return result.IsString == isString ? result : throw Error(isString ? "VAL$ gives a string" : "VAL gives a number");
    }

    // A string in quotes, in which two stand for one on the Spectrum, and a token does on the ZX81.
    private BasicValue Quoted()
    {
        List<byte> text = [];
        for (_at++; _at < _bytes.Length; _at++)
        {
            if (_bytes[_at] == SinclairBasicDialect.Enter) { break; }
            bool isQuote = _bytes[_at] == '"';
            if (isQuote && !(_dialect.QuoteToken < 0 && _at + 1 < _bytes.Length && _bytes[_at + 1] == '"'))
            {
                _at++;
                return BasicValue.Of([.. text]);
            }

            if (isQuote) { _at++; }
            text.Add(_bytes[_at]);
        }

        throw Error("a string has no quote at its end");
    }

    // A variable, an argument of the function, or an element of an array, whose brackets for a string array can end with
    // a part of the string.
    private BasicValue Variable()
    {
        string name = Name();
        bool bracket = Peek() == '(';

        // A letter with a bracket is always an array.
        if (!bracket || name.EndsWith('$'))
        {
            foreach ((string parameter, int place) in _parameters)
            {
                if (parameter == name) { return _values[(_parametersLine, place)]; }
            }
        }

        if ((bracket || name.EndsWith('$')) && _variables.FindArray(name) is { } array)
        {
            if (!bracket) { throw new FormatException(WrongSubscript); }
            int[] subscripts = new int[array.Dimensions.Count];
            byte next = (byte)',';
            _at++;
            for (int index = 0; index < subscripts.Length; index++)
            {
                if (next != ',') { throw new FormatException(WrongSubscript); }
                subscripts[index] = Integer(Number(Expression(0)), 0xFFFF);
                next = Peek();
                if (subscripts[index] < 1 || subscripts[index] > array.Dimensions[index])
                {
                    throw new FormatException(WrongSubscript);
                }

                _at++;
            }

            BasicValue value = _variables.Read(array.Kind, array.ElementAddress(subscripts));
            if (next == ')') { return value; }
            if (next != ',' || value.Text is not { } text) { throw new FormatException(WrongSubscript); }
            return BasicValue.Of(Part(text));
        }

        return _variables.Find(name) is { } variable && !(bracket && variable.Kind != BasicVariableKind.String)
            ? _variables.Read(variable.Kind, variable.ValueAddress)
            : throw new FormatException($"2 Variable not found: {name}{(bracket ? "(" : "")}.");
    }

    // The name at this place, as the variables have it.
    private string Name()
    {
        using ValueStringBuilder name = new(stackalloc char[64]);
        while (_dialect.IsNameCharacter(Peek())) { name.Append((char)_bytes[_at++]); }
        if (Peek() == '$')
        {
            name.Append('$');
            _at++;
        }

        return _dialect.VariableName(name.ToString());
    }

    private byte[] Slice(byte[] text)
    {
        _at++;
        return Part(text);
    }

    // A part of a string, up to the bracket after it: all of it, a character, or from one TO another.
    private byte[] Part(byte[] text)
    {
        if (Peek() == ')')
        {
            _at++;
            return text;
        }

        int from = 1;
        int to = text.Length;
        bool single = !IsTo();
        if (single)
        {
            from = Integer(Number(Expression(0)), 0xFFFF);
            to = from;
        }

        if (IsTo())
        {
            _at++;
            to = Peek() == ')' ? text.Length : Integer(Number(Expression(0)), 0xFFFF);
        }

        Expect(')');

        // One that ends before it starts is empty, wherever that is.
        if (to < from) { return []; }
        return from < 1 || to > text.Length ? throw new FormatException(WrongSubscript) : text[(from - 1)..to];

        bool IsTo() => _dialect.Keyword(Peek()) == "TO";
    }

    // FN: the value of the DEF FN with this name and type. Each argument goes to its place as soon as it is worked out, so
    // that a call of the same function in a later one changes it, as in the ROM.
    private BasicValue UserFunction()
    {
        string name = Name();
        Expect('(');
        (byte[] line, int definition) = Definition(name) ?? throw new FormatException($"P FN without DEF: {name}.");
        List<(string Name, int Place)> parameters = Parameters(line, definition, out int body);
        for (int index = 0; index < parameters.Count; index++)
        {
            if (index > 0 && !Next(',')) { throw new FormatException(WrongParameter); }
            BasicValue value = Expression(0);
            (string parameter, int place) = parameters[index];
            if (value.IsString != parameter.EndsWith('$')) { throw new FormatException(WrongParameter); }
            _values[(line, place)] = value;
        }

        if (Peek() != ')' && (parameters.Count == 0 || !Next(')'))) { throw new FormatException(WrongParameter); }
        Expect(')');
        (byte[] bytes, int at, List<(string Name, int Place)> own, byte[] ownLine) = (_bytes, _at, _parameters, _parametersLine);
        try
        {
            // The function's own arguments hide those of one that it is in.
            (_bytes, _at, _parameters, _parametersLine) = (line, body, parameters, line);
            return Expression(0);
        }
        finally
        {
            (_bytes, _at, _parameters, _parametersLine) = (bytes, at, own, ownLine);
        }
    }

    // Goes past a comma or bracket between arguments, if it is this one; anything else there is no FN.
    private bool Next(char character)
    {
        byte value = Peek();
        if (value is not ((byte)',' or (byte)')')) { throw Error("')' is missing"); }
        if (value != character) { return false; }
        _at++;
        return true;
    }

    // The arguments that a DEF FN names, with where each has its value, and where its expression is.
    private List<(string Name, int Place)> Parameters(byte[] line, int definition, out int body)
    {
        (byte[] bytes, int at) = (_bytes, _at);
        try
        {
            (_bytes, _at) = (line, definition);
            List<(string, int)> parameters = [];
            Expect('(');
            while (Peek() != ')')
            {
                if (parameters.Count > 0) { Expect(','); }
                string name = Name();
                if (name.Length == 0) { throw Error("an argument has no name"); }
                parameters.Add((name, _at));
                if (Peek() == SinclairBasicDialect.NumberMark) { _at += 1 + SpectrumNumber.Size; }
            }

            _at++;
            Expect('=');
            body = _at;
            return parameters;
        }
        finally
        {
            (_bytes, _at) = (bytes, at);
        }
    }

    // Where the first DEF FN of a function is, after its name.
    private (byte[] Line, int At)? Definition(string name)
    {
        try
        {
            _lines ??= [.. _dialect.Read(_memory).Lines.Select(line => line.Tokens.ToArray())];
        }
        catch (InvalidDataException)
        {
            return null;
        }

        (byte[] bytes, int place) = (_bytes, _at);
        try
        {
            foreach (byte[] line in _lines)
            {
                _bytes = line;
                bool inString = false;
                bool starts = true;
                for (int at = 0; at < _bytes.Length; at += SinclairBasicDialect.LengthAt(_bytes[at]))
                {
                    // The ROM looks where statements start, after a colon in a REM too.
                    if (starts)
                    {
                        at = _dialect.SkipSpaces(_bytes, at);
                        if (at >= _bytes.Length) { break; }
                        _at = at + 1;
                        if (_bytes[at] == _dialect.DefineToken && Name() == name)
                        {
                            return (_bytes, _at);
                        }
                    }

                    byte value = _bytes[at];
                    if (value == '"') { inString = !inString; }
                    starts = !inString && value is ((byte)':' or SpectrumBasicDialect.Then);
                }
            }

            return null;
        }
        finally
        {
            (_bytes, _at) = (bytes, place);
        }
    }

    // The next character that counts, or 0 at the end.
    private byte Peek()
    {
        _at = _dialect.SkipSpaces(_bytes, _at);
        return _at < _bytes.Length ? _bytes[_at] : (byte)0;
    }

    private void Expect(char character)
    {
        if (Peek() != character) { throw Error($"'{character}' is missing"); }
        _at++;
    }

    // A number as the ROM takes one for an address, a character or a place: the nearest whole one.
    private int Integer(double number, int most)
    {
        double whole = (SpectrumNumber.FromDouble(number) + SpectrumNumber.FromDouble(0.5)).Floor().Value;
        return whole >= 0 && whole <= most && (number >= 0 || _dialect.RoundsToZero)
            ? (int)whole
            : throw new FormatException($"{OutOfRange} 0 to {most} is the range.");
    }

    private static double Within(double number, bool isRight) =>
        isRight ? number : throw new FormatException($"{InvalidArgument} the function has no value there.");

    private static BasicValue Near(double value) => new(SpectrumNumber.FromDouble(value).Value);

    private static BasicValue Truth(bool holds) => new(holds ? 1 : 0);

    private double Number(BasicValue value) => value.IsString ? throw Error("a string is not a number") : value.Number;

    private byte[] Text(BasicValue value) => value.Text ?? throw Error("a number is not a string");

    private FormatException Error(string message) => new($"{_dialect.Nonsense} {message}.");
}
