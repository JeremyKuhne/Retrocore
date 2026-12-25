// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.RegularExpressions;

namespace Retrocore.Basic;

/// <summary>
///  Evaluates BASIC expressions against a machine's variables without running BASIC, so nothing changes: no RND,
///  no I/O, nothing that moves strings or makes variables.
/// </summary>
/// <remarks>
///  <para>
///   The expression is tokenized as the ROM would tokenize it, so reserved words are found where BASIC finds them;
///   a bare name such as <c>SCORE</c> is the variable it names, as a debugger's hover and watch mean it. Operators
///   have BASIC's precedence. True is 1 in AppleSoft and -1 in Level II, whose AND, OR and NOT work on the bits of
///   integers. Variables BASIC has not made yet are zero or empty, as BASIC reads them.
///  </para>
/// </remarks>
public sealed partial class BasicEvaluator
{
    private const int MaximumDepth = 32;
    private const string EmptyAscii = "?ILLEGAL QUANTITY ERROR: ASC of an empty string.";
    private const int AutomaticDimension = 11;

    private static readonly HashSet<string> s_refused =
    [
        "RND", "FRE", "POS", "USR", "INP", "INKEY$", "TIME$", "POINT", "PDL", "SCRN(", "TAB(", "SPC(", "VARPTR", "MEM",
        "ERL", "ERR", "CVI", "CVS", "CVD", "EOF", "LOC", "LOF", "MKI$", "MKS$", "MKD$", "USING",
        "EVAL", "BUTTON", "BOTON"
    ];

    private readonly BasicDialect _dialect;
    private readonly IBasicMemory _memory;
    private readonly BasicVariables _variables;
    private readonly Func<string, (string Parameter, string Body)?>? _functions;
    private readonly Dictionary<string, BasicValue> _bound = [with(StringComparer.Ordinal)];
    private byte[] _bytes = [];
    private int _at;
    private int _depth;

    /// <summary>
    ///  Creates an evaluator.
    /// </summary>
    /// <param name="dialect">The interpreter.</param>
    /// <param name="memory">The memory.</param>
    /// <param name="functions">
    ///  Finds a DEF FN function's parameter and body by name, for FN calls; null for none. Business BASIC's
    ///  are found from their entries instead.
    /// </param>
    public BasicEvaluator(
        BasicDialect dialect,
        IBasicMemory memory,
        Func<string, (string Parameter, string Body)?>? functions = null)
    {
        ArgumentNullException.ThrowIfNull(dialect);
        ArgumentNullException.ThrowIfNull(memory);
        _dialect = dialect;
        _memory = memory;
        _variables = new(dialect, memory);
        _functions = functions;
    }

    private bool LevelTwo => _dialect == BasicDialect.Level2;

    // MBASIC has Level II's types and suffixes, with ^ for powers.
    private bool Mbasic => _dialect == BasicDialect.Mbasic;

    // Altair Extended and Disk BASIC have MBASIC's types, operators and constants, without the dots in names.
    private bool Extended => _dialect is AltairExtendedDialect;

    // The Model 100 has Level II's types and suffixes, MBASIC's operators and ^, and BCD doubles of 14 digits.
    private bool Model100 => _dialect == BasicDialect.Model100;

    // Altair BASIC has only single precision, with no suffix, and in 8K BASIC strings.
    private AltairBasicDialect? Altair => _dialect as AltairBasicDialect;

    // Whether ! and # are suffixes, for single and double precision.
    private bool Typed => LevelTwo || Mbasic || Extended || Model100;

    // Level II, MBASIC, Altair BASIC, Color BASIC and the PET's BASIC take true as -1, and AND, OR and NOT bit by bit on
    // 16-bit integers.
    private bool Bitwise => Typed || _dialect is ColorBasicDialect or PetBasicDialect or AltairBasicDialect;

    private double True => Bitwise ? -1 : 1;

