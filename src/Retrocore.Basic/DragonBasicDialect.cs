// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  The Dragon's Extended Color BASIC, with the words DragonDOS adds when its ROM is fitted.
/// </summary>
/// <remarks>
///  <para>
///   It is Color and Extended Color BASIC in one ROM, whose words, and so tokens, are in another order: from <c>LET</c>
///   on, the same byte is mostly another word than on a Color Computer. The rest is <see cref="ColorBasicDialect"/>'s:
///   the way a line is crunched, listed and laid out in memory, and the direct page.
///  </para>
///  <para>
///   The tables are the ROM's, the same in every Dragon's, and DragonDOS 1.0's, which SuperDOS shares. <i>Inside the
///   Dragon</i> (Smeed and Sommerville, 1983) lists both with their tokens.
///  </para>
/// </remarks>
internal sealed class DragonBasicDialect : ColorBasicDialect
{
    private const byte DragonSubToken = 0xBD;

    // The ROM's commands and operators from $80, then DragonDOS's from $CE.
    private static readonly string[] s_dragonCommands =
    [
        "FOR", "GO", "REM", "'", "ELSE", "IF", "DATA", "PRINT", "ON", "INPUT", "END", "NEXT", "DIM", "READ", "LET",
        "RUN", "RESTORE", "RETURN", "STOP", "POKE", "CONT", "LIST", "CLEAR", "NEW", "DEF", "CLOAD", "CSAVE", "OPEN",
        "CLOSE", "LLIST", "SET", "RESET", "CLS", "MOTOR", "SOUND", "AUDIO", "EXEC", "SKIPF", "DEL", "EDIT", "TRON",
        "TROFF", "LINE", "PCLS", "PSET", "PRESET", "SCREEN", "PCLEAR", "COLOR", "CIRCLE", "PAINT", "GET", "PUT", "DRAW",
        "PCOPY", "PMODE", "PLAY", "DLOAD", "RENUM", "TAB(", "TO", "SUB", "FN", "THEN", "NOT", "STEP", "OFF", "+", "-",
        "*", "/", "^", "AND", "OR", ">", "=", "<", "USING",
        "AUTO", "BACKUP", "BEEP", "BOOT", "CHAIN", "COPY", "CREATE", "DIR", "DRIVE", "DSKINIT", "FREAD", "FWRITE",
        "ERROR", "KILL", "LOAD", "MERGE", "PROTECT", "WAIT", "RENAME", "SAVE", "SREAD", "SWRITE", "VERIFY", "FROM",
        "FLREAD", "SWAP"
    ];

    // The ROM's functions from $FF $80, then DragonDOS's from $FF $A2.
    private static readonly string[] s_dragonFunctions =
    [
        "SGN", "INT", "ABS", "POS", "RND", "SQR", "LOG", "EXP", "SIN", "COS", "TAN", "ATN", "PEEK", "LEN", "STR$",
        "VAL", "ASC", "CHR$", "EOF", "JOYSTK", "FIX", "HEX$", "LEFT$", "RIGHT$", "MID$", "POINT", "INKEY$", "MEM",
        "VARPTR", "INSTR", "TIMER", "PPOINT", "STRING$", "USR",
        "LOF", "FREE", "ERL", "ERR", "HIMEM", "LOC", "FRE$"
    ];

    private DragonBasicDialect(string displayName, int commands, int functions)
        : base(displayName, s_dragonCommands[..commands], s_dragonFunctions[..functions])
    {
    }

    /// <summary>
    ///  Gets the Dragon's BASIC as its own ROM knows it.
    /// </summary>
    internal static DragonBasicDialect Rom { get; } = new("Dragon Extended Color BASIC", 78, 34);

    /// <summary>
    ///  Gets the Dragon's BASIC with DragonDOS's words, every word the two ROMs know.
    /// </summary>
    internal static DragonBasicDialect DragonDos { get; } = new("Dragon Extended Color BASIC with DragonDOS", 104, 41);

    /// <inheritdoc/>
    public override string Name => "dragonbasic";

    /// <inheritdoc/>
    internal override int StackGosubToken => DragonSubToken;
}
