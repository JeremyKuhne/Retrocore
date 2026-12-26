// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Touki.Text;

namespace Retrocore.Basic;

/// <summary>
///  Evaluates Spectrum BASIC's expressions against a machine's variables, as the ROM's <c>Evaluate</c> does.
/// </summary>
/// <remarks>
///  <para>
///   The arithmetic is the ROM's, to the last bit (<see cref="SpectrumNumber"/>). The functions that the ROM works out
///   from a series, from <c>SIN</c> to <c>SQR</c> and <c>^</c>, give the nearest number here, which can differ from the
///   ROM's in the last places.
///  </para>
///  <para>
///   <c>FN</c> finds its <c>DEF FN</c> in the program, and gives it its arguments without writing them there.
///   <c>RND</c>, <c>INKEY$</c>, <c>IN</c> and <c>USR</c> are refused, as they change the machine or read its devices, and
///   so are <c>POINT</c>, <c>SCREEN$</c> and <c>ATTR</c>.
///  </para>
/// </remarks>
internal sealed class SpectrumBasicExpression
{
    private const int MaximumDepth = 32;
    private const string Nonsense = "C Nonsense in BASIC:";
    private const string InvalidArgument = "A Invalid argument:";
    private const string OutOfRange = "B Integer out of range:";
    private const string WrongSubscript = "3 Subscript wrong.";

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

    private readonly BasicVariables _variables;
    private readonly IBasicMemory _memory;

    // The arguments of the FN that is being worked out.
    private Dictionary<string, BasicValue> _arguments = [];
    private byte[] _bytes = [];
    private int _at;
    private int _depth;

    /// <summary>
    ///  Creates an evaluator.
    /// </summary>
    /// <param name="variables">The machine's variables.</param>
    /// <param name="memory">The memory, for PEEK and for the program's functions.</param>
    internal SpectrumBasicExpression(BasicVariables variables, IBasicMemory memory)
    {
        _variables = variables;
        _memory = memory;
    }

    /// <summary>
    ///  Evaluates an expression.
    /// </summary>
    /// <param name="expression">The expression.</param>
    /// <returns>The result.</returns>
    /// <exception cref="FormatException">The expression is not Spectrum BASIC, or is refused.</exception>
    internal BasicResult Evaluate(string expression)
    {
        try
        {
            return new(Whole(SpectrumBasicDialect.Instance.Tokenize(expression)));
        }
        catch (OverflowException exception)
        {
            throw new FormatException($"{exception.Message}.", exception);
        }
    }

    /// <summary>
    ///  Writes a result as Spectrum BASIC prints it; a string is quoted.
    /// </summary>
    /// <param name="value">The value.</param>
    /// <returns>The text.</returns>
    internal static string Format(BasicValue value)
    {
        if (value.Text is not { } text) { return SpectrumNumber.FromDouble(value.Number).ToString(); }
        StringBuilder builder = new("\"");
        foreach (byte character in text) { BasicText.AppendCharacter(builder, character); }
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
            return Peek() is 0 or SpectrumBasicDialect.Enter ? value : throw Error("something is left over");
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
        string name = SpectrumBasicDialect.Instance.Keyword(value) ?? ((char)value).ToString();
        int priority = name switch
        {
            "OR" => 2,
            "AND" => 3,
            "=" or "<" or ">" or "<=" or ">=" or "<>" => 5,
            "+" or "-" => 6,
            "*" or "/" => 8,
            "^" => 10,
            _ => 0
        };

        return priority == 0 ? null : (name, priority);
    }