    /// <summary>
    ///  Evaluates an expression.
    /// </summary>
    /// <param name="expression">The expression, as BASIC would take it.</param>
    /// <returns>The result.</returns>
    /// <exception cref="FormatException">
    ///  The expression is not BASIC, or uses what cannot run without BASIC.
    /// </exception>
    public BasicResult Evaluate(string expression)
    {
        ArgumentNullException.ThrowIfNull(expression);
        if (_dialect is IntegerBasicDialect)
        {
            return new IntegerBasicExpression(_variables, _memory).Evaluate(expression);
        }

        if (_dialect == BasicDialect.BusinessBasic)
        {
            return new BusinessBasicExpression(_variables).Evaluate(expression);
        }

        if (_dialect is BbcBasicDialect)
        {
            return new BbcBasicExpression(_variables, _memory, _functions).Evaluate(expression);
        }

        if (_dialect is AtariBasicDialect)
        {
            return new AtariBasicExpression(_variables, _memory).Evaluate(expression);
        }

        if (_dialect is TiBasicDialect tiBasic)
        {
            return new TiBasicExpression(tiBasic, _variables, _functions).Evaluate(expression);
        }

        if (_dialect is Level1Dialect)
        {
            return new Level1BasicExpression(_variables).Evaluate(expression);
        }

        string trimmed = expression.Trim();
        if ((Mbasic ? MbasicBareName() : BareName()).IsMatch(trimmed)) { return Variable(trimmed, subscripts: null); }
        byte[] saved = _bytes;
        int savedAt = _at;
        try
        {
            _bytes = _dialect.Tokenize(expression);
            _at = 0;
            BasicResult result = Or();
            Skip();
            if (_at < _bytes.Length) { throw Syntax($"'{Rest()}' is left over"); }
            return result;
        }
        finally
        {
            _bytes = saved;
            _at = savedAt;
        }
    }

    /// <summary>
    ///  Tests whether a result is true, as IF tests it: not zero, or for a string, not empty.
    /// </summary>
    /// <param name="result">The result.</param>
    /// <returns>Whether it is true.</returns>
    public static bool IsTrue(BasicResult result) =>
        result.Value.IsString ? result.Value.Text?.Length > 0 : result.Value.Number != 0;

    /// <summary>
    ///  Tests whether a result is true as a dialect's IF tests it: BBC BASIC's IF takes a number as a 32-bit integer,
    ///  so 0.5 is false, and takes no string, as TI BASIC's takes none; the others as
    ///  <see cref="IsTrue(BasicResult)"/>.
    /// </summary>
    /// <param name="result">The result.</param>
    /// <param name="dialect">The dialect.</param>
    /// <returns>Whether it is true.</returns>
    /// <exception cref="FormatException">
    ///  BBC BASIC, and the result is a string or too big for an integer; or TI BASIC, and it is a string.
    /// </exception>
    public static bool IsTrue(BasicResult result, BasicDialect dialect)
    {
        ArgumentNullException.ThrowIfNull(dialect);
        if (dialect is TiBasicDialect && result.Value.IsString)
        {
            throw new FormatException("STRING-NUMBER MISMATCH: a condition is a number.");
        }

        if (dialect is not BbcBasicDialect) { return IsTrue(result); }
        if (result.Value.IsString) { throw new FormatException("Type mismatch: a condition is a number."); }
        // An integer is true when not zero; a real is made one first, which refuses one of 2^31 or more in size.
        if (result.Value.Long is long integer) { return integer != 0; }
        double real = result.Value.Number;
        return Math.Abs(real) < BbcBasicExpression.TwoToThe31 ? Math.Truncate(real) != 0 : throw new FormatException("Too big.");
    }

    /// <summary>
    ///  Writes a result as PRINT would, without a positive number's leading space; a string is quoted.
    /// </summary>
    /// <param name="result">The result.</param>
    /// <returns>The text.</returns>
    public string Format(BasicResult result)
    {
        if (_dialect is IntegerBasicDialect) { return IntegerBasicExpression.Format(result.Value); }
        if (_dialect == BasicDialect.BusinessBasic) { return BusinessBasicExpression.Format(result.Value); }
        if (_dialect is AtariBasicDialect) { return AtariBasicExpression.Format(result.Value); }
        if (_dialect is Level1Dialect) { return Level1BasicExpression.Format(result.Value); }
        if (_dialect is TiBasicDialect) { return TiBasicExpression.Format(result.Value); }
        if (result.Value.Text is { } text)
        {
            StringBuilder builder = new("\"");
            foreach (byte value in text) { BasicText.AppendCharacter(builder, value); }
            return builder.Append('"').ToString();
        }

        if (_dialect is BbcBasicDialect) { return BbcBasicExpression.Format(result.Value.Number); }
        int digits = Model100 ? (result.Double ? 14 : 6) : LevelTwo || Mbasic || Extended ? (result.Double ? 16 : 6) : Altair is null ? 9 : 6;

        // 4K BASIC writes a number under .1 with an exponent; the others go down to .01 without one.
        return BasicNumbers.Format(result.Value.Number, digits, Altair is { EightK: false } ? -1 : -2);
    }

