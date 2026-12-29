// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Machines.JupiterAce;

namespace Retrocore.Hosting;

/// <summary>
///  Has the Jupiter Ace's ROM compile a FORTH source file, as if its lines were typed one after another, and notes
///  which line each word of a list came from.
/// </summary>
/// <remarks>
///  <para>
///   Each line goes where the ROM has the line that is typed, at the bottom of the screen, with the state that ENTER
///   leaves. The ROM's source (<c>Keyboard.asm</c>, <c>Interpreter.asm</c>) describes both.
///  </para>
///  <para>
///   A line that starts the program could run for good. So the lines after the last one that defines something are left
///   for <see cref="Rest"/>, which the launch has typed once the debugger is there.
///  </para>
/// </remarks>
internal sealed class JupiterAceForthCompiler
{
    private const int Columns = JupiterAceVideo.Columns;

    // The typed line has at most 22 rows, with a 0 before the text and the cursor after it.
    private const int LongestText = (22 * Columns) - 2;

    // The bytes that `DOES>` and `RUNS>` compile, before the list of what the made words do.
    private const int ActionSize = 7;

    // How long a line may take.
    private const int LongestLine = 60 * JupiterAceMachine.ClockHertz;

    // A backslash word of its own starts a comment that the ROM doesn't get.
    private const string Comment = "\\";

    private const byte Space = (byte)' ';
    private const byte Cursor = 0x97;
    private const byte Copyright = 0x7F;
    private const char PoundSign = '\u00A3';
    private const char CopyrightSign = '\u00A9';
    private const byte NoError = 0xFF;

    // The words of the ROM that change the dictionary.
    private static readonly string[] s_defining =
    [
        ":", ";", "VARIABLE", "CONSTANT", "CREATE", "DEFINER", "COMPILER", "DOES>", "RUNS>", "VOCABULARY", "IMMEDIATE",
        "ALLOT", ",", "C,", "FORGET", "REDEFINE"
    ];

    private readonly JupiterAceDebugTarget _target;
    private readonly JupiterAceDictionary _dictionary;
    private readonly string _path;
    private readonly (string Text, List<string> Words, char? Open)[] _lines;
    private readonly int _compiled;
    private readonly Action _poll;

    // The ROM's variables, and the screen's and the typed line's place.
    private readonly ushort _inputBuffer;
    private readonly ushort _inputLine;
    private readonly ushort _inputLineEnd;
    private readonly ushort _cursor;
    private readonly ushort _inputState;
    private readonly ushort _error;
    private readonly ushort _flags;
    private readonly ushort _printAddress;
    private readonly ushort _dictionaryEnd;
    private readonly ushort _screen;
    private readonly int _inputEnd;
    private readonly ushort _nextLine;
    private readonly ushort _unknownWord;
    private readonly ushort _exit;
    private readonly ushort _moves;
    private readonly ushort _endDefining;
    private readonly ushort _endCompiling;
    private readonly byte _lineDone;
    private readonly byte _takesKeys;
    private readonly byte _incomplete;

    // Each line's part of the lists, and the lists that start for a line elsewhere than its part does.
    private readonly List<(int Line, int Start, int End)> _parts = [];
    private readonly List<(int Line, int List)> _heads = [];

    // The lowest end that the dictionary had while a line ran, and whether words moved.
    private int _low;
    private bool _hasMoved;

