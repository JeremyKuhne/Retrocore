// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The two switch blocks on the IBM PC's system board, which tell the BIOS what the machine has.
/// </summary>
/// <remarks>
///  <para>
///   From "8255A I/O Bit Map" and Appendix G of the <i>IBM Personal Computer Technical Reference</i> (April 1983). A
///   switch that is off reads as 1. Block 2 gives the memory past the first 64K in units of 32K.
///  </para>
/// </remarks>
/// <param name="First">Block 1, as port <c>60h</c> reads it.</param>
/// <param name="Second">Block 2's first five switches, the first of them in bit 0.</param>
internal readonly record struct PcSwitches(byte First, byte Second)
{
    /// <summary>
    ///  Gets the switches set for a machine.
    /// </summary>
    /// <param name="options">What the machine has.</param>
    /// <returns>The switches.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The machine can't have that.</exception>
    public static PcSwitches For(PcOptions options)
    {
        int ram = options.RamKilobytes;
        if (ram is not (16 or 32 or 48) && (ram is < 64 or > 640 || ram % 32 != 0))
        {
            throw new ArgumentOutOfRangeException(
                nameof(options),
                $"An IBM PC has 16K, 32K, 48K, or 64K to 640K in steps of 32K, not {ram}K.");
        }

        int drives = options.DriveCount;
        if (drives is < 0 or > 4)
        {
            throw new ArgumentOutOfRangeException(nameof(options), $"An IBM PC has up to 4 drives, not {drives}.");
        }

        int banks = Math.Min(ram / 16, 4) - 1;
        int display = (options.Adapter, options.Display) switch
        {
            (PcAdapter.Mda, _) => 3,
            (PcAdapter.Cga, PcDisplay.Color40) => 1,
            (PcAdapter.Cga, PcDisplay.Color80) => 2,
            (PcAdapter.Cga, PcDisplay.Monochrome) => 3,
            _ => 0
        };

        int first = (drives == 0 ? 0 : 1) | (banks << 2) | (display << 4) | (Math.Max(drives - 1, 0) << 6);
        return new((byte)first, (byte)(Math.Max(ram - 64, 0) / 32));
    }
}
