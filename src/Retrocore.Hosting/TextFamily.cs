// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The systems that keep text and BASIC programs in one way, where Retrocore converts it.
/// </summary>
internal enum TextFamily
{
    /// <summary>
    ///  A system whose text Retrocore does not convert.
    /// </summary>
    None,

    /// <summary>
    ///  Apple DOS: a carriage return after each line, and the high bit set.
    /// </summary>
    Dos,

    /// <summary>
    ///  ProDOS and SOS: a carriage return after each line.
    /// </summary>
    ProDos,

    /// <summary>
    ///  Apple Pascal and the Lisa's Workshop: pages, as <see cref="Media.PascalTextFile"/> writes them.
    /// </summary>
    Pascal,

    /// <summary>
    ///  The Color Computer's Disk BASIC: a carriage return after each line, and a type for text.
    /// </summary>
    RsDos,

    /// <summary>
    ///  The Dragon's DragonDOS: a carriage return after each line, and a header before a program.
    /// </summary>
    DragonDos,

    /// <summary>
    ///  LDOS 5 and others for the Models I and III: a carriage return after each line.
    /// </summary>
    Ldos,

    /// <summary>
    ///  Tapes of the TRS-80's Level I BASIC, which has no text files.
    /// </summary>
    Level1,

    /// <summary>
    ///  TRSDOS 6 and LS-DOS 6, and the Model II's TRSDOS: as LDOS, with another BASIC.
    /// </summary>
    Trsdos6,

    /// <summary>
    ///  CP/M: a carriage return and a line feed after each line, and $1A to the end of the last record.
    /// </summary>
    Cpm,

    /// <summary>
    ///  The Xerox Alto and OS-9: a carriage return after each line, and names in small letters too. They have no BASIC that
    ///  Retrocore reads.
    /// </summary>
    Alto,

    /// <summary>
    ///  The Atari ST's GEMDOS: a carriage return and a line feed after each line. It has no BASIC that Retrocore reads.
    /// </summary>
    Gemdos,

    /// <summary>
    ///  MSX-DOS: a carriage return and a line feed after each line, and an end mark, <c>$1A</c>, after the last, which is
    ///  the end of the file. Retrocore does not read its programs' tokens.
    /// </summary>
    MsxDos,

    /// <summary>
    ///  The Model 100: a carriage return and a line feed after each line, in a file whose name ends in <c>.DO</c>.
    /// </summary>
    Model100,

    /// <summary>
    ///  Commodore's: PETSCII, and a carriage return.
    /// </summary>
    Commodore,

    /// <summary>
    ///  Acorn's: ASCII with a pound sign for the grave accent, and a carriage return.
    /// </summary>
    Acorn,

    /// <summary>
    ///  The Atari 8-bit computers': ATASCII, with its own line end.
    /// </summary>
    Atari,

    /// <summary>
    ///  The Coleco Adam: ASCII with a carriage return after each line, in which SmartBASIC keeps its programs too.
    /// </summary>
    Adam,

    /// <summary>
    ///  The TI-99/4A: ASCII in records, each a line.
    /// </summary>
    Ti99,

    /// <summary>
    ///  The Macintosh: its own characters, and a carriage return after each line.
    /// </summary>
    Macintosh
}
