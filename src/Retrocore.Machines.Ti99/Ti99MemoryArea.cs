// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Ti99;

/// <summary>
///  What an address reaches on the TI-99/4A console (TI-99/4A Console and Peripheral Expansion System Technical Data,
///  A.3; Editor/Assembler manual §24.2).
/// </summary>
public enum Ti99MemoryArea
{
    /// <summary>
    ///  The console ROM, at <c>&gt;0000</c>-<c>&gt;1FFF</c>.
    /// </summary>
    Rom,

    /// <summary>
    ///  The memory expansion's 8 KB block, at <c>&gt;2000</c>-<c>&gt;3FFF</c>, on the I/O port, or on the 16-bit bus
    ///  in a console modified to hold it.
    /// </summary>
    LowExpansion,

    /// <summary>
    ///  The paged-in card's DSR ROM, for a card with no area of its own, or the Super AMS card's registers, at
    ///  <c>&gt;4000</c>-<c>&gt;5FFF</c>, on the I/O port.
    /// </summary>
    Dsr,

    /// <summary>
    ///  The cartridge's ROM, at <c>&gt;6000</c>-<c>&gt;7FFF</c>.
    /// </summary>
    Cartridge,

    /// <summary>
    ///  The 256-byte scratchpad RAM, at <c>&gt;8000</c>-<c>&gt;83FF</c>, repeating every 256 bytes.
    /// </summary>
    Scratchpad,

    /// <summary>
    ///  The sound chip, written at <c>&gt;8400</c>-<c>&gt;87FF</c>.
    /// </summary>
    Sound,

    /// <summary>
    ///  The video display processor's read data and status, at <c>&gt;8800</c>-<c>&gt;8BFF</c>.
    /// </summary>
    VideoRead,

    /// <summary>
    ///  The video display processor's write data and address, at <c>&gt;8C00</c>-<c>&gt;8FFF</c>.
    /// </summary>
    VideoWrite,

    /// <summary>
    ///  The speech module's read port, at <c>&gt;9000</c>-<c>&gt;93FF</c>.
    /// </summary>
    SpeechRead,

    /// <summary>
    ///  The speech module's write port, at <c>&gt;9400</c>-<c>&gt;97FF</c>.
    /// </summary>
    SpeechWrite,

    /// <summary>
    ///  The GROMs' read data and address, at <c>&gt;9800</c>-<c>&gt;9BFF</c>.
    /// </summary>
    GromRead,

    /// <summary>
    ///  The GROMs' write data and address, at <c>&gt;9C00</c>-<c>&gt;9FFF</c>.
    /// </summary>
    GromWrite,

    /// <summary>
    ///  The memory expansion's 24 KB block, at <c>&gt;A000</c>-<c>&gt;FFFF</c>, on the I/O port, or on the 16-bit bus
    ///  in a console modified to hold it.
    /// </summary>
    HighExpansion,

    /// <summary>
    ///  The RS232 card's DSR ROM, at <c>&gt;4000</c>-<c>&gt;5FFF</c> while that card is the one paged in.
    /// </summary>
    Rs232Dsr,

    /// <summary>
    ///  The disk controller's DSR ROM, at <c>&gt;4000</c>-<c>&gt;5FFF</c> while that card is the one paged in.
    /// </summary>
    DiskDsr,

    /// <summary>
    ///  The P-Code card's ROMs, at <c>&gt;4000</c>-<c>&gt;5FFF</c> while that card is the one paged in.
    /// </summary>
    PcodeDsr
}
