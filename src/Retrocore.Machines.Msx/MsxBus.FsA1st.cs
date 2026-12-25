// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <content>
///  <para>
///   What the FS-A1ST's memory and I/O have beside the FS-A1WX's.
///  </para>
///  <para>
///   Designed from Panasonic's <i>FS-A1ST Technical Guide</i>, whose page 9 has the slots and the ports, the
///   <i>MSX-Datapack</i> volume 3 and the machine's own ROM. The slots are the FS-A1WX's, but the RAM is 256K, sixteen
///   segments, the disk interface has four banks and the built-in programs are 4 MB.
///  </para>
///  <para>
///   In the mode that has the ROMs in RAM (<see cref="MsxS1990.IsRomInRam"/>), segment 12 is read where the first
///   half of the BIOS and BASIC is, 13 for the second, 14 for the extension ROM and 15 for the first half of the
///   Kanji driver, which is where the BIOS copies each; none of the four takes a write (the chip's pin
///   <c>DRAMWE</c>). The handbook (section 1.1.7) says that the mode takes them out of the mapper, and the
///   <i>MSX-Datapack</i> (section 3.1) that they can't be used as RAM, but neither what a read of one gets there; here
///   it still gets the RAM's byte.
///  </para>
///  <para>
///   Ports: Panasonic's own aren't there, <c>$A4</c>, <c>$A5</c>, <c>$A7</c> and <c>$E4</c> to <c>$E7</c> are the system
///   IC's (<see cref="MsxS1990"/>), and a reset leaves 0 at <c>$F4</c>, as the ROM's use of it needs. The machine has no
///   cassette port: the engine's tape input is tied to 5 volts (page 20).
///  </para>
/// </content>
public sealed partial class MsxBus
{
    /// <summary>
    ///  The size of the FS-A1ST's RAM.
    /// </summary>
    public const int StRamSize = 0x4_0000;

    // Where the RAM has the ROMs' copies: segments 12 to 15.
    private const int RomCopies = 0x3_0000;
    private const int SubRomCopy = 0x3_8000;
    private const int KanjiDriverCopy = 0x3_C000;

    /// <summary>
    ///  Gets the FS-A1ST's system IC, or null for another model.
    /// </summary>
    public MsxS1990? SystemIc { get; }

    // Whether the board is the FS-A1WX's or, for what they share, the FS-A1ST's.
    private bool IsPanasonic => Model is MsxModel.FsA1wx or MsxModel.FsA1st;

    /// <summary>
    ///  Gets the place in the RAM of what a read of an address gets from it: the RAM's own, or a copied ROM's in the
    ///  mode that has the ROMs there.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="area">What it reaches.</param>
    /// <returns>The place in <see cref="Ram"/>, or null when the RAM doesn't answer.</returns>
    internal int? RamSource(ushort address, MsxMemoryArea area) => area switch
    {
        MsxMemoryArea.Ram => RamIndex(address),
        _ when SystemIc?.IsRomInRam != true => null,
        MsxMemoryArea.Rom => RomCopies + address,
        MsxMemoryArea.SubRom => SubRomCopy + address,
        MsxMemoryArea.KanjiDriver when address < 0x8000 => KanjiDriverCopy + (address & 0x3FFF),
        _ => null
    };

    /// <summary>
    ///  Gets whether an address reaches RAM that takes a write.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it does.</returns>
    internal bool TakesRamWrite(ushort address) =>
        AreaAt(address) == MsxMemoryArea.Ram && (SystemIc?.IsRomInRam != true || RamIndex(address) < RomCopies);

    private void WriteRam(int index, byte value)
    {
        if (SystemIc?.IsRomInRam == true && index >= RomCopies) { return; }
        _ram[index] = value;
    }
}
