// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;

namespace Retrocore.Hosting;

/// <summary>
///  A BASIC a machine hosts: its dialect, where its ROM's routines are, and its interpreter's state, for the
///  debugger's BASIC thread.
/// </summary>
/// <remarks>
///  <para>
///   The dialect reads what every machine running that BASIC shares, such as the program's format. The rest, such as
///   where the interpreter keeps its stack and whether it is paged in, is the machine's, which says here. A machine
///   that can host a BASIC lists it before one is in memory, so a launch can boot to it.
///  </para>
/// </remarks>
internal interface IBasicRuntime : ILanguageRuntime
{
    /// <summary>
    ///  Gets BASIC's memory: what the CPU reads, except on a machine whose BASIC lives in RAM a ROM can be banked
    ///  over, as the Kaypro's does, and with the Apple III's extended addresses where Business BASIC uses them.
    /// </summary>
    IBasicMemory Memory { get; }

    /// <summary>
    ///  Gets the BASIC's dialect, which reads its program and its interpreter's state; null while the machine sees
    ///  none in memory, as before SOS loads the Apple III's Business BASIC from its disk. A machine may name
    ///  a BASIC it loads as a program before it is loaded, as the Kaypro names MBASIC.
    /// </summary>
    BasicDialect? Dialect { get; }

    /// <summary>
    ///  Gets whether the debugger has the source or the symbols of the BASIC this machine runs, or will load from its disk, which a
    ///  basic launch needs to find BASIC's prompt.
    /// </summary>
    bool HasSource { get; }

    /// <summary>
    ///  Gets how long, in the machine's time, a basic launch waits for BASIC's prompt after power-on.
    /// </summary>
    double BootSeconds { get; }

    /// <summary>
    ///  Gets whether a basic launch presses RETURN once a second on the way to BASIC's prompt, as the Model I's
    ///  MEMORY SIZE? needs.
    /// </summary>
    bool PressesReturnForPrompt { get; }

    /// <summary>
    ///  Gets the BASIC ROM's statement dispatch and command loop, or null when the SDK has neither the source nor
    ///  the symbols of the running ROM.
    /// </summary>
    BasicRom? Rom { get; }

    /// <summary>
    ///  Gets whether BASIC's code is in memory now, so <see cref="Rom"/>'s addresses are BASIC's: always, but on a
    ///  machine whose BASIC is a paged ROM, as the BBC Micro's is, only while it is paged in, and on one whose ROM runs
    ///  other programs, as the Model 100's does, only while BASIC is the program running.
    /// </summary>
    bool PagedIn { get; }

    /// <summary>
    ///  Gets whether <see cref="Memory"/> has BASIC's program and variables now: always, but on a machine that puts other
    ///  memory in their place while some of its ROM's routines run, as an MSX does.
    /// </summary>
    bool ProgramPagedIn { get; }

    /// <summary>
    ///  Gets whether the program can go to another place in memory while it runs, as when the ZX Interface 1 makes room for
    ///  its variables and channels below it, or the Apple III's <c>BGRAF.INV</c> for its graphics.
    /// </summary>
    bool ProgramMoves { get; }

    /// <summary>
    ///  Gets whether <see cref="Rom"/> is given only while the interpreter's code is in memory, as a target
    ///  whose BASIC is a program checks, so that the debugger need not find <see cref="BasicRom.Gone"/>'s
    ///  statement, or <see cref="BasicRom.StatementStart"/>'s when it brings BASIC back to its prompt, through
    ///  the CPU's view of memory, which may have a ROM banked over it, or where no loaded source covers it.
    /// </summary>
    bool RomInMemory { get; }

    /// <summary>
    ///  Gets whether BASIC is in direct mode, running no line of the program, as its dialect reads it, or
    ///  with no BASIC in memory.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A target whose BASIC runs a line that its dialect cannot see in memory alone says so here, as Level I's
    ///   READ, which keeps its line on the stack while it stores a DATA item.
    ///  </para>
    /// </remarks>
    bool InDirectMode { get; }

    /// <summary>
    ///  Gets what to do when BASIC is not in direct mode and the debugger cannot bring it there, for a target where
    ///  that can mean more than a program running; null for the session's own message. A target that gives one is
    ///  refused at once while <see cref="PagedIn"/> is false.
    /// </summary>
    string? AwayMessage { get; }

    /// <summary>
    ///  Gets the number of the BASIC line running, or last run.
    /// </summary>
    int CurrentLine { get; }

    /// <summary>
    ///  Gets the character a basic launch types where <see cref="PressesReturnForPrompt"/> says it types one: RETURN,
    ///  or the number of a BASIC in the TI-99/4A's menu.
    /// </summary>
    /// <param name="dialect">The BASIC the launched file names; null when it names none.</param>
    /// <returns>The character.</returns>
    char PromptKey(BasicDialect? dialect);