    // MBASIC's and the Model 100's logical operators below OR, at their precedences: IMP, then EQV, then XOR.
    private BasicResult Or() => Mbasic || Extended || Model100 ? Imp() : Disjunction();

    private BasicResult Imp()
    {
        BasicResult left = Eqv();
        while (Take("IMP")) { left = Logic(left, Eqv(), (a, b) => ~a | b, (a, b) => !a || b); }
        return left;
    }

    private BasicResult Eqv()
    {
        BasicResult left = Xor();
        while (Take("EQV")) { left = Logic(left, Xor(), (a, b) => ~(a ^ b), (a, b) => a == b); }
        return left;
    }

    private BasicResult Xor()
    {
        BasicResult left = Disjunction();
        while (Take("XOR")) { left = Logic(left, Disjunction(), (a, b) => a ^ b, (a, b) => a != b); }
        return left;
    }

    private BasicResult Disjunction()
    {
        BasicResult left = And();
        while (Take("OR")) { left = Logic(left, And(), (a, b) => a | b, (a, b) => a || b); }
        return left;
    }

    private BasicResult And()
    {
        BasicResult left = Not();
        while (Take("AND")) { left = Logic(left, Not(), (a, b) => a & b, (a, b) => a && b); }
        return left;
    }

    private BasicResult Not()
    {
        if (!Take("NOT")) { return Relation(); }
        double value = Number(Not());
        return new(new(Bitwise ? ~LogicInteger(value) : (value == 0 ? 1 : 0)));
    }

    private BasicResult Relation()
    {
        BasicResult left = Additive();
        while (true)
        {
            bool less = false;
            bool equal = false;
            bool greater = false;
            while (true)
            {
                if (Take("<")) { less = true; }
                else if (Take("=")) { equal = true; }
                else if (Take(">")) { greater = true; }
                else { break; }
            }

            if (!less && !equal && !greater) { return left; }
            BasicResult right = Additive();
            int order = Compare(left, right);
            bool holds = (less && order < 0) || (equal && order == 0) || (greater && order > 0);
            left = new(new(holds ? True : 0));
        }
    }

    private BasicResult Additive()
    {
        BasicResult left = AdditiveOperand();
        while (true)
        {
            if (Take("+"))
            {
                BasicResult right = AdditiveOperand();
                left = left.Value.IsString || right.Value.IsString
                    ? new(BasicValue.Of([.. Text(left), .. Text(right)]))
                    : Arithmetic(Number(left) + Number(right), left, right);
            }
            else if (Take("-"))
            {
                BasicResult right = AdditiveOperand();
                left = Arithmetic(Number(left) - Number(right), left, right);
            }
            else
            {
                return left;
            }
        }
    }

    // MBASIC's and the Model 100's MOD and \ bind between + and *, MOD the looser.
    private BasicResult AdditiveOperand() => Mbasic || Extended || Model100 ? Modulus() : Term();

    private BasicResult Modulus()
    {
        BasicResult left = IntegerQuotient();
        while (Take("MOD"))
        {
            (int dividend, int divisor) = IntegerOperands(left, IntegerQuotient());
            left = new(new(dividend % divisor), Integer: true);
        }

        return left;
    }

    private BasicResult IntegerQuotient()
    {
        BasicResult left = Term();
        while (Take("\\"))
        {
            (int dividend, int divisor) = IntegerOperands(left, Term());
            left = new(new(dividend / divisor), Integer: true);
        }

        return left;
    }

    // MOD's and the backslash's operands, as CINT makes them; a zero divisor is an error.
    private (int Dividend, int Divisor) IntegerOperands(BasicResult left, BasicResult right)
    {
        int divisor = LogicInteger(Number(right));
        return divisor == 0
            ? throw new FormatException("?Division by zero.")
            : (LogicInteger(Number(left)), divisor);
    }

