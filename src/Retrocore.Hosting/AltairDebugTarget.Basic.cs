// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Machines.Altair;

namespace Retrocore.Hosting;

// Altair BASIC: the BASIC thread, while a release AltairBasicRelease knows is in memory.
internal sealed partial class AltairDebugTarget
{
    // FOR's token, variable, step's sign, step, limit, line and text pointer.
    private const int ForEntrySize = 16;

    // Extended BASIC's, with a byte more: whether the loop is an integer's.
    private const int ExtendedForEntrySize = 17;

    // How far up from the stack pointer NEWSTT's address is looked for: the room an expression's evaluation takes.
    private const int StackSearch = 512;

    // The errors, by the code ERROR takes, twice the message's place in BASIC's table of two-letter names; the 1975
    // Reference Manual's Appendix C says what each means, and the 1977 one's MO, which only 8K BASIC 4.0 has. 4K BASIC
    // has those up to ID.
    private static readonly string[] s_errors =
    [
        "NF: NEXT without FOR", "SN: Syntax error", "RG: RETURN without GOSUB", "OD: Out of data",
        "FC: Function call error", "OV: Overflow", "OM: Out of memory", "US: Undefined statement", "BS: Bad subscript",
        "DD: Double dimension", "/0: Division by zero", "ID: Illegal direct", "TM: Type mismatch",
        "OS: Out of string space", "LS: Long string", "ST: String temporaries", "CN: Continue error",
        "UF: Undefined function", "MO: Missing operand"
    ];

    // Extended and Disk BASIC's messages by error code: 1-23, then the disk's from 50, as their tables have them.
    private static readonly Dictionary<int, string> s_extendedErrors = new()
    {
        [1] = "NEXT without FOR", [2] = "Syntax error", [3] = "RETURN without GOSUB", [4] = "Out of data",
        [5] = "Illegal function call", [6] = "Overflow", [7] = "Out of memory", [8] = "Undefined line number",
        [9] = "Subscript out of range", [10] = "Redimensioned array", [11] = "Division by zero", [12] = "Illegal direct",
        [13] = "Type mismatch", [14] = "Out of string space", [15] = "String too long",
        [16] = "String formula too complex", [17] = "Can't continue", [18] = "Undefined user function",
        [19] = "No RESUME", [20] = "RESUME without error", [22] = "Missing operand", [23] = "Line buffer overflow",
        [50] = "FIELD overflow", [51] = "Internal error", [52] = "Bad file number", [53] = "File not found",
        [54] = "Bad file mode", [55] = "File already open", [56] = "Disk not mounted", [57] = "Disk I/O error",
        [58] = "File already exists", [59] = "Set to non-disk string", [60] = "Disk already mounted", [61] = "Disk full",
        [62] = "Input past end", [63] = "Bad record number", [64] = "Bad file name", [65] = "Mode-mismatch",
        [66] = "Direct statement in file", [67] = "Too many files", [68] = "Out of random blocks",
        [69] = "File link error", [70] = "Bad random sector"
    };

    private AltairBasicRelease? _release;

    /// <inheritdoc/>
    public override bool HostsBasic => true;

    /// <inheritdoc/>
    public override BasicDialect? Basic => Release?.Dialect;

    /// <inheritdoc/>
    public override BasicRom? BasicRom => Release?.Rom;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   <see cref="BasicRom"/> is there only while BASIC's own bytes are.
    ///  </para>
    /// </remarks>
    public override bool BasicRomInMemory => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The debugger knows where the releases' routines are without a source, before one is in memory.
    ///  </para>
    /// </remarks>
    public override bool HasBasicSource => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Long enough to load Disk BASIC and answer each of BASIC's first questions at a key a second.
    ///  </para>
    /// </remarks>
    public override double BasicBootSeconds => 60;

    /// <inheritdoc/>
    public override int BasicTextPointer => _machine.Processor.Registers.HL;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The stack as the statement began, which is all there is above <c>NEWSTT</c>'s address, pushed for the
    ///   statement to return to. Between statements it is the stack itself.
    ///  </para>
    /// </remarks>
    public override int BasicStack
    {
        get
        {
            int top = _machine.Processor.Registers.SP;
            if (Release is not { } release) { return top; }
            for (int at = top; at < Math.Min(top + StackSearch, 0xFFFE); at++)
            {
                if (Word(at) == release.Rom.StatementStart) { return at + 2; }
            }

            return top;
        }
    }

    /// <inheritdoc/>
    public override int BasicLiveStack => _machine.Processor.Registers.SP;

