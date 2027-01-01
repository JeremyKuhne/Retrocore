// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

/// <summary>
///  AppleSoft's interpreter on a launched Apple II or Apple IIgs, for the BASIC thread: where its statements start,
///  its errors, and its state in page zero, which are the same in all of its versions.
/// </summary>
/// <remarks>
///  <para>
///   <c>GONE</c> is <c>JSR CHRGET</c>, then <c>JSR GONE3</c> to run the statement <c>CHRGET</c> fetched. ProDOS's
///   BASIC.SYSTEM turns <c>TRACE</c> on and takes the "#" that <c>TRACE</c> prints before <c>GONE</c>, so it sees every
///   statement start: it fetches the statement's first character itself and jumps to the <c>JSR GONE3</c>, past
///   <c>GONE</c>.
///  </para>
/// </remarks>
/// <param name="target">The machine.</param>
internal sealed class AppleSoftInterpreter(DebugTargetBase target)
{
    /// <summary>
    ///  The bytes a FOR keeps on the stack.
    /// </summary>
    internal const int ForSize = 18;

    /// <summary>
    ///  The bytes a GOSUB keeps on the stack: its five over the statement fetcher's return address, which RETURN uses.
    /// </summary>
    internal const int GosubSize = 7;

    /// <summary>
    ///  The stack pointer <c>STKINI</c> sets, with its bottom entry, which <c>FNDFOR</c> must not take for a FOR, at
    ///  <c>$01FF</c>.
    /// </summary>
    internal const byte EmptyStack = 0xFE;

    // The page-zero flags that AppleSoft's stack reset (STKINI) and MAIN set: the string temporaries, subscripts
    // allowed, the direct-mode line, and ONERR off.
    private const ushort TempPointer = 0x52;
    private const byte FirstTemporary = 0x55;
    private const ushort SubscriptFlag = 0x14;
    private const ushort CurrentLineHigh = 0x76;
    private const ushort ErrorFlag = 0xD8;

    // The text pointer, inside CHRGET, which runs from $B1 to its RTS at $C8 (CHRRTS); the
    // stack pointer NEWSTT saves (REMSTK); the current line (CURLIN).
    private const ushort TextPointerAddress = 0xB8;
    private const ushort CharacterFetch = 0xB1;
    private const ushort CharacterFetchReturn = 0xC8;
    private const ushort StatementStack = 0xF8;
    private const ushort CurrentLine = 0x75;
    private const byte OnErrActive = 0x80;

    private const int GoneFetchLength = 3;
    private const byte RtiOpcode = 0x40;

    // The errors by the code ERROR is given in X, which is also what ONERR leaves at 222.
    private static readonly Dictionary<int, string> s_errors = new()
    {
        [0] = "NEXT WITHOUT FOR",
        [16] = "SYNTAX",
        [22] = "RETURN WITHOUT GOSUB",
        [42] = "OUT OF DATA",
        [53] = "ILLEGAL QUANTITY",
        [69] = "OVERFLOW",
        [77] = "OUT OF MEMORY",
        [90] = "UNDEF'D STATEMENT",
        [107] = "BAD SUBSCRIPT",
        [120] = "REDIM'D ARRAY",
        [133] = "DIVISION BY ZERO",
        [149] = "ILLEGAL DIRECT",
        [163] = "TYPE MISMATCH",
        [176] = "STRING TOO LONG",
        [191] = "FORMULA TOO COMPLEX",
        [210] = "CAN'T CONTINUE",
        [224] = "UNDEF'D FUNCTION"
    };

    // Whether GONE's JSR CHRGET has run since NEWSTT and its JSR GONE3 has not yet: GONE started this statement. Kept
    // as instructions are fetched, so an interrupt between the two leaves it as it was.
    private bool _goneFetching;

    // Whether the last instruction was an RTI: an interrupt that came at an instruction boundary returns to it, which
    // starts nothing that the boundary did not start before the interrupt.
    private bool _returnedFromInterrupt;

    /// <summary>
    ///  Gets the ROM's addresses, or null when it has neither its source nor its symbol file.
    /// </summary>
    internal BasicRom? Rom { get; private set; }

    /// <summary>
    ///  Gets the text pointer.
    /// </summary>
    internal int TextPointer => target.Peek(TextPointerAddress) | (target.Peek(TextPointerAddress + 1) << 8);

    /// <summary>
    ///  Tests whether an address is in <c>CHRGET</c>, which AppleSoft copies into page zero and runs there: it is
    ///  AppleSoft's, so Step Into on CALL stops in the machine code CALL runs, not where CALL's address is fetched.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it is in <c>CHRGET</c>.</returns>
    internal static bool InCharacterFetch(uint address) => address is >= CharacterFetch and <= CharacterFetchReturn;

