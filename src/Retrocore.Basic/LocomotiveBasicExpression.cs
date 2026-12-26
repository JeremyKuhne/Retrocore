// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text;

namespace Retrocore.Basic;

/// <summary>
///  Evaluates Locomotive BASIC's expressions against a machine's variables, as the ROM does.
/// </summary>
/// <remarks>
///  <para>
///   Integers are 16 bits and become reals when a result doesn't fit, and the arithmetic on reals is the ROM's, to the
///   last bit (<see cref="LocomotiveNumber"/>). The functions that the ROM works out from a series, from <c>SIN</c> to
///   <c>SQR</c> and <c>^</c>, give the nearest number here, which can differ from the ROM's in the last places. A division
///   by zero and an overflow are errors here; with real numbers a program only prints a message and goes on with
///   the largest number, unless it has <c>ON ERROR GOTO</c>.
///  </para>
///  <para>
///   What changes the machine or reads its devices is refused, as <c>RND</c>, <c>INKEY$</c> and <c>TEST</c> are, and so is
///   <c>DEC$</c>.
///  </para>
/// </remarks>
internal sealed class LocomotiveBasicExpression
{
    private const int MaximumDepth = 32;
    private const int DefaultBound = 10;
    private const byte FirstOperator = 0xEE;
    private const byte Not = 0xFE;
    private const byte MiddleString = 0xAC;
    private const byte ErrorLine = 0xE3;

    private const string Syntax = "2 Syntax error:";
    private const string Improper = "5 Improper argument:";
    private const string TooLarge = "6 Overflow:";
    private const string BadSubscript = "9 Subscript out of range:";
    private const string Mismatch = "13 Type mismatch:";

    // The priorities of what the ROM has no table for: all below, NOT, a comparison and a minus sign.
    private const int NotPriority = 0x08;
    private const int ComparisonPriority = 0x0A;
    private const int NegatePriority = 0x14;

    // The functions of one number that give a number.
    private static readonly HashSet<string> s_numeric =
    [
        "ABS", "ATN", "CINT", "COS", "CREAL", "EXP", "FIX", "INT", "LOG", "LOG10", "SGN", "SIN", "SQR", "TAN", "UNT"
    ];

    private readonly LocomotiveBasicDialect _dialect;
    private readonly BasicVariables _variables;
    private readonly IBasicMemory _memory;

    // The arguments of the function that is being worked out.
    private List<(string Name, BasicVariableKind Kind, BasicResult Value)> _arguments = [];
    private byte[] _bytes = [];
    private int _at;
    private int _depth;

    /// <summary>
    ///  Creates an evaluator.
    /// </summary>
    /// <param name="dialect">The interpreter.</param>
    /// <param name="variables">The machine's variables.</param>
    /// <param name="memory">The memory, for PEEK and for the program's functions.</param>
    internal LocomotiveBasicExpression(LocomotiveBasicDialect dialect, BasicVariables variables, IBasicMemory memory)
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
    /// <exception cref="FormatException">The expression is not Locomotive BASIC, or is refused.</exception>
    internal BasicResult Evaluate(string expression)
    {
        try
        {
            return Whole(_dialect.Tokenize(expression), at: 0);
        }
        catch (OverflowException exception)
        {
            throw new FormatException($"{TooLarge} a number is at most 1.70141E+38.", exception);
        }
        catch (DivideByZeroException exception)
        {
            throw new FormatException("11 Division by zero.", exception);
        }
    }

    /// <summary>
    ///  Writes a result as Locomotive BASIC prints it, without the space before a number; a string is quoted.
    /// </summary>
    /// <param name="value">The value.</param>
    /// <returns>The text.</returns>
    internal static string Format(BasicValue value)
    {
        if (value.Text is not { } text) { return LocomotiveNumber.FromDouble(value.Number).ToString(); }
        StringBuilder builder = new("\"");
        foreach (byte character in text) { BasicText.AppendCharacter(builder, character); }
        return builder.Append('"').ToString();
    }

    // Works out a text from a place to its end, and goes back to the one that has it.
    private BasicResult Whole(byte[] bytes, int at)
    {
        (byte[] savedBytes, int savedAt) = (_bytes, _at);
        (_bytes, _at) = (bytes, at);
        try
        {
            BasicResult result = Expression(0);
            return Peek() is 0 or LocomotiveBasicDialect.Separator
                ? result
                : throw new FormatException($"{Syntax} something is left over.");
        }
        finally
        {
            (_bytes, _at) = (savedBytes, savedAt);
        }
    }

