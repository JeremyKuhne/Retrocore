// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  SmartBASIC's tokenizer, TOKENIZE_LINE: each statement's token and the tokens its syntax steps make, checked as
///  SmartBASIC checks a typed line.
/// </summary>
/// <remarks>
///  <para>
///   This follows the SDK's <c>SmartBasic.asm</c> routine by routine (CLASSIFY_CHARACTER, TOKENIZE_STATEMENT, the
///   SYNTAX_ steps of SYNTAX_TABLE, TOKENIZE_EXPRESSION and TOKENIZE_VARIABLE), so a line gives the bytes SmartBASIC
///   stores and is refused where SmartBASIC refuses it, with its message and at the character its caret marks.
///  </para>
///  <para>
///   A statement is its length, its token and its tokens; the line ends in a 0. A variable is two bytes, $8C or'd
///   with its symbol's number's top two bits and then the number's low byte, then the count of its name's characters
///   past the first two and those characters in lower case; a variable new to the program is added to the symbols
///   after the whole line is read, in the order the line names them, as RESOLVE_REFERENCES adds them.
///  </para>
/// </remarks>
internal sealed class SmartBasicSyntax
{
    /// <summary>
    ///  The token of a statement with no word, an assignment (the implied LET).
    /// </summary>
    internal const byte ImpliedLet = 0x01;

    /// <summary>
    ///  The token of REM.
    /// </summary>
    internal const byte RemStatement = 0x09;

    /// <summary>
    ///  The token of DATA.
    /// </summary>
    internal const byte DataStatement = 0x0C;

    /// <summary>
    ///  The token of CALL.
    /// </summary>
    internal const byte CallStatement = 0x1D;

    /// <summary>
    ///  The token of <c>&amp;</c>, whose text is kept as REM's is.
    /// </summary>
    internal const byte AmpersandStatement = 0x42;

    /// <summary>
    ///  The first of the small numbers, 0 to 9: the token less this is the number.
    /// </summary>
    internal const byte SmallNumber = 0x80;

    /// <summary>
    ///  A number from 10 to 255: then its byte.
    /// </summary>
    internal const byte ByteNumber = 0x8A;

    /// <summary>
    ///  A number from 256 to 32767, or a line number to 65535: then its two bytes, low first.
    /// </summary>
    internal const byte WordNumber = 0x8B;

    /// <summary>
    ///  A variable: or'd with its symbol's number's top two bits.
    /// </summary>
    internal const byte Variable = 0x8C;

    /// <summary>
    ///  REM's, DATA's and <c>&amp;</c>'s text: then its length and characters.
    /// </summary>
    internal const byte Text = 0x90;

    /// <summary>
    ///  A string: then its length and characters.
    /// </summary>
    internal const byte QuotedString = 0x91;

    /// <summary>
    ///  Any other number: then its five bytes.
    /// </summary>
    internal const byte Float = 0x92;

    /// <summary>
    ///  The first operator's token.
    /// </summary>
    internal const byte FirstOperator = 0xA0;

    /// <summary>
    ///  THEN followed by a statement, which follows with its own length.
    /// </summary>
    internal const byte ThenStatement = 0xB2;

    /// <summary>
    ///  THEN followed by a line number.
    /// </summary>
    internal const byte ThenLine = 0xB3;

    /// <summary>
    ///  The most tokens a line may have, with its ending 0: 256 is Line Too Long.
    /// </summary>
    internal const int MaximumLength = 255;

    private const byte Plus = 0xA0;
    private const byte Minus = 0xA1;
    private const byte Equal = 0xAA;
    private const byte Not = 0xAD;
    private const byte GoToWord = 0xAE;
    private const byte GoSubWord = 0xAF;
    private const byte StepWord = 0xB0;
    private const byte AtWord = 0xB1;
    private const byte ToWord = 0xB4;
    private const byte Colon = 0xB5;
    private const byte NumberSign = 0xB6;
    private const byte Open = 0xB7;
    private const byte Close = 0xB8;
    private const byte Comma = 0xB9;
    private const byte Semicolon = 0xBA;

    // CLASSIFY_CHARACTER's kinds.
    private const int WordKind = 0;
    private const int NumberKind = 1;

    // The most uses a line may make of variables the program doesn't have yet, each use counted, of one name or
    // many (NOTE_REFERENCE): a 43rd is Statement Too Complex.
    private const int MaximumReferences = 42;

    // One more than the most symbols: SYMBOL_COUNT's top six bits must stay clear, so $3FF is the most.
    private const int MaximumSymbols = 0x400;

    // OPERATOR_TYPES, by token from $A0: the low four bits the precedence (lower binds tighter), bit 7 numbers only,
    // bit 6 a string result from strings (+).
    private static readonly byte[] s_operatorTypes = [0x42, 0x82, 0x81, 0x81, 0x80, 0x03, 0x03, 0x03, 0x03, 0x03, 0x03, 0x84, 0x85];

