// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The Peripheral Expansion System's P-Code card: the ROMs and GROMs of TI's UCSD p-System, which takes over the
///  console at power-up.
/// </summary>
/// <remarks>
///  <para>
///   From the Peripheral Expansion System Theory of Operation, §6 and §7, with its PAL's equations (§7.4.1), and the
///   card's schematic (drawing 1039317, revision C). The CRU base is <c>&gt;1F00</c>. While the card is paged in, a
///   4 KB ROM (U1) answers <c>&gt;4000</c>-<c>&gt;4FFF</c>, and <c>&gt;5000</c>-<c>&gt;5FFF</c> has one half or the
///   other of an 8 KB ROM (U18), but for the eight addresses the GROMs take there.
///  </para>
///  <para>
///   The GROMs' addresses are <c>&gt;5BFC</c> to read data, <c>&gt;5BFE</c> to read the address, <c>&gt;5FFC</c> to
///   write data and <c>&gt;5FFE</c> to write the address. The PAL takes the ROM off <c>&gt;5BFC</c>-<c>&gt;5BFF</c>
///   and <c>&gt;5FFC</c>-<c>&gt;5FFF</c>, whatever the cycle. U15 adds A15 to the GROMs' select, so they see only the
///   even byte's cycle of a word, and the PAL adds A05 and DBIN, so a read at an address for writing, as the
///   processor makes before each write, doesn't reach them. In such a cycle nothing drives the card's inner bus,
///   which its driver (U3) still puts on the system's: the model gives <c>&gt;FF</c> (its own reading). The eight
///   GROMs are in parallel, 48 KB from G<c>&gt;0000</c>. Their READY, at a clock of 375 kHz (§7.3), is not modeled, as
///   the console's GROMs' is not.
///  </para>
///  <para>
///   The CRU bits (§6.10.1) are the eight of a latch (U12), addressed by A08, A13 and A14 with A09 low: the first at
///   <c>&gt;1F00</c> pages the card in and the fifth, at <c>&gt;1F80</c>, picks the 8 KB ROM's upper half. Neither
///   the latch's address nor the PAL's term for its strobe (CRUWT) has A10-A12, so the bits repeat every four from
///   <c>&gt;1F00</c> to <c>&gt;1F3E</c> and from <c>&gt;1F80</c> to <c>&gt;1FBE</c>. There is no CRU input. RESET
///   clears the latch. The LED shows the page bit, as TI sets its jumper (W2).
///  </para>
/// </remarks>
public sealed class Ti99PcodeCard : Ti99PeripheralCard
{
    /// <summary>
    ///  The card's CRU base (§6.10).
    /// </summary>
    public const ushort CardCruBase = 0x1F00;

    /// <summary>
    ///  The bytes of the ROM at <c>&gt;4000</c> (U1).
    /// </summary>
    public const int RomSize = 0x1000;

    /// <summary>
    ///  The bytes of the paged ROM at <c>&gt;5000</c> (U18), both halves.
    /// </summary>
    public const int PagedRomSize = 0x2000;

    /// <summary>
    ///  The card's GROMs.
    /// </summary>
    public const int GromCount = 8;

    private const ushort PagedStart = 0x5000;

    // The eight addresses the ROM leaves to the GROMs are those with A04 and A06-A13 high: >5BFC-5BFF and >5FFC-5FFF.
    private const int GromMask = 0x0BFC;

    // A05 is high in the addresses for writing, A14 in those of the GROMs' address and A15 in a word's odd byte.
    private const int WriteLine = 0x0400;
    private const int AddressLine = 0x0002;
    private const int OddLine = 0x0001;

    // The latch's bits: the page, and the 8 KB ROM's half.
    private const int PageBit = 0;
    private const int HalfBit = 4;

    private readonly byte[] _pagedRom;
    private readonly Tmc0430[] _groms;
    private bool _upperHalf;

