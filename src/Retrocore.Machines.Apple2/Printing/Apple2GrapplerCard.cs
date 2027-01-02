// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.States;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  Orange Micro's Grappler+: a parallel printer port with 4K of firmware in two banks, in any slot.
/// </summary>
/// <remarks>
///  <para>
///   Built from the <i>Grappler+ User's Guide</i> (Orange Micro), appendices C and D, and notes by an owner who traced
///   the card. The ports are at <c>$C080</c> plus 16 times the slot, and only address lines 0 to 2 count. Any of them
///   reads the status: bit 7 is the interrupt request, bits 6-4 switches 2 to 4, bit 3 the printer's busy, bit 2 its
///   paper out, bit 1 its select, and bit 0 whether it has acknowledged the last character.
///  </para>
///  <para>
///   Each line does its own work in a write: with lines 0 and 1 low the byte goes to the printer, line 0 high selects
///   the ROM's second bank, line 1 high turns the interrupt off and ends its request, and line 2 high has the next
///   acknowledge request one. So <c>$C084</c>'s write sends a character and asks for the interrupt.
///  </para>
///  <para>
///   A read of the card's page selects the first bank, whose first 256 bytes the page shows. The two banks are each
///   2K, at <c>$C800</c>-<c>$CFFF</c>. Switch 1 holds the data's bit 7 low.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Apple2GrapplerCard : IApple2SlotCard
{
    /// <summary>
    ///  The size of the card's ROM.
    /// </summary>
    public const int RomSize = 0x1000;

    private const int BankSize = 0x800;

    [NotState("ROM")]
    private readonly byte[] _rom;
    private int _bank;
    private bool _acknowledged = true;
    private bool _interruptEnabled;
    private bool _interruptRequested;
    private bool _acknowledgeLine;

    /// <summary>
    ///  Creates a card.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <param name="rom">The card's 4K ROM.</param>
    /// <param name="printer">What switches 2 to 4 choose.</param>
    /// <exception cref="ArgumentException">The ROM is not 4K.</exception>
    internal Apple2GrapplerCard(int slot, ReadOnlySpan<byte> rom, GrapplerPrinter printer)
    {
        if (rom.Length != RomSize)
        {
            throw new ArgumentException($"The Grappler+'s ROM is 4 KB, not {rom.Length} bytes.", nameof(rom));
        }

        _rom = rom.ToArray();
        Slot = slot;
        Printer = printer;
        Port = new(
            Apple2Machine.ReferenceHertz,
            $"Grappler+ in slot {slot}",
            $"slot{slot}printer",
            $"Printer (slot {slot})");

        Port.Device.TextHasHighBit = true;
        Port.LinesChanged = LinesChanged;
    }

    /// <summary>
    ///  Gets the card's slot.
    /// </summary>
    public int Slot { get; }

    /// <summary>
    ///  Gets the card's 4K ROM.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets or sets what switches 2 to 4 choose. The firmware reads them for every picture, and at PR# to know
    ///  whether to pass everything on.
    /// </summary>
    public GrapplerPrinter Printer { get; set; }

    /// <summary>
    ///  Gets or sets whether switch 1 is on, which sends every character with bit 7 low. Off, the firmware chooses.
    /// </summary>
    public bool SevenBits { get; set; }

    /// <summary>
    ///  Gets the port, whose device's file takes what is printed.
    /// </summary>
    public ParallelPort Port { get; }

    // The acknowledge sets the latch as the pulse begins.
    private void LinesChanged()
    {
        bool acknowledge = Port.Lines.HasFlag(PrinterLines.Acknowledge);
        if (acknowledge && !_acknowledgeLine)
        {
            _acknowledged = true;
            _interruptRequested |= _interruptEnabled;
        }

        _acknowledgeLine = acknowledge;
    }

    /// <inheritdoc/>
    bool IApple2SlotCard.InterruptRequested => _interruptRequested;

    /// <inheritdoc/>
    bool IApple2SlotCard.UsesExpansionSpace => true;

    /// <inheritdoc/>
    bool IApple2SlotCard.HasExpansionSpace { get; set; }

    /// <inheritdoc/>
    byte IApple2SlotCard.PeekPort(int port, byte floatingBus)
    {
        PrinterLines lines = Port.Lines;
        int status = (int)Printer << 4;
        if (_interruptRequested) { status |= 0x80; }
        if (lines.HasFlag(PrinterLines.Busy)) { status |= 0x08; }
        if (lines.HasFlag(PrinterLines.PaperOut)) { status |= 0x04; }
        if (lines.HasFlag(PrinterLines.Selected)) { status |= 0x02; }
        if (_acknowledged) { status |= 0x01; }
        return (byte)status;
    }

    /// <inheritdoc/>
    void IApple2SlotCard.WritePort(int port, byte value)
    {
        if ((port & 1) != 0) { _bank = BankSize; }
        if ((port & 2) != 0)
        {
            _interruptEnabled = false;
            _interruptRequested = false;
        }

        if ((port & 4) != 0) { _interruptEnabled = true; }
        if ((port & 3) != 0) { return; }

        _acknowledged = false;
        Port.Strobe((byte)(SevenBits ? value & 0x7F : value));
    }

    /// <inheritdoc/>
    byte IApple2SlotCard.ReadPage(byte offset)
    {
        _bank = 0;
        return _rom[offset];
    }

    /// <inheritdoc/>
    byte IApple2SlotCard.PeekPage(byte offset) => _rom[offset];

    /// <inheritdoc/>
    byte IApple2SlotCard.PeekExpansion(ushort address) => _rom[_bank + (address - 0xC800)];

    /// <inheritdoc/>
    void IApple2SlotCard.Tick() => Port.Advance(1);

    /// <inheritdoc/>
    void IApple2SlotCard.Reset()
    {
        _bank = 0;
        _acknowledged = true;
        _interruptEnabled = false;
        _interruptRequested = false;
        ((IApple2SlotCard)this).HasExpansionSpace = false;
    }
}