    private readonly byte[] _text;
    private readonly List<SmartBasicSymbol> _symbols;
    private readonly List<byte> _tokens = [];
    private readonly List<int> _sources = [];
    private readonly List<(byte Flags, string Name, int Token, int Start)> _references = [];
    private int _at;

    private SmartBasicSyntax(byte[] text, List<SmartBasicSymbol> symbols)
    {
        _text = text;
        _symbols = symbols;
    }

    /// <summary>
    ///  Gets the statements, in STATEMENT_TABLE's order: each one's token, name and steps.
    /// </summary>
    internal static (byte Token, string Name, SmartBasicStep[] Steps)[] Statements { get; } =
    [
        (0x01, "", [SmartBasicStep.Let]),
        (0x02, "GOSUB", [SmartBasicStep.LineNumber]),
        (0x03, "GOTO", [SmartBasicStep.LineNumber]),
        (0x04, "INPUT", [SmartBasicStep.Input]),
        (0x05, "LET", [SmartBasicStep.Let]),
        (0x06, "NEXT", [SmartBasicStep.Next]),
        (0x07, "PRINT", [SmartBasicStep.Print]),
        (0x08, "READ", [SmartBasicStep.Variables]),
        (0x09, "REM", [SmartBasicStep.Rem]),
        (0x0A, "FOR", [SmartBasicStep.ForVariable, SmartBasicStep.To, SmartBasicStep.Number, SmartBasicStep.StepNumber]),
        (0x0B, "IF", [SmartBasicStep.Expression, SmartBasicStep.Then]),
        (0x0C, "DATA", [SmartBasicStep.Data]),
        (0x0D, "DIM", [SmartBasicStep.Variables]),
        (0x0E, "ON", [SmartBasicStep.Number, SmartBasicStep.On]),
        (0x0F, "ONERR", [SmartBasicStep.GoTo, SmartBasicStep.LineNumber]),
        (0x10, "STOP", []),
        (0x11, "RETURN", []),
        (0x12, "END", []),
        (0x13, "DEF", [SmartBasicStep.Def]),
        (0x14, "CLEAR", []),
        (0x15, "RESUME", []),
        (0x16, "NEW", []),
        (0x17, "POP", []),
        (0x18, "RUN", [SmartBasicStep.Run]),
        (0x19, "LIST", [SmartBasicStep.List]),
        (0x1A, "TRACE", []),
        (0x1B, "NOTRACE", []),
        (0x1C, "DEL", [SmartBasicStep.Del]),
        (0x1D, "CALL", [SmartBasicStep.Number]),
        (0x1E, "CONT", []),
        (0x1F, "CLRERR", []),
        (0x20, "GET", [SmartBasicStep.Variable]),
        (0x21, "POKE", [SmartBasicStep.Number, SmartBasicStep.Comma, SmartBasicStep.Number]),
        (0x22, "RESTORE", []),
        (0x23, "HOME", []),
        (0x24, "DRAW", [SmartBasicStep.Number, SmartBasicStep.At]),
        (0x25, "XDRAW", [SmartBasicStep.Number, SmartBasicStep.At]),
        (0x26, "FLASH", []),
        (0x27, "INVERSE", []),
        (0x28, "NORMAL", []),
        (0x29, "TEXT", []),
        (0x2A, "GR", []),
        (0x2B, "HGR", []),
        (0x2C, "HGR2", []),
        (0x2D, "HLIN", [SmartBasicStep.Number, SmartBasicStep.Comma, SmartBasicStep.Number, SmartBasicStep.AtWord, SmartBasicStep.Number]),
        (0x2E, "VLIN", [SmartBasicStep.Number, SmartBasicStep.Comma, SmartBasicStep.Number, SmartBasicStep.AtWord, SmartBasicStep.Number]),
        (0x2F, "HPLOT", [SmartBasicStep.Hplot]),
        (0x30, "PLOT", [SmartBasicStep.Number, SmartBasicStep.Comma, SmartBasicStep.Number]),
        (0x31, "HTAB", [SmartBasicStep.Number]),
        (0x32, "VTAB", [SmartBasicStep.Number]),
        (0x33, "SHLOAD", []),
        (0x34, "RECALL", [SmartBasicStep.Variable]),
        (0x35, "STORE", [SmartBasicStep.Variable]),
        (0x36, "WAIT", [SmartBasicStep.Number, SmartBasicStep.Comma, SmartBasicStep.Number, SmartBasicStep.OptionalNumber]),
        (0x37, "SPEED", [SmartBasicStep.Equal, SmartBasicStep.Number]),
        (0x38, "ROT", [SmartBasicStep.Equal, SmartBasicStep.Number]),
        (0x39, "SCALE", [SmartBasicStep.Equal, SmartBasicStep.Number]),
        (0x3A, "COLOR", [SmartBasicStep.Equal, SmartBasicStep.Number]),
        (0x3B, "HCOLOR", [SmartBasicStep.Equal, SmartBasicStep.Number]),
        (0x3C, "IN", [SmartBasicStep.NumberSign, SmartBasicStep.Number]),
        (0x3D, "PR", [SmartBasicStep.NumberSign, SmartBasicStep.Number]),
        (0x3E, "HIMEM", [SmartBasicStep.Colon, SmartBasicStep.Number]),
        (0x3F, "LOMEM", [SmartBasicStep.Colon, SmartBasicStep.Number]),
        (0x40, "BREAK", []),
        (0x41, "NOBREAK", []),
        (0x07, "?", [SmartBasicStep.Print]),
        (0x42, "&", [SmartBasicStep.Rem]),
    ];