    private BasicResult Term()
    {
        BasicResult left = Unary();
        while (true)
        {
            if (Take("*"))
            {
                BasicResult right = Unary();
                left = Arithmetic(Number(left) * Number(right), left, right);
            }
            else if (Take("/"))
            {
                BasicResult right = Unary();
                double divisor = Number(right);
                if (divisor == 0) { throw new FormatException(Bitwise ? "?/0 ERROR." : "?DIVISION BY ZERO ERROR."); }
                left = Arithmetic(Number(left) / divisor, left, right, integers: false);
            }
            else
            {
                return left;
            }
        }
    }

    // A result of + - * / or ^. The Model 100's math package works in double precision: a single operand is made a
    // double and the result is one, and only an integer by an integer, for + - and *, stays an integer unless it
    // overflows (Math2.asm's single routines widen through CONDS; INTDIV makes / single, so double).
    private BasicResult Arithmetic(double value, BasicResult left, BasicResult right, bool integers = true)
    {
        if (!Model100) { return new(new(value), left.Double || right.Double); }
        return integers && left.Integer && right.Integer && value is >= short.MinValue and <= short.MaxValue
            ? new(new(value), Integer: true)
            : new(new(value), Double: true);
    }

    private BasicResult Unary()
    {
        if (Take("-"))
        {
            BasicResult value = Unary();
            return new(new(-Number(value)), value.Double, value.Integer);
        }

        return Take("+") ? Unary() : Power();
    }

    private BasicResult Power()
    {
        BasicResult left = Primary();
        while (Take(LevelTwo ? "[" : "^"))
        {
            BasicResult right = Unary();
            left = Arithmetic(Math.Pow(Number(left), Number(right)), left, right, integers: false);
        }

        return left;
    }

    private BasicResult Primary()
    {
        Skip();
        if (_at >= _bytes.Length) { throw Syntax("the expression ends early"); }
        byte value = _bytes[_at];
        if (value == '(')
        {
            _at++;
            BasicResult inner = Or();
            Expect(')');
            return inner;
        }

        if (value == '"') { return StringLiteral(); }

        // MBASIC crunches numbers into binary constants, which are read whole.
        if ((Mbasic || Extended) && value < ' ' && MbasicDialect.TryReadConstant(_bytes, ref _at, out double constant, out bool isDouble))
        {
            return new(new(constant), isDouble);
        }

        if (char.IsAsciiDigit((char)value) || value == '.') { return NumberLiteral(); }
        if (_dialect.KeywordAt(_bytes, _at, out int length) is { } word)
        {
            _at += length;
            return word == "FN" ? Function() : Call(_dialect.EnglishWord(word), word);
        }

        if (char.IsAsciiLetter((char)value)) { return Name(); }
        throw Syntax($"'{Rest()}' is not a value");
    }

    private BasicResult StringLiteral()
    {
        _at++;
        int end = Array.IndexOf(_bytes, (byte)'"', _at);
        if (end < 0) { end = _bytes.Length; }
        byte[] text = _bytes[_at..end];
        _at = Math.Min(end + 1, _bytes.Length);
        return new(BasicValue.Of(text));
    }

    private BasicResult NumberLiteral()
    {
        StringBuilder text = new();
        while (_at < _bytes.Length && (char.IsAsciiDigit((char)_bytes[_at]) || _bytes[_at] is (byte)'.' or (byte)' '))
        {
            text.Append((char)_bytes[_at++]);
        }

        bool precise = false;
        if (_at < _bytes.Length && _bytes[_at] is (byte)'E' or (byte)'D')
        {
            precise = _bytes[_at] == 'D';
            int at = _at + 1;
            string sign = "";
            if (at < _bytes.Length && _dialect.Keyword(_bytes[at]) is "+" or "-")
            {
                sign = _dialect.Keyword(_bytes[at]) ?? "";
                at++;
            }

            if (at < _bytes.Length && char.IsAsciiDigit((char)_bytes[at]))
            {
                text.Append('E').Append(sign);
                _at = at;
                int digits = _at;
                while (_at < _bytes.Length && char.IsAsciiDigit((char)_bytes[_at])) { _at++; }
                text.Append(Encoding.ASCII.GetString(_bytes, digits, _at - digits));
            }
        }

        string literal = text.ToString().Replace(" ", "", StringComparison.Ordinal);
        char suffix = '\0';
        if (_at < _bytes.Length && Typed && _bytes[_at] is (byte)'#' or (byte)'!' or (byte)'%')
        {
            suffix = (char)_bytes[_at];
            precise |= suffix == '#';
            _at++;
        }

        if (!BasicNumbers.TryParse(literal, out double number)) { throw Syntax($"'{text}' is not a number"); }
        if (!Model100) { return new(new(number), precise); }

        // The Model 100's FIN makes a whole number in an integer's range an integer, as % does (truncating), and one
        // whose mantissa has seven digits or more a double, as a D exponent or # does. A zero before the point does
        // not count while no other digit has (FINDIG); zeros after the point do.
        bool whole = literal.AsSpan().IndexOfAny('.', 'E') < 0;
        bool integer = suffix == '%' || (suffix == '\0' && !precise && whole && number <= short.MaxValue);
        int mantissa = literal.AsSpan().IndexOfAny('E', 'D') is >= 0 and int end ? end : literal.Length;
        int counted = literal[..mantissa].TrimStart('0').Count(char.IsAsciiDigit);
        precise |= suffix == '\0' && !integer && counted >= 7;
        return new(new(integer ? Math.Truncate(number) : number), precise && !integer, integer);
    }