    // An expression up to an operator of this priority or a lower one.
    private BasicResult Expression(int priority)
    {
        if (++_depth > MaximumDepth)
        {
            throw new FormatException("7 Memory full: the expression is nested too deeply.");
        }

        try
        {
            BasicResult left = Operand();
            while (Peek() is >= FirstOperator and < Not and byte operation && Priority(operation) > priority)
            {
                _at++;
                left = Apply(operation, left, Expression(Priority(operation)));
            }

            return left;
        }
        finally
        {
            _depth--;
        }
    }

    // The operators are in the order of their tokens: the comparisons, + - * / ^ \ AND MOD OR XOR.
    private static int Priority(byte operation) => operation switch
    {
        < 0xF4 => ComparisonPriority,
        0xF4 or 0xF5 => 0x0C,
        0xF6 or 0xF7 => 0x12,
        0xF8 => 0x16,
        0xF9 => 0x10,
        0xFA => 0x06,
        0xFB => 0x0E,
        0xFC => 0x04,
        _ => 0x02
    };

    private static BasicResult Apply(byte operation, BasicResult left, BasicResult right)
    {
        if (left.Value.Text is { } text && operation <= 0xF4)
        {
            byte[] other = Text(right);
            if (operation < 0xF4) { return Compare(operation, text.AsSpan().SequenceCompareTo(other)); }
            return text.Length + other.Length > byte.MaxValue
                ? throw new FormatException("15 String too long: a string holds at most 255 characters.")
                : new(BasicValue.Of([.. text, .. other]));
        }

        double first = Number(left);
        double second = Number(right);
        bool integers = left.Integer && right.Integer;
        switch (operation)
        {
            case 0xF4 when integers: return Whole(first + second);
            case 0xF5 when integers: return Whole(first - second);
            case 0xF6 when integers: return Whole(first * second);
            case 0xF4: return Real(LocomotiveNumber.FromDouble(first) + LocomotiveNumber.FromDouble(second));
            case 0xF5: return Real(LocomotiveNumber.FromDouble(first) - LocomotiveNumber.FromDouble(second));
            case 0xF6: return Real(LocomotiveNumber.FromDouble(first) * LocomotiveNumber.FromDouble(second));
            case 0xF7: return Real(LocomotiveNumber.FromDouble(first) / LocomotiveNumber.FromDouble(second));
            case 0xF8: return Power(first, second);
            case < 0xF4: return Compare(operation, first.CompareTo(second));
        }

        int here = Integer(first);
        int by = Integer(second);
        return operation switch
        {
            0xF9 => by == 0 ? throw new DivideByZeroException() : Whole(here / by),
            0xFB => by == 0 ? throw new DivideByZeroException() : Whole(here % by),
            0xFA => Whole(here & by),
            0xFC => Whole(here | by),
            _ => Whole(here ^ by)
        };
    }

    // The comparisons' tokens, from $EE, have a bit for each order that they hold for: greater, equal and less.
    private static BasicResult Compare(byte operation, int order)
    {
        int holds = operation - (FirstOperator - 1);
        return Truth((holds & (order > 0 ? 1 : order == 0 ? 2 : 4)) != 0);
    }

    private static BasicResult Power(double number, double power)
    {
        if (power == 0) { return Whole(1) with { Integer = false }; }
        if (number == 0) { return power < 0 ? throw new DivideByZeroException() : new(new(0)); }
        return number < 0 && power != Math.Truncate(power)
            ? throw new FormatException($"{Improper} a negative number has no such power.")
            : Near(Math.Pow(number, power));
    }

