// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  A ROM cartridge for the ZX Interface 2, which takes the place of the Spectrum's ROM.
/// </summary>
public sealed class SpectrumCartridge
{
    /// <summary>
    ///  Creates a cartridge.
    /// </summary>
    /// <param name="rom">Its ROM: 16K, or 8K, which repeats.</param>
    /// <exception cref="ArgumentException">It is another size.</exception>
    public SpectrumCartridge(ReadOnlySpan<byte> rom)
    {
        if (rom.Length is not (SpectrumBus.PageSize or SpectrumBus.PageSize / 2))
        {
            throw new ArgumentException($"A Spectrum cartridge has 16K or 8K, not {rom.Length} bytes.", nameof(rom));
        }

        Size = rom.Length;
        byte[] page = new byte[SpectrumBus.PageSize];
        rom.CopyTo(page);
        rom.CopyTo(page.AsSpan(page.Length - rom.Length));
        Rom = page;
    }

    /// <summary>
    ///  Gets the bytes in its ROM.
    /// </summary>
    public int Size { get; }

    /// <summary>
    ///  Gets the 16K the Z80 sees.
    /// </summary>
    internal byte[] Rom { get; }
}