    // A variable or array element, named as BASIC names it: letters and digits, then a suffix.
    private BasicResult Name()
    {
        string name = Letters();
        if (_at < _bytes.Length && IsSuffix(_bytes[_at])) { name += (char)_bytes[_at++]; }

        List<int>? subscripts = null;
        Skip();
        if (_at < _bytes.Length && _bytes[_at] == '(')
        {
            _at++;
            subscripts = [.. Arguments().Select(argument => (int)Math.Truncate(Number(argument)))];
        }

        return Variable(name, subscripts);
    }

    // Letters and digits, as a name continues, and periods in MBASIC's names.
    private string Letters()
    {
        int start = _at;
        while (_at < _bytes.Length && (char.IsAsciiLetterOrDigit((char)_bytes[_at]) || (Mbasic && _bytes[_at] == '.')))
        {
            _at++;
        }

        return Encoding.ASCII.GetString(_bytes, start, _at - start);
    }

    // A type suffix: $ and %, and on Level II, MBASIC and the Model 100 ! and # too; Altair 8K BASIC has only $, and 4K
    // BASIC none.
    private bool IsSuffix(byte value) => Altair is { } altair
        ? altair.EightK && value == '$'
        : value is (byte)'$' or (byte)'%' || (Typed && value is (byte)'!' or (byte)'#');

    private BasicResult Variable(string name, List<int>? subscripts)
    {
        string key = name.ToUpperInvariant();
        if (subscripts is null && _bound.TryGetValue(key, out BasicValue bound)) { return new(bound); }

        // Commodore BASIC's ST, TI, TI$, DS and DS$, and BASIC 7.0's ER and EL, are the machine's, not the variable
        // table's, as MEM and TIME$ are elsewhere.
        if (subscripts is null && _dialect is PetBasicDialect pet && pet.IsReservedVariable(name))
        {
            throw new FormatException($"{name} cannot be evaluated without running BASIC.");
        }

        if (subscripts is null)
        {
            if (_variables.Find(name) is not { } variable)
            {
                return name.EndsWith('$') ? new(BasicValue.Of([])) : new(new(0));
            }

            return new(
                _variables.Read(variable.Kind, variable.ValueAddress),
                variable.Kind == BasicVariableKind.Double,
                variable.Kind == BasicVariableKind.Integer);
        }

        if (_variables.FindArray(name) is not { } array)
        {
            // BASIC makes an array it has not seen with 11 elements for each subscript.
            if (subscripts.Any(subscript => subscript is < 0 or >= AutomaticDimension))
            {
                throw new FormatException("?BAD SUBSCRIPT ERROR.");
            }

            return name.EndsWith('$') ? new(BasicValue.Of([])) : new(new(0));
        }

        try
        {
            return new(
                _variables.Read(array.Kind, array.ElementAddress(subscripts)),
                array.Kind == BasicVariableKind.Double,
                array.Kind == BasicVariableKind.Integer);
        }
        catch (ArgumentOutOfRangeException exception)
        {
            throw new FormatException(exception.Message.Split(" (")[0], exception);
        }
    }