    private BasicResult Operand()
    {
        byte value = Peek();
        switch (value)
        {
            case 0 or LocomotiveBasicDialect.Separator:
                throw new FormatException("22 Operand missing.");
            case 0xF4:
                _at++;
                return Operand();
            case 0xF5:
                _at++;
                BasicResult negated = Expression(NegatePriority);
                return Of(-Number(negated), negated.Integer);
            case Not:
                _at++;
                return Whole(~Integer(Number(Expression(NotPriority))));
            case (byte)'(':
                return Bracketed();
            case (byte)'"':
                return Quoted();
            case (byte)'@':
                _at++;
                return Address();
            case ErrorLine:
                _at++;
                int line = BasicProgram.Word(_memory, _dialect.Layout.ErrorLine);
                return new(new(line == 0 ? 0 : BasicProgram.Word(_memory, line)));
            case MiddleString:
                _at++;
                return Middle();
            case LocomotiveBasicDialect.FunctionCall:
                _at++;
                return UserFunction();
            case LocomotiveBasicDialect.Function when _at + 1 < _bytes.Length:
                string word = _dialect.Word((LocomotiveBasicDialect.Function << 8) | _bytes[_at + 1]) ?? "";
                _at += 2;
                return Function(word);
            case <= LocomotiveBasicDialect.Untyped:
                return Variable();
            case < 0x20:
                return Constant(value);
            default:
                throw new FormatException($"{Syntax} an operand is missing.");
        }
    }

    // A number, in one of the forms that a line has them in.
    private BasicResult Constant(byte value)
    {
        int at = _at + 1;
        if (value < LocomotiveBasicDialect.ByteNumber)
        {
            _at++;
            return Whole(value - LocomotiveBasicDialect.Zero);
        }

        if (value == LocomotiveBasicDialect.ByteNumber)
        {
            _at += 2;
            return Whole(_bytes[at]);
        }

        if (value == LocomotiveBasicDialect.RealNumber)
        {
            _at += 1 + LocomotiveNumber.Size;
            return Real(LocomotiveNumber.Read(_bytes.AsSpan(at, LocomotiveNumber.Size)));
        }

        _at += 3;
        int word = _bytes[at] | (_bytes[at + 1] << 8);

        // A line's number is a real. Its place, once the program has run, is the byte before the line.
        return value switch
        {
            LocomotiveBasicDialect.LinePlace => new(new(BasicProgram.Word(_memory, word + 3))),
            LocomotiveBasicDialect.LineNumber => new(new(word)),
            _ => Whole((short)word)
        };
    }

    private BasicResult Function(string word)
    {
        switch (word)
        {
            case "PI":
                return Near(Math.PI);
            case "ERR":
                return Whole(_memory.Read(_dialect.Layout.ErrorNumber));
            case "DERR":
                return Whole(_memory.Read(_dialect.Layout.ErrorNumber + 1));
            case "HIMEM":
                return new(new(BasicProgram.Word(_memory, _dialect.Layout.LastByte)));
            case "MIN" or "MAX":
                return Extreme(word == "MAX");
            case "ROUND":
                return Round();
            case "BIN$" or "HEX$":
                return Digits(word == "BIN$" ? 1 : 4);
            case "INSTR":
                return InString();
            case "LEFT$" or "RIGHT$":
                return Side(word == "RIGHT$");
            case "STRING$":
                return Repeated();
        }

        if (word.Length == 0) { throw new FormatException($"{Syntax} an operand is missing."); }
        return Single(word, Argument) is { } result
            ? result
            : throw new FormatException($"{word} reads or changes the machine, so it is not evaluated here.");

        BasicResult Argument() => Peek() == '('
            ? Bracketed()
            : throw new FormatException($"{Syntax} '(' is missing after {word}.");
    }

    // The functions of one argument in brackets, or null for one that isn't evaluated here.
    private BasicResult? Single(string word, Func<BasicResult> argument)
    {
        switch (word)
        {
            case "ASC":
                byte[] first = Text(argument());
                return first.Length == 0 ? throw new FormatException($"{Improper} the string is empty.") : Whole(first[0]);
            case "LEN":
                return Whole(Text(argument()).Length);
            case "VAL":
                return Value(Text(argument()));
            case "LOWER$":
                return Cased(Text(argument()), from: 'A');
            case "UPPER$":
                return Cased(Text(argument()), from: 'a');
            case "CHR$":
                return new(BasicValue.Of([(byte)Byte(argument())]));
            case "SPACE$":
                return new(BasicValue.Of([.. Enumerable.Repeat((byte)' ', Byte(argument()))]));
            case "STR$":
                string text = Format(new(Number(argument())));
                return new(BasicValue.Of(Encoding.ASCII.GetBytes(text[0] == '-' ? text : $" {text}")));
            case "PEEK":
                return Whole(_memory.Read(Unsigned(Number(argument()))));
        }

        if (!s_numeric.Contains(word)) { return null; }
        BasicResult value = argument();
        double number = Number(value);
        return word switch
        {
            "ABS" => Of(Math.Abs(number), value.Integer),
            "SGN" => Whole(Math.Sign(number)),
            "INT" => Whole(Math.Floor(number)),
            "FIX" => Whole(Math.Truncate(number)),
            "CINT" => Whole(Integer(number)),
            "CREAL" => new(new(number)),
            "UNT" => Whole((short)Unsigned(number)),
            "SIN" => Near(Math.Sin(Turned(number))),
            "COS" => Near(Math.Cos(Turned(number))),
            "TAN" => Near(Math.Tan(Turned(number))),
            "ATN" => Near(Math.Atan(number) / Angle),
            "EXP" => Near(Math.Exp(number)),
            "SQR" => Near(Math.Sqrt(Within(number, number >= 0))),
            "LOG" => Near(Math.Log(Positive(number))),
            _ => Near(Math.Log10(Positive(number)))
        };
    }