    /// <summary>
    ///  Gets the operators and words, in OPERATOR_TABLE's order: each one's token and name.
    /// </summary>
    internal static (byte Token, string Name)[] Operators { get; } =
    [
        (0xA0, "+"), (0xA1, "-"), (0xA2, "*"), (0xA3, "/"), (0xA4, "^"), (0xA5, "<"), (0xA6, ">"), (0xA7, "<="),
        (0xA8, ">="), (0xA9, "<>"), (0xAA, "="), (0xAB, "AND"), (0xAC, "OR"), (0xAD, "NOT"), (0xAE, "GOTO"),
        (0xAF, "GOSUB"), (0xB0, "STEP"), (0xB1, "AT"), (0xB2, "THEN"), (0xB3, "THEN"), (0xB4, "TO"), (0xB5, ":"),
        (0xB6, "#"), (0xB7, "("), (0xB8, ")"), (0xB9, ","), (0xBA, ";"), (0xA7, "=<"), (0xA8, "=>"), (0xA9, "><"),
    ];

    /// <summary>
    ///  Tokenizes a line's statements, the text after its number, as TOKENIZE_LINE does, adding the variables it
    ///  names first to the symbols.
    /// </summary>
    /// <param name="text">The statements' characters.</param>
    /// <param name="symbols">The symbols, which new variables are added to.</param>
    /// <param name="sources">Where each token came from in the text.</param>
    /// <returns>The tokens, without the line's ending 0.</returns>
    /// <exception cref="BasicSyntaxException">SmartBASIC refuses the line.</exception>
    internal static byte[] Tokenize(ReadOnlySpan<byte> text, List<SmartBasicSymbol> symbols, out int[] sources)
    {
        SmartBasicSyntax syntax = new([.. text, 0], symbols);
        syntax.TokenizeLine();
        sources = [.. syntax._sources];
        return [.. syntax._tokens];
    }

    /// <summary>
    ///  Gets a statement's name, as LIST spells it.
    /// </summary>
    /// <param name="token">The statement's token.</param>
    /// <returns>The name, the first in the table with the token, or <see langword="null"/>.</returns>
    internal static string? StatementName(byte token)
    {
        foreach ((byte statement, string name, _) in Statements)
        {
            if (statement == token) { return name; }
        }

        return null;
    }

    /// <summary>
    ///  Gets an operator's name, as LIST spells it.
    /// </summary>
    /// <param name="token">The operator's token.</param>
    /// <returns>The name, the first in the table with the token, or <see langword="null"/>.</returns>
    internal static string? OperatorName(byte token)
    {
        foreach ((byte value, string name) in Operators)
        {
            if (value == token) { return name; }
        }

        return null;
    }

    // TOKENIZE_LINE: statements separated by colons, then the new variables added and their tokens filled in.
    private void TokenizeLine()
    {
        while (true)
        {
            TokenizeStatement();
            int separator = StatementSeparator();
            if (separator > 0) { continue; }
            if (separator == 0) { break; }
            throw Message("Meaning Of Line Unclear\r ':' Expected ?");
        }

        // The ending 0.
        Emit(0);
        _tokens.RemoveAt(_tokens.Count - 1);
        _sources.RemoveAt(_sources.Count - 1);
        ResolveReferences();
    }

    // STATEMENT_SEPARATOR: 1 after one or more colons and more text, 0 at the end, -1 at anything else.
    private int StatementSeparator()
    {
        int character = SkipSpaces();
        if (character == 0) { return 0; }
        if (character != ':') { return -1; }
        while (true)
        {
            _at++;
            character = SkipSpaces();
            if (character == 0) { return 0; }
            if (character != ':') { return 1; }
        }
    }

    // TOKENIZE_STATEMENT: the statement's length, then its tokens.
    private void TokenizeStatement()
    {
        int start = _tokens.Count;
        Emit(0);
        TokenizeKeyword();
        _tokens[start] = (byte)(_tokens.Count - start - 1);
    }