    // FN name(argument): the DEF FN body with its parameter bound to the argument.
    private BasicResult Function()
    {
        Skip();
        string name = Letters();
        Expect('(');
        BasicResult argument = Or();
        Expect(')');
        if (_functions?.Invoke(name.ToUpperInvariant()) is not { } function)
        {
            throw new FormatException("?UNDEF'D FUNCTION ERROR.");
        }

        if (++_depth > MaximumDepth) { throw new FormatException("?FORMULA TOO COMPLEX ERROR."); }
        string parameter = function.Parameter.ToUpperInvariant();
        bool had = _bound.TryGetValue(parameter, out BasicValue previous);
        _bound[parameter] = argument.Value;
        try
        {
            return Evaluate(function.Body);
        }
        finally
        {
            _depth--;
            if (had) { _bound[parameter] = previous; }
            else { _bound.Remove(parameter); }
        }
    }

    // A function by its English word, and by the dialect's in messages.
    private BasicResult Call(string word, string shown)
    {
        if (s_refused.Contains(word))
        {
            throw new FormatException($"{shown.TrimEnd('(')} cannot be evaluated without running BASIC.");
        }

        Skip();
        if (!word.EndsWith('(')) { Expect('('); }
        List<BasicResult> arguments = Arguments();
        double First() => Number(arguments[0]);
        byte[] Text0() => Text(arguments[0]);
        int Count(int index) => (int)Math.Truncate(Number(arguments[index]));
        return word switch
        {
            "SGN" => Whole(Math.Sign(First())),
            "INT" => Like(arguments[0], Math.Floor(First())),
            "ABS" => Like(arguments[0], Math.Abs(First())),
            "SQR" => Transcendental(Math.Sqrt(First())),
            "LOG" => Transcendental(Math.Log(First())),
            "EXP" => Transcendental(Math.Exp(First())),
            "COS" => Transcendental(Math.Cos(First())),
            "SIN" => Transcendental(Math.Sin(First())),
            "TAN" => Transcendental(Math.Tan(First())),
            "ATN" => Transcendental(Math.Atan(First())),
            "FIX" => Like(arguments[0], Math.Truncate(First())),

            // The Model 100's CINT truncates, as its other conversions to integers do (FN_CINT through FACINT), and Altair
            // Extended BASIC's goes down.
            "CINT" => Whole(ToInteger(Model100
                ? Math.Truncate(First())
                : Extended ? Math.Floor(First()) : Math.Round(First(), MidpointRounding.AwayFromZero))),
            "CSNG" => Numeric(First()),
            "CDBL" => new(new(First()), Double: true),
            "PEEK" => Whole(_memory.Read(Count(0) & 0xFFFF)),
            "LEN" => Whole(Text0().Length),
            "ASC" => Text0() is { Length: > 0 } text ? Whole(text[0]) : throw new FormatException(EmptyAscii),
            "VAL" => Numeric(BasicNumbers.TryParse(Leading(Encoding.ASCII.GetString(Text0())), out double number) ? number : 0),
            "STR$" => new(BasicValue.Of(Encoding.ASCII.GetBytes((First() >= 0 ? " " : "") + Format(arguments[0])))),
            "CHR$" => new(BasicValue.Of([(byte)Count(0)])),
            "LEFT$" => new(BasicValue.Of([.. Text0().Take(Count(1))])),
            "RIGHT$" => new(BasicValue.Of([.. Text0().Skip(Math.Max(0, Text0().Length - Count(1)))])),
            "MID$" => new(BasicValue.Of([.. Text0().Skip(Count(1) - 1).Take(arguments.Count > 2 ? Count(2) : 255)])),
            "STRING$" => Repeat(arguments),
            "INSTR" => Whole(Instr(arguments)),
            _ => throw new FormatException($"{shown} is not a function.")
        };
    }

    private static BasicResult Numeric(double value) => new(new(value));

    // A function whose result is an integer.
    private static BasicResult Whole(double value) => new(new(value), Integer: true);

    // A function whose result has its argument's type, as INT, ABS and FIX keep it.
    private BasicResult Like(BasicResult argument, double value) =>
        Model100 ? new(new(value), argument.Double, argument.Integer) : Numeric(value);

    // SQR, LOG, EXP and the trigonometry, which the Model 100 works in double precision (OKNORM makes the argument
    // double with FN_CDBL).
    private BasicResult Transcendental(double value) => Model100 ? new(new(value), Double: true) : Numeric(value);