    /// <summary>
    ///  Reads a file.
    /// </summary>
    /// <param name="target">The machine, whose ROM waits for a line.</param>
    /// <param name="dictionary">Reads its dictionary.</param>
    /// <param name="symbols">The symbols of its ROM's source.</param>
    /// <param name="path">The file.</param>
    /// <param name="poll">Runs before each line, and throws to stop.</param>
    /// <exception cref="IOException">The file doesn't read.</exception>
    internal JupiterAceForthCompiler(
        JupiterAceDebugTarget target,
        JupiterAceDictionary dictionary,
        IReadOnlyDictionary<string, long> symbols,
        string path,
        Action poll)
    {
        _target = target;
        _dictionary = dictionary;
        _path = Path.GetFullPath(path);
        _poll = poll;
        _lines = [.. File.ReadAllLines(_path).Select(Scan)];
        _compiled = LastDefinition(_lines) + 1;
        _inputBuffer = Symbol("InputBuffer");
        _inputLine = Symbol("InputLine");
        _inputLineEnd = Symbol("InputLineEnd");
        _cursor = Symbol("Cursor");
        _inputState = Symbol("InputState");
        _error = Symbol("ErrorNumber");
        _flags = Symbol("Flags");
        _printAddress = Symbol("PrintAddress");
        _dictionaryEnd = Symbol("DictionaryEnd");
        _screen = Symbol("Screen");
        _inputEnd = Symbol("INPUT_END");
        _nextLine = Symbol("MainLoop::NextLine");
        _unknownWord = Symbol("Line::Unknown");
        _exit = Symbol("Exit");
        _moves = Symbol("CorrectAddresses");
        _endDefining = Symbol("EndDefining");
        _endCompiling = Symbol("EndCompiling");
        _lineDone = (byte)(1 << Symbol("LINE_DONE"));
        _takesKeys = (byte)(1 << Symbol("TAKES_KEYS"));
        _incomplete = (byte)(1 << Symbol("INCOMPLETE"));

        ushort Symbol(string name) => (ushort)symbols[name];
    }

    /// <summary>
    ///  Gets the characters of the lines after the last one that defines something, to be typed: they start the
    ///  program. <see cref="Compile"/> reads them.
    /// </summary>
    internal IReadOnlyList<byte[]> Rest { get; private set; } = [];

    /// <summary>
    ///  Gets whether FORTH itself waits for a line, not a word that has <c>QUERY</c>, and nothing is typed on it.
    /// </summary>
    internal bool IsAtEmptyLine => _target.WaitsForLine
        && Caller == _nextLine
        && Word(_cursor) == Word(_inputBuffer) + 1
        && Word(_inputLineEnd) == Word(_inputBuffer) + 2;

    // The word that waits for a line is in a list, whose place is on the Z80's stack.
    private int Caller => Word(_target.Machine.Processor.Registers.SP) - 2;

    /// <summary>
    ///  Compiles the lines up to the last one that defines something, and clears the screen.
    /// </summary>
    /// <returns>What each line compiled.</returns>
    /// <exception cref="InvalidDataException">
    ///  The ROM has an error for a line that it compiles or doesn't know a word in it, or the line doesn't end; a line
    ///  is too long, or has a character that the ROM doesn't, or a comment or text without an end; or a definition
    ///  isn't finished.
    /// </exception>
    internal JupiterAceForthModule Compile()
    {
        byte[][] lines = [.. Enumerable.Range(1, _lines.Length).Select(Codes)];
        Rest = [.. lines.Skip(_compiled).Where(line => line.Length != 0)];
        ClearScreen();
        for (int index = 0; index < _compiled; index++)
        {
            if (lines[index].Length == 0) { continue; }
            _poll();
            _low = Word(_dictionaryEnd);
            _hasMoved = false;
            Run(index + 1, lines[index]);

            // Words that are forgotten or move take the lines that they came from along.
            int kept = _hasMoved ? 0 : _low;
            _parts.RemoveAll(part => part.End > kept);
            _heads.RemoveAll(head => head.List > kept);
            if (!_hasMoved) { AddParts(index + 1, _low, Word(_dictionaryEnd)); }
        }

        if ((_target.Peek(_flags) & _incomplete) != 0)
        {
            throw Error(_compiled, "the last definition has no ;");
        }

        ClearScreen();
        return new(
            _path,
            _dictionaryEnd,
            [
                .. _parts.OrderBy(part => part.Start).Select(part => new JupiterAceForthRange(
                    part.Line,
                    (ushort)part.Start,
                    Bytes(part.Start, part.End)))
            ],
            [.. _heads.Select(head => (head.Line, (ushort)head.List))]);
    }

