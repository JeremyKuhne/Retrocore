// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;

namespace Retrocore.Hosting;

/// <summary>
///  A release of Altair BASIC the debugger knows: where its routines are, and the state besides its pointers that the
///  debugger reads and sets.
/// </summary>
/// <remarks>
///  <para>
///   BASIC is a program in RAM, so nothing says which release, if any, is there but its own bytes. The addresses were
///   read from MITS's tapes, by following each routine; Microsoft's names for them are those its later 8080 BASICs use.
///  </para>
/// </remarks>
/// <param name="Dialect">The dialect, with the release's own pointers.</param>
/// <param name="Rom">Where the release runs statements, stops and reports errors.</param>
/// <param name="StatementTable">The table of the statements' routines, which <c>GONE</c> dispatches through.</param>
/// <param name="SavedText">
///  SAVTXT, where <c>NEWSTT</c> keeps the text pointer for CONT; null in 4K BASIC, which has no CONT.
/// </param>
/// <param name="Temporaries">
///  TEMPPT, the pointer to the first free string temporary, with the temporaries after it; null in 4K BASIC.
/// </param>
/// <param name="SubscriptFlag">SUBFLG, whether names may have subscripts now; null in 4K BASIC.</param>
internal sealed record AltairBasicRelease(
    AltairBasicDialect Dialect,
    BasicRom Rom,
    ushort StatementTable,
    ushort? SavedText,
    ushort? Temporaries,
    ushort? SubscriptFlag)
{
    // RST 2, CHRGET, which GONE starts with, and LXI D and LXI H.
    private const byte ReadCharacter = 0xD7;
    private const byte LoadDE = 0x11;
    private const byte LoadHL = 0x21;

    // How far into GONE the statement table's address is.
    private const int TableLoad = 21;

    /// <summary>
    ///  Gets the releases.
    /// </summary>
    internal static IReadOnlyList<AltairBasicRelease> All { get; } =
    [
        // The end of the program is the prompt's own first instruction in 4K BASIC, though its 4.0 enters the prompt an
        // instruction further on from its first questions.
        new(
            AltairBasicDialect.FourK32,
            Places(0x0421, 0x043E, prompt: 0x01F9, error: 0x01D5, run: 0x02A1, resume: 0, stop: 0x01F8, end: 0x01F9),
            StatementTable: 0x00D2,
            SavedText: null,
            Temporaries: null,
            SubscriptFlag: null),
        new(
            AltairBasicDialect.FourK40,
            Places(0x042F, 0x044C, prompt: 0x0201, error: 0x01DB, run: 0x02A9, resume: 0, stop: 0x01FE, end: 0x01FF),
            StatementTable: 0x00CC,
            SavedText: null,
            Temporaries: null,
            SubscriptFlag: null),
        new(
            AltairBasicDialect.EightK32,
            Places(
                0x058D,
                0x05B1,
                prompt: 0x02FB,
                error: 0x02D4,
                run: 0x06AE,
                resume: 0x061B,
                stop: 0x05F9,
                end: 0x05FA,
                stopKind: BasicRom.StopOrInput),
            StatementTable: 0x0170,
            SavedText: 0x0237,
            Temporaries: 0x021D,
            SubscriptFlag: 0x0235),
        new(
            AltairBasicDialect.EightK40,
            Places(0x060C, 0x0630, prompt: 0x02F7, error: 0x02D1, run: 0x079C, resume: 0x06AD, stop: 0x0688, end: 0x0689),
            StatementTable: 0x015B,
            SavedText: 0x0243,
            Temporaries: 0x0228,
            SubscriptFlag: 0x0240)
    ];

    /// <summary>
    ///  Tests whether this release is in memory: <c>GONE</c> pushes <c>NEWSTT</c>'s address to return to, and loads the
    ///  statement table's.
    /// </summary>
    /// <param name="target">The machine.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsIn(DebugTargetBase target)
    {
        ushort gone = Rom.Gone;
        return target.BasicPeek(gone) == ReadCharacter
            && target.BasicPeek((ushort)(gone + 1)) == LoadDE
            && Word(gone + 2) == Rom.StatementStart
            && target.BasicPeek((ushort)(gone + TableLoad)) == LoadHL
            && Word(gone + TableLoad + 1) == StatementTable;

        int Word(int address) => target.BasicPeek((ushort)address) | (target.BasicPeek((ushort)(address + 1)) << 8);
    }

    // STOP, END and Control-C all pass one place, where the statement tells which, and go on to the one a program that
    // runs off its last line reaches.
    private static BasicRom Places(
        ushort statementStart,
        ushort gone,
        ushort prompt,
        ushort error,
        ushort run,
        ushort resume,
        ushort stop,
        ushort end,
        string stopKind = "STOP")
    {
        Dictionary<ushort, string> stops = new() { [stop] = stopKind, [end] = "ENDCON" };
        return new(statementStart, gone, prompt, error, run, resume, stops);
    }
}
