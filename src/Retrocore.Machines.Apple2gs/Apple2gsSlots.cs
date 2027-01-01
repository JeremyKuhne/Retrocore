// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  The IIgs's seven slots, and the Apple II cards in them.
/// </summary>
/// <remarks>
///  <para>
///   Each slot but 3 has a built-in device too, and the Slot register, <c>$C02D</c>, which the Control Panel sets,
///   chooses which of the two answers at the slot's <c>$Cn00</c> page and at its ports. The ports of slots 3 and 4
///   always go to the card, and slot 3's page follows the IIe's SLOTC3ROM switch [1 ch. 8, Table 8-2 and the notes
///   around it]. A card's interrupt, and its clock, need no such choice.
///  </para>
///  <para>
///   The mouse card and the 3.5 controller that Retrocore's own firmware runs stand in for devices that the IIgs has
///   built in, and the SoftCard's Z80 takes the IIe's bus over, so those three cards do not go in here.
///  </para>
/// </remarks>
public sealed class Apple2gsSlots
{
    // The slots whose ports answer whatever the Slot register says.
    private const byte AlwaysAtPorts = (1 << 3) | (1 << 4);
    private readonly Apple2Slots _slots = new();

    // Each card's drives, or null for an empty slot.
    private readonly List<IDevice>?[] _devices = new List<IDevice>?[Apple2Slots.Last + 1];
    private readonly IApple2SlotHost _host;
    private IApple2SlotCard[] _cards = [];
    private Mockingboard[] _mockingboards = [];

    /// <summary>
    ///  Creates the empty slots.
    /// </summary>
    /// <param name="host">The machine, as the cards use it.</param>
    internal Apple2gsSlots(IApple2SlotHost host) => _host = host;

    /// <summary>
    ///  Gets the drives on the cards, in the slots' order. The list is a new one after a card goes in or comes out.
    /// </summary>
    public IReadOnlyList<IDevice> Devices { get; private set; } = [];

    /// <summary>
    ///  Gets whether a card pulls the interrupt request line.
    /// </summary>
    internal bool InterruptRequest
    {
        get
        {
            foreach (IApple2SlotCard card in _cards)
            {
                if (card.InterruptRequested) { return true; }
            }

            return false;
        }
    }

    /// <summary>
    ///  Gets whether a slot has no card.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <returns>Whether a card can go in.</returns>
    public bool IsFree(int slot) => slot is >= 1 and <= Apple2Slots.Last && _devices[slot] is null;

    /// <summary>
    ///  Gets the card in a slot, or <see langword="null"/> when it is empty.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <returns>The card, as the method that put it in gave it.</returns>
    public object? CardIn(int slot) => _slots[slot];

    /// <summary>
    ///  Gets the drives on a slot's card, as <see cref="Devices"/> has them.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <returns>The drives, none for an empty slot.</returns>
    public IReadOnlyList<IDevice> DevicesIn(int slot) => _devices[slot] ?? [];

    /// <summary>
    ///  Puts a Disk II card in a slot.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <param name="firmware">The card's boot ROM and sequencer.</param>
    /// <returns>The card.</returns>
    /// <exception cref="InvalidOperationException">The slot is not free.</exception>
    public DiskIIController InstallDiskII(int slot, DiskIIFirmware firmware)
    {
        ArgumentNullException.ThrowIfNull(firmware);
        DiskIIController card = new();
        card.SetFirmware(firmware);
        Install(slot, card, new Apple2FloppyDrive(card, drive: 1, slot), new Apple2FloppyDrive(card, drive: 2, slot));
        return card;
    }

    /// <summary>
    ///  Puts a ProFile interface card in a slot, with a ProFile cabled to it that has no image yet.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <returns>The card.</returns>
    /// <exception cref="InvalidOperationException">The slot is not free.</exception>
    public Apple2ProFileCard InstallProFile(int slot)
    {
        Apple2ProFileCard card = new(slot, _host);
        Install(slot, card, card.Drive);
        return card;
    }