    private byte[] Bytes(int start, int end) =>
        [.. Enumerable.Range(start, end - start).Select(address => _target.Peek((uint)address))];

    // The last line, from 0, that has a word that changes the dictionary, or -1. The words that DEFINER makes do too.
    private static int LastDefinition((string Text, List<string> Words, char? Open)[] lines)
    {
        HashSet<string> defining = [with(StringComparer.OrdinalIgnoreCase), .. s_defining];
        int last = -1;
        for (int index = 0; index < lines.Length; index++)
        {
            string? before = null;
            foreach (string word in lines[index].Words)
            {
                if (defining.Contains(word)) { last = index; }
                if ("DEFINER".Equals(before, StringComparison.OrdinalIgnoreCase)) { defining.Add(word); }
                before = word;
            }
        }

        return last;
    }

    // Reads a line as the ROM does, less a comment that a backslash starts: its text, its words without comments, text
    // and the character of ASCII, and the delimiter that a comment or text lacks. After a delimiter a word can follow
    // at once.
    private static (string Text, List<string> Words, char? Open) Scan(string line)
    {
        string text = line.Replace('\t', ' ').Trim();
        List<string> words = [];
        int next = 0;
        while (Next() is { } word)
        {
            if (word == Comment) { return (text[..(next - 1)].TrimEnd(), words, null); }
            words.Add(word);
            if (word.Equals("ASCII", StringComparison.OrdinalIgnoreCase)) { Next(); }
            char? delimiter = word switch { "(" => ')', ".\"" => '"', _ => null };
            if (delimiter is not { } end) { continue; }

            // The text begins after a space, and what ends it doesn't count at its start.
            int start = Math.Min(next + 1, text.Length);
            while (start < text.Length && text[start] == end) { start++; }
            int at = text.IndexOf(end, start);
            if (at < 0) { return (text, words, end); }
            next = at + 1;
        }

        return (text, words, null);

        string? Next()
        {
            while (next < text.Length && text[next] == ' ') { next++; }
            int start = next;
            while (next < text.Length && text[next] != ' ') { next++; }
            return start == next ? null : text[start..next];
        }
    }

    // A line's characters, as the ROM has them.
    private byte[] Codes(int number)
    {
        (string text, _, char? open) = _lines[number - 1];
        if (open is { } delimiter) { throw Error(number, $"there is no {delimiter} on the line"); }
        if (text.Length > LongestText)
        {
            throw Error(number, $"the line has {text.Length} characters, more than the {LongestText} that FORTH takes");
        }

        return [.. text.Select(character => Code(number, character))];
    }

    // Puts a line where the ROM has the one that is typed, as it is when ENTER ends it, and runs until the next.
    private void Run(int number, byte[] text)
    {
        int rows = (text.Length + 2 + Columns - 1) / Columns;
        int start = _inputEnd - (rows * Columns);

        // What the ROM prints goes above the line, and the line may not cover it.
        if (Word(_printAddress) > start - (2 * Columns)) { ClearScreen(); }
        for (int address = start; address < _inputEnd; address++) { Poke(address, Space); }
        Poke(start, 0);
        for (int index = 0; index < text.Length; index++) { Poke(start + 1 + index, text[index]); }
        int end = start + 1 + text.Length;
        Poke(end, Cursor);
        PokeWord(_inputBuffer, start);
        PokeWord(_inputLine, start);
        PokeWord(_cursor, end);
        PokeWord(_inputLineEnd, end + 1);
        byte state = _target.Peek(_inputState);
        Poke(_inputState, (byte)((state & ~_takesKeys) | _lineDone));

        byte error = NoError;
        JupiterAceMachine machine = _target.Machine;
        for (int cycle = 0; !(machine.Processor.IsInstructionBoundary && _target.WaitsForLine); cycle++)
        {
            if (cycle == LongestLine)
            {
                throw Error(number, "the line doesn't end. What starts the program goes after the last definition");
            }

            machine.StepCycle();
            if (_target.Peek(_error) is not NoError and byte code) { error = code; }
            if (!machine.Processor.IsInstructionBoundary) { continue; }
            _low = Math.Min(_low, Word(_dictionaryEnd));
            _hasMoved |= machine.Processor.Registers.PC == _moves;
        }

        if (Caller != _nextLine && Caller != _unknownWord)
        {
            throw Error(number, "the line asks for input. What starts the program goes after the last definition");
        }

        if (error != NoError) { throw Error(number, $"ERROR {error}, {Meaning(error)}"); }

        // A word that the ROM doesn't know stays in the line, with what comes after it.
        string left = string.Concat(Enumerable.Range(Word(_inputBuffer) + 1, _inputEnd - Word(_inputBuffer) - 1)
            .Where(address => address != Word(_cursor))
            .Select(address => _target.Peek((uint)address) switch
            {
                JupiterAceDebugTarget.Pound => PoundSign,
                Copyright => CopyrightSign,
                byte code => (char)code
            })).Trim(' ', '\0');

        if (left.Length != 0) { throw Error(number, $"FORTH doesn't know {left.Split(' ')[0]}"); }
    }