    // A string with its letters of one case, from this one on, in the other.
    private static BasicResult Cased(byte[] text, char from) => new(BasicValue.Of(
        [.. text.Select(value => value >= from && value < from + 26 ? (byte)(value ^ 0x20) : value)]));

    // What an angle is multiplied by to make it radians.
    private double Angle => _memory.Read(_dialect.Layout.AngleMode) == 0 ? 1 : Math.PI / 180;

    // An angle in radians. The ROM counts its half turns in 16 bits.
    private double Turned(double angle)
    {
        double radians = angle * Angle;
        return Within(radians, Math.Round(Math.Abs(radians / Math.PI)) <= ushort.MaxValue);
    }

    // MIN and MAX: the first of the largest or smallest, which is a real as soon as one before it, or it, is.
    private BasicResult Extreme(bool largest)
    {
        Expect('(');
        BasicResult best = Expression(0);
        while (Next(','))
        {
            BasicResult other = Expression(0);
            bool integer = best.Integer && other.Integer;
            int order = Number(other).CompareTo(Number(best));
            best = (largest ? order > 0 : order < 0) ? other : best;
            best = best with { Integer = integer };
        }

        Expect(')');
        return best;
    }

    // ROUND: to a number of places after the point, or before it if that is negative.
    private BasicResult Round()
    {
        Expect('(');
        BasicResult value = Expression(0);
        double number = Number(value);
        int places = Next(',') ? Integer(Number(Expression(0))) : 0;
        if (places is < -39 or > 39) { throw new FormatException($"{Improper} the places are -39 to 39."); }
        Expect(')');
        if (value.Integer && places >= 0) { return value; }
        LocomotiveNumber scaled;
        try
        {
            scaled = LocomotiveNumber.FromDouble(number).ScaleByTen(places);
        }
        catch (OverflowException)
        {
            return new(new(number));
        }

        // One with more digits than a real holds stays.
        long rounded = Math.Abs(scaled.Value) < uint.MaxValue ? scaled.Rounded() : -1;
        if (rounded < 0) { return value; }
        double result = LocomotiveNumber.FromInteger(number < 0 ? -rounded : rounded).ScaleByTen(-places).Value;
        return value.Integer ? Whole(Integer(result)) : places == 0 ? Whole(result) : new(new(result));
    }

    // BIN$ and HEX$: a digit for each group of bits, with zeros before them up to a width.
    private BasicResult Digits(int bits)
    {
        Expect('(');
        int value = Unsigned(Number(Expression(0)));
        int width = Next(',') ? Byte(Expression(0)) : 0;
        if (width > 16) { throw new FormatException($"{Improper} the width is at most 16."); }
        Expect(')');
        string text = value.ToString(bits == 1 ? "B" : "X", CultureInfo.InvariantCulture).PadLeft(width, '0');
        return new(BasicValue.Of(Encoding.ASCII.GetBytes(text)));
    }

    private BasicResult InString()
    {
        Expect('(');
        BasicResult first = Expression(0);
        int start = 1;
        if (!first.Value.IsString)
        {
            start = Byte(first);
            if (start == 0) { throw new FormatException($"{Improper} a string's first character is 1."); }
            Expect(',');
            first = Expression(0);
        }

        byte[] text = Text(first);
        Expect(',');
        byte[] search = Text(Expression(0));
        Expect(')');
        if (start > text.Length) { return Whole(0); }
        int found = text.AsSpan(start - 1).IndexOf(search);
        return Whole(found < 0 ? 0 : found + start);
    }