    /// <summary>
    ///  Puts an Apple II SCSI Card in a slot, with places for hard disks that have no image yet.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <param name="rom">The card's 16K ROM.</param>
    /// <param name="disks">How many places for hard disks, from 1 to <see cref="Apple2ScsiCard.MostDisks"/>.</param>
    /// <returns>The card.</returns>
    /// <exception cref="ArgumentException">The ROM is not 16K.</exception>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="disks"/> is another number.</exception>
    /// <exception cref="InvalidOperationException">The slot is not free.</exception>
    public Apple2ScsiCard InstallScsi(int slot, ReadOnlySpan<byte> rom, int disks = 1)
    {
        Apple2ScsiCard card = new(slot, _host, rom, disks);
        Install(slot, card, [.. card.Disks]);
        return card;
    }

    /// <summary>
    ///  Puts the Retrocore Block Controller in slot 7, the one its firmware is for.
    /// </summary>
    /// <param name="disk">The disk in it, or <see langword="null"/> for none.</param>
    /// <returns>The card.</returns>
    /// <exception cref="InvalidOperationException">The slot is not free.</exception>
    public RetrocoreBlockController InstallBlockController(IBlockDevice? disk = null)
    {
        RetrocoreBlockController card = new(_host, disk);
        Install(slot: 7, card, card);
        return card;
    }

    /// <summary>
    ///  Puts a Mockingboard in a slot. Its sound is mixed with the machine's.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <returns>The card.</returns>
    /// <exception cref="InvalidOperationException">The slot is not free.</exception>
    public Mockingboard InstallMockingboard(int slot)
    {
        Mockingboard card = new();
        Install(slot, card);
        return card;
    }

    /// <summary>
    ///  Puts a 3.5 controller that runs Apple's own firmware in a slot, with its power just on.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <param name="rom">The card's 32K EPROM, 341-0438-A.</param>
    /// <returns>The card.</returns>
    /// <exception cref="ArgumentException">The EPROM is not 32K.</exception>
    /// <exception cref="InvalidOperationException">The slot is not free.</exception>
    public Apple2SuperDriveCard InstallSuperDrive(int slot, ReadOnlySpan<byte> rom)
    {
        Apple2SuperDriveCard card = new(slot, rom, namesSlot: true);
        Install(slot, card, [.. card.Drives]);
        return card;
    }

    /// <summary>
    ///  Puts a Super Serial Card in a slot.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <param name="rom">The card's 2K ROM, 341-0065-A.</param>
    /// <param name="switches">
    ///  Its switches that are on, such as <see cref="Apple2SuperSerialCard.SwitchesFor"/> gives.
    /// </param>
    /// <param name="imageWriter">The ImageWriter on its cable, or null for none.</param>
    /// <returns>The card.</returns>
    /// <exception cref="ArgumentException">The ROM is not 2K.</exception>
    /// <exception cref="InvalidOperationException">The slot is not free.</exception>
    public Apple2SuperSerialCard InstallSuperSerial(
        int slot,
        ReadOnlySpan<byte> rom,
        SuperSerialSwitches switches,
        ImageWriterModel? imageWriter = null)
    {
        Apple2SuperSerialCard card = new(slot, rom, switches, imageWriter);
        Install(slot, card, card.Device);
        return card;
    }

    /// <summary>
    ///  Puts a Grappler+ in a slot.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <param name="rom">The card's 4K ROM: Retrocore's own firmware, or a dump of Orange Micro's.</param>
    /// <param name="printer">The kind of printer its switches choose.</param>
    /// <param name="connect">Puts a printer on the card's port, or null to leave it with the port's own file.</param>
    /// <returns>The card.</returns>
    /// <exception cref="ArgumentException">The ROM is not 4K.</exception>
    /// <exception cref="InvalidOperationException">The slot is not free.</exception>
    public Apple2GrapplerCard InstallGrappler(
        int slot,
        ReadOnlySpan<byte> rom,
        GrapplerPrinter printer = GrapplerPrinter.Epson,
        Action<ParallelPort>? connect = null)
    {
        Apple2GrapplerCard card = new(slot, rom, printer);
        connect?.Invoke(card.Port);
        Install(slot, card, card.Port.Device);
        return card;
    }

    /// <summary>
    ///  Takes the card out of a slot, with its drives and the disks in them.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <exception cref="InvalidOperationException">The slot has no card.</exception>
    public void Remove(int slot)
    {
        if (slot is < 1 or > Apple2Slots.Last || _devices[slot] is null)
        {
            throw new InvalidOperationException($"Slot {slot} has no card.");
        }

        _slots.Set(slot, card: null);
        _devices[slot] = null;
        CardsChanged();
    }