    private static BasicValue Apply(string operation, BasicValue left, BasicValue right)
    {
        if (left.Text is { } text)
        {
            if (operation == "AND") { return Number(right) == 0 ? BasicValue.Of([]) : left; }
            byte[] other = Text(right);
            if (operation == "+") { return BasicValue.Of([.. text, .. other]); }
            return Compare(operation, text.AsSpan().SequenceCompareTo(other)) ?? throw Error($"{operation} isn't for strings");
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
            "^" => Power(first, second),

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

    // An operand, with the parts taken from it if it is a string.
    private BasicValue Operand()
    {
        BasicValue value = First();
        while (value.Text is { } text && Peek() == '(') { value = BasicValue.Of(Slice(text)); }
        return value;
    }

    private BasicValue First()
    {
        byte value = Peek();
        if (value is (byte)'+')
        {
            _at++;
            return First();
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
            return inner;
        }

        if (value == '"') { return Quoted(); }
        if (value == '.' || value == SpectrumBasicDialect.Binary || char.IsAsciiDigit((char)value))
        {
            // The value comes after the digits.
            _at = Array.IndexOf(_bytes, SpectrumBasicDialect.NumberMark, _at);
            if (_at < 0 || _at + SpectrumNumber.Size >= _bytes.Length)
            {
                throw Error("a number has no value");
            }

            SpectrumNumber number = SpectrumNumber.Read(_bytes.AsSpan(_at + 1, SpectrumNumber.Size));
            _at += 1 + SpectrumNumber.Size;
            return new(number.Value);
        }

        if (char.IsAsciiLetter((char)value)) { return Variable(); }
        if (SpectrumBasicDialect.Instance.Keyword(value) is not { } word) { throw Error("an operand is missing"); }
        _at++;
        return Function(word);
    }

    private BasicValue Function(string word)
    {
        switch (word)
        {
            case "NOT": return Truth(Number(Expression(NotPriority)) == 0);
            case "PI": return new(SpectrumNumber.FromDouble(Math.PI).Value);
            case "FN": return UserFunction();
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
                "CODE" => new(text.Length == 0 ? 0 : text[0]),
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
            "CHR$" => BasicValue.Of([(byte)Integer(number, 0xFF)]),
            _ => BasicValue.Of(Encoding.ASCII.GetBytes(SpectrumNumber.FromDouble(number).ToString()))
        };
    }

    // VAL and VAL$: the text is typed in, with the words in it as tokens.
    private BasicValue Value(byte[] text, bool isString)
    {
        StringBuilder escaped = new();
        foreach (byte value in text)
        {
            if (value < BasicDialect.FirstToken) { BasicText.AppendCharacter(escaped, value); }
            else { BasicText.AppendEscape(escaped, value); }
        }

        BasicValue result = Whole(SpectrumBasicDialect.Instance.Tokenize(escaped.ToString()));
        return result.IsString == isString ? result : throw Error(isString ? "VAL$ gives a string" : "VAL gives a number");
    }

    // A string in quotes, in which two stand for one.
    private BasicValue Quoted()
    {
        List<byte> text = [];
        for (_at++; _at < _bytes.Length; _at++)
        {
            bool isQuote = _bytes[_at] == '"';
            if (isQuote && !(_at + 1 < _bytes.Length && _bytes[_at + 1] == '"'))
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
        if (_arguments.TryGetValue(name, out BasicValue argument)) { return argument; }
        bool bracket = Peek() == '(';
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
        while (char.IsAsciiLetterOrDigit((char)Peek())) { name.Append((char)_bytes[_at++]); }
        if (Peek() == '$')
        {
            name.Append('$');
            _at++;
        }

        return BasicVariables.SpectrumName(name.ToString());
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

        bool IsTo() => SpectrumBasicDialect.Instance.Keyword(Peek()) == "TO";
    }

    // FN: the value of the DEF FN with this name and type, with its arguments.
    private BasicValue UserFunction()
    {
        string name = Name();
        List<BasicValue> values = [];
        Expect('(');
        if (Peek() == ')') { _at++; }
        else
        {
            values.Add(Expression(0));
            while (Peek() == ',')
            {
                _at++;
                values.Add(Expression(0));
            }

            Expect(')');
        }

        (byte[] line, int at) = Definition(name) ?? throw new FormatException($"P FN without DEF: {name}.");
        (byte[] bytes, int place, Dictionary<string, BasicValue> arguments) = (_bytes, _at, _arguments);
        try
        {
            (_bytes, _at) = (line, at);
            Dictionary<string, BasicValue> own = [];
            Expect('(');
            while (Peek() != ')')
            {
                if (own.Count > 0) { Expect(','); }
                string argument = Name();
                if (Peek() == SpectrumBasicDialect.NumberMark) { _at += 1 + SpectrumNumber.Size; }
                if (own.Count >= values.Count || values[own.Count].IsString != argument.EndsWith('$') || !own.TryAdd(argument, values[own.Count]))
                {
                    throw new FormatException("Q Parameter error.");
                }
            }

            if (own.Count != values.Count) { throw new FormatException("Q Parameter error."); }
            _at++;
            Expect('=');

            // The function's own arguments hide those of one that it is in.
            _arguments = own;
            return Expression(0);
        }
        finally
        {
            (_bytes, _at, _arguments) = (bytes, place, arguments);
        }
    }

    // Where the first DEF FN of a function is, after its name.
    private (byte[] Line, int At)? Definition(string name)
    {
        BasicProgram program;
        try
        {
            program = SpectrumBasicDialect.Read(_memory);
        }
        catch (InvalidDataException)
        {
            return null;
        }

        (byte[] bytes, int place) = (_bytes, _at);
        try
        {
            foreach (BasicLine line in program.Lines)
            {
                _bytes = line.Tokens.ToArray();
                bool inString = false;
                for (int at = 0; at < _bytes.Length; at += SpectrumBasicDialect.LengthAt(_bytes[at]))
                {
                    byte value = _bytes[at];
                    if (value == '"') { inString = !inString; }
                    if (inString) { continue; }
                    if (value == SpectrumBasicDialect.Instance.RemToken) { break; }
                    if (value != SpectrumBasicDialect.DefineFunction) { continue; }
                    _at = at + 1;
                    if (Name() == name) { return (_bytes, _at); }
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
        _at = SpectrumBasicDialect.SkipSpaces(_bytes, _at);
        return _at < _bytes.Length ? _bytes[_at] : (byte)0;
    }

    private void Expect(char character)
    {
        if (Peek() != character) { throw Error($"'{character}' is missing"); }
        _at++;
    }

    // A number as the ROM takes one for an address, a character or a place: the nearest whole one.
    private static int Integer(double number, int most)
    {
        double whole = Math.Floor(number + 0.5);
        return whole >= 0 && whole <= most
            ? (int)whole
            : throw new FormatException($"{OutOfRange} 0 to {most} is the range.");
    }

    private static double Within(double number, bool isRight) =>
        isRight ? number : throw new FormatException($"{InvalidArgument} the function has no value there.");

    private static BasicValue Near(double value) => new(SpectrumNumber.FromDouble(value).Value);

    private static BasicValue Truth(bool holds) => new(holds ? 1 : 0);

    private static double Number(BasicValue value) => value.IsString ? throw Error("a string is not a number") : value.Number;

    private static byte[] Text(BasicValue value) => value.Text ?? throw Error("a number is not a string");

    private static FormatException Error(string message) => new($"{Nonsense} {message}.");
}