    private BasicResult Side(bool right)
    {
        Expect('(');
        byte[] text = Text(Expression(0));
        Expect(',');
        int length = Math.Min(Byte(Expression(0)), text.Length);
        Expect(')');
        return new(BasicValue.Of(right ? text[^length..] : text[..length]));
    }

    private BasicResult Middle()
    {
        Expect('(');
        byte[] text = Text(Expression(0));
        Expect(',');
        int start = Byte(Expression(0));
        if (start == 0) { throw new FormatException($"{Improper} a string's first character is 1."); }
        int length = Next(',') ? Byte(Expression(0)) : byte.MaxValue;
        Expect(')');
        start = Math.Min(start - 1, text.Length);
        return new(BasicValue.Of(text[start..Math.Min(start + length, text.Length)]));
    }

    // STRING$: a number of the same character, given by its code or as a string's first.
    private BasicResult Repeated()
    {
        Expect('(');
        int count = Byte(Expression(0));
        Expect(',');
        BasicResult character = Expression(0);
        Expect(')');
        if (character.Value.Text is { Length: 0 }) { throw new FormatException($"{Improper} the string is empty."); }
        byte value = character.Value.Text is { } text ? text[0] : (byte)Byte(character);
        return new(BasicValue.Of([.. Enumerable.Repeat(value, count)]));
    }

    // VAL: the number that a string starts with. One that starts with something else is 0, unless that is a sign, a point
    // or an &.
    private BasicResult Value(byte[] text)
    {
        int[] units = [.. text.TakeWhile(value => value != 0).Select(value => (int)value)];
        int at = LocomotiveNumber.SkipSpaces(units, 0);
        if (at < units.Length && units[at] == '&')
        {
            byte[] bytes = _dialect.Crunch(units.AsSpan(at)).ToArray();
            return bytes[0] == '&' ? throw NoNumber() : Whole((short)(bytes[1] | (bytes[2] << 8)));
        }

        bool signed = at < units.Length && units[at] is '-' or '+';
        bool negative = signed && units[at] == '-';
        if (signed) { at = LocomotiveNumber.SkipSpaces(units, at + 1); }
        if (at >= units.Length || (units[at] != '.' && units[at] is < '0' or > '9'))
        {
            return signed ? throw NoNumber() : Whole(0);
        }

        int start = at;
        LocomotiveNumber number = LocomotiveNumber.Parse(units, ref at, out bool integer) ?? throw NoNumber();

        // The sign belongs to the number, so -32768 is an integer.
        integer |= negative && number.Value == -short.MinValue && !units.AsSpan(start, at - start).ContainsAny('.', 'e', 'E');
        return Of(negative ? -number.Value : number.Value, integer);

        static FormatException NoNumber() => new($"{Mismatch} the string isn't a number.");
    }

    // The value that @ gives of a variable or an element: where it is.
    private BasicResult Address()
    {
        (string name, BasicVariableKind kind) = Name();
        if (Peek() is (byte)'(' or (byte)'[')
        {
            int[] subscripts = Subscripts();
            return _variables.FindArray(Signed(name, kind)) is { } array
                ? new(new(Element(array, subscripts)))
                : throw new FormatException($"{Improper} BASIC has not made {name} yet.");
        }

        return _variables.Find(Signed(name, kind)) is { } variable
            ? new(new(variable.ValueAddress))
            : throw new FormatException($"{Improper} BASIC has not made {name} yet.");
    }

    // A variable or an element of an array. One that BASIC hasn't made is 0 or empty.
    private BasicResult Variable()
    {
        (string name, BasicVariableKind kind) = Name();
        if (Peek() is (byte)'(' or (byte)'[')
        {
            int[] subscripts = Subscripts();
            if (_variables.FindArray(Signed(name, kind)) is { } array)
            {
                return Read(kind, Element(array, subscripts));
            }

            return subscripts.Any(subscript => subscript > DefaultBound)
                ? throw new FormatException($"{BadSubscript} {name} has no DIM, so its subscripts go to {DefaultBound}.")
                : Missing(kind);
        }

        foreach ((string argument, BasicVariableKind type, BasicResult value) in _arguments)
        {
            if (argument == name && type == kind) { return value; }
        }

        return _variables.Find(Signed(name, kind)) is { } variable ? Read(kind, variable.ValueAddress) : Missing(kind);
    }