    /// <summary>
    ///  Gets whether a card answers at one of the slots' ports.
    /// </summary>
    /// <param name="address">The address, <c>$C090</c>-<c>$C0FF</c>.</param>
    /// <param name="slotSelect">The Slot register.</param>
    /// <returns>Whether one does.</returns>
    internal bool AnswersPort(ushort address, byte slotSelect) => PortCard(address, slotSelect) is not null;

    /// <summary>
    ///  Reads one of the slots' ports.
    /// </summary>
    /// <param name="address">The address, <c>$C090</c>-<c>$C0FF</c>.</param>
    /// <param name="slotSelect">The Slot register.</param>
    /// <param name="floatingBus">What a port with nothing to say reads.</param>
    /// <returns>The byte.</returns>
    internal byte ReadPort(ushort address, byte slotSelect, byte floatingBus) =>
        PortCard(address, slotSelect)?.ReadPort(address & 0x0F, floatingBus) ?? floatingBus;

    /// <summary>
    ///  Reads one of the slots' ports, changing nothing.
    /// </summary>
    /// <param name="address">The address, <c>$C090</c>-<c>$C0FF</c>.</param>
    /// <param name="slotSelect">The Slot register.</param>
    /// <param name="floatingBus">What a port with nothing to say reads.</param>
    /// <returns>The byte.</returns>
    internal byte PeekPort(ushort address, byte slotSelect, byte floatingBus) =>
        PortCard(address, slotSelect)?.PeekPort(address & 0x0F, floatingBus) ?? floatingBus;

    /// <summary>
    ///  Writes one of the slots' ports.
    /// </summary>
    /// <param name="address">The address, <c>$C090</c>-<c>$C0FF</c>.</param>
    /// <param name="slotSelect">The Slot register.</param>
    /// <param name="value">The byte.</param>
    internal void WritePort(ushort address, byte slotSelect, byte value) =>
        PortCard(address, slotSelect)?.WritePort(address & 0x0F, value);

    /// <summary>
    ///  Gets the card that answers at an address that the built-in ROM leaves to the cards.
    /// </summary>
    /// <param name="address">The address, <c>$C100</c>-<c>$CFFF</c>.</param>
    /// <returns>The card, or <see langword="null"/> when none does.</returns>
    internal IApple2SlotCard? At(ushort address) => address >= 0xC800 ? _slots.ExpansionCard : _slots.AtPage(address);

    /// <summary>
    ///  Follows an access that the cards see to <c>$C100</c>-<c>$CFFF</c>.
    /// </summary>
    /// <param name="address">The address.</param>
    internal void Access(ushort address) => _slots.Access(address);

    /// <summary>
    ///  Runs the cards for one of the Mega II's cycles.
    /// </summary>
    internal void Tick()
    {
        foreach (IApple2SlotCard card in _cards) { card.Tick(); }
    }

    /// <summary>
    ///  Resets the cards, which keep their disks.
    /// </summary>
    internal void Reset()
    {
        foreach (IApple2SlotCard card in _cards) { card.Reset(); }
    }

    /// <summary>
    ///  Works out the cards' sound now: the sum of each Mockingboard's two outputs, from 0 to 1 each.
    /// </summary>
    /// <returns>The level.</returns>
    internal float MixSound()
    {
        float level = 0;
        foreach (Mockingboard card in _mockingboards) { level += card.Left + card.Right; }
        return level;
    }

    private IApple2SlotCard? PortCard(ushort address, byte slotSelect)
    {
        int slot = (address >> 4) & 7;
        return ((slotSelect | AlwaysAtPorts) & (1 << slot)) == 0 ? null : _slots[slot];
    }

    private void Install(int slot, IApple2SlotCard card, params IDevice[] devices)
    {
        if (!IsFree(slot)) { throw new InvalidOperationException($"Slot {slot} is not free for a card."); }
        _slots.Set(slot, card);
        _devices[slot] = [.. devices];
        CardsChanged();
    }

    private void CardsChanged()
    {
        _cards = [.. Enumerable.Range(1, Apple2Slots.Last).Select(slot => _slots[slot]).OfType<IApple2SlotCard>()];
        _mockingboards = [.. _cards.OfType<Mockingboard>()];
        Devices = [.. _devices.SelectMany(devices => devices ?? [])];
    }
}