    /// <inheritdoc/>
    public override int BasicForSize => Release?.Dialect is AltairExtendedDialect ? ExtendedForEntrySize : ForEntrySize;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC asks how much memory to use and how wide the terminal is, where Return takes the default, and then which
    ///   functions to keep, "WANT SIN?" or, in 4K BASIC 4.0, "SIN?", where a Y, and then Return, keeps them all. From 4.1
    ///   on Extended and Disk BASIC ask which "LINEPRINTER?" there is, and ask again until one is given: C, the 88-C700.
    ///   Disk BASIC asks how many drives and files there are, where Return takes the default too.
    ///  </para>
    /// </remarks>
    public override char BasicPromptKey(BasicDialect? dialect)
    {
        string question = _machine.Terminal.Line(_machine.Terminal.CursorRow).TrimEnd();
        bool functions = question == "SIN?" || (question.StartsWith("WANT ", StringComparison.Ordinal) && question.EndsWith('?'));
        return functions ? 'Y' : question == "LINEPRINTER?" ? 'C' : '\r';
    }

    /// <inheritdoc/>
    public override (int Code, string Message, bool Handled) BasicError()
    {
        int code = _machine.Processor.Registers.E;
        if (Release?.Dialect is AltairExtendedDialect extended)
        {
            // ON ERROR GOTO takes an error unless one is being handled.
            string text = code <= extended.LastError ? s_extendedErrors.GetValueOrDefault(code, "Unprintable error") : "Unprintable error";
            return (code, text, Word(extended.ErrorLine) != 0 && BasicPeek((ushort)extended.ErrorFlag) == 0);
        }

        string message = code % 2 == 0 && code / 2 < s_errors.Length ? s_errors[code / 2] : "Error";
        return (code, message, false);
    }

    /// <inheritdoc/>
    public override void SetBasicStatement(int line, int textPointer)
    {
        if (Release is not { } release) { return; }
        if (release.SavedText is { } saved)
        {
            SetWord(saved, MicrosoftSavedText.For(Word, Word(release.Dialect.Pointers.ProgramStart), textPointer));
        }

        SetWord(release.Dialect.Pointers.CurrentLine, line);
        _machine.Processor.Registers = _machine.Processor.Registers with { HL = (ushort)textPointer };
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As BASIC's stack reset does: the stack starts at STKTOP with a zero at its base, which ends the search for a
    ///   FOR entry, and all but 4K BASIC frees its string temporaries, allows subscripts and forgets where CONT would go on.
    ///   Direct mode is marked.
    ///  </para>
    /// </remarks>
    public override void EnterBasicPrompt(BasicRom rom)
    {
        if (Release is not { } release) { return; }
        BasicPointers pointers = release.Dialect.Pointers;
        int stack = Word(pointers.StackTop ?? 0) - 2;
        SetWord(stack, 0);
        if (release.Temporaries is { } temporaries) { SetWord(temporaries, temporaries + 2); }
        if (release.SubscriptFlag is { } subscripts) { BasicPoke(subscripts, 0); }
        if (release.SavedStack is { } saved) { SetWord(saved, stack + 2); }
        if (pointers.ContinueText != 0) { SetWord(pointers.ContinueText, 0); }
        SetWord(pointers.CurrentLine, 0xFFFF);
        _machine.Processor.Registers = _machine.Processor.Registers with { SP = (ushort)stack, PC = rom.Prompt };
        Stepper.Calls.Reset();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC itself, from <c>$0000</c> up to the program, and the boot PROMs: what a BASIC step into machine code steps
    ///   over.
    ///  </para>
    /// </remarks>
    public override bool InRom(uint address) =>
        _machine.Bus.Area((ushort)address) is not (AltairMemoryArea.None or AltairMemoryArea.Ram)
            || (Release is { } release && address < Word(release.Dialect.Pointers.ProgramStart));

    // The release in memory, or null: the one found last while it is still there.
    private AltairBasicRelease? Release
    {
        get
        {
            if (_release is { } last && last.IsIn(this)) { return last; }
            _release = null;
            foreach (AltairBasicRelease release in AltairBasicRelease.All)
            {
                if (release.IsIn(this)) { return _release = release; }
            }

            return null;
        }
    }

    private int Word(int address) => BasicPeek((ushort)address) | (BasicPeek((ushort)(address + 1)) << 8);

    private void SetWord(int address, int value)
    {
        BasicPoke((ushort)address, (byte)value);
        BasicPoke((ushort)(address + 1), (byte)(value >> 8));
    }
}