    // Notes the parts of lists that a line compiled: what it added, without words' headers and data.
    private void AddParts(int line, int before, int after)
    {
        foreach (JupiterAceWord word in _dictionary.Words())
        {
            if (word.End <= before || word.Start >= after) { continue; }
            if (_dictionary.ListStart(word) is not { } list) { continue; }
            int start = Math.Max(before, list);
            int end = Math.Min(after, ListEnd(list, word.End));
            if (start < end) { _parts.Add((line, start, end)); }
            else if (word.Start >= before) { _heads.Add((line, list)); }

            // What the words do that a defining or compiling word makes is a list of its own.
            for (int cell = start; cell < end; cell += _dictionary.CellSize((uint)cell))
            {
                if (Word(cell) == _endDefining || Word(cell) == _endCompiling)
                {
                    _heads.Add((line, cell + ActionSize));
                }
            }
        }
    }

    // Where a list ends: after its `;`, as data can follow it, or where the word does when it isn't finished.
    private int ListEnd(int list, int end)
    {
        for (int cell = list; cell < end; cell += _dictionary.CellSize((uint)cell))
        {
            if (Word(cell) == _exit) { return cell + 2; }
        }

        return end;
    }

    // CLS, but for the line that is typed.
    private void ClearScreen()
    {
        for (int address = _screen; address < Word(_inputBuffer); address++) { Poke(address, Space); }
        PokeWord(_printAddress, _screen);
    }

    private byte Code(int number, char character) => character switch
    {
        PoundSign => JupiterAceDebugTarget.Pound,
        CopyrightSign => Copyright,
        >= ' ' and < (char)0x7F => (byte)character,
        _ => throw Error(number, $"the Jupiter Ace has no {character}")
    };

    // The errors that the ROM's source has in its ErrorCode.
    private static string Meaning(byte error) => error switch
    {
        1 => "not enough memory",
        2 => "the data stack has too few numbers",
        3 => "BREAK",
        4 => "a word that only compiles, outside a definition",
        5 => "words that belong together, such as IF and THEN, don't match",
        6 => "a word's name is missing or too long",
        7 => "PICK or ROLL without a positive number",
        8 => "a floating point number is too large",
        9 => "AT or PLOT outside the screen, or in the line itself",
        10 => "the tape",
        11 => "REDEFINE or FORGET can't be done",
        12 => "the newest word isn't finished",
        13 => "the word isn't there, or is in the ROM",
        14 => "LIST or EDIT of a word that isn't a list",
        _ => "one of the program's own"
    };

    private InvalidDataException Error(int line, string message) =>
        new(string.Create(CultureInfo.InvariantCulture, $"{_path}({line}): error: {message}."));

    private void Poke(int address, byte value) => _target.Poke((uint)address, value);

    private void PokeWord(int address, int value)
    {
        Poke(address, (byte)value);
        Poke(address + 1, (byte)(value >> 8));
    }

    private int Word(int address) => _target.Peek((uint)address) | (_target.Peek((uint)address + 1) << 8);
}