    /// <summary>
    ///  Creates the card.
    /// </summary>
    /// <param name="rom">The 4 KB ROM at <c>&gt;4000</c>.</param>
    /// <param name="pagedRom">The 8 KB ROM at <c>&gt;5000</c>, its lower half first.</param>
    /// <param name="groms">The eight GROMs' 6 KB each, from G<c>&gt;0000</c>.</param>
    /// <exception cref="ArgumentException">An image is the wrong size, or there are not eight GROMs.</exception>
    public Ti99PcodeCard(ReadOnlyMemory<byte> rom, ReadOnlySpan<byte> pagedRom, IReadOnlyList<byte[]> groms)
        : base(CardCruBase, CheckedRom(rom))
    {
        ArgumentNullException.ThrowIfNull(groms);
        if (pagedRom.Length != PagedRomSize)
        {
            throw new ArgumentException(
                $"The P-Code card's ROM at >5000 has 8 KB; this one has {pagedRom.Length} bytes.",
                nameof(pagedRom));
        }

        if (groms.Count != GromCount || groms.Any(grom => grom.Length != Tmc0430.Size))
        {
            throw new ArgumentException(
                $"The P-Code card has {GromCount} GROMs of {Tmc0430.Size} bytes.",
                nameof(groms));
        }

        _pagedRom = pagedRom.ToArray();
        _groms = [.. groms.Select((contents, number) => new Tmc0430(number, contents))];
    }

    /// <inheritdoc/>
    public override Ti99MemoryArea DsrArea => Ti99MemoryArea.PcodeDsr;

    /// <summary>
    ///  Gets the 8 KB ROM at <c>&gt;5000</c>, its lower half first.
    /// </summary>
    public ReadOnlyMemory<byte> PagedRom => _pagedRom;

    /// <summary>
    ///  Gets the card's GROMs, 0 to 7.
    /// </summary>
    public IReadOnlyList<Tmc0430> Groms => _groms;

    /// <summary>
    ///  Gets whether the upper half of the 8 KB ROM is at <c>&gt;5000</c> (the bit at <c>&gt;1F80</c>).
    /// </summary>
    public bool IsUpperHalfSelected => _upperHalf;

    /// <inheritdoc/>
    public override byte? ReadMemory(ushort address)
    {
        if (!IsDsrSelected || !IsGromAddress(address)) { return PeekMemory(address); }
        if ((address & (WriteLine | OddLine)) != 0) { return 0xFF; }

        // Every GROM sees the access, and all but the one the address names leave the bus alone.
        byte? value = null;
        foreach (Tmc0430 grom in _groms)
        {
            byte? driven = (address & AddressLine) != 0 ? grom.ReadAddress() : grom.ReadData();
            value ??= driven;
        }

        return value ?? 0xFF;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The GROMs' addresses give nothing here, as a read there moves the GROMs' address.
    ///  </para>
    /// </remarks>
    public override byte? PeekMemory(ushort address)
    {
        if (address is < PagedStart or >= DsrStart + DsrSpace) { return base.PeekMemory(address); }
        return !IsDsrSelected || IsGromAddress(address)
            ? null
            : _pagedRom[address - PagedStart + (_upperHalf ? PagedRomSize / 2 : 0)];
    }

    /// <inheritdoc/>
    public override void WriteMemory(ushort address, byte value)
    {
        if (!IsDsrSelected || !IsGromAddress(address) || (address & (WriteLine | OddLine)) != WriteLine) { return; }
        foreach (Tmc0430 grom in _groms)
        {
            if ((address & AddressLine) != 0)
            {
                grom.WriteAddress(value);
            }
            else
            {
                grom.WriteData(value);
            }
        }
    }

    /// <inheritdoc/>
    public override void PowerOn()
    {
        base.PowerOn();
        _upperHalf = false;
    }

    /// <inheritdoc/>
    protected override void WriteBlockBit(int bit, bool value)
    {
        // A09 low, and A08, A13 and A14 the latch's bit.
        if ((bit & 0x20) != 0) { return; }
        switch (((bit & 0x40) >> 4) | (bit & 3))
        {
            case PageBit:
                IsDsrSelected = value;
                break;
            case HalfBit:
                _upperHalf = value;
                break;
        }
    }

    private static bool IsGromAddress(ushort address) =>
        address is >= PagedStart and < DsrStart + DsrSpace && (address & GromMask) == GromMask;

    private static ReadOnlyMemory<byte> CheckedRom(ReadOnlyMemory<byte> rom) => rom.Length == RomSize
        ? rom
        : throw new ArgumentException(
            $"The P-Code card's ROM at >4000 has 4 KB; this one has {rom.Length} bytes.",
            nameof(rom));
}
