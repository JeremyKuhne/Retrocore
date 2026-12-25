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
///   read from MITS's tapes and disks, by following each routine; Microsoft's names for them are those its later 8080
///   BASICs use.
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
/// <param name="SavedStack">
///  SAVSTK, where <c>NEWSTT</c> keeps the stack pointer for an error; null in 4K and 8K BASIC.
/// </param>
internal sealed record AltairBasicRelease(
    BasicDialect Dialect,
    BasicRom Rom,
    ushort StatementTable,
    ushort? SavedText,
    ushort? Temporaries,
    ushort? SubscriptFlag,
    ushort? SavedStack = null)
{
    // RST 2, CHRGET, which GONE starts with but for Disk BASIC 300-5-F's, which calls it, and LXI D and LXI H.
    private const byte ReadCharacter = 0xD7;
    private const byte Call = 0xCD;
    private const byte LoadDE = 0x11;
    private const byte LoadHL = 0x21;

    // How far past CHRGET the statement table's address is.
    private const int TableLoad = 20;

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
            SubscriptFlag: 0x0240),
        Extended(
            AltairExtendedDialect.Extended40,
            Places(0x0EAD, 0x0EEC, prompt: 0x08B9, error: 0x0848, run: 0x11B4, resume: 0x1025, stop: 0x0FE7, end: 0x0FE8)),
        Extended(
            AltairExtendedDialect.Extended41,
            Places(0x0E39, 0x0E78, prompt: 0x08C2, error: 0x0851, run: 0x1140, resume: 0x0FB1, stop: 0x0F73, end: 0x0F74)),
        Extended(
            AltairExtendedDialect.Disk40,
            Places(0x12A8, 0x12E7, prompt: 0x0C43, error: 0x0BC5, run: 0x15B7, resume: 0x1428, stop: 0x13EA, end: 0x13EB)),
        Extended(
            AltairExtendedDialect.Disk41,
            Places(0x123B, 0x127A, prompt: 0x0C52, error: 0x0BD4, run: 0x154A, resume: 0x13BB, stop: 0x137D, end: 0x137E)),
        Extended(
            AltairExtendedDialect.Disk50,
            Places(0x1239, 0x1274, prompt: 0x0D9F, error: 0x0D21, run: 0x15DD, resume: 0x139B, stop: 0x135D, end: 0x135E)),
        Extended(
            AltairExtendedDialect.Disk300C,
            Places(0x122C, 0x1267, prompt: 0x0D9B, error: 0x0D1D, run: 0x151D, resume: 0x138E, stop: 0x1350, end: 0x1351)),
        Extended(
            AltairExtendedDialect.Disk300F,
            Places(0x1280, 0x12BF, prompt: 0x0DCF, error: 0x0D5C, run: 0x1586, resume: 0x13EC, stop: 0x13AA, end: 0x13AB),
            statementTable: 0x0048)
    ];

    /// <summary>
    ///  Tests whether this release is in memory: <c>GONE</c> pushes <c>NEWSTT</c>'s address to return to, and loads the
    ///  statement table's.
    /// </summary>
    /// <param name="target">The machine.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsIn(DebugTargetBase target)
    {
        byte first = target.BasicPeek(Rom.Gone);
        if (first is not (ReadCharacter or Call)) { return false; }
        int at = Rom.Gone + (first == Call ? 3 : 1);
        return target.BasicPeek((ushort)at) == LoadDE
            && Word(at + 1) == Rom.StatementStart
            && target.BasicPeek((ushort)(at + TableLoad)) == LoadHL
            && Word(at + TableLoad + 1) == StatementTable;

        int Word(int address) => target.BasicPeek((ushort)address) | (target.BasicPeek((ushort)(address + 1)) << 8);
    }

    // Extended and Disk BASIC's, whose dialects know where their state is.
    private static AltairBasicRelease Extended(AltairExtendedDialect dialect, BasicRom rom, ushort statementTable = 0x003B) =>
        new(
            dialect,
            rom,
            statementTable,
            (ushort)dialect.SavedText,
            (ushort)dialect.Temporaries,
            (ushort)dialect.SubscriptFlag,
            (ushort)dialect.SavedStack);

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