    // TOKENIZE_KEYWORD: the statement's word, or an assignment, and its steps.
    private void TokenizeKeyword()
    {
        if (!Classify(out int kind, out int length)) { return; }
        if (kind != WordKind && _text[_at] != '&') { throw Message("Illegal Command"); }
        SmartBasicStep[] steps;
        int found = FindStatement(length);
        if (found < 0)
        {
            Emit(ImpliedLet);
            steps = [SmartBasicStep.Let];
        }
        else
        {
            Emit(Statements[found].Token);
            _at += length;
            steps = Statements[found].Steps;
        }

        foreach (SmartBasicStep step in steps) { Run(step); }
    }

    private void Run(SmartBasicStep step)
    {
        switch (step)
        {
            case SmartBasicStep.Let:
                {
                    bool isString = RequireVariable();
                    if (!ExpectOperator(Equal, out _)) { throw Message("Illegal Command"); }
                    LetValue(isString);
                    break;
                }

            case SmartBasicStep.LineNumber:
                SyntaxLineNumber();
                break;
            case SmartBasicStep.Run:
                if (Classify(out int kind, out _))
                {
                    if (kind != NumberKind) { throw Expected("Line Number"); }
                    TokenizeLineNumber();
                }

                break;
            case SmartBasicStep.Del:
                if (!LineRange()) { throw Expected("Line Number Range"); }
                break;
            case SmartBasicStep.List:
                LineRange();
                break;
            case SmartBasicStep.Rem:
                TokenizeText(Text, 0, inQuotes: false);
                break;
            case SmartBasicStep.Data:
                TokenizeText(Text, ':', inQuotes: false);
                break;
            case SmartBasicStep.ForVariable:
                ForVariable();
                break;
            case SmartBasicStep.To:
                Require(ToWord, "'TO'");
                break;
            case SmartBasicStep.Number:
                SyntaxNumber();
                break;
            case SmartBasicStep.StepNumber:
                if (ExpectOperator(StepWord, out _)) { SyntaxNumber(); }
                break;
            case SmartBasicStep.Expression:
                if (!Expression(out _)) { throw Expected("Equation"); }
                break;
            case SmartBasicStep.Then:
                SyntaxThen();
                break;
            case SmartBasicStep.Def:
                if (!FunctionName()) { throw Expected("'FN<function name>'"); }
                ForVariable();
                break;
            case SmartBasicStep.Next:
                if (OptionalVariable(out _)) { VariablesAfterFirst(); }
                break;
            case SmartBasicStep.Variables:
                RequireVariable();
                VariablesAfterFirst();
                break;
            case SmartBasicStep.Input:
                if (SkipSpaces() == '"')
                {
                    TokenizeText(QuotedString, '"', inQuotes: true);
                    if (!ExpectOperator(Semicolon, out _)) { throw Expected("';'"); }
                }

                RequireVariable();
                VariablesAfterFirst();
                break;
            case SmartBasicStep.On:
                if (!ExpectOperator(GoToWord, out _) && !ExpectOperator(GoSubWord, out _))
                {
                    throw Expected("'GOTO' or 'GOSUB'");
                }

                do
                {
                    SyntaxLineNumber();
                }
                while (ExpectOperator(Comma, out _));

                break;
            case SmartBasicStep.GoTo:
                Require(GoToWord, "'GOTO'");
                break;
            case SmartBasicStep.Print:
                SyntaxPrint();
                break;
            case SmartBasicStep.Variable:
                RequireVariable();
                break;
            case SmartBasicStep.Comma:
                Require(Comma, "','");
                break;
            case SmartBasicStep.OptionalNumber:
                if (ExpectOperator(Comma, out _)) { SyntaxNumber(); }
                break;
            case SmartBasicStep.Hplot:
                ExpectOperator(ToWord, out _);
                do
                {
                    SyntaxNumber();
                    Require(Comma, "','");
                    SyntaxNumber();
                }
                while (ExpectOperator(ToWord, out _));

                break;
            case SmartBasicStep.At:
                if (ExpectOperator(AtWord, out _))
                {
                    SyntaxNumber();
                    Require(Comma, "','");
                    SyntaxNumber();
                }

                break;
            case SmartBasicStep.AtWord:
                Require(AtWord, "'AT'");
                break;
            case SmartBasicStep.Equal:
                Require(Equal, "'='");
                break;
            case SmartBasicStep.NumberSign:
                Require(NumberSign, "'#'");
                break;
            case SmartBasicStep.Colon:
                Emit(Colon);
                if (SkipSpaces() != ':') { throw Expected("':'"); }
                _at++;
                break;
        }
    }

    // SYNTAX_LET_VALUE: a value of the variable's type.
    private void LetValue(bool isString)
    {
        if (isString)
        {
            if (!TypedExpression(isString: true)) { throw Expected("String Equation"); }
        }
        else
        {
            SyntaxNumber();
        }
    }

