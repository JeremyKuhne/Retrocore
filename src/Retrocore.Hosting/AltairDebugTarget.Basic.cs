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

    // How far up from the stack pointer NEWSTT's address is looked for: the room an expression's evaluation takes.
    private const int StackSearch = 512;

    // The errors, by the code ERROR takes, twice the message's place in BASIC's table of two-letter names; the 1975
    // Reference Manual's Appendix C says what each means, and the 1977 one's MO, which only 4.0 has. 4K BASIC has those
    // up to ID.
    private static readonly string[] s_errors =
    [
        "NF: NEXT without FOR", "SN: Syntax error", "RG: RETURN without GOSUB", "OD: Out of data",
        "FC: Function call error", "OV: Overflow", "OM: Out of memory", "US: Undefined statement", "BS: Bad subscript",
        "DD: Double dimension", "/0: Division by zero", "ID: Illegal direct", "TM: Type mismatch",
        "OS: Out of string space", "LS: Long string", "ST: String temporaries", "CN: Continue error",
        "UF: Undefined function", "MO: Missing operand"
    ];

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
    ///   Long enough to answer each of BASIC's first questions at a key a second.
    ///  </para>
    /// </remarks>
    public override double BasicBootSeconds => 30;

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
    public override int BasicForSize => ForEntrySize;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC asks how much memory to use and how wide the terminal is, where Return takes the default, and then which
    ///   functions to keep, "WANT SIN?" or, in 4K BASIC 4.0, "SIN?", where a Y, and then Return, keeps them all.
    ///  </para>
    /// </remarks>
    public override char BasicPromptKey(BasicDialect? dialect)
    {
        string question = _machine.Terminal.Line(_machine.Terminal.CursorRow).TrimEnd();
        bool functions = question == "SIN?" || (question.StartsWith("WANT ", StringComparison.Ordinal) && question.EndsWith('?'));
        return functions ? 'Y' : '\r';
    }

    /// <inheritdoc/>
    public override (int Code, string Message, bool Handled) BasicError()
    {
        int code = _machine.Processor.Registers.E;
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
    ///   As BASIC's stack reset does: the stack starts at STKTOP with a word at its base whose low byte, zero, ends the
    ///   search for a FOR entry, and 8K BASIC frees its string temporaries, allows subscripts and forgets where CONT would go on.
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
        if (release.Dialect.EightK) { SetWord(pointers.ContinueText, 0); }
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
        _machine.Bus.Area((ushort)address) is AltairMemoryArea.Dbl or AltairMemoryArea.Mbl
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
