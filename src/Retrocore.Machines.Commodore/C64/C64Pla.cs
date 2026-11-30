// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C64;

/// <summary>
///  The 64's 906114-01 PLA: which chip answers an address, from the 6510's LORAM, HIRAM and CHAREN lines and the
///  cartridge's GAME and EXROM.
/// </summary>
/// <remarks>
///  <para>
///   The 32 configurations are those of the 64's reference guides, checked against the PLA's fuse map
///   (<c>C64PlaTests</c>). With no cartridge (GAME and EXROM high): BASIC at <c>$A000</c> when LORAM and HIRAM are
///   both high, the kernal at <c>$E000</c> when HIRAM is, and at <c>$D000</c> the I/O when CHAREN is high or the
///   character ROM when it is low, unless LORAM and HIRAM are both low, which leaves RAM everywhere. An 8K cartridge
///   (EXROM low) adds ROML at <c>$8000</c> when LORAM and HIRAM are high; a 16K one (both low) adds ROMH at
///   <c>$A000</c> in BASIC's place whenever HIRAM is high, and shows no character ROM with HIRAM low. Ultimax (GAME
///   low, EXROM high) maps only the low 4K of RAM, ROML at <c>$8000</c>, the I/O, and ROMH at <c>$E000</c>.
///  </para>
///  <para>
///   Writes reach the RAM under the ROMs. In Ultimax they reach the cartridge at ROML and ROMH, and nothing where
///   nothing is mapped.
///  </para>
/// </remarks>
public static class C64Pla
{
    /// <summary>
    ///  LORAM, the 6510's port bit 0.
    /// </summary>
    public const int LoRam = 1;

    /// <summary>
    ///  HIRAM, the 6510's port bit 1.
    /// </summary>
    public const int HiRam = 2;

    /// <summary>
    ///  CHAREN, the 6510's port bit 2.
    /// </summary>
    public const int CharEn = 4;

    /// <summary>
    ///  The expansion port's GAME.
    /// </summary>
    public const int Game = 8;

    /// <summary>
    ///  The expansion port's EXROM.
    /// </summary>
    public const int ExRom = 16;

    /// <summary>
    ///  The lines with no cartridge and the port's lines high, as at power-on: BASIC, the I/O and the kernal.
    /// </summary>
    public const int Standard = LoRam | HiRam | CharEn | Game | ExRom;

    // The processor's bank of each 4K page for each configuration of the lines: 32 reads' maps then 32 writes'.
    private static readonly C64Bank[][] s_maps = BuildMaps();

    /// <summary>
    ///  What answers the processor at an address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="lines">LORAM, HIRAM, CHAREN, GAME and EXROM's levels, a bit set where the line is high.</param>
    /// <param name="write">Whether the access writes.</param>
    /// <returns>What answers.</returns>
    public static C64Bank Processor(int address, int lines, bool write) =>
        (uint)address <= 0xFFFF && (uint)lines < 32
            ? s_maps[(write ? 32 : 0) + lines][address >> 12]
            : Decode(address, lines, write);

    /// <summary>
    ///  Gets the processor's bank for each 4K page in one configuration of the lines, which the bus looks up by
    ///  <c>address &gt;&gt; 12</c>. It is shared; the bus only reads it.
    /// </summary>
    /// <param name="lines">LORAM, HIRAM, CHAREN, GAME and EXROM's levels, 0-31.</param>
    /// <param name="write">Whether the map is for writes.</param>
    /// <returns>The 16 banks.</returns>
    internal static C64Bank[] ProcessorMap(int lines, bool write) => s_maps[(write ? 32 : 0) + lines];

    private static C64Bank[][] BuildMaps()
    {
        C64Bank[][] maps = new C64Bank[64][];
        for (int map = 0; map < maps.Length; map++)
        {
            maps[map] = new C64Bank[16];
            for (int page = 0; page < 16; page++) { maps[map][page] = Decode(page << 12, map & 31, map >= 32); }
        }

        return maps;
    }

    /// <summary>
    ///  Decodes what answers the processor at an address from the lines, as the maps are built.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="lines">LORAM, HIRAM, CHAREN, GAME and EXROM's levels, a bit set where the line is high.</param>
    /// <param name="write">Whether the access writes.</param>
    /// <returns>What answers.</returns>
    internal static C64Bank Decode(int address, int lines, bool write)
    {
        bool loram = (lines & LoRam) != 0;
        bool hiram = (lines & HiRam) != 0;
        bool charen = (lines & CharEn) != 0;
        bool game = (lines & Game) != 0;
        bool exrom = (lines & ExRom) != 0;
        bool ultimax = !game && exrom;
        C64Bank bank = (address >> 12) switch
        {
            0 => C64Bank.Ram,
            < 8 or 0xC => ultimax ? C64Bank.None : C64Bank.Ram,
            8 or 9 => ultimax || (loram && hiram && !exrom) ? C64Bank.RomL : C64Bank.Ram,
            0xA or 0xB => ultimax
                ? C64Bank.None
                : hiram && !game && !exrom
                    ? C64Bank.RomH
                    : loram && hiram && game ? C64Bank.Basic : C64Bank.Ram,
            0xD => ultimax
                ? C64Bank.Io
                : (!loram && !hiram) || (!hiram && !game && !exrom && !charen)
                    ? C64Bank.Ram
                    : charen ? C64Bank.Io : C64Bank.CharacterRom,
            _ => ultimax ? C64Bank.RomH : hiram ? C64Bank.Kernal : C64Bank.Ram
        };

        if (!write)
        {
            return bank;
        }

        return bank switch
        {
            C64Bank.Basic or C64Bank.Kernal or C64Bank.CharacterRom => C64Bank.Ram,
            C64Bank.RomL or C64Bank.RomH when !ultimax => C64Bank.Ram,
            _ => bank
        };
    }

    /// <summary>
    ///  What answers the VIC-II at an address in its 16K.
    /// </summary>
    /// <param name="address">The chip's 14-bit address.</param>
    /// <param name="bankBit0">CIA 2's PA0, high for the banks at <c>$0000</c> and <c>$8000</c>.</param>
    /// <param name="lines">The lines, of which GAME and EXROM matter.</param>
    /// <returns>RAM, the character ROM in the banks at <c>$0000</c> and <c>$8000</c>, or in Ultimax ROMH.</returns>
    public static C64Bank Video(int address, bool bankBit0, int lines)
    {
        bool ultimax = (lines & (Game | ExRom)) == ExRom;
        if (ultimax)
        {
            return (address & 0x3000) == 0x3000 ? C64Bank.RomH : C64Bank.Ram;
        }

        return bankBit0 && (address & 0x3000) == 0x1000 ? C64Bank.CharacterRom : C64Bank.Ram;
    }
}