    // SYNTAX_NUMBER: a number expression, or Numeric Equation Expected.
    private void SyntaxNumber()
    {
        if (!TypedExpression(isString: false)) { throw Expected("Numeric Equation"); }
    }

    // SYNTAX_NUMBER_OPTIONAL and SYNTAX_STRING_OPTIONAL: an expression of the type; its tokens stay when it is of
    // the other type.
    private bool TypedExpression(bool isString) => Expression(out bool found) && found == isString;

    // SYNTAX_FOR_VARIABLE: a variable that is not a string, = and a number.
    private void ForVariable()
    {
        bool isString = RequireVariable();
        Require(Equal, "'='");
        if (isString) { throw Expected("Real Variable"); }
        SyntaxNumber();
    }

    // SYNTAX_THEN and SYNTAX_THEN_OR_GOTO: GOTO and a line, THEN and a line ($B3), or THEN and a statement ($B2).
    private void SyntaxThen()
    {
        if (ExpectOperator(GoToWord, out byte found))
        {
            SyntaxLineNumber();
            return;
        }

        if (found != ThenStatement) { throw Expected("'THEN'"); }

        // THEN's word, which ExpectOperator left.
        Classify(out _, out int length);
        _at += length;
        if (!Classify(out int kind, out _)) { throw Message("Illegal Command"); }
        if (kind == NumberKind)
        {
            Emit(ThenLine);
            SyntaxLineNumber();
            return;
        }

        if (kind != WordKind) { throw Message("Illegal Command"); }
        Emit(ThenStatement);
        TokenizeStatement();
    }

    // SYNTAX_FN_NAME: FN, then a word, as the start of the text.
    private bool FunctionName()
    {
        if (!Classify(out _, out int length) || length < 2 || !StartsWithFn()) { return false; }
        int saved = _at;
        _at += 2;
        bool word = Classify(out int kind, out _) && kind == WordKind;
        _at = saved;
        return word;
    }

    // SYNTAX_LINE_RANGE: a line number, a comma or minus and a line number, or both; false when there is none.
    private bool LineRange()
    {
        if (!Classify(out int kind, out _)) { return false; }
        if (kind == NumberKind)
        {
            TokenizeLineNumber();
            LineRangeEnd();
            return true;
        }

        if (kind == WordKind) { return false; }
        return LineRangeEnd();
    }

    // SYNTAX_LINE_RANGE_SEPARATOR: a comma or minus, then a line number; false when the number is not there.
    private bool LineRangeEnd()
    {
        if (!ExpectOperator(Comma, out _) && !ExpectOperator(Minus, out _)) { return false; }
        if (!Classify(out int kind, out _) || kind != NumberKind) { return false; }
        TokenizeLineNumber();
        return true;
    }

    // SYNTAX_VARIABLES_NEXT: more variables after commas.
    private void VariablesAfterFirst()
    {
        while (ExpectOperator(Comma, out _)) { RequireVariable(); }
    }

    // SYNTAX_PRINT: expressions, separated by ; and , or by nothing before a string, a number or a name, where a ;
    // is put in.
    private void SyntaxPrint()
    {
        while (true)
        {
            Expression(out _);
            while (true)
            {
                if (ExpectOperator(Semicolon, out _) || ExpectOperator(Comma, out _)) { break; }
                int character = SkipSpaces();
                if (character is 0 or ':') { return; }
                if (character is ';' or ',') { continue; }
                if (character is '"' or '.' || IsDigit(character) || IsLetter(character))
                {
                    Emit(Semicolon);
                    break;
                }

                return;
            }
        }
    }

    // SYNTAX_LINE_NUMBER: a line number, or Line Number Expected.
    private void SyntaxLineNumber()
    {
        if (!Classify(out int kind, out _) || kind != NumberKind) { throw Expected("Line Number"); }
        TokenizeLineNumber();
    }

    // TOKENIZE_LINE_NUMBER and PARSE_LINE_NUMBER: digits to 65535.
    private void TokenizeLineNumber()
    {
        int number = 0;
        while (true)
        {
            number += _text[_at] & 0x0F;
            if (number > 0xFFFF) { throw Message("Number Too Big"); }
            _at++;
            if (!IsDigit(_text[_at])) { break; }
            number *= 10;
            if (number > 0xFFFF) { throw Message("Number Too Big"); }
        }

        TokenizeInteger(number);
    }

    // TOKENIZE_INTEGER: 0 to 9 as one token, to 255 as a byte, to 65535 as a word.
    private void TokenizeInteger(int number)
    {
        if (number > 0xFF)
        {
            Emit(WordNumber);
            Emit((byte)number);
            Emit((byte)(number >> 8));
        }
        else if (number >= 10)
        {
            Emit(ByteNumber);
            Emit((byte)number);
        }
        else
        {
            Emit((byte)(SmallNumber | number));
        }
    }