    private static BasicResult Missing(BasicVariableKind kind) => kind == BasicVariableKind.String
        ? new(BasicValue.Of([]))
        : new(new(0), Integer: kind == BasicVariableKind.Integer);

    private BasicResult Read(BasicVariableKind kind, int address) =>
        new(_variables.Read(kind, address), Integer: kind == BasicVariableKind.Integer);

    private static int Element(BasicArray array, int[] subscripts)
    {
        try
        {
            return array.ElementAddress(subscripts);
        }
        catch (ArgumentOutOfRangeException exception)
        {
            string bounds = string.Join(',', array.Dimensions.Select(size => size - 1));
            throw new FormatException($"{BadSubscript} {array.Name} goes to {bounds}.", exception);
        }
    }

    // The subscripts, in round or square brackets, or one of each.
    private int[] Subscripts()
    {
        List<int> subscripts = [];
        do
        {
            _at++;
            int subscript = Integer(Number(Expression(0)));
            if (subscript < 0) { throw new FormatException($"{Improper} a subscript is negative."); }
            subscripts.Add(subscript);
        }
        while (Peek() == ',');

        if (Peek() is not ((byte)')' or (byte)']')) { throw new FormatException($"{Syntax} ')' is missing."); }
        _at++;
        return [.. subscripts];
    }

    // The variable at this place: its name in upper case, and its type, which its letter gives if it has no sign.
    private (string Name, BasicVariableKind Kind) Name()
    {
        byte type = Peek();
        if (type is < 2 or > LocomotiveBasicDialect.Untyped)
        {
            throw new FormatException($"{Syntax} a name is missing.");
        }

        LocomotiveElement element = LocomotiveBasicDialect.Elements(_bytes.AsSpan(_at))[0];
        string name = LocomotiveBasicDialect.NameOf(_bytes.AsSpan(_at), element).ToUpperInvariant();
        _at += element.Length;
        return (name, LocomotiveBasicDialect.TypeSign(type) switch
        {
            "%" => BasicVariableKind.Integer,
            "$" => BasicVariableKind.String,
            "!" => BasicVariableKind.Real,

            // A program that has run has the type that its name's letter gave.
            _ => type switch
            {
                0x0B => BasicVariableKind.Integer,
                0x0C => BasicVariableKind.String,
                _ => _variables.LocomotiveDefault(name[0])
            }
        });
    }

    private static string Signed(string name, BasicVariableKind kind) => name + kind switch
    {
        BasicVariableKind.Integer => "%",
        BasicVariableKind.String => "$",
        _ => "!"
    };

    // FN: the expression of the DEF FN with this name and type, with its arguments in place of the variables with their
    // names. Only the function's own arguments are, not those of one that it is in.
    private BasicResult UserFunction()
    {
        (string name, BasicVariableKind kind) = Name();
        int definition = _variables.LocomotiveDefinition(Signed(name, kind));
        if (definition == 0) { throw new FormatException($"18 Unknown user function: no DEF FN has made {name} yet."); }
        byte[] bytes = LineFrom(definition);
        List<(string Name, BasicVariableKind Kind, BasicResult Value)> arguments = [];
        int body = 0;
        if (InDefinition(0, Peek) == '(')
        {
            Expect('(');
            byte next;
            do
            {
                if (arguments.Count > 0) { Expect(','); }
                (string argument, BasicVariableKind type) = InDefinition(body + 1, Name);
                arguments.Add((argument, type, Converted(Expression(0), type)));
                next = InDefinition(body, Peek);
            }
            while (next == ',');

            Expect(')');
            if (next != ')') { throw new FormatException($"{Syntax} the definition of {name} has no ')'."); }
            body++;
        }

        if (InDefinition(body, Peek) != 0xEF)
        {
            throw new FormatException($"{Syntax} the definition of {name} has no '='.");
        }

        List<(string Name, BasicVariableKind Kind, BasicResult Value)> outer = _arguments;
        _arguments = arguments;
        try
        {
            return Converted(Whole(bytes, body + 1), kind);
        }
        finally
        {
            _arguments = outer;
        }

        // Reads something from the definition, and leaves the place after it in body.
        T InDefinition<T>(int at, Func<T> read)
        {
            (byte[] savedBytes, int savedAt) = (_bytes, _at);
            (_bytes, _at) = (bytes, at);
            try
            {
                return read();
            }
            finally
            {
                body = _at;
                (_bytes, _at) = (savedBytes, savedAt);
            }
        }
    }