    // STRING$(count, character): the character as a code or the first of a string.
    private static BasicResult Repeat(List<BasicResult> arguments)
    {
        byte character = arguments[1].Value.IsString ? Text(arguments[1]).FirstOrDefault() : (byte)Number(arguments[1]);
        return new(BasicValue.Of([.. Enumerable.Repeat(character, (int)Math.Truncate(Number(arguments[0])))]));
    }

    // The arguments in parentheses, after the opening one.
    private List<BasicResult> Arguments()
    {
        List<BasicResult> arguments = [Or()];
        while (Skip() && _at < _bytes.Length && _bytes[_at] == ',')
        {
            _at++;
            arguments.Add(Or());
        }

        Expect(')');
        return arguments;
    }

    private static int Instr(List<BasicResult> arguments)
    {
        int start = arguments.Count == 3 ? (int)Number(arguments[0]) : 1;
        byte[] text = Text(arguments[^2]);
        byte[] find = Text(arguments[^1]);
        if (start < 1 || start > text.Length) { return 0; }
        int found = text.AsSpan(start - 1).IndexOf(find);
        return found < 0 ? 0 : found + start;
    }

    private BasicResult Logic(BasicResult left, BasicResult right, Func<int, int, int> bits, Func<bool, bool, bool> logic) =>
        Bitwise
            ? new(new(bits(LogicInteger(Number(left)), LogicInteger(Number(right)))))
            : new(new(logic(Number(left) != 0, Number(right) != 0) ? 1 : 0));

    // AND, OR and NOT's operand as an integer. The PET's BASIC, as AYINT and QINT do, and Altair BASIC go down to the
    // integer below; MBASIC, as CINT does, rounds a half away from zero; Level II and Color BASIC truncate toward zero.
    private int LogicInteger(double value)
    {
        bool floors = Extended || _dialect is PetBasicDialect or AltairBasicDialect;
        if (floors) { return ToInteger(Math.Floor(value)); }
        return ToInteger(Mbasic ? Math.Round(value, MidpointRounding.AwayFromZero) : value);
    }

    private static int ToInteger(double value) =>
        value is < short.MinValue or > short.MaxValue
            ? throw new FormatException("?ILLEGAL QUANTITY ERROR: AND, OR and NOT take -32768 to 32767.")
            : (short)Math.Truncate(value);

    private static int Compare(BasicResult left, BasicResult right)
    {
        if (left.Value.IsString != right.Value.IsString) { throw new FormatException("?TYPE MISMATCH ERROR."); }
        return left.Value.IsString ? Text(left).AsSpan().SequenceCompareTo(Text(right)) : Number(left).CompareTo(Number(right));
    }

    private static double Number(BasicResult result) =>
        result.Value.IsString ? throw new FormatException("?TYPE MISMATCH ERROR: a string where a number is needed.") : result.Value.Number;

    private static byte[] Text(BasicResult result) =>
        result.Value.Text ?? throw new FormatException("?TYPE MISMATCH ERROR: a number where a string is needed.");

    private static string Leading(string text) => LeadingNumber().Match(text).Value;

    private bool Take(string keyword)
    {
        Skip();
        if (_at >= _bytes.Length
            || _dialect.KeywordAt(_bytes, _at, out int length) is not { } word
            || _dialect.EnglishWord(word) != keyword)
        {
            return false;
        }

        _at += length;
        return true;
    }

    private void Expect(char character)
    {
        Skip();
        if (_at >= _bytes.Length || _bytes[_at] != character) { throw Syntax($"'{character}' is missing"); }
        _at++;
    }

    // Skips the spaces Level II keeps; always true, for chaining.
    private bool Skip()
    {
        while (_at < _bytes.Length && _bytes[_at] == ' ') { _at++; }
        return true;
    }

    private string Rest() => _dialect.Detokenize(_bytes.AsSpan(_at));

    private static FormatException Syntax(string why) => new($"?SYNTAX ERROR: {why}.");

    [GeneratedRegex(@"^[A-Za-z][A-Za-z0-9]*[$%!#]?$")]
    private static partial Regex BareName();

    // MBASIC's names hold periods too.
    [GeneratedRegex(@"^[A-Za-z][A-Za-z0-9.]*[$%!#]?$")]
    private static partial Regex MbasicBareName();

    [GeneratedRegex(@"^\s*[-+]?(\d+\.?\d*|\.\d+)([ED][-+]?\d+)?", RegexOptions.IgnoreCase)]
    private static partial Regex LeadingNumber();
}