    // TOKENIZE_NUMBER: a whole number to 32767 as an integer, any other as its five bytes.
    private void TokenizeNumber()
    {
        int start = _at;
        Span<byte> value = stackalloc byte[SmartBasicNumbers.Size];
        bool parsed;
        try
        {
            parsed = SmartBasicNumbers.Parse(_text, ref _at, value);
        }
        catch (OverflowException)
        {
            // OVERFLOW_ERROR stops the line as a run-time error, without the line and its caret.
            throw new BasicSyntaxException("?Overflow Error", start);
        }

        if (!parsed) { throw new BasicSyntaxException("Number Too Big", _at); }
        int exponent = value[4];
        if (exponent == 0)
        {
            Emit(SmallNumber, start);
            return;
        }

        double number = SmartBasicNumbers.ToDouble(value);
        if (exponent is >= 0x81 and < 0x90 && number == Math.Floor(number) && number <= 0x7FFF)
        {
            TokenizeInteger((int)number, start);
            return;
        }

        Emit(Float, start);
        foreach (byte part in value) { Emit(part, start); }
    }

    private void TokenizeInteger(int number, int source)
    {
        int first = _tokens.Count;
        TokenizeInteger(number);
        for (int index = first; index < _sources.Count; index++) { _sources[index] = source; }
    }

    // TOKENIZE_TEXT: a token, a length and characters: a string to its closing quote, REM's text to the line's end,
    // DATA's to a colon outside quotes.
    private void TokenizeText(byte token, int end, bool inQuotes)
    {
        int source = _at;
        if (token == QuotedString) { _at++; }
        Emit(token, source);
        int length = _tokens.Count;
        Emit(0, source);
        int count = 0;
        bool quoted = inQuotes;
        while (true)
        {
            byte character = _text[_at];
            if (character == 0)
            {
                if (end == '"') { throw Expected("'\"'"); }
                break;
            }

            _at++;
            if (character == end && end != 0)
            {
                if (character != ':') { break; }
                if (!quoted)
                {
                    _at--;
                    break;
                }
            }
            else if (character == '"')
            {
                quoted = !quoted;
            }

            count++;
            Emit(character, _at - 1);
        }

        _tokens[length] = (byte)count;
    }

    // TOKENIZE_EXPRESSION: an operand, then operators and operands, checked for type; false when there is no
    // operand at all. The type is true for a string.
    private bool Expression(out bool isString)
    {
        isString = false;
        if (!Operand(out int type)) { return false; }
        int h = OperatorChain(type, 0x0F, type, out _);
        isString = (h & 1) != 0;
        return true;
    }

    // TOKENIZE_EXPRESSION_OPERATOR and the levels above it: B the left side's type with its operator's flags, C the
    // precedence being parsed, H the right side's. Returns H; the last operator's precedence is in the out value.
    private int OperatorChain(int b, int c, int h, out int l)
    {
        // TYPE_MISMATCH_MESSAGE puts the caret where this level's operator was looked for.
        SkipSpaces();
        int mark = _at;
        if (BinaryOperator(out byte token))
        {
            int type = s_operatorTypes[token - FirstOperator];
            l = type & 0x0F;
            h = (type & 0xF0) | h;
            while (l < c)
            {
                if (!Operand(out int operand)) { throw Message("Illegal Equation"); }
                h = OperatorChain(h, l, operand, out l);
            }
        }
        else
        {
            l = 0x0F;
        }

        if ((c & 0x08) != 0) { return h; }
        if ((b & 0x80) != 0 && (h & 1) != 0) { throw new BasicSyntaxException("Type Mismatch", mark); }
        if (((b ^ h) & 1) != 0) { throw new BasicSyntaxException("Type Mismatch", mark); }
        return (b & 0x40) != 0 ? h : h & ~1;
    }

    // TOKENIZE_BINARY_OPERATOR: an operator from + to OR.
    private bool BinaryOperator(out byte token)
    {
        token = 0;
        if (!Classify(out _, out int length)) { return false; }
        int found = FindOperator(length);
        if (found < 0 || found >= Not) { return false; }
        token = (byte)found;
        Emit(token);
        _at += length;
        return true;
    }

    // TOKENIZE_OPERAND: NOTs and signs, then a number, a variable, a string or an expression in parentheses; false
    // when there is none, an error when signs come before nothing.
    private bool Operand(out int type)
    {
        type = 0;
        bool prefixed = Prefixes();
        if (!Classify(out int kind, out int length))
        {
            if (prefixed) { throw Expected("Equation"); }
            return false;
        }

        if (kind == NumberKind || _text[_at] == '.')
        {
            TokenizeNumber();
            return true;
        }

        if (kind == WordKind)
        {
            type = TokenizeVariable(length) ? 1 : 0;
            return true;
        }

        if (_text[_at] == '"')
        {
            TokenizeText(QuotedString, '"', inQuotes: true);
            type = 1;
            return true;
        }

        if (!ExpectOperator(Open, out _)) { return false; }
        if (!Expression(out bool isString))
        {
            // TOKENIZE_PARENTHESES takes the type from H, which the failed operand left at OPERATOR_TABLE's page
            // ($03), so empty parentheses are a string.
            isString = true;
        }

        if (!ExpectOperator(Close, out _)) { throw Expected("')'"); }
        type = isString ? 1 : 0;
        return true;
    }