    /// <summary>
    ///  Gets where in BASIC's code an instruction is, as <see cref="Rom"/> gives its addresses.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It is the instruction's own address, except in a BASIC that is partly in another language: TI BASIC's prompt,
    ///   errors and commands are in GPL, so where the GPL interpreter fetches an instruction, this is that
    ///   instruction's address in GROM.
    ///  </para>
    /// </remarks>
    /// <param name="pc">The instruction's address.</param>
    /// <returns>The place.</returns>
    ushort Place(ushort pc);

    /// <summary>
    ///  Gets the statement that starts at an instruction: its line's number and the address of its first byte.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The Microsoft BASICs start every statement at <see cref="BasicRom.Gone"/>. A BASIC that starts them in
    ///   more than one place, or only sometimes at one, says so here, as AppleSoft does under ProDOS's BASIC.SYSTEM,
    ///   which enters each statement past <c>GONE</c>.
    ///  </para>
    /// </remarks>
    /// <param name="pc">The instruction's address.</param>
    /// <returns>The statement, or null when none starts there.</returns>
    (int Line, int Address)? StatementStart(ushort pc);

    /// <summary>
    ///  Gets the GOSUBs in progress, most recent first: the line each was in and the address before the place it
    ///  returns to; null when they are read from the CPU's stack by their tokens, as the Microsoft BASICs keep them.
    /// </summary>
    IReadOnlyList<(int Line, int TextPointer)>? Gosubs { get; }

    /// <summary>
    ///  Gets the calls in progress, most recent first, for a BASIC with more kinds than GOSUB, as BBC BASIC's PROCs
    ///  and FNs: the line each was made from, the address before the place it returns to, and its kind; null to take
    ///  <see cref="Gosubs"/>, each a GOSUB.
    /// </summary>
    IReadOnlyList<(int Line, int TextPointer, string Kind)>? Calls { get; }

    /// <summary>
    ///  Gets the variables of the running statement and of each caller that has others, most recent first, so that the
    ///  main program's are last; null for a BASIC whose variables are every frame's.
    /// </summary>
    IReadOnlyList<BasicScope>? Scopes { get; }

    /// <summary>
    ///  Gets the text pointer at the start of a statement, at <see cref="BasicRom.Gone"/>: the colon or line
    ///  start before the statement.
    /// </summary>
    int TextPointer { get; }

    /// <summary>
    ///  Gets the address of BASIC's most recent stack entry, a FOR or GOSUB, as saved when the statement began.
    /// </summary>
    int Stack { get; }

    /// <summary>
    ///  Gets the address of BASIC's most recent stack entry from the stack pointer, which is right at
    ///  <see cref="BasicRom.Gone"/> even where the saved one is stale, as AppleSoft's is after a GOSUB.
    /// </summary>
    int LiveStack { get; }

    /// <summary>
    ///  Gets the size of a FOR entry on BASIC's stack.
    /// </summary>
    int ForSize { get; }

    /// <summary>
    ///  Gets the size of a GOSUB entry on BASIC's stack, with anything left under it.
    /// </summary>
    int GosubSize { get; }

    /// <summary>
    ///  Describes the error being reported, at <see cref="BasicRom.Error"/>.
    /// </summary>
    /// <returns>
    ///  The error's code as BASIC gives it, or -1 where it gives none, or <see cref="BasicRom.NoLine"/>
    ///  where the error is of no line either; its message; and whether an error handler will take it.
    /// </returns>
    (int Code, string Message, bool Handled) Error();

    /// <summary>
    ///  Moves BASIC to another statement, at <see cref="BasicRom.Gone"/>: sets the current line and the text
    ///  pointer the statement fetch continues from. A statement start past <c>GONE</c> moves back to it.
    /// </summary>
    /// <param name="line">The line number.</param>
    /// <param name="textPointer">The address before the statement's first byte.</param>
    void SetStatement(int line, int textPointer);

    /// <summary>
    ///  Tests whether an address is one a BASIC step into machine code steps over now: the machine's ROM, a
    ///  cartridge's included, rather than RAM, and on some targets more, each saying which: the BBC Micro's I/O
    ///  pages, the CoCo 3's copy of its ROM in RAM while its map is in place, or MBASIC and CP/M from the BDOS up on
    ///  the Kaypro while MBASIC runs.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it is ROM, or what the target counts with it.</returns>
    bool InRom(uint address);

    /// <summary>
    ///  Puts a program in place of the one in memory, while BASIC is at its prompt or between statements.
    /// </summary>
    /// <param name="program">The program.</param>
    /// <exception cref="InvalidOperationException">It doesn't fit, or BASIC can't take it now.</exception>
    void Write(BasicProgram program);

    /// <summary>
    ///  Puts BASIC at its prompt, as after an error or a typed line: resets its stack and flags, marks direct
    ///  mode, and continues at the command loop. The CPU must be between instructions.
    /// </summary>
    /// <param name="rom">The ROM's addresses.</param>
    void EnterPrompt(BasicRom rom);
}