    /// <summary>
    ///  Gets the address of the stack's top as the current statement started.
    /// </summary>
    internal int Stack => 0x0100 + target.Peek(StatementStack) + 1;

    /// <summary>
    ///  Takes the ROM's addresses from its source.
    /// </summary>
    /// <param name="symbols">The assembled source's symbols, or null without one.</param>
    internal void SetSource(IReadOnlyDictionary<string, long>? symbols) => Rom = BasicRom.From(
        symbols,
        "MAIN",
        run: "RUN",
        resume: "CONT",
        [("STOP", "STOP"), ("END", "END"), ("ENDCON", "ENDCON")]);

    /// <summary>
    ///  Follows the statement dispatch at each instruction fetched; an interrupt's response fetches none.
    /// </summary>
    /// <param name="address">The instruction's address.</param>
    /// <param name="opcode">Its opcode.</param>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    internal void ObserveFetch(uint address, byte opcode)
    {
        _returnedFromInterrupt = opcode == RtiOpcode;
        if (Rom is not { } rom) { return; }
        if (address == rom.Gone)
        {
            _goneFetching = true;
        }
        else if (address == (uint)(rom.Gone + GoneFetchLength) || address == rom.StatementStart)
        {
            _goneFetching = false;
        }
    }

    /// <summary>
    ///  Forgets what <see cref="ObserveFetch"/> followed, for instructions that ran unobserved.
    /// </summary>
    internal void Forget()
    {
        _goneFetching = false;
        _returnedFromInterrupt = false;
    }

    /// <summary>
    ///  Finds the statement that starts at an address: at <c>GONE</c>, with the text pointer before it, or at
    ///  <c>GONE</c>'s <c>JSR GONE3</c> with the text pointer on it when <c>GONE</c> did not run first. Neither starts one
    ///  again when an interrupt returns there.
    /// </summary>
    /// <param name="pc">The address of the instruction about to run.</param>
    /// <returns>The statement's line and address, or null when none starts there.</returns>
    internal (int Line, int Address)? StatementStart(ushort pc)
    {
        if (_returnedFromInterrupt || Rom is not { } rom) { return null; }
        if (pc == rom.Gone) { return (target.BasicCurrentLine, TextPointer + 1); }
        return pc == rom.Gone + GoneFetchLength && !_goneFetching ? (target.BasicCurrentLine, TextPointer) : null;
    }

    /// <summary>
    ///  Describes the error that <c>ERROR</c> is about to report.
    /// </summary>
    /// <param name="code">X.</param>
    /// <returns>The error, and whether <c>ONERR</c> takes it.</returns>
    internal (int Code, string Message, bool Handled) Error(int code)
    {
        string message = s_errors.TryGetValue(code, out string? text) ? $"?{text} ERROR" : $"error {code}";
        return (code, message, (target.Peek(ErrorFlag) & OnErrActive) != 0);
    }

    /// <summary>
    ///  Runs a statement next, where the CPU is at the start of another.
    /// </summary>
    /// <param name="line">The statement's line.</param>
    /// <param name="textPointer">The address before it.</param>
    /// <param name="pc">Where the CPU is.</param>
    /// <returns>
    ///  Where the CPU goes on: past <c>GONE</c>'s <c>JSR CHRGET</c>, as under BASIC.SYSTEM, the old statement's first
    ///  character is already fetched, so it is back at <c>GONE</c> to fetch the new one's. The stack is the same at both.
    /// </returns>
    internal ushort SetStatement(int line, int textPointer, ushort pc)
    {
        target.Poke(CurrentLine, (byte)line);
        target.Poke(CurrentLine + 1, (byte)(line >> 8));
        target.Poke(TextPointerAddress, (byte)textPointer);
        target.Poke(TextPointerAddress + 1, (byte)(textPointer >> 8));
        return Rom is { } rom && pc == rom.Gone + GoneFetchLength ? rom.Gone : pc;
    }

    /// <summary>
    ///  Puts page zero and the stack as they are at the prompt, for a CPU that goes to it with <see cref="EmptyStack"/>.
    /// </summary>
    internal void ClearForPrompt()
    {
        target.Poke(TempPointer, FirstTemporary);
        target.Poke(SubscriptFlag, 0);
        target.Poke(CurrentLineHigh, 0xFF);
        target.Poke(ErrorFlag, 0);
        target.Poke(0x01FF, 0);
    }
}