    // The program's bytes from a place in a line to the zero at its end.
    private byte[] LineFrom(int address)
    {
        (int line, int end) = _dialect.ProgramBounds(_memory);
        while (line < end && BasicProgram.Word(_memory, line) is > 0 and int length)
        {
            if (address > line && address < line + length)
            {
                byte[] bytes = new byte[line + length - 1 - address];
                for (int index = 0; index < bytes.Length; index++) { bytes[index] = _memory.Read(address + index); }
                return bytes;
            }

            line += length;
        }

        throw new FormatException("18 Unknown user function: its DEF FN is not in the program.");
    }

    private static BasicResult Converted(BasicResult result, BasicVariableKind kind) => kind switch
    {
        BasicVariableKind.String => new(BasicValue.Of(Text(result))),
        BasicVariableKind.Integer => Whole(Integer(Number(result))),
        _ => new(new(Number(result)))
    };

    private BasicResult Bracketed()
    {
        Expect('(');
        BasicResult inner = Expression(0);
        Expect(')');
        return inner;
    }

    // A string in quotes; the last can be missing.
    private BasicResult Quoted()
    {
        ReadOnlySpan<byte> rest = _bytes.AsSpan(_at + 1);
        int end = rest.IndexOfAny((byte)'"', (byte)0);
        if (end < 0) { end = rest.Length; }
        _at += 1 + end;
        if (_at < _bytes.Length && _bytes[_at] == '"') { _at++; }
        return new(BasicValue.Of(rest[..end].ToArray()));
    }

    private static byte[] Text(BasicResult result) =>
        result.Value.Text ?? throw new FormatException($"{Mismatch} a string is needed.");

    private static double Number(BasicResult result) =>
        result.Value.IsString ? throw new FormatException($"{Mismatch} a number is needed.") : result.Value.Number;

    // A number as an integer, rounded, a half away from zero.
    private static int Integer(double number)
    {
        double rounded = Math.Round(number, MidpointRounding.AwayFromZero);
        return rounded is >= short.MinValue and <= short.MaxValue
            ? (int)rounded
            : throw new FormatException($"{TooLarge} an integer is -32768 to 32767.");
    }

    // A number as an address: an integer's 16 bits, or a number up to 65535.
    private static int Unsigned(double number)
    {
        double rounded = Math.Round(number, MidpointRounding.AwayFromZero);
        return rounded is >= short.MinValue and <= ushort.MaxValue
            ? (int)rounded & 0xFFFF
            : throw new FormatException($"{TooLarge} an address is -32768 to 65535.");
    }

    private static int Byte(BasicResult result) => Integer(Number(result)) is >= 0 and <= byte.MaxValue and int value
        ? value
        : throw new FormatException($"{Improper} a number from 0 to 255 is needed.");

    private static double Within(double number, bool valid) =>
        valid ? number : throw new FormatException($"{Improper} the function has no value there.");

    // The ROM takes a logarithm that there isn't for one that is too large.
    private static double Positive(double number) => number > 0 ? number : throw new OverflowException();

    // A whole number, which is an integer if it fits one.
    private static BasicResult Whole(double number) => Of(number, integer: true);

    private static BasicResult Of(double number, bool integer) =>
        new(new(number), Integer: integer && number is >= short.MinValue and <= short.MaxValue);

    private static BasicResult Truth(bool value) => Whole(value ? -1 : 0);

    private static BasicResult Real(LocomotiveNumber number) => new(new(number.Value));

    private static BasicResult Near(double number) => Real(LocomotiveNumber.FromDouble(number));

    private bool Next(char character)
    {
        if (Peek() != character) { return false; }
        _at++;
        return true;
    }

    private void Expect(char character)
    {
        if (!Next(character)) { throw new FormatException($"{Syntax} '{character}' is missing."); }
    }

    private byte Peek()
    {
        while (_at < _bytes.Length && _bytes[_at] == ' ') { _at++; }

        return _at < _bytes.Length ? _bytes[_at] : (byte)0;
    }
}