    // TOKENIZE_PREFIXES: any NOTs and runs of signs; true when there was one.
    private bool Prefixes()
    {
        bool any = false;
        while (ExpectOperator(Not, out _) || ExpectOperator(Plus, out _) || ExpectOperator(Minus, out _))
        {
            any = true;
        }

        return any;
    }

    // SYNTAX_VARIABLE: a variable, or Variable Expected; true for a string.
    private bool RequireVariable()
    {
        if (!OptionalVariable(out bool isString)) { throw Expected("Variable"); }
        return isString;
    }

    // SYNTAX_VARIABLE_OPTIONAL: a variable when a word follows.
    private bool OptionalVariable(out bool isString)
    {
        isString = false;
        if (!Classify(out int kind, out int length) || kind != WordKind) { return false; }
        isString = TokenizeVariable(length);
        return true;
    }

    // TOKENIZE_VARIABLE: FN and a name, or a name, its suffix and its subscripts; true for a string.
    private bool TokenizeVariable(int length)
    {
        int flags = 0;
        if (length >= 2 && StartsWithFn())
        {
            _at += 2;
            if (!Classify(out int kind, out length) || kind != WordKind) { throw Expected("Variable"); }
            flags = SmartBasicSymbol.Callable | SmartBasicSymbol.UserFunction;
        }

        if (FindStatement(length) >= 0 || FindOperator(length) >= 0) { throw Message("Illegal Variable Name"); }
        int start = _at;
        _at += length;
        flags |= VariableSuffix();
        int after = _at;
        _at = start;

        int found = FindSymbol((byte)flags, start, length);
        int index;
        if (found < 0)
        {
            if (_references.Count >= MaximumReferences)
            {
                throw Message("Statement Too Complex");
            }

            _references.Add(((byte)flags, Name(start, length), _tokens.Count, start));
            index = 0;
        }
        else
        {
            index = found;
        }

        int extra = length;
        int symbolFlags = found < 0 ? flags : _symbols[found].Flags;
        if (((symbolFlags + 0x40) & 0x80) != 0) { extra = 1; }
        Emit((byte)(Variable | (index >> 8)), start);
        Emit((byte)index, start);
        extra = extra <= 2 ? 0 : extra - 2;
        Emit((byte)extra, start);
        for (int character = 0; character < extra; character++)
        {
            Emit(Lower(_text[start + 2 + character]), start + 2 + character);
        }

        _at = after;
        if (ExpectOperator(Open, out _))
        {
            do
            {
                if (!Expression(out _)) { throw Expected("Equation"); }
            }
            while (ExpectOperator(Comma, out _));

            if (!ExpectOperator(Close, out _)) { throw Expected("')'"); }
        }

        return (flags & SmartBasicSymbol.String) != 0;
    }

    // VARIABLE_SUFFIX: $ or %, after any spaces, and the array flag when ( follows, after any spaces.
    private int VariableSuffix()
    {
        int character = SkipSpaces();
        if (character == 0) { return 0; }
        int flags = 0;
        if (character == '$')
        {
            flags = SmartBasicSymbol.String;
            _at++;
        }
        else if (character == '%')
        {
            flags = SmartBasicSymbol.Integer;
            _at++;
        }

        if (SkipSpaces() == '(') { flags |= SmartBasicSymbol.Array; }
        return flags;
    }

    // FIND_SYMBOL: the first symbol of the kind whose name matches, a built-in function's whole name, a variable's
    // first two characters; -1 when there is none.
    private int FindSymbol(byte flags, int start, int length)
    {
        for (int index = 0; index < _symbols.Count; index++)
        {
            SmartBasicSymbol symbol = _symbols[index];
            if ((symbol.Flags & SmartBasicSymbol.Kind) != (flags & SmartBasicSymbol.Kind)) { continue; }
            int typed = symbol.HasShortName ? Math.Min(length, 2) : length;
            if (Matches(start, typed, symbol.Name)) { return index; }
        }

        return -1;
    }

