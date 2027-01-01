// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  A fixed disk adapter in a slot of an IBM PC or PC XT, at ports <c>320h</c> to <c>323h</c> with its BIOS at
///  <c>C8000h</c>.
/// </summary>
/// <remarks>
///  <para>
///   From "IBM Fixed Disk Adapter" in the <i>IBM Options and Adapters Technical Reference</i>, volume 2 (April 1984). It
///   interrupts on IRQ 5 and moves its data on DMA channel 3, which the board asks for itself.
///  </para>
///  <para>
///   The ROM is as long as its third byte says. IBM's of 1985 says 4K, and its chip of 8K has that twice: the PC's BIOS,
///   which looks for a ROM every 2K, would start it twice if the card showed both, and it can't stand that.
///  </para>
/// </remarks>
/// <param name="adapter">The adapter.</param>
internal sealed class PcFixedDiskCard(XtFixedDiskAdapter adapter) : IPcCard
{
    /// <summary>
    ///  Where the BIOS is.
    /// </summary>
    internal const uint RomStart = 0xC8000;

    private const int FirstPort = 0x320;
    private const int SizeUnit = 512;

    private readonly int _size = Math.Min(adapter.Rom[2] * SizeUnit, adapter.Rom.Length);

    /// <inheritdoc/>
    public bool IsReady => true;

    /// <inheritdoc/>
    public PcMemoryArea AreaAt(uint address) =>
        address - RomStart < _size ? PcMemoryArea.AdapterRom : PcMemoryArea.Empty;

    /// <inheritdoc/>
    public void SelectMemory(uint address, byte? value)
    {
    }

    /// <inheritdoc/>
    public byte ReadMemory(uint address) => adapter.Rom[(int)(address - RomStart)];

    /// <inheritdoc/>
    public byte PeekMemory(uint address) => ReadMemory(address);

    /// <inheritdoc/>
    public void WriteMemory(uint address, byte value)
    {
    }

    /// <inheritdoc/>
    public bool HasPort(int port) => (port & 0x3FC) == FirstPort;

    /// <inheritdoc/>
    public byte ReadPort(int port) => adapter.ReadPort(port);

    /// <inheritdoc/>
    public void WritePort(int port, byte value) => adapter.WritePort(port, value);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The board runs the adapter with the timer's clock, as it does the diskettes'.
    ///  </para>
    /// </remarks>
    public void Clock()
    {
    }

    /// <inheritdoc/>
    public void Reset() => adapter.Reset();
}
