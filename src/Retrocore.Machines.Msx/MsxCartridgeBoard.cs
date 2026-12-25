// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  The boards an MSX cartridge's ROM is on, by how a program reaches more of it than the slot shows.
/// </summary>
/// <remarks>
///  <para>
///   All but <see cref="Standard"/> show the ROM at <c>$4000</c>-<c>$BFFF</c>, in windows of 8K or 16K that a write to
///   ROM addresses points at another bank. The addresses are the ones that each board's own games write.
///  </para>
/// </remarks>
public enum MsxCartridgeBoard
{
    /// <summary>
    ///  ROM alone, up to 64K.
    /// </summary>
    Standard,

    /// <summary>
    ///  Konami's board without sound: 8K windows, of which the first keeps bank 0 and the others change with a write
    ///  anywhere in them.
    /// </summary>
    Konami,

    /// <summary>
    ///  Konami's board with the SCC: 8K windows, changed by <c>$5000</c>, <c>$7000</c>, <c>$9000</c> and <c>$B000</c>,
    ///  each through the next 2K. Bank <c>$3F</c> at <c>$9000</c> shows the sound chip at <c>$9800</c>.
    /// </summary>
    KonamiScc,

    /// <summary>
    ///  ASCII's board with 8K windows, changed by <c>$6000</c>, <c>$6800</c>, <c>$7000</c> and <c>$7800</c>, each
    ///  through the next 2K.
    /// </summary>
    Ascii8,

    /// <summary>
    ///  <see cref="Ascii8"/> with 8K of battery-backed RAM, the bank after the ROM's last.
    /// </summary>
    Ascii8Ram,

    /// <summary>
    ///  ASCII's board with 16K windows, changed by <c>$6000</c> and <c>$7000</c>, each through the next 2K.
    /// </summary>
    Ascii16,

    /// <summary>
    ///  <see cref="Ascii16"/> with 2K of battery-backed RAM, bank <c>$10</c>.
    /// </summary>
    Ascii16Ram,

    /// <summary>
    ///  Konami's Game Master 2: 8K windows, of which the first keeps bank 0 and the others change with a write to their
    ///  first 4K; bit 4 shows its 8K of battery-backed RAM instead, 4K at a time, and bit 5 which. The RAM is
    ///  written at <c>$B000</c>-<c>$BFFF</c>.
    /// </summary>
    GameMaster2,

    /// <summary>
    ///  Irem's R-Type: a 16K window at <c>$4000</c> that keeps the last bank, and one at <c>$8000</c>, changed by
    ///  <c>$7000</c>-<c>$7FFF</c>.
    /// </summary>
    RType
}
