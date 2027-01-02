// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips.Scsi;
using Retrocore.Machines.States;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  Apple's Apple II SCSI Card: an NCR 5380 with 16K of firmware and 8K of memory, in any slot, and the hard disks on
///  its SCSI bus.
/// </summary>
/// <remarks>
///  <para>
///   Built from the card's schematic (J. Sobola, 2005) [1] and what the revision C firmware, 341-0437-A, does with it.
///   Of the 16 ports at <c>$C080</c> plus 16 times the slot, <c>+0</c> to <c>+7</c> are the 5380's registers;
///   <c>+8</c> moves a byte with the 5380's DACK; <c>+9</c> reads the switches, one bit for the card's SCSI ID;
///   <c>+A</c> sets the bank latch; an access to <c>+B</c> resets the 5380; and bit 7 of <c>+E</c> is its DRQ. The
///   decoder's outputs for <c>+C</c>, <c>+D</c> and <c>+F</c> go nowhere, though the firmware writes to <c>+D</c>.
///  </para>
///  <para>
///   The latch's bits 0 to 3 choose the 1K of the ROM at <c>$CC00</c>-<c>$CFFF</c>, and its bits 4 to 6 the 1K of the
///   memory at <c>$C800</c>-<c>$CBFF</c>. The card's page shows the first 256 bytes of the ROM, or of its second half
///   while bit 3 is set, as the gates that hold the ROM's address lines 8 to 12 low there leave out line 13. The
///   machine's reset clears the latch and resets the 5380, and leaves the memory as it is.
///  </para>
///  <para>
///   Nothing drives the data lines at the ports that the decoder leaves alone, and resistors pull them up, so those
///   are taken to read <c>$FF</c>; a read of <c>+A</c> clocks that into the latch. The card can hold the processor's RDY
///   line until DRQ, which takes no time here, as the bus answers at once; so a read of <c>+8</c> without DRQ gives
///   the last byte instead of stopping the machine. The 5380's interrupt pin isn't connected.
///  </para>
///  <para>
///   Reference: [1] <em>Apple II SCSI Card</em>, schematic, updated February 23, 2006 (Apple II Documentation Project).
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Apple2ScsiCard : IApple2SlotCard
{
    /// <summary>
    ///  The size of the card's ROM.
    /// </summary>
    public const int RomSize = 0x4000;

    /// <summary>
    ///  The card's SCSI ID as Apple ships it, the one of the highest priority.
    /// </summary>
    public const int DefaultId = 7;

    /// <summary>
    ///  The most hard disks on the bus: one for each ID but the card's.
    /// </summary>
    public const int MostDisks = 7;

    private const int RamSize = 0x2000;
    private const int BankSize = 0x400;
    private const ushort RomWindow = 0xCC00;

    [NotState("ROM")]
    private readonly byte[] _rom;
    private readonly byte[] _ram = new byte[RamSize];
    private readonly Ncr5380 _controller;
    private byte _latch;

    /// <summary>
    ///  Creates a card, with places for hard disks on its bus.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <param name="host">The machine, whose cycles time the drives' activity.</param>
    /// <param name="rom">The card's 16K ROM.</param>
    /// <param name="disks">How many places its bus has, from 1 to <see cref="MostDisks"/>.</param>
    /// <exception cref="ArgumentException">The ROM is not 16K.</exception>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="disks"/> is another number.</exception>
    internal Apple2ScsiCard(int slot, IApple2SlotHost host, ReadOnlySpan<byte> rom, int disks)
    {
        if (rom.Length != RomSize)
        {
            throw new ArgumentException($"The Apple II SCSI Card's ROM is 16 KB, not {rom.Length} bytes.", nameof(rom));
        }

        ArgumentOutOfRangeException.ThrowIfLessThan(disks, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(disks, MostDisks);
        _rom = rom.ToArray();
        Slot = slot;
        ScsiBus bus = new();
        _controller = new(bus);
        ScsiHardDiskSlot[] places = new ScsiHardDiskSlot[disks];
        for (int i = 0; i < places.Length; i++)
        {
            // The firmware looks from ID 6 down, so the first place is the one a machine starts from.
            int id = DefaultId - 1 - i;
            places[i] = new(
                id,
                $"slot{slot}scsi{id}",
                $"SCSI disk {id} (slot {slot})",
                $"Hard disk with SCSI ID {id}",
                $"Apple II SCSI Card in slot {slot}",
                "For the Apple II SCSI Card Utilities to partition",
                Apple2Machine.ReferenceHertz,
                () => host.CycleCount,
                "hdv",
                "po");

            bus.Add(places[i].Drive);
        }

        Disks = places;
    }

    /// <summary>
    ///  Gets the card's slot.
    /// </summary>
    public int Slot { get; }

    /// <summary>
    ///  Gets the places for hard disks, by their SCSI IDs from 6 down.
    /// </summary>
    public IReadOnlyList<ScsiHardDiskSlot> Disks { get; }

    /// <summary>
    ///  Gets the bank latch, as <c>+A</c> last set it.
    /// </summary>
    internal byte Latch => _latch;

    /// <inheritdoc/>
    bool IApple2SlotCard.UsesExpansionSpace => true;

    /// <inheritdoc/>
    bool IApple2SlotCard.HasExpansionSpace { get; set; }

    /// <inheritdoc/>
    byte IApple2SlotCard.ReadPort(int port, byte floatingBus)
    {
        switch (port)
        {
            case < 8:
                return _controller.Read(port);
            case 0x8:
                return _controller.ReadDma();
            case 0xA:
                _latch = 0xFF;
                return 0xFF;
            case 0xB:
                _controller.Reset();
                return 0xFF;
            default:
                return ((IApple2SlotCard)this).PeekPort(port, floatingBus);
        }
    }

    /// <inheritdoc/>
    byte IApple2SlotCard.PeekPort(int port, byte floatingBus) => port switch
    {
        < 8 => _controller.Peek(port),
        0x8 => _controller.Peek(6),
        0x9 => 1 << DefaultId,
        0xE when !_controller.DmaRequest => 0x7F,
        _ => 0xFF
    };

    /// <inheritdoc/>
    void IApple2SlotCard.WritePort(int port, byte value)
    {
        switch (port)
        {
            case < 8:
                _controller.Write(port, value);
                break;
            case 0x8:
                _controller.WriteDma(value);
                break;
            case 0xA:
                _latch = value;
                break;
            case 0xB:
                _controller.Reset();
                break;
        }
    }

    /// <inheritdoc/>
    byte IApple2SlotCard.PeekPage(byte offset) => _rom[((_latch & 0x08) * BankSize) + offset];

    /// <inheritdoc/>
    byte IApple2SlotCard.PeekExpansion(ushort address) => address < RomWindow
        ? _ram[RamOffset(address)]
        : _rom[((_latch & 0x0F) * BankSize) + (address & (BankSize - 1))];

    /// <inheritdoc/>
    (byte[] Memory, int Offset)? IApple2SlotCard.ExpansionStorage(ushort address) =>
        address < RomWindow ? (_ram, RamOffset(address)) : null;

    /// <inheritdoc/>
    void IApple2SlotCard.WriteExpansion(ushort address, byte value)
    {
        if (address < RomWindow) { _ram[RamOffset(address)] = value; }
    }

    /// <inheritdoc/>
    void IApple2SlotCard.Reset()
    {
        _latch = 0;
        _controller.Reset();
        ((IApple2SlotCard)this).HasExpansionSpace = false;
    }

    private int RamOffset(ushort address) => (((_latch >> 4) & 7) * BankSize) + (address & (BankSize - 1));
}
