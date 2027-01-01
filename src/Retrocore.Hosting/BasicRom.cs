// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Where a machine's BASIC ROM runs statements, stops and reports errors, from the SDK's source or symbol file of the
///  ROM that is running, or for a cartridge without one, from the cartridge. Each is a place as
///  <see cref="IBasicRuntime.Place"/> gives it.
/// </summary>
/// <param name="StatementStart">
///  The statement fetcher, <c>NEWSTT</c>, where BASIC is between statements and saves its stack.
/// </param>
/// <param name="Gone">
///  Where each statement starts, <c>GONE</c>: the current line number is set, and the text pointer is at the colon or
///  the line's start before the statement.
/// </param>
/// <param name="Prompt">Where the command loop starts: AppleSoft's <c>MAIN</c>, Level II's <c>READY</c>.</param>
/// <param name="Error">Where an error is reported, <c>ERROR</c>.</param>
/// <param name="Run">Where the <c>RUN</c> statement's handler starts.</param>
/// <param name="Continue">Where the <c>CONT</c> statement's handler starts.</param>
/// <param name="Stops">
///  Where a program stops, by what stops it: STOP, END, BREAK, running off the end of the program, or an error raised
///  past <paramref name="Error"/>.
/// </param>
internal sealed record BasicRom(
    ushort StatementStart,
    ushort Gone,
    ushort Prompt,
    ushort Error,
    ushort Run,
    ushort Continue,
    IReadOnlyDictionary<ushort, string> Stops)
{
    /// <summary>
    ///  The stop where Integer BASIC prints STOPPED AT, for Control-C and for an error in a running program.
    /// </summary>
    internal const string IntegerStop = "INTSTOP";

    /// <summary>
    ///  The stop where Apple-1 BASIC prints STOPPED AT, for a key typed while a program runs and for an error in a
    ///  running program.
    /// </summary>
    internal const string Apple1Stop = "A1STOP";

    /// <summary>
    ///  The stop at Integer BASIC's END, which STOPPED AT runs into.
    /// </summary>
    internal const string IntegerEnd = "INTEND";

    /// <summary>
    ///  Where Integer BASIC and Apple-1 BASIC run off the program's last line, an error, while the program still runs:
    ///  ERRMESS, which reports it, comes after BASIC has left the program.
    /// </summary>
    internal const string IntegerRanOff = "INTRANOFF";

    /// <summary>
    ///  Where a ROM raises an error by jumping into its error routine past the entry the debugger watches, as the
    ///  CoCo 3's <c>ONTRAP_UL</c> does for a missing ON ERR or ON BRK line: an error, which no handler takes.
    /// </summary>
    internal const string UnhookedError = "UNHOOKEDERROR";

    /// <summary>
    ///  The stop the Color Computer's STOP statement and BREAK key share, which runs on into the program's end.
    /// </summary>
    internal const string StopOrBreak = "STOPBREAK";

    /// <summary>
    ///  The stop only a STOP statement comes to, wherever it is in its line, as Locomotive BASIC's.
    /// </summary>
    internal const string StopStatement = "STOPSTATEMENT";

    /// <summary>
    ///  The stop only the key that breaks a program comes to, as Locomotive BASIC's.
    /// </summary>
    internal const string BreakKey = "BREAKKEY";

    /// <summary>
    ///  Spectrum BASIC's stop for STOP typed at INPUT.
    /// </summary>
    internal const string StopInInput = "STOPININPUT";

    /// <summary>
    ///  The stop Altair 8K BASIC 3.2's STOP, END and Control-C share with a Return alone typed at INPUT, which stops the
    ///  program too.
    /// </summary>
    internal const string StopOrInput = "STOPINPUT";

    /// <summary>
    ///  The stop TI BASIC's BREAK statement shares with the CLEAR key and the breakpoints that <c>BREAK 100</c> sets:
    ///  each prints BREAKPOINT AT and the line.
    /// </summary>
    internal const string Breakpoint = "BREAKPOINT";

    /// <summary>
    ///  The code of an error that has none and is of no line, as TI BASIC's for a FOR without NEXT, which RUN finds.
    /// </summary>
    internal const int NoLine = -2;

    /// <summary>
    ///  Gets the addresses from a ROM's assembled symbols.
    /// </summary>
    /// <param name="symbols">The symbols; null when the ROM has neither its source nor its symbol file.</param>
    /// <param name="prompt">The name of the command loop's entry.</param>
    /// <param name="run">The name of the <c>RUN</c> handler.</param>
    /// <param name="resume">The name of the <c>CONT</c> handler.</param>
    /// <param name="stops">The labels where a program stops, and what each means.</param>
    /// <returns>The addresses, or null when the symbols lack any of them.</returns>
    internal static BasicRom? From(
        IReadOnlyDictionary<string, long>? symbols,
        string prompt,
        string run,
        string resume,
        (string Label, string Kind)[] stops)
    {
        if (symbols is null) { return null; }
        Dictionary<ushort, string> found = [];
        foreach ((string label, string kind) in stops)
        {
            if (!symbols.TryGetValue(label, out long address)) { return null; }
            found[(ushort)address] = kind;
        }

        if (symbols.TryGetValue("NEWSTT", out long statement)
            && symbols.TryGetValue("GONE", out long gone)
            && symbols.TryGetValue(prompt, out long entry)
            && symbols.TryGetValue("ERROR", out long error)
            && symbols.TryGetValue(run, out long runs)
            && symbols.TryGetValue(resume, out long resumes))
        {
            return new BasicRom(
                (ushort)statement,
                (ushort)gone,
                (ushort)entry,
                (ushort)error,
                (ushort)runs,
                (ushort)resumes,
                found);
        }

        return null;
    }
}