    // RESOLVE_REFERENCES: each new variable added, unless an earlier one of the line added it, and its token filled in.
    private void ResolveReferences()
    {
        foreach ((byte flags, string name, int token, int start) in _references)
        {
            int index = -1;
            for (int at = 0; at < _symbols.Count; at++)
            {
                SmartBasicSymbol symbol = _symbols[at];
                if ((symbol.Flags & SmartBasicSymbol.Kind) != (flags & SmartBasicSymbol.Kind)) { continue; }
                string typed = symbol.HasShortName && name.Length > 2 ? name[..2] : name;
                if (string.Equals(typed, symbol.Name, StringComparison.OrdinalIgnoreCase)) { index = at; break; }
            }

            if (index < 0)
            {
                // RESOLVE_REFERENCE reports it at the name, where the reference started.
                if (_symbols.Count + 1 >= MaximumSymbols)
                {
                    throw new BasicSyntaxException("Too Many Variables Declared", start);
                }

                string kept = name.Length > 2 ? name[..2] : name;
                _symbols.Add(new((byte)(flags | kept.Length), kept.ToLowerInvariant()));
                index = _symbols.Count - 1;
            }

            _tokens[token] = (byte)(Variable | (index >> 8));
            _tokens[token + 1] = (byte)index;
        }
    }

    // COMPARE_WORD: the characters, each the same or differing only in bit 5, and the same length.
    private bool Matches(int start, int length, string name)
    {
        if (length != name.Length) { return false; }
        for (int index = 0; index < length; index++)
        {
            int typed = _text[start + index];
            if (typed != name[index] && (typed ^ 0x20) != name[index]) { return false; }
        }

        return true;
    }

    // FN, as the start of the word at the text.
    private bool StartsWithFn() => Matches(_at, 2, "FN");

    // FIND_STATEMENT_WORD: the statement whose name is the word, by its index in the table; -1 when none is.
    private int FindStatement(int length)
    {
        for (int index = 0; index < Statements.Length; index++)
        {
            if (Matches(_at, length, Statements[index].Name)) { return index; }
        }

        return -1;
    }

    // FIND_OPERATOR_WORD: the operator's token whose name is the word; -1 when none is.
    private int FindOperator(int length)
    {
        foreach ((byte token, string name) in Operators)
        {
            if (Matches(_at, length, name)) { return token; }
        }

        return -1;
    }

    // EXPECT_OPERATOR: the operator, emitted and passed; false otherwise, with the operator there was, or 0.
    private bool ExpectOperator(byte token, out byte found)
    {
        found = 0;
        if (!Classify(out _, out int length)) { return false; }
        int match = FindOperator(length);
        if (match < 0) { return false; }
        found = (byte)match;
        if (found != token) { return false; }
        Emit(token);
        _at += length;
        return true;
    }

    // An operator the syntax needs, or the message that it was expected.
    private void Require(byte token, string expected)
    {
        if (!ExpectOperator(token, out _)) { throw Expected(expected); }
    }

    // CLASSIFY_CHARACTER: after any spaces, a word (letters, then letters and digits), a number's digits, or another
    // character, its length 1 or 2 for <=, >=, <>, ><, =< and =>; ? is a word. False at the end or a colon.
    private bool Classify(out int kind, out int length)
    {
        kind = 2;
        length = 1;
        int character = SkipSpaces();
        if (character == 0 || character == ':') { return false; }
        if (IsLetter(character))
        {
            kind = WordKind;
            while (IsLetter(_text[_at + length]) || IsDigit(_text[_at + length])) { length++; }
            return true;
        }

        if (IsDigit(character))
        {
            kind = NumberKind;
            while (IsDigit(_text[_at + length])) { length++; }
            return true;
        }

        int next = _text[_at + 1];
        switch (character)
        {
            case '?':
                kind = WordKind;
                break;
            case '=':
                if (next is '<' or '>') { length = 2; }
                break;
            case '<':
                if (next is '>' or '=') { length = 2; }
                break;
            case '>':
                if (next is '<' or '=') { length = 2; }
                break;
        }

        return true;
    }

    // SKIP_SPACES: past spaces and control characters, to the next character or the end.
    private int SkipSpaces()
    {
        while (_text[_at] != 0 && _text[_at] < 0x21) { _at++; }
        return _text[_at];
    }

    private void Emit(byte value) => Emit(value, _at);

    // EMIT_TOKEN: 256 tokens are Line Too Long.
    private void Emit(byte value, int source)
    {
        if (_tokens.Count >= MaximumLength) { throw Message("Line Too Long"); }
        _tokens.Add(value);
        _sources.Add(source);
    }

    private string Name(int start, int length)
    {
        char[] name = new char[length];
        for (int index = 0; index < length; index++) { name[index] = (char)_text[start + index]; }
        return new string(name);
    }

    private static byte Lower(byte character) => character is >= (byte)'A' and <= (byte)'Z' ? (byte)(character | 0x20) : character;

    private static bool IsLetter(int character) => character is (>= 'A' and <= 'Z') or (>= 'a' and <= 'z');

    private static bool IsDigit(int character) => character is >= '0' and <= '9';

    private BasicSyntaxException Message(string message) => new(message, _at);

    private BasicSyntaxException Expected(string what) => new($"{what} Expected", _at);
}
