// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  The 128's banking in C128 mode: what the 8721 PLA selects for an 8502 address from the MMU's configuration
///  register.
/// </summary>
/// <remarks>
///  <para>
///   From the <em>Commodore 128 Programmer's Reference Guide</em>, chapter 13 ("The Configuration Register", figure
///   13-5) and chapter 16 ("System architecture", "Chip select generation"), with <em>Mapping the Commodore 128</em>'s
///   entry for <c>$FF00</c>. The configuration register's bit 0 selects the I/O at <c>$D000-$DFFF</c> when low; bit 1
///   BASIC's low ROM at <c>$4000-$7FFF</c> when low, RAM when high; bits 2-3 the space at <c>$8000-$BFFF</c> and bits
///   4-5 the space at <c>$C000-$FFFF</c>, each <c>%00</c> for the system ROM (BASIC's high ROM, or the kernal ROM),
///   <c>%01</c> the internal function ROM, <c>%10</c> the external function ROM and <c>%11</c> RAM. The I/O, when
///   selected, overrides whatever bits 4-5 put at <c>$D000-$DFFF</c>, and with the kernal ROM selected and the I/O not,
///   that range shows the character ROM. Bits 6-7 choose the RAM bank, which is the MMU's business (<see
///   cref="C128Mmu"/>). The MMU's registers at <c>$FF00-$FF04</c> answer in every configuration.
///  </para>
///  <para>
///   The PLA decodes the processor's own address, so the MMU's relocation of pages 0 and 1 moves only RAM: a ROM is
///   always at its own addresses (Reference Guide, chapter 13, "The Page Pointers"; chapter 16, "C128 RAM memory
///   organization"). A write to a ROM bleeds through to the RAM under it (chapter 16, "System architecture"). This
///   map leaves out the 8502's own port at <c>$00</c> and <c>$01</c>, which the bus handles.
///  </para>
/// </remarks>
public static class C128Pla
{
    /// <summary>
    ///  The configuration register bit that selects RAM or ROM, instead of the I/O, at <c>$D000-$DFFF</c>.
    /// </summary>
    public const int NoIo = 0x01;

    /// <summary>
    ///  The configuration register bit that selects RAM, instead of BASIC's low ROM, at <c>$4000-$7FFF</c>.
    /// </summary>
    public const int LowRam = 0x02;

    /// <summary>
    ///  The configuration register's two bits for <c>$8000-$BFFF</c>.
    /// </summary>
    public const int MiddleMask = 0x0C;

    /// <summary>
    ///  The configuration register's two bits for <c>$C000-$FFFF</c>.
    /// </summary>
    public const int HighMask = 0x30;

    // The processor's bank of each 1K block for each configuration of bits 0-5: 64 reads' maps then 64 writes'.
    private static readonly C128Bank[][] s_maps = BuildMaps();

    /// <summary>
    ///  What answers the 8502 at an address in C128 mode.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="configuration">The MMU's configuration register.</param>
    /// <param name="write">Whether the access writes.</param>
    /// <returns>What answers.</returns>
    public static C128Bank Processor(int address, int configuration, bool write)
    {
        if ((uint)address > 0xFFFF)
        {
            throw new ArgumentOutOfRangeException(nameof(address));
        }

        return (address & 0xFFF8) == 0xFF00 && (address & 7) <= 4
            ? C128Bank.Mmu
            : s_maps[(write ? 64 : 0) + (configuration & 0x3F)][address >> 10];
    }

    /// <summary>
    ///  Gets the processor's bank for each 1K block in one configuration, which the bus looks up by
    ///  <c>address &gt;&gt; 10</c>. It is shared; the bus only reads it. The MMU's registers at <c>$FF00-$FF04</c> are
    ///  not in it: the bus checks them first.
    /// </summary>
    /// <param name="configuration">The MMU's configuration register, of which bits 0-5 matter.</param>
    /// <param name="write">Whether the map is for writes.</param>
    /// <returns>The 64 banks.</returns>
    internal static C128Bank[] ProcessorMap(int configuration, bool write) =>
        s_maps[(write ? 64 : 0) + (configuration & 0x3F)];

    private static C128Bank[][] BuildMaps()
    {
        C128Bank[][] maps = new C128Bank[128][];
        for (int map = 0; map < maps.Length; map++)
        {
            maps[map] = new C128Bank[64];
            for (int block = 0; block < 64; block++)
            {
                maps[map][block] = Decode(block << 10, map & 0x3F, map >= 64);
            }
        }

        return maps;
    }

    /// <summary>
    ///  Decodes what answers the 8502 at an address, leaving out the MMU's registers, as the maps are built.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="configuration">The MMU's configuration register.</param>
    /// <param name="write">Whether the access writes.</param>
    /// <returns>What answers.</returns>
    internal static C128Bank Decode(int address, int configuration, bool write)
    {
        C128Bank bank = (address >> 12) switch
        {
            < 4 => C128Bank.Ram,
            < 8 => (configuration & LowRam) == 0 ? C128Bank.BasicLow : C128Bank.Ram,
            < 0xC => Space((configuration & MiddleMask) >> 2, C128Bank.BasicHigh),
            0xD when (configuration & NoIo) == 0 => C128Bank.Io,
            0xD => Space((configuration & HighMask) >> 4, C128Bank.CharacterRom),
            _ => Space((configuration & HighMask) >> 4, C128Bank.Kernal)
        };

        return write && bank != C128Bank.Io ? C128Bank.Ram : bank;
    }

    private static C128Bank Space(int bits, C128Bank system) => bits switch
    {
        0 => system,
        1 => C128Bank.InternalFunctionRom,
        2 => C128Bank.ExternalFunctionRom,
        _ => C128Bank.Ram
    };
}
