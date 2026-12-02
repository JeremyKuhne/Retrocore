// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C64;

/// <summary>
///  The kinds of 64 cartridge the machine runs, numbered as VICE's <c>.crt</c> format numbers their hardware.
/// </summary>
internal enum C64CartridgeType : ushort
{
    /// <summary>
    ///  ROM and nothing else: 8K at <c>$8000</c>, 16K at <c>$8000-$BFFF</c>, or Ultimax, with ROMH at <c>$E000</c>, as
    ///  its EXROM and GAME lines choose.
    /// </summary>
    Normal = 0,

    /// <summary>
    ///  Action Replay 4.x to 6, and its relatives: 32K of ROM in four 8K banks and 8K of RAM, run by a control register
    ///  written at I/O 1 (GAME, EXROM, a disable bit, the bank, RAM in ROML's place, and the end of a freeze), with
    ///  ROML's last page at I/O 2, and a freeze button that raises NMI and maps the cartridge in Ultimax.
    /// </summary>
    ActionReplay = 1,

    /// <summary>
    ///  The Final Cartridge III: 64K in four 16K banks, run by a register at <c>$DFFF</c> (the bank, EXROM, GAME, NMI
    ///  and a bit that hides the register), with ROML's last 512 bytes at I/O 1 and I/O 2, and a freeze button.
    /// </summary>
    FinalCartridgeIII = 3,

    /// <summary>
    ///  Ocean's: 8K banks, up to 64, chosen by the low six bits of a write to I/O 1; ROML shows the bank, and in 16K
    ///  mode, as a 256K cartridge runs, so does ROMH.
    /// </summary>
    Ocean = 5,

    /// <summary>
    ///  Fun Play and Power Play: 16 8K banks, chosen by a write to I/O 1 whose bits 3-5 are the bank's low three bits
    ///  and bit 0 its fourth; <c>$86</c> switches the cartridge off.
    /// </summary>
    FunPlay = 7,

    /// <summary>
    ///  The Final Cartridge and Final Cartridge II: 16K that any access to I/O 1 switches off and any access to I/O 2
    ///  switches on, both reading ROML's last 512 bytes, and a freeze button.
    /// </summary>
    FinalCartridge = 13,

    /// <summary>
    ///  System 3's and the C64 Game System's: 8K banks, up to 64, chosen by the address a write to I/O 1 goes to.
    /// </summary>
    System3 = 15,

    /// <summary>
    ///  Dinamic's: 16 8K banks, chosen by the address a read of I/O 1 comes from.
    /// </summary>
    Dinamic = 17,

    /// <summary>
    ///  Magic Desk, Domark's and HES Australia's: 8K banks, up to 128, chosen by the low seven bits of a write to
    ///  I/O 1, whose bit 7 switches the cartridge off.
    /// </summary>
    MagicDesk = 19,

    /// <summary>
    ///  EasyFlash: 64 banks of ROML and ROMH chosen at <c>$DE00</c>, its lines set at <c>$DE02</c>, booting in Ultimax by
    ///  its jumper, and 256 bytes of RAM at I/O 2. Its flash is read as ROM.
    /// </summary>
    EasyFlash = 32
}
