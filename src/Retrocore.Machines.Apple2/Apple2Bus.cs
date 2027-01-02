// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Chips.Scsi;
using Retrocore.Machines.Devices;
using Retrocore.Machines.States;
using Retrocore.Media;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  An Apple II's memory, language card, read-sensitive switches, video, keyboard and slots.
/// </summary>
/// <remarks>
///  <para>
///   The IIe adds the IIe's own switches at $C000-$C00F (written) and $C011-$C01F (read), auxiliary memory, the
///   built-in $C100-$CFFF firmware with its slot 3 80-column firmware, and double hi-res. On the II Plus those
///   addresses are the keyboard's, the language card is a card in slot 0, and slot 3 takes a card like the others.
///  </para>
///  <para>
///   The IIc has the IIe's switches but for the two that choose slots' ROMs, as its own always answers at
///   $C100-$CFFF, and <see cref="Ports"/> in place of the slots.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Apple2Bus : IBus<ushort, byte>, IApple2SlotHost
{
    private const byte ControlC = 3;
    [NotState("ROM")]
    private readonly Apple2Roms _roms;
    private readonly bool _iie;

    // The first address past the board's RAM: $C000 with 48 KiB, the IIe's always.
    private ushort _ramTop = 0xC000;

    // The slot 0 firmware card's 12 KiB for $D000-$FFFF, and whether it answers there instead of the board's ROM.
    [NotState("ROM")]
    private byte[]? _firmwareCard;
    private bool _firmwareCardActive;
    private readonly byte[] _main = new byte[65536];
    private readonly byte[] _auxiliary = new byte[65536];
    private readonly byte[] _mainBank1 = new byte[4096];
    private readonly byte[] _auxiliaryBank1 = new byte[4096];
    private readonly Queue<byte> _keys = new();
    private bool _prewrite;
    private bool _internalC8;
    private byte _keyboard;

    // The game port's push buttons, read at $C061-$C063: the Open Apple and Closed Apple keys are buttons 0 and 1.
    private readonly bool[] _buttons = new bool[3];

    // The buttons down at the last reset, which read as down until the reset handler has had time to read them.
    private readonly bool[] _heldAtReset = new bool[3];
    private ulong _resetHoldEnd;

    // The cards that answer in the slots. Slot six has DiskII, which does not answer until it has its firmware, unless
    // another card was put there.
    private readonly Apple2Slots _slots = new();

    // The Disk II card in each slot, by slot number; slot six's is DiskII. A card answers only once it has firmware.
    private readonly DiskIIController?[] _diskCards = new DiskIIController?[8];

    // The installed cards other than slot six's, which tick with it every cycle.
    private DiskIIController[] _otherCards = [];

    // The Z80 SoftCard, in any free slot.
    private SoftCard? _softCard;
    // The ProFile interface card in each slot, by slot number.
    private readonly Apple2ProFileCard?[] _proFiles = new Apple2ProFileCard?[8];

    // The Super Serial Card in each slot, by slot number.
    private readonly Apple2SuperSerialCard?[] _superSerials = new Apple2SuperSerialCard?[8];

    // The Grappler+ in each slot, by slot number.
    private readonly Apple2GrapplerCard?[] _grapplers = new Apple2GrapplerCard?[8];

    // The Apple II SCSI Card in each slot, by slot number.
    private readonly Apple2ScsiCard?[] _scsiCards = new Apple2ScsiCard?[8];

    // The cards with a port to something outside the machine, which can interrupt, and the Videoterm: all run every cycle.
    // The cards with a port to something outside the machine, which can interrupt, and the Videoterm: all run every cycle.
    [NotState("The cards of its other fields")]
    private IApple2SlotCard[] _portCards = [];

    // The 3.5 controller that runs Apple's own firmware, in any free slot.
    [NotStateYet]
    private Apple2SuperDriveCard? _superDrive;

    /// <summary>
    ///  Constructs a IIe's bus with externally supplied firmware and an optional Retrocore Block Controller disk.
    /// </summary>
    /// <param name="roms">The firmware.</param>
    /// <param name="disk">The disk for slot 7's Retrocore Block Controller, or null for none.</param>
    /// <param name="blockController">
    ///  Whether slot 7 holds the Retrocore Block Controller when <paramref name="disk"/> is null, with its slot empty.
    /// </param>
    public Apple2Bus(Apple2Roms roms, IBlockDevice? disk = null, bool blockController = false)
        : this(Apple2Model.IIeEnhanced, roms, disk, blockController)
    {
    }

    /// <summary>
    ///  Constructs a model's bus with externally supplied firmware and an optional Retrocore Block Controller disk.
    /// </summary>
    /// <param name="model">The model, whose hardware the bus has.</param>
    /// <param name="roms">The firmware.</param>
    /// <param name="disk">The disk for slot 7's Retrocore Block Controller, or null for none.</param>
    /// <param name="blockController">
    ///  Whether slot 7 holds the Retrocore Block Controller when <paramref name="disk"/> is null, with its slot empty.
    /// </param>
    public Apple2Bus(Apple2Model model, Apple2Roms roms, IBlockDevice? disk = null, bool blockController = false)
    {
        ArgumentNullException.ThrowIfNull(roms);
        Model = model;
        _iie = model.HasIIeFeatures();
        LanguageCardInstalled = _iie;
        _roms = roms;
        if (model.IsIIc())
        {
            if (disk is not null || blockController)
            {
                throw new ArgumentException($"The {model.DisplayName()} has no slot for the Retrocore Block Controller.", nameof(blockController));
            }

            if (model == Apple2Model.IIcPlus && !roms.HasSecondBank)
            {
                throw new ArgumentException("The Apple IIc Plus has a 32 KiB system ROM.", nameof(roms));
            }

            Ports = new(hasCrystal: roms.HasSecondBank, isPlus: model == Apple2Model.IIcPlus);
        }
        else if (roms.HasSecondBank)
        {
            throw new ArgumentException("Only the Apple IIc and IIc Plus have a 32 KiB system ROM.", nameof(roms));
        }

        Video = new(this, roms);
        Mouse = new(this);
        Disk35 = new(this);
        _diskCards[6] = DiskII;
        _slots.Set(6, DiskII);
        if (disk is not null || blockController)
        {
            BlockController = new(this, disk);
            _slots.Set(7, BlockController);
        }

        FindClockedCards();
        ResetSwitches();
    }

    /// <summary>
    ///  Gets the model whose hardware the bus has.
    /// </summary>
    public Apple2Model Model { get; }

    /// <summary>
    ///  Gets soft-switch state.
    /// </summary>
    public Apple2Switches Switches { get; private set; }

    /// <summary>
    ///  Gets the NTSC scanner and graphics renderer.
    /// </summary>
    public Apple2Video Video { get; }

    /// <summary>
    ///  Gets the slot-six floppy controller; card firmware is supplied separately by the caller.
    /// </summary>
    public DiskIIController DiskII { get; } = new();

    /// <summary>
    ///  Gets what an Apple IIc has built in in place of slots, or null on the other models.
    /// </summary>
    [NotStateYet]
    public Apple2cPorts? Ports { get; }

    /// <summary>
    ///  Puts an ImageWriter or a serial line on one of an Apple IIc's serial ports, in place of what is there.
    /// </summary>
    /// <param name="port">The port, 1 or 2.</param>
    /// <param name="imageWriter">Whether it is an ImageWriter.</param>
    /// <exception cref="InvalidOperationException">The machine is not a IIc, or it has no such port.</exception>
    public void ConnectSerial(int port, bool imageWriter) => ConnectSerial(
        port,
        imageWriter
            ? new ImageWriter(
                Apple2Machine.ReferenceHertz,
                ImageWriterModel.ImageWriter,
                $"serial{port}printer",
                $"ImageWriter (port {port})",
                $"Serial port {port}")
            : null);

    /// <summary>
    ///  Puts a printer or a serial line on one of an Apple IIc's serial ports, in place of what is there.
    /// </summary>
    /// <param name="port">The port, 1 or 2.</param>
    /// <param name="printer">
    ///  The printer, or the serial interface of one, made for the machine's
    ///  <see cref="IMachineClock.ReferenceHertz"/>, or null for a serial line.
    /// </param>
    /// <exception cref="InvalidOperationException">The machine is not a IIc, or it has no such port.</exception>
    public void ConnectSerial(int port, ISerialPrinter? printer)
    {
        if (Ports is null || port is < 1 or > 2)
        {
            throw new InvalidOperationException($"There is no serial port {port}.");
        }

        Ports.SerialPorts[port - 1].Connect(printer);
        CardChanges++;
    }

    /// <summary>
    ///  Puts a memory expansion card in an Apple IIc or IIc Plus, in place of any there.
    /// </summary>
    /// <param name="card">The card, or null for none.</param>
    /// <exception cref="InvalidOperationException">The machine is not a IIc whose ROM knows the card.</exception>
    public void InstallMemoryCard(Apple2cMemoryCard? card)
    {
        // Version 3 is the first for the boards with the connector, whose numbers go up from there.
        if (Ports is null || Roms.Version is < 3 or 0xFF)
        {
            throw new InvalidOperationException("Only an Apple IIc with a ROM of version 3 or later, or a IIc Plus, takes a memory expansion card.");
        }

        Ports.MemoryCard = card;
        CardChanges++;
    }

    /// <summary>
    ///  Gets the Retrocore Block Controller in slot 7, or null when the bus was made without it.
    /// </summary>
    public RetrocoreBlockController? BlockController { get; }

    /// <summary>
    ///  Gets how many times a card has been put in or taken out, so a list of the machine's devices knows to change.
    /// </summary>
    public int CardChanges
    {
        get;
        private set
        {
            field = value;
            FindClockedCards();
        }
    }

    private void FindClockedCards()
    {
        _hasClockedCards = _otherCards.Length != 0
            || _portCards.Length != 0
            || _superDrive is not null
            || MockingboardInstalled
            || MouseSlot != 0
            || Ports is not null;
    }

    // Whether anything but the drive controller in slot 6 and the speaker runs with the clock or can interrupt.
    [NotState("Worked out from the cards")]
    private bool _hasClockedCards;

    /// <summary>
    ///  Gets the Disk II card in a slot.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <returns>The card, or null when the slot has none.</returns>
    /// <exception cref="ArgumentOutOfRangeException">There is no such slot.</exception>
    public DiskIIController? DiskIIIn(int slot)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(slot, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(slot, 7);
        return Card(slot);
    }

    /// <summary>
    ///  Gets whether a slot is free for a card. Slot 3 is free on the II Plus; on the IIe its space is the 80-column
    ///  firmware's. The IIc has no slots.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <returns>Whether a card can go in.</returns>
    public bool IsSlotFree(int slot) =>
        slot is >= 1 and <= 7 && (slot != 3 || !_iie) && Ports is null && _slots[slot] is null;

    /// <summary>
    ///  Puts a Disk II card in a free slot. It answers at once: at $C080 plus 16 times the slot, and its boot ROM at
    ///  $Cn00, so <c>PR#</c> boots it, and the firmware's startup scan finds it after a reset.
    /// </summary>
    /// <param name="slot">The slot: 1 to 7, though 3 only on the II Plus.</param>
    /// <param name="firmware">The card's boot ROM and sequencer.</param>
    /// <returns>The card.</returns>
    /// <exception cref="InvalidOperationException">The slot is not free.</exception>
    public DiskIIController InstallDiskII(int slot, DiskIIFirmware firmware)
    {
        ArgumentNullException.ThrowIfNull(firmware);
        if (!IsSlotFree(slot))
        {
            throw new InvalidOperationException($"Slot {slot} is not free for a card.");
        }

        DiskIIController card = slot == 6 ? DiskII : new();
        card.SetFirmware(firmware);
        _diskCards[slot] = card;
        _slots.Set(slot, card);
        CardsChanged();
        return card;
    }

    /// <summary>
    ///  Takes the Disk II card out of a slot, ejecting its disks.
    /// </summary>
    /// <param name="slot">The slot.</param>
    /// <exception cref="InvalidOperationException">The slot has no Disk II card.</exception>
    public void RemoveDiskII(int slot)
    {
        DiskIIController card = (slot is >= 1 and <= 7 ? Card(slot) : null)
            ?? throw new InvalidOperationException($"Slot {slot} has no Disk II card.");

        card.RemoveFirmware();
        if (slot != 6)
        {
            _diskCards[slot] = null;
            Empty(slot);
        }

        CardsChanged();
    }

    // Takes a card out of a slot. Slot six's own Disk II card waits there for its firmware.
    private void Empty(int slot) => _slots.Set(slot, slot == 6 ? DiskII : null);

    private DiskIIController? Card(int slot) => _diskCards[slot] is { IsInstalled: true } card ? card : null;

    /// <summary>
    ///  Gets the ProFile interface card in a slot.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <returns>The card, or null when the slot has none.</returns>
    /// <exception cref="ArgumentOutOfRangeException">There is no such slot.</exception>
    public Apple2ProFileCard? ProFileIn(int slot)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(slot, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(slot, 7);
        return _proFiles[slot];
    }

    /// <summary>
    ///  Puts a ProFile interface card in a free slot, with a ProFile cabled to it that has no image yet. Its firmware
    ///  answers at once at $Cn00, so <c>PR#</c> boots it and the startup scan finds it after a reset, and its ports at
    ///  $C080 plus 16 times the slot.
    /// </summary>
    /// <param name="slot">The slot: 1 to 7, though 3 only on the II Plus.</param>
    /// <returns>The card.</returns>
    /// <exception cref="InvalidOperationException">The slot is not free.</exception>
    public Apple2ProFileCard InstallProFile(int slot)
    {
        if (!IsSlotFree(slot))
        {
            throw new InvalidOperationException($"Slot {slot} is not free for a card.");
        }

        Apple2ProFileCard card = new(slot, this);
        _proFiles[slot] = card;
        _slots.Set(slot, card);
        CardsChanged();
        return card;
    }

    /// <summary>
    ///  Takes the ProFile interface card out of a slot, with its ProFile.
    /// </summary>
    /// <param name="slot">The slot.</param>
    /// <exception cref="InvalidOperationException">The slot has no ProFile card.</exception>
    public void RemoveProFile(int slot)
    {
        Apple2ProFileCard card = (slot is >= 1 and <= 7 ? _proFiles[slot] : null)
            ?? throw new InvalidOperationException($"Slot {slot} has no ProFile card.");

        card.Drive.Eject();
        _proFiles[slot] = null;
        Empty(slot);
        CardsChanged();
    }

    /// <summary>
    ///  Gets the Super Serial Card in a slot.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <returns>The card, or null when the slot has none.</returns>
    /// <exception cref="ArgumentOutOfRangeException">There is no such slot.</exception>
    public Apple2SuperSerialCard? SuperSerialIn(int slot)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(slot, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(slot, 7);
        return _superSerials[slot];
    }

    /// <summary>
    ///  Puts a Super Serial Card in a free slot. Its firmware answers at once at $Cn00, so <c>PR#</c> and <c>IN#</c>
    ///  use it, and its ports at $C080 plus 16 times the slot.
    /// </summary>
    /// <param name="slot">The slot: 1 to 7, though 3 only on the II Plus.</param>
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
        if (!IsSlotFree(slot))
        {
            throw new InvalidOperationException($"Slot {slot} is not free for a card.");
        }

        Apple2SuperSerialCard card = new(slot, rom, switches, imageWriter);
        _superSerials[slot] = card;
        _slots.Set(slot, card);
        PortCardsChanged();
        return card;
    }

    /// <summary>
    ///  Takes the Super Serial Card out of a slot, dropping its interrupt.
    /// </summary>
    /// <param name="slot">The slot.</param>
    /// <exception cref="InvalidOperationException">The slot has no Super Serial Card.</exception>
    public void RemoveSuperSerial(int slot)
    {
        if (slot is < 1 or > 7 || _superSerials[slot] is null)
        {
            throw new InvalidOperationException($"Slot {slot} has no Super Serial Card.");
        }

        _superSerials[slot] = null;
        Empty(slot);
        PortCardsChanged();
    }

    /// <summary>
    ///  Gets the Grappler+ in a slot.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <returns>The card, or null when the slot has none.</returns>
    /// <exception cref="ArgumentOutOfRangeException">There is no such slot.</exception>
    public Apple2GrapplerCard? GrapplerIn(int slot)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(slot, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(slot, 7);
        return _grapplers[slot];
    }

    /// <summary>
    ///  Puts a Grappler+ in a free slot. Its firmware answers at once at $Cn00, so <c>PR#</c> prints on it.
    /// </summary>
    /// <param name="slot">The slot: 1 to 7, though 3 only on the II Plus.</param>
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
        if (!IsSlotFree(slot))
        {
            throw new InvalidOperationException($"Slot {slot} is not free for a card.");
        }

        Apple2GrapplerCard card = new(slot, rom, printer);
        connect?.Invoke(card.Port);
        _grapplers[slot] = card;
        _slots.Set(slot, card);
        PortCardsChanged();
        return card;
    }

    /// <summary>
    ///  Takes the Grappler+ out of a slot, dropping its interrupt.
    /// </summary>
    /// <param name="slot">The slot.</param>
    /// <exception cref="InvalidOperationException">The slot has no Grappler+.</exception>
    public void RemoveGrappler(int slot)
    {
        if (slot is < 1 or > 7 || _grapplers[slot] is null)
        {
            throw new InvalidOperationException($"Slot {slot} has no Grappler+.");
        }

        _grapplers[slot] = null;
        Empty(slot);
        PortCardsChanged();
    }

    /// <summary>
    ///  Gets the Apple II SCSI Card in a slot.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <returns>The card, or null when the slot has none.</returns>
    /// <exception cref="ArgumentOutOfRangeException">There is no such slot.</exception>
    public Apple2ScsiCard? ScsiIn(int slot)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(slot, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(slot, 7);
        return _scsiCards[slot];
    }

    /// <summary>
    ///  Puts an Apple II SCSI Card in a free slot, with places for hard disks that have no image yet. Its firmware
    ///  answers at once at $Cn00, so <c>PR#</c> boots it and the startup scan finds it after a reset.
    /// </summary>
    /// <param name="slot">The slot: 1 to 7, though 3 only on the II Plus.</param>
    /// <param name="rom">The card's 16K ROM.</param>
    /// <param name="disks">How many places for hard disks, from 1 to <see cref="Apple2ScsiCard.MostDisks"/>.</param>
    /// <returns>The card.</returns>
    /// <exception cref="ArgumentException">The ROM is not 16K.</exception>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="disks"/> is another number.</exception>
    /// <exception cref="InvalidOperationException">The slot is not free.</exception>
    public Apple2ScsiCard InstallScsi(int slot, ReadOnlySpan<byte> rom, int disks = 1)
    {
        if (!IsSlotFree(slot))
        {
            throw new InvalidOperationException($"Slot {slot} is not free for a card.");
        }

        Apple2ScsiCard card = new(slot, this, rom, disks);
        _scsiCards[slot] = card;
        _slots.Set(slot, card);
        CardsChanged();
        return card;
    }

    /// <summary>
    ///  Takes the Apple II SCSI Card out of a slot, with its hard disks.
    /// </summary>
    /// <param name="slot">The slot.</param>
    /// <exception cref="InvalidOperationException">The slot has no SCSI card.</exception>
    public void RemoveScsi(int slot)
    {
        Apple2ScsiCard card = (slot is >= 1 and <= 7 ? _scsiCards[slot] : null)
            ?? throw new InvalidOperationException($"Slot {slot} has no SCSI card.");

        foreach (ScsiHardDiskSlot disk in card.Disks) { disk.Eject(); }
        _scsiCards[slot] = null;
        Empty(slot);
        CardsChanged();
    }

    /// <summary>
    ///  Gets whether a card with a port to something outside the machine, or a IIc's own port, pulls the interrupt
    ///  request line.
    /// </summary>
    internal bool PortInterruptRequested
    {
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        get
        {
            foreach (IApple2SlotCard card in _portCards)
            {
                if (card.InterruptRequested) { return true; }
            }

            return Ports is { InterruptRequested: true };
        }
    }

    /// <summary>
    ///  Gets whether a card or a IIc's port pulls the interrupt request line.
    /// </summary>
    internal bool InterruptRequested => _hasClockedCards
        && (Mockingboard.InterruptRequested || Mouse.InterruptRequested || PortInterruptRequested);

    private void PortCardsChanged()
    {
        _portCards = [.. _superSerials.OfType<IApple2SlotCard>(), .. _grapplers.OfType<IApple2SlotCard>()];
        if (Videoterm is { } videoterm) { _portCards = [.. _portCards, videoterm]; }
        CardChanges++;
    }

    /// <summary>
    ///  Gets the Videoterm in slot 3, or null.
    /// </summary>
    public Apple2VideotermCard? Videoterm { get; private set; }

    /// <summary>
    ///  Gets whether the monitor shows the Videoterm's picture rather than the Apple's, as Videx's Soft Video Switch
    ///  chooses: while annunciator 0 is on and the display is all text, which is when the color burst is off.
    /// </summary>
    public bool ShowsVideoterm => Videoterm is not null && Annunciator0 && Has(Apple2Switches.Text);

    /// <summary>
    ///  Gets whether annunciator 0 is on: <c>$C059</c> turns it on and <c>$C058</c> off.
    /// </summary>
    public bool Annunciator0 { get; private set; }

    /// <summary>
    ///  Puts a Videoterm in slot 3, if it is free, so <c>PR#3</c> and <c>IN#3</c> use it. The keyboard has the shift wire
    ///  that its firmware supports, to push button 2, from then on.
    /// </summary>
    /// <param name="rom">The card's 1K firmware.</param>
    /// <param name="characters">Its 2K character generator.</param>
    /// <returns>The card.</returns>
    /// <exception cref="ArgumentException">A ROM is not its size.</exception>
    /// <exception cref="InvalidOperationException">The slot is not free.</exception>
    public Apple2VideotermCard InstallVideoterm(ReadOnlySpan<byte> rom, ReadOnlySpan<byte> characters)
    {
        if (!IsSlotFree(Apple2VideotermCard.Slot))
        {
            throw new InvalidOperationException("Slot 3 is not free for a card.");
        }

        Apple2VideotermCard card = new(rom, characters);
        Videoterm = card;
        _slots.Set(Apple2VideotermCard.Slot, card);
        PortCardsChanged();
        return card;
    }

    /// <summary>
    ///  Takes the Videoterm out of slot 3.
    /// </summary>
    /// <exception cref="InvalidOperationException">There is none.</exception>
    public void RemoveVideoterm()
    {
        if (Videoterm is null) { throw new InvalidOperationException("Slot 3 has no Videoterm."); }
        Videoterm = null;
        Empty(Apple2VideotermCard.Slot);
        PortCardsChanged();
    }

    private const ulong FrameCycles = 65 * 262;
    private const ulong VerticalBlankCycle = 65 * 192;

    private void CardsChanged()
    {
        List<DiskIIController> others = [];
        for (int slot = 1; slot <= 7; slot++)
        {
            if (slot != 6 && Card(slot) is { } card) { others.Add(card); }
        }

        _otherCards = [.. others];
        CardChanges++;
    }

    /// <summary>
    ///  Gets the two-VIA/two-AY Mockingboard, which answers in slot 4 while <see cref="MockingboardInstalled"/>.
    /// </summary>
    public Mockingboard Mockingboard { get; } = new();

    /// <summary>
    ///  Gets whether the Mockingboard is in slot 4. It is out until <see cref="InstallMockingboard"/> puts it in.
    /// </summary>
    public bool MockingboardInstalled { get; private set; }

    /// <summary>
    ///  Puts the Mockingboard in slot 4, reset. It answers at once at $C400-$C4FF.
    /// </summary>
    /// <exception cref="InvalidOperationException">Slot 4 is not free.</exception>
    public void InstallMockingboard()
    {
        if (!IsSlotFree(4)) { throw new InvalidOperationException("Slot 4 is not free for a card."); }
        Audio.Settle();
        Mockingboard.Reset();
        MockingboardInstalled = true;
        _slots.Set(4, Mockingboard);
        CardChanges++;
    }

    /// <summary>
    ///  Takes the Mockingboard out of slot 4, silencing it and dropping its interrupt.
    /// </summary>
    /// <exception cref="InvalidOperationException">Slot 4 has no Mockingboard.</exception>
    public void RemoveMockingboard()
    {
        if (!MockingboardInstalled) { throw new InvalidOperationException("Slot 4 has no Mockingboard."); }
        Audio.Settle();
        MockingboardInstalled = false;
        Empty(4);
        Mockingboard.Reset();
        CardChanges++;
    }

    /// <summary>
    ///  Gets the Z80 SoftCard, or null when none is installed.
    /// </summary>
    public SoftCard? SoftCard => _softCard;

    /// <summary>
    ///  Puts a Z80 SoftCard in a free slot, off, with its Z80 to start from zero at the first switch.
    /// </summary>
    /// <param name="slot">The slot: 1 to 7, though 3 only on the II Plus.</param>
    /// <returns>The card.</returns>
    /// <exception cref="InvalidOperationException">
    ///  The slot is not free, or a SoftCard is already installed.
    /// </exception>
    public SoftCard InstallSoftCard(int slot)
    {
        if (_softCard is not null || !IsSlotFree(slot))
        {
            throw new InvalidOperationException($"Slot {slot} is not free for a SoftCard.");
        }

        _softCard = new(this, slot);
        _slots.Set(slot, _softCard);
        CardChanges++;
        return _softCard;
    }

    /// <summary>
    ///  Takes the SoftCard out. The 6502 gets the bus back if the Z80 had it.
    /// </summary>
    /// <exception cref="InvalidOperationException">No SoftCard is installed.</exception>
    public void RemoveSoftCard()
    {
        if (_softCard is null) { throw new InvalidOperationException("No SoftCard is installed."); }
        Empty(_softCard.Slot);
        _softCard = null;
        CardChanges++;
    }

    /// <summary>
    ///  Gets the mouse card, which answers in <see cref="MouseSlot"/> once <see cref="InstallMouse"/> puts it in.
    /// </summary>
    public Apple2MouseCard Mouse { get; }

    /// <summary>
    ///  Gets the slot the mouse card is in, or 0 when it is out.
    /// </summary>
    public int MouseSlot => Mouse.Slot;

    /// <summary>
    ///  Puts the mouse card in a free slot, off and reset. Its firmware answers at once at $Cn00, and its ports at
    ///  $C080 plus 16 times the slot.
    /// </summary>
    /// <param name="slot">The slot: 1 to 7, though 3 only on the II Plus.</param>
    /// <exception cref="InvalidOperationException">The slot is not free, or the card is already in another.</exception>
    public void InstallMouse(int slot)
    {
        if (MouseSlot != 0) { throw new InvalidOperationException($"The mouse card is already in slot {MouseSlot}."); }
        if (!IsSlotFree(slot))
        {
            throw new InvalidOperationException($"Slot {slot} is not free for a card.");
        }

        Mouse.Reset();
        Mouse.Slot = slot;
        _slots.Set(slot, Mouse);
        CardChanges++;
    }

    /// <summary>
    ///  Takes the mouse card out, dropping its interrupt.
    /// </summary>
    /// <exception cref="InvalidOperationException">The mouse card is not in.</exception>
    public void RemoveMouse()
    {
        if (MouseSlot == 0) { throw new InvalidOperationException("The mouse card is not in a slot."); }
        Empty(MouseSlot);
        Mouse.Slot = 0;
        Mouse.Reset();
        CardChanges++;
    }

    /// <summary>
    ///  Gets the 3.5 disk controller that answers calls itself, in <see cref="Disk35Slot"/> once
    ///  <see cref="InstallDisk35"/> puts it in.
    /// </summary>
    public Apple2Disk35Card Disk35 { get; }

    /// <summary>
    ///  Gets the slot <see cref="Disk35"/> is in, or 0 when it is out.
    /// </summary>
    public int Disk35Slot => Disk35.Slot;

    /// <summary>
    ///  Puts <see cref="Disk35"/> in a free slot. Its firmware answers at once at $Cn00, so <c>PR#</c> boots it and the
    ///  startup scan finds it, and its ports at $C080 plus 16 times the slot. Its drives keep their disks.
    /// </summary>
    /// <param name="slot">The slot: 1 to 7, though 3 only on the II Plus.</param>
    /// <exception cref="InvalidOperationException">
    ///  The slot is not free, or a 3.5 controller of either kind is already in.
    /// </exception>
    public void InstallDisk35(int slot)
    {
        if (Disk35ControllerSlot is not 0 and var other)
        {
            throw new InvalidOperationException($"A 3.5 controller is already in slot {other}.");
        }

        if (!IsSlotFree(slot))
        {
            throw new InvalidOperationException($"Slot {slot} is not free for a card.");
        }

        Disk35.Reset();
        Disk35.Slot = slot;
        _slots.Set(slot, Disk35);
        CardChanges++;
    }

    /// <summary>
    ///  Moves <see cref="Disk35"/> to another free slot, its disks still in its drives, as if it had been taken out
    ///  and put back.
    /// </summary>
    /// <param name="slot">The slot: 1 to 7, though 3 only on the II Plus.</param>
    /// <exception cref="InvalidOperationException">The card is not in, or the slot is not free.</exception>
    public void MoveDisk35(int slot)
    {
        if (Disk35Slot == 0) { throw new InvalidOperationException("The 3.5 controller is not in a slot."); }
        if (!IsSlotFree(slot))
        {
            throw new InvalidOperationException($"Slot {slot} is not free for a card.");
        }

        Disk35.Reset();
        Empty(Disk35Slot);
        Disk35.Slot = slot;
        _slots.Set(slot, Disk35);
        CardChanges++;
    }

    /// <summary>
    ///  Takes <see cref="Disk35"/> out, ejecting its disks.
    /// </summary>
    /// <exception cref="InvalidOperationException">The card is not in.</exception>
    public void RemoveDisk35()
    {
        if (Disk35Slot == 0) { throw new InvalidOperationException("The 3.5 controller is not in a slot."); }
        Empty(Disk35Slot);
        Disk35.Slot = 0;
        foreach (Apple2Disk35Drive drive in Disk35.Drives) { drive.Eject(); }
        Disk35.Reset();
        CardChanges++;
    }

    /// <summary>
    ///  Gets the slot either kind of 3.5 controller is in, or 0 when there is none. A machine has only one.
    /// </summary>
    public int Disk35ControllerSlot => _superDrive?.Slot ?? Disk35Slot;

    /// <summary>
    ///  Gets the drives of the 3.5 controller in <see cref="Disk35ControllerSlot"/>, none when there is no controller.
    /// </summary>
    public IReadOnlyList<Apple2Disk35Drive> Disk35Drives => _superDrive?.Drives ?? (Disk35Slot != 0 ? Disk35.Drives : []);

    /// <summary>
    ///  Gets the 3.5 controller that runs Apple's own firmware on its own processor, or null when none is installed.
    /// </summary>
    public Apple2SuperDriveCard? SuperDrive => _superDrive;

    /// <summary>
    ///  Puts a 3.5 controller that runs Apple's own firmware in a free slot, with its power just on. The host's calls,
    ///  and its boot, wait for the card's self-test, about a quarter of a second.
    /// </summary>
    /// <param name="slot">The slot: 1 to 7, though 3 only on the II Plus.</param>
    /// <param name="rom">The card's 32K EPROM, 341-0438-A.</param>
    /// <returns>The card.</returns>
    /// <exception cref="ArgumentException">The EPROM is not 32K.</exception>
    /// <exception cref="InvalidOperationException">The slot is not free, or there is a 3.5 controller.</exception>
    public Apple2SuperDriveCard InstallSuperDrive(int slot, ReadOnlySpan<byte> rom)
    {
        if (Disk35ControllerSlot != 0 || !IsSlotFree(slot))
        {
            throw new InvalidOperationException($"Slot {slot} is not free for a 3.5 controller.");
        }

        _superDrive = new(slot, rom);
        _slots.Set(slot, _superDrive);
        CardChanges++;
        return _superDrive;
    }

    /// <summary>
    ///  Moves the 3.5 controller that runs Apple's own firmware to another free slot, its disks still in its drives, as
    ///  if a reset followed.
    /// </summary>
    /// <param name="slot">The slot: 1 to 7, though 3 only on the II Plus.</param>
    /// <exception cref="InvalidOperationException">There is no such card, or the slot is not free.</exception>
    public void MoveSuperDrive(int slot)
    {
        if (_superDrive is null) { throw new InvalidOperationException("No such 3.5 controller is installed."); }
        if (!IsSlotFree(slot))
        {
            throw new InvalidOperationException($"Slot {slot} is not free for a card.");
        }

        Empty(_superDrive.Slot);
        _superDrive.Slot = slot;
        _slots.Set(slot, _superDrive);
        _superDrive.Reset();
        CardChanges++;
    }

    /// <summary>
    ///  Takes out the 3.5 controller that runs Apple's own firmware, ejecting its disks.
    /// </summary>
    /// <exception cref="InvalidOperationException">There is no such card.</exception>
    public void RemoveSuperDrive()
    {
        if (_superDrive is null) { throw new InvalidOperationException("No such 3.5 controller is installed."); }
        Empty(_superDrive.Slot);
        foreach (Apple2Disk35Drive drive in _superDrive.Drives) { drive.Eject(); }
        _superDrive = null;
        CardChanges++;
    }

    // The card that answers at an address in $C100-$CFFF, or null while the IIe's own ROM does there or no card has it.
    private IApple2SlotCard? CardAt(ushort address) => CardAt(address, InternalRom(address));

    private IApple2SlotCard? CardAt(ushort address, bool internalRom) =>
        internalRom ? null : address < 0xC800 ? _slots.AtPage(address) : _slots.ExpansionCard;

    // Follows an access to $C100-$CFFF: one to a card's page gives it $C800-$CFFF, and one to $CFFF takes that from the
    // cards and from the IIe's own ROM, whichever has it.
    private void DecodeExpansionSpace(ushort address, bool internalRom)
    {
        if (address == 0xCFFF) { _internalC8 = false; }
        if (address == 0xCFFF || !internalRom) { _slots.Access(address); }
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void DecodeExpansionWrite(ushort address, bool internalRom, byte value)
    {
        // The MIG and a slot card never answer the same cycle.
        if (internalRom) { MigAt(address)?.Write(address, value); }
        DecodeExpansionSpace(address, internalRom);
    }

    /// <summary>
    ///  Gets cycle-stamped stereo speaker/Mockingboard resampling. A caller-owned sink enables output.
    /// </summary>
    [NotState("The host's sound")]
    public Apple2Audio Audio { get; } = new();

    /// <summary>
    ///  Has the host's sound go on from the speaker and Mockingboard as they are, as after a save state is put in.
    /// </summary>
    public void GoOnWithSound() => Audio.GoOn(Speaker, MockingboardInstalled ? Mockingboard : null);

    /// <summary>
    ///  Gets whether the language card's 16 KiB is there: built into the IIe, a card in slot 0 of the II Plus.
    ///  Without it, $D000-$FFFF is always ROM and $C080-$C08F do nothing.
    /// </summary>
    public bool LanguageCardInstalled { get; private set; }

    /// <summary>
    ///  Gets or sets how much RAM a II or II Plus's board has at $0000-$BFFF: 16, 32 or 48 KiB. Past it, reads see
    ///  the floating bus and writes go nowhere. The IIe always has 48 KiB.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">The size is not 16, 32 or 48, or is not 48 on a IIe.</exception>
    public int RamKilobytes
    {
        get => _ramTop / 1024;
        set
        {
            if (value is not (16 or 32 or 48) || (_iie && value != 48))
            {
                throw new ArgumentOutOfRangeException(nameof(value), "The II and II Plus have 16, 32 or 48 KiB; the IIe 48.");
            }

            _ramTop = (ushort)(value * 1024);
        }
    }

    /// <summary>
    ///  Gets whether slot 0 of a II or II Plus is empty, free for the language card or a firmware card.
    /// </summary>
    public bool IsSlot0Free => !_iie && !LanguageCardInstalled && _firmwareCard is null;

    /// <summary>
    ///  Gets whether slot 0 has a firmware card: the other model's BASIC and Monitor, AppleSoft on a II and Integer
    ///  BASIC on a II Plus, in 12 KiB of ROM that answers at $D000-$FFFF in place of the board's.
    /// </summary>
    public bool FirmwareCardInstalled => _firmwareCard is not null;

    /// <summary>
    ///  Gets the firmware card's 12 KiB of ROM for $D000-$FFFF; empty with no card.
    /// </summary>
    public ReadOnlyMemory<byte> FirmwareCardRom => _firmwareCard;

    /// <summary>
    ///  Gets whether the firmware card's ROM answers at $D000-$FFFF. Any access to $C080 (or another even address
    ///  up to $C08E) selects it, and to $C081 (or another odd one) the board's ROM, as DOS 3.3 does to find a BASIC.
    /// </summary>
    public bool FirmwareCardActive => _firmwareCard is not null && _firmwareCardActive;

    /// <summary>
    ///  Puts a firmware card in a II or II Plus's slot 0.
    /// </summary>
    /// <param name="rom">The card's 12 KiB of ROM for $D000-$FFFF.</param>
    /// <param name="active">
    ///  Whether its ROM answers at power-on and reset, as the card's switch is set: up for the card's BASIC.
    /// </param>
    /// <exception cref="InvalidOperationException">Slot 0 is not free.</exception>
    /// <exception cref="ArgumentException">The ROM is not 12 KiB.</exception>
    public void InstallFirmwareCard(ReadOnlySpan<byte> rom, bool active = true)
    {
        if (!IsSlot0Free) { throw new InvalidOperationException("Slot 0 is not free for a card."); }
        if (rom.Length != 0x3000) { throw new ArgumentException("A firmware card holds 12 KiB.", nameof(rom)); }
        _firmwareCard = rom.ToArray();
        _firmwareCardActive = active;
        FirmwareCardSwitchUp = active;
        CardChanges++;
    }

    /// <summary>
    ///  Takes the firmware card out of slot 0, so $D000-$FFFF reads the board's ROM again.
    /// </summary>
    /// <exception cref="InvalidOperationException">Slot 0 has no firmware card.</exception>
    public void RemoveFirmwareCard()
    {
        if (_firmwareCard is null) { throw new InvalidOperationException("Slot 0 has no firmware card."); }
        _firmwareCard = null;
        CardChanges++;
    }

    // The firmware card's switch: whether its ROM answers after a reset.
    private bool FirmwareCardSwitchUp { get; set; }

    /// <summary>
    ///  Puts a language card in a II or II Plus's slot 0, reading ROM and write-protected as at power-on.
    /// </summary>
    /// <exception cref="InvalidOperationException">Slot 0 is not free, or the language card is built in.</exception>
    public void InstallLanguageCard()
    {
        if (!IsSlot0Free) { throw new InvalidOperationException("Slot 0 is not free for a card."); }
        LanguageCardInstalled = true;
        ResetLanguageCard();
        CardChanges++;
    }

    /// <summary>
    ///  Takes the language card out of a II or II Plus's slot 0, so $D000-$FFFF reads the ROM again.
    /// </summary>
    /// <exception cref="InvalidOperationException">There is no language card, or it is the IIe's own.</exception>
    public void RemoveLanguageCard()
    {
        if (_iie) { throw new InvalidOperationException("The IIe's language card is built in."); }
        if (!LanguageCardInstalled) { throw new InvalidOperationException("Slot 0 has no language card."); }
        LanguageCardInstalled = false;
        ResetLanguageCard();
        CardChanges++;
    }

    /// <summary>
    ///  Gets whether language-card reads select RAM.
    /// </summary>
    public bool LanguageCardRead { get; private set; }

    /// <summary>
    ///  Gets whether language-card writes are enabled.
    /// </summary>
    public bool LanguageCardWrite { get; private set; }

    /// <summary>
    ///  Gets whether language-card bank two is selected.
    /// </summary>
    public bool LanguageCardBank2 { get; private set; }

    /// <summary>
    ///  Gets the number of elapsed machine clock cycles.
    /// </summary>
    public ulong CycleCount { get; private set; }

    /// <summary>
    ///  Gets the scanline within the 262-line NTSC frame.
    /// </summary>
    public int Scanline => (int)(CycleCount / 65 % 262);

    /// <summary>
    ///  Gets the column clock within the 65-cycle scanline.
    /// </summary>
    public int ColumnClock => (int)(CycleCount % 65);

    /// <summary>
    ///  Gets main RAM without memory-map side effects.
    /// </summary>
    public ReadOnlySpan<byte> MainMemory => _main;

    /// <summary>
    ///  Gets auxiliary RAM without memory-map side effects.
    /// </summary>
    public ReadOnlySpan<byte> AuxiliaryMemory => _auxiliary;

    /// <summary>
    ///  Copies a physical 64 KiB RAM bank without changing mapping or language-card latches.
    ///  Layout is low 48 KiB, D000 bank one, D000 bank two, and the shared E000-FFFF area.
    /// </summary>
    /// <param name="auxiliary">Whether to copy auxiliary RAM.</param>
    /// <param name="destination">Exactly 65536 destination bytes.</param>
    public void CopyPhysicalRam(bool auxiliary, Span<byte> destination)
    {
        if (destination.Length != 65536)
        {
            throw new ArgumentException("A 64 KiB destination is required.", nameof(destination));
        }

        ReadOnlySpan<byte> memory = auxiliary ? _auxiliary : _main;
        memory[..0xC000].CopyTo(destination);
        (auxiliary ? _auxiliaryBank1 : _mainBank1).CopyTo(destination[0xC000..0xD000]);
        memory[0xD000..0xE000].CopyTo(destination[0xD000..0xE000]);
        memory[0xE000..].CopyTo(destination[0xE000..]);
    }

    /// <summary>
    ///  Gets the speaker toggle state.
    /// </summary>
    public bool Speaker { get; private set; }

    /// <summary>
    ///  Resets memory-map controls without erasing RAM.
    /// </summary>
    public void ResetSwitches()
    {
        SetSwitches(Apple2Switches.Text);
        ResetLanguageCard();
        _internalC8 = false;
        IsSecondRomBank = false;
    }

    /// <summary>
    ///  Gets whether a IIc's second 16 KiB of ROM answers at $C100-$FFFF, not its first.
    /// </summary>
    public bool IsSecondRomBank { get; private set; }

    private void ResetLanguageCard()
    {
        _firmwareCardActive = FirmwareCardSwitchUp;
        LanguageCardRead = false;
        LanguageCardWrite = false;
        LanguageCardBank2 = true;
        _prewrite = false;
    }

    /// <summary>
    ///  Advances the device clock by one cycle.
    ///  Apple2Machine calls the video's ScanCycle before the CPU access; direct bus callers should do the same for
    ///  raster timing.
    /// </summary>
    public void Tick()
    {
        DiskII.Tick();
        if (_hasClockedCards) { TickCards(); }
        Audio.Tick(Speaker, MockingboardInstalled ? Mockingboard : null);
        CycleCount++;
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void TickCards()
    {
        foreach (DiskIIController card in _otherCards) { card.Tick(); }
        if (MockingboardInstalled) { Mockingboard.Tick(); }
        _superDrive?.Tick();
        foreach (IApple2SlotCard card in _portCards) { card.Tick(); }
        if (Ports is { } ports && ports.Tick(CycleCount % FrameCycles == VerticalBlankCycle)) { LatchKey(); }

        // The mouse card's interrupts come as vertical blanking starts, after the 192 visible lines.
        if (MouseSlot != 0 && CycleCount % FrameCycles == VerticalBlankCycle) { Mouse.VerticalBlank(); }
    }

    /// <summary>
    ///  Resets peripheral control state without removing media or clearing machine RAM.
    /// </summary>
    public void ResetDevices()
    {
        DiskII.Reset();
        foreach (DiskIIController card in _otherCards) { card.Reset(); }
        Mockingboard.Reset();
        _softCard?.Reset();
        Mouse.Reset();
        Ports?.Reset();
        Disk35.Reset();
        _superDrive?.Reset();
        foreach (Apple2ProFileCard? card in _proFiles) { card?.Reset(); }
        foreach (IApple2SlotCard? card in _scsiCards) { card?.Reset(); }
        foreach (IApple2SlotCard card in _portCards) { card.Reset(); }

        ((IApple2SlotCard?)BlockController)?.Reset();
        Audio.Reset();
        Speaker = false;
    }

    /// <summary>
    ///  Gets the game port's paddles and the controller buttons that join the keyboard's.
    /// </summary>
    public Apple2GamePort GamePort { get; } = new();

    /// <summary>
    ///  Presses or releases a game-port push button. The keyboard's Open Apple key is button 0 and its Closed
    ///  Apple key button 1; button 2 is the game port's third input.
    /// </summary>
    /// <param name="button">0, 1 or 2.</param>
    /// <param name="pressed">Whether it is down.</param>
    public void SetButton(int button, bool pressed)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(button);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(button, 2);
        _buttons[button] = pressed;
    }

    /// <summary>
    ///  Gets how long the buttons down at a reset stay down: a tenth of a second of the machine's time.
    /// </summary>
    public const ulong ResetHoldCycles = 102_273;

    /// <summary>
    ///  Keeps the buttons that are down now down for <see cref="ResetHoldCycles"/> more cycles, however soon they are
    ///  released.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The IIe's reset handler reads Open Apple and Closed Apple to choose a restart or the self-test, some time
    ///   after it starts. Real fingers are still on the keys then; a debugger that stops at the handler's first
    ///   instruction lets them go first. The hold counts the machine's cycles, so time stopped does not use it up.
    ///  </para>
    /// </remarks>
    public void HoldButtonsThroughReset()
    {
        _buttons.CopyTo(_heldAtReset, 0);
        _resetHoldEnd = CycleCount + ResetHoldCycles;
    }

    /// <summary>
    ///  Queues a seven-bit keyboard character.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Keys wait in order until the program takes each one, so typed text arrives whole. CONTROL-C does not wait:
    ///   BASIC and the Monitor look for it in the latch without taking other keys, so it replaces the latched key
    ///   and the queue, as a key pressed on the real keyboard replaces the one latched.
    ///  </para>
    ///  <para>
    ///   The II Plus's keyboard has no lowercase, so a lowercase letter arrives as its capital. With a Videoterm in, the
    ///   shift wire on push button 2 tells its firmware which it was. An at sign, a right bracket and a caret are typed with
    ///   shift there, on P, M and N, and its firmware makes them those letters while its lowercase is on.
    ///  </para>
    /// </remarks>
    /// <param name="character">The character code.</param>
    public void QueueKey(byte character)
    {
        if (character > 127) { throw new ArgumentOutOfRangeException(nameof(character)); }
        bool lowercase = character is >= (byte)'a' and <= (byte)'z';
        if (!_iie && lowercase) { character -= 32; }
        if (character == ControlC)
        {
            _keys.Clear();
            _keyboard = ControlC | 128;
            Ports?.PressKey();
            return;
        }

        // The shift wire has to tell a key typed with shift from one without, where that changes what the card's firmware
        // makes of it, so bit 7 marks the one with.
        if (Videoterm is not null
            && !lowercase
            && character is (>= (byte)'@' and <= (byte)'Z') or (byte)']' or (byte)'^')
        {
            character |= 128;
        }

        _keys.Enqueue(character);
        LatchKey();
    }

    /// <summary>
    ///  Gets how many typed keys the program has not taken yet: those queued, and one latched with its strobe set.
    /// </summary>
    public int KeysWaiting => _keys.Count + ((_keyboard & 128) != 0 ? 1 : 0);

    /// <summary>
    ///  Gets the firmware the bus was built with.
    /// </summary>
    public Apple2Roms Roms => _roms;

    /// <summary>
    ///  Reads logical memory without triggering soft switches or consuming keyboard input.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The mapped byte.</returns>
    public byte Peek(ushort address) => ReadCore(address, sideEffects: false);

    /// <summary>
    ///  Gets the storage a read of an address uses under the current memory map, without side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The memory area that supplies the byte <see cref="Peek"/> returns.</returns>
    public Apple2MemoryArea ReadArea(ushort address)
    {
        if (address < 0xC000)
        {
            if (address >= _ramTop) { return Apple2MemoryArea.None; }
            return ReferenceEquals(Ram(address, write: false), _auxiliary) ? Apple2MemoryArea.AuxiliaryRam : Apple2MemoryArea.MainRam;
        }

        if (address < 0xC100) { return Apple2MemoryArea.Io; }
        if (address >= 0xD000)
        {
            return LanguageCardRead ? LanguageCardArea(address) : Apple2MemoryArea.SystemRom;
        }

        if (InternalRom(address)) { return Apple2MemoryArea.SystemRom; }
        if (address >= 0xC800)
        {
            if (CardAt(address) is not { } card) { return Apple2MemoryArea.None; }
            return card.ExpansionStorage(address) is null ? Apple2MemoryArea.CardRom : Apple2MemoryArea.CardRam;
        }

        int slot = (address >> 8) & 7;
        bool driven = _slots[slot] is { Page: not Apple2SlotPage.None };
        return driven ? Apple2MemoryArea.Slot1Rom + (slot - 1) : Apple2MemoryArea.None;
    }

    /// <summary>
    ///  Gets the storage a write to an address reaches under the current memory map, without side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>
    ///  The memory area the byte goes to: <see cref="Apple2MemoryArea.None"/> where a write changes nothing, such as
    ///  ROM with the language card's RAM write-protected.
    /// </returns>
    public Apple2MemoryArea WriteArea(ushort address)
    {
        if (address < 0xC000)
        {
            if (address >= _ramTop) { return Apple2MemoryArea.None; }
            return ReferenceEquals(Ram(address, write: true), _auxiliary) ? Apple2MemoryArea.AuxiliaryRam : Apple2MemoryArea.MainRam;
        }

        if (address < 0xC100) { return Apple2MemoryArea.Io; }
        if (address >= 0xD000) { return LanguageCardWrite ? LanguageCardArea(address) : Apple2MemoryArea.None; }
        IApple2SlotCard? card = CardAt(address);
        if (address >= 0xC800)
        {
            return card?.ExpansionStorage(address) is null ? Apple2MemoryArea.None : Apple2MemoryArea.CardRam;
        }

        return card is { Page: Apple2SlotPage.Registers }
            ? Apple2MemoryArea.Slot1Rom + (((address >> 8) & 7) - 1)
            : Apple2MemoryArea.None;
    }

    /// <summary>
    ///  Reads one memory area's storage directly, whatever the memory map.
    /// </summary>
    /// <param name="area">
    ///  The area: main or auxiliary RAM at $0000-$BFFF, language-card RAM at $D000-$FFFF (bank one at
    ///  $D000-$DFFF), the system ROM at $C100-$FFFF, a slot's ROM when it has one, or the RAM or the ROM at
    ///  $C800-$CFFF of the card that has that space, with the banks its latch chooses; the RAM is the 3.5
    ///  controller's when no other card with RAM there has the space.
    /// </param>
    /// <param name="address">The CPU address the byte answers at when the area is mapped.</param>
    /// <param name="value">The byte.</param>
    /// <returns>Whether the area holds a byte at that address.</returns>
    public bool PeekArea(Apple2MemoryArea area, ushort address, out byte value)
    {
        if (area == Apple2MemoryArea.SystemRom)
        {
            bool system = address >= (_iie ? 0xC100 : 0xD000);
            value = system ? SystemRom(address) : (byte)0;
            return system;
        }

        // A slot's ROM page. The Mockingboard's page is its VIAs, not ROM.
        if (area is >= Apple2MemoryArea.Slot1Rom and <= Apple2MemoryArea.Slot7Rom)
        {
            int slot = area - Apple2MemoryArea.Slot1Rom + 1;
            if (address >> 8 == (0xC0 | slot) && _slots[slot] is { Page: Apple2SlotPage.Memory } card)
            {
                value = card.PeekPage((byte)address);
                return true;
            }

            value = 0;
            return false;
        }

        if (area == Apple2MemoryArea.CardRom)
        {
            if (address is < 0xC800 or >= 0xD000
                || _slots.ExpansionCard is not { } card
                || card.ExpansionStorage(address) is not null)
            {
                value = 0;
                return false;
            }

            value = card.PeekExpansion(address);
            return true;
        }

        if (Storage(area, address) is not { } storage)
        {
            value = 0;
            return false;
        }

        value = storage.Memory[storage.Offset];
        return true;
    }

    /// <summary>
    ///  Writes one RAM area's storage directly, whatever the memory map.
    /// </summary>
    /// <param name="area">The RAM area, as <see cref="PeekArea"/> takes it.</param>
    /// <param name="address">The CPU address the byte answers at when the area is mapped.</param>
    /// <param name="value">The byte.</param>
    /// <returns>Whether the area is RAM holding a byte at that address.</returns>
    public bool PokeArea(Apple2MemoryArea area, ushort address, byte value)
    {
        if (Storage(area, address) is not { } storage) { return false; }
        if (area is Apple2MemoryArea.MainRam or Apple2MemoryArea.AuxiliaryRam) { Video.Settle(); }
        storage.Memory[storage.Offset] = value;
        return true;
    }

    /// <summary>
    ///  Gets whether a memory area is RAM holding a byte at an address, so <see cref="PokeArea"/> can write it.
    /// </summary>
    /// <param name="area">The area.</param>
    /// <param name="address">The CPU address.</param>
    /// <returns>Whether the area holds RAM there.</returns>
    public bool HoldsRam(Apple2MemoryArea area, ushort address) => Storage(area, address) is not null;

    /// <summary>
    ///  Writes physical main or auxiliary RAM, bypassing I/O and ROM mapping.
    /// </summary>
    /// <param name="auxiliary">Whether to write auxiliary RAM.</param>
    /// <param name="address">The RAM address.</param>
    /// <param name="value">The byte.</param>
    public void SetRam(bool auxiliary, ushort address, byte value)
    {
        if (Apple2Video.Shows(address, Switches)) { Video.Settle(); }
        (auxiliary ? _auxiliary : _main)[address] = value;
    }

    // The array and index that hold a RAM area's byte at a CPU address, or null where the area has none.
    private (byte[] Memory, int Offset)? Storage(Apple2MemoryArea area, ushort address) => area switch
    {
        Apple2MemoryArea.MainRam when address < 0xC000 => (_main, address),
        Apple2MemoryArea.AuxiliaryRam when address < 0xC000 => (_auxiliary, address),
        Apple2MemoryArea.MainLanguageCard when address >= 0xD000 => (_main, address),
        Apple2MemoryArea.AuxiliaryLanguageCard when address >= 0xD000 => (_auxiliary, address),
        Apple2MemoryArea.MainLanguageCardBank1 when address is >= 0xD000 and < 0xE000 => (_mainBank1, address - 0xD000),
        Apple2MemoryArea.AuxiliaryLanguageCardBank1 when address is >= 0xD000 and < 0xE000 => (_auxiliaryBank1, address - 0xD000),
        Apple2MemoryArea.CardRam when address is >= 0xC800 and < 0xD000 =>
            _slots.ExpansionCard?.ExpansionStorage(address) ?? _superDrive?.HostStorage(address),
        _ => null
    };

    // The language-card RAM an address at $D000-$FFFF uses under the current bank and zero-page switches.
    private Apple2MemoryArea LanguageCardArea(ushort address)
    {
        bool auxiliary = Has(Apple2Switches.AltZeroPage);
        bool bank1 = address < 0xE000 && !LanguageCardBank2;
        return (auxiliary, bank1) switch
        {
            (false, false) => Apple2MemoryArea.MainLanguageCard,
            (false, true) => Apple2MemoryArea.MainLanguageCardBank1,
            (true, false) => Apple2MemoryArea.AuxiliaryLanguageCard,
            (true, true) => Apple2MemoryArea.AuxiliaryLanguageCardBank1
        };
    }

    /// <inheritdoc/>
    public byte Read(ushort address) => ReadCore(address, sideEffects: true);

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (address < 0xC000)
        {
            if (Apple2Video.Shows(address, Switches)) { Video.Settle(); }
            if (address < _ramTop) { Ram(address, write: true)[address] = value; }
        }
        else if (address is >= 0xC090 and < 0xC100)
        {
            Ports?.Write(address, value);
            _slots.AtPort(address)?.WritePort(address & 15, value);
        }
        else if (address < 0xC100)
        {
            WriteSwitch(address, value);
        }
        else if (address < 0xD000)
        {
            bool internalRom = InternalRom(address);
            IApple2SlotCard? card = CardAt(address, internalRom);
            if (address >= 0xC800) { card?.WriteExpansion(address, value); }
            else { card?.WritePage((byte)address, value); }

            DecodeExpansionWrite(address, internalRom, value);
        }
        else if (LanguageCardWrite)
        {
            HighRam(address)[HighOffset(address)] = value;
        }
    }

    private byte ReadCore(ushort address, bool sideEffects)
    {
        if (address < 0xC000) { return address < _ramTop ? Ram(address, write: false)[address] : FloatingBus(); }
        if (address < 0xC100)
        {
            if (address >= 0xC090)
            {
                byte floating = FloatingBus();
                if (Ports is { } ports)
                {
                    return sideEffects ? ports.Read(address, floating) : ports.Peek(address, floating);
                }

                IApple2SlotCard? card = _slots.AtPort(address);
                if (card is null) { return floating; }
                return sideEffects ? card.ReadPort(address & 15, floating) : card.PeekPort(address & 15, floating);
            }

            if (Ports is { } iicPorts && ReadIIcStatus(iicPorts, address) is { } status)
            {
                if (sideEffects) { AccessSwitch(address, write: false); }
                return (byte)((status ? 128 : 0) | (address <= 0xC01F ? _keyboard & 127 : FloatingBus() & 127));
            }

            if (sideEffects) { AccessSwitch(address, write: false); }
            if (address < 0xC010) { return _keyboard; }

            // The II Plus clears the keyboard strobe at $C010-$C01F and puts nothing on the bus; the IIe answers
            // with the latched key and a switch's state in bit 7.
            if (!_iie && address <= 0xC01F) { return FloatingBus(); }
            if (address == 0xC010)
            {
                return (byte)(_keyboard & 127);
            }

            if (address is >= 0xC011 and <= 0xC01F)
            {
                return (byte)((_keyboard & 127) | (Status(address) ? 128 : 0));
            }

            // A button reads in bit 7, held by the keyboard's Apple keys or a controller; the other bits are
            // whatever the bus last carried.
            if (address is >= 0xC061 and <= 0xC063)
            {
                int button = address - 0xC061;
                bool held = _heldAtReset[button] && CycleCount < _resetHoldEnd;
                return (byte)((FloatingBus() & 127) | (_buttons[button] || held || GamePort.Button(button) || (button == 2 && ShiftWire) ? 128 : 0));
            }

            // A paddle's timer reads the same way: bit 7 stays high until it times out.
            if (address is >= 0xC064 and <= 0xC067)
            {
                return (byte)((FloatingBus() & 127) | (GamePort.Timing(address - 0xC064, CycleCount) ? 128 : 0));
            }

            return FloatingBus();
        }

        if (address >= 0xD000)
        {
            return LanguageCardRead ? HighRam(address)[HighOffset(address)] : SystemRom(address);
        }

        bool internalRom = InternalRom(address);
        IApple2SlotCard? slotCard = CardAt(address, internalRom);
        if (sideEffects && _iie && address is >= 0xC300 and < 0xC400 && !Has(Apple2Switches.SlotC3Rom))
        {
            _internalC8 = true;
        }

        byte result = 0xFF;
        if (internalRom) { result = SlotSystemRom(address, sideEffects); }
        else if (slotCard is not null)
        {
            result = address >= 0xC800
                ? slotCard.PeekExpansion(address)
                : sideEffects ? slotCard.ReadPage((byte)address) : slotCard.PeekPage((byte)address);
        }

        if (sideEffects) { DecodeExpansionSpace(address, internalRom); }
        return result;
    }

    // The board's ROM byte, or the firmware card's at $D000-$FFFF while it answers.
    private byte SystemRom(ushort address) => _firmwareCardActive && _firmwareCard is { } card && address >= 0xD000
        ? card[address - 0xD000]
        : _roms.System[address - 0xC000 + (IsSecondRomBank ? Apple2Roms.BankSize : 0)];

    // The IIc Plus's MIG, where it answers, or null.
    private Apple2cMig? MigAt(ushort address) => IsSecondRomBank && Apple2cMig.Answers(address) ? Ports?.Mig : null;

    private byte SlotSystemRom(ushort address, bool sideEffects) => IsSecondRomBank
        ? ReadSecondSlotRom(address, sideEffects)
        : _roms.System[address - 0xC000];

    [MethodImpl(MethodImplOptions.NoInlining)]
    private byte ReadSecondSlotRom(ushort address, bool sideEffects)
    {
        byte rom = _roms.System[address - 0xC000 + Apple2Roms.BankSize];
        if (Ports?.Mig is not { } mig || !Apple2cMig.Answers(address)) { return rom; }
        return sideEffects ? mig.Read(address, rom) : mig.Peek(address, rom);
    }

    // Whether $C100-$CFFF reads the IIe's built-in firmware: all of it with INTCXROM, slot 3's page unless
    // SLOTC3ROM, and $C800-$CFFF once slot 3's page has been read. The IIc has nothing else, and the II Plus none.
    private bool InternalRom(ushort address) => _iie
        && (Ports is not null
            || Has(Apple2Switches.InternalCxRom)
            || (address is >= 0xC300 and < 0xC400 && !Has(Apple2Switches.SlotC3Rom))
            || (address >= 0xC800 && _internalC8));

    private byte[] Ram(ushort address, bool write)
    {
        bool auxiliary = address < 0x200 ? Has(Apple2Switches.AltZeroPage) : Has(write ? Apple2Switches.RamWrite : Apple2Switches.RamRead);
        if (Has(Apple2Switches.Store80)
            && (address is >= 0x400 and < 0x800 || (Has(Apple2Switches.HiRes) && address is >= 0x2000 and < 0x4000)))
        {
            auxiliary = Has(Apple2Switches.Page2);
        }

        return auxiliary ? _auxiliary : _main;
    }

    /// <summary>
    ///  Lets the time of a cycle of an Apple IIc Plus's processor go by, which may be less than one of the machine's.
    /// </summary>
    /// <param name="accelerator">The accelerator.</param>
    /// <param name="address">The address that the cycle used.</param>
    /// <param name="write">Whether it was a write.</param>
    internal void Pass(Apple2cAccelerator accelerator, ushort address, bool write)
    {
        for (int cycles = accelerator.Pass(address, write, CachePlace(address, write), CycleCount); cycles != 0; cycles--)
        {
            Tick();
        }
    }

    // A number for the memory that has an address's byte now, or -1 for what the accelerator doesn't cache.
    private int CachePlace(ushort address, bool write)
    {
        if (address is >= 0xC000 and < 0xC100 || MigAt(address) is not null) { return -1; }
        Apple2MemoryArea area = write ? WriteArea(address) : ReadArea(address);
        return ((int)area << 1) | (area == Apple2MemoryArea.SystemRom && IsSecondRomBank ? 1 : 0);
    }

    private byte[] HighRam(ushort address) => address < 0xE000 && !LanguageCardBank2
        ? Has(Apple2Switches.AltZeroPage) ? _auxiliaryBank1 : _mainBank1
        : Has(Apple2Switches.AltZeroPage) ? _auxiliary : _main;
    private int HighOffset(ushort address) => address < 0xE000 && !LanguageCardBank2 ? address - 0xD000 : address;
    private bool Has(Apple2Switches flag) => (Switches & flag) != 0;
    private bool Status(ushort address) => address switch
    {
        0xC011 => LanguageCardBank2, 0xC012 => LanguageCardRead,
        0xC013 => Has(Apple2Switches.RamRead), 0xC014 => Has(Apple2Switches.RamWrite),
        0xC015 => Has(Apple2Switches.InternalCxRom), 0xC016 => Has(Apple2Switches.AltZeroPage),
        0xC017 => Has(Apple2Switches.SlotC3Rom), 0xC018 => Has(Apple2Switches.Store80),
        0xC019 => Scanline < 192, 0xC01A => Has(Apple2Switches.Text),
        0xC01B => Has(Apple2Switches.Mixed), 0xC01C => Has(Apple2Switches.Page2),
        0xC01D => Has(Apple2Switches.HiRes), 0xC01E => Has(Apple2Switches.AlternateCharacters),
        0xC01F => Has(Apple2Switches.Column80), _ => false
    };

    // Bit 7 of the addresses that an Apple IIc answers in its own way, or null where it is as a IIe.
    private bool? ReadIIcStatus(Apple2cPorts ports, ushort address)
    {
        Apple2cMousePort mouse = ports.Mouse;
        switch (address)
        {
            case 0xC010:
                return ports.IsKeyDown;
            case 0xC015 or 0xC017 or 0xC019 or (>= 0xC040 and <= 0xC043):
                return mouse.Status(address);
            case >= 0xC060 and <= 0xC06F:
                // An eight-way multiplexer, which does not see A3.
                int input = address & 7;
                bool held = input is 1 or 2
                    && (_buttons[input - 1]
                        || (_heldAtReset[input - 1] && CycleCount < _resetHoldEnd)
                        || (!mouse.IsConnected && GamePort.Button(input - 1)));

                return input switch
                {
                    0 => ports.Is40Columns,
                    1 or 2 => held,
                    3 => !(mouse.IsConnected && mouse.Button),
                    4 or 5 when mouse.IsConnected => GamePort.IsTriggered,
                    4 or 5 => GamePort.Timing(input - 4, CycleCount),
                    6 => mouse.X1,
                    _ => mouse.Y1
                };

            // The GLU does not see A1 or A2. The ROM's own test of the switches has the first of each pair 1 while the
            // IOU's are off, and the second 1 while double hi-res is off.
            case >= 0xC078 and <= 0xC07F:
                return (address & 1) == 0 ? ports.IsIouDisabled : !Has(Apple2Switches.DoubleHiRes);
            default:
                return null;
        }
    }

    // Follows an access to a switch only an Apple IIc has, and gets whether that is all there is to it.
    private bool AccessIIcSwitch(Apple2cPorts ports, ushort address, bool write)
    {
        switch (address)
        {
            // Its own ROM always answers at $C100-$CFFF.
            case 0xC006 or 0xC007 or 0xC00A or 0xC00B:
                return true;
            // Apple's manual gives $C028 alone and reserves the rest, all of which MAME's machine answers.
            case >= 0xC020 and <= 0xC02F:
                if (_roms.HasSecondBank) { IsSecondRomBank = !IsSecondRomBank; }
                if (!IsSecondRomBank) { ports.Mig?.Reset(); }
                return true;
            case >= 0xC048 and <= 0xC04F:
                ports.Mouse.ClearMovement();
                return true;
            // With the IOU's off, $C05E and $C05F are double hi-res's, as on a IIe, and the manual reserves the others.
            case >= 0xC058 and <= 0xC05F when !ports.IsIouDisabled:
                ports.Mouse.AccessSwitch(address);
                return true;
            case >= 0xC070 and <= 0xC07F:
                ports.AccessPaddles(address, write);
                return false;
            default:
                return false;
        }
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void WriteSwitch(ushort address, byte value)
    {
        if (Ports?.Accelerator is { } accelerator && address is >= 0xC05A and <= 0xC05F)
        {
            accelerator.Write(address, value);
        }

        AccessSwitch(address, write: true);
    }

    private void AccessSwitch(ushort address, bool write)
    {
        if (Ports is { } ports && AccessIIcSwitch(ports, address, write)) { return; }
        if (address is >= 0xC080 and <= 0xC08F)
        {
            if (_firmwareCard is not null) { _firmwareCardActive = (address & 1) == 0; }
            if (!LanguageCardInstalled) { return; }
            bool odd = (address & 1) != 0;
            if (!odd)
            {
                LanguageCardWrite = false;
                _prewrite = false;
            }
            else if (write)
            {
                _prewrite = false;
            }
            else
            {
                if (_prewrite) { LanguageCardWrite = true; }
                _prewrite = true;
            }

            LanguageCardBank2 = (address & 8) == 0;
            LanguageCardRead = (address & 3) is 0 or 3;
            return;
        }

        if (address == 0xC010 || ((write || !_iie) && address is >= 0xC011 and <= 0xC01F))
        {
            _keyboard &= 127;
            Ports?.KeyTaken();
            LatchKey();
            return;
        }

        if (address is >= 0xC030 and <= 0xC03F)
        {
            Speaker = !Speaker;
            return;
        }

        // PTRIG: any access to $C070-$C07F starts the four paddle timers.
        if (address is >= 0xC070 and <= 0xC07F)
        {
            GamePort.Trigger(CycleCount);
            return;
        }

        if (address is 0xC058 or 0xC059)
        {
            Annunciator0 = address == 0xC059;
            return;
        }

        // The rest are the IIe's own switches, but for the display's four pairs.
        if (!_iie && address is < 0xC050 or > 0xC057) { return; }
        Apple2Switches flag = address switch
        {
            0xC000 or 0xC001 when write => Apple2Switches.Store80,
            0xC002 or 0xC003 when write => Apple2Switches.RamRead,
            0xC004 or 0xC005 when write => Apple2Switches.RamWrite,
            0xC006 or 0xC007 when write => Apple2Switches.InternalCxRom,
            0xC008 or 0xC009 when write => Apple2Switches.AltZeroPage,
            0xC00A or 0xC00B when write => Apple2Switches.SlotC3Rom,
            0xC00C or 0xC00D when write => Apple2Switches.Column80,
            0xC00E or 0xC00F when write => Apple2Switches.AlternateCharacters,
            0xC050 or 0xC051 => Apple2Switches.Text, 0xC052 or 0xC053 => Apple2Switches.Mixed,
            0xC054 or 0xC055 => Apple2Switches.Page2, 0xC056 or 0xC057 => Apple2Switches.HiRes,
            0xC05E or 0xC05F => Apple2Switches.DoubleHiRes,
            _ => Apple2Switches.None
        };

        if (flag == Apple2Switches.DoubleHiRes)
        {
            SetAnnunciator3((address & 1) != 0);
            return;
        }

        bool enabled = (address & 1) != 0;
        SetSwitches(enabled ? Switches | flag : Switches & ~flag);
    }

    // Annunciator 3 is on by $C05F, for the single modes, and off by $C05E. As it goes on, an RGB card shifts the
    // opposite of the 80-column switch into its two mode bits (US patent 4,631,692, Video-7's).
    private void SetAnnunciator3(bool on)
    {
        if (on == !Has(Apple2Switches.DoubleHiRes)) { return; }
        if (!on)
        {
            SetSwitches(Switches | Apple2Switches.DoubleHiRes);
            return;
        }

        Apple2Switches switches = Switches & ~(Apple2Switches.DoubleHiRes | RgbModes);
        if (Has(Apple2Switches.RgbMode1)) { switches |= Apple2Switches.RgbMode2; }
        if (!Has(Apple2Switches.Column80)) { switches |= Apple2Switches.RgbMode1; }
        SetSwitches(switches);
    }

    // An RGB card's bits. Unlike a real card's, which start as both set and which the firmware's reset shifts, these start
    // clear and a reset clears them, so that programs that don't know the card are in color.
    private const Apple2Switches RgbModes = Apple2Switches.RgbMode1 | Apple2Switches.RgbMode2;

    private void SetSwitches(Apple2Switches switches)
    {
        if (switches == Switches) { return; }
        Video.Settle();
        Switches = switches;
    }

    private void LatchKey()
    {
        if ((_keyboard & 128) != 0 || _keys.Count == 0 || Ports is { IsKeyboardFree: false }) { return; }
        byte key = _keys.Dequeue();
        _isShifted = key > 127;
        _keyboard = (byte)(key | 128);
        Ports?.PressKey();
    }

    // Whether the last key latched was typed with a shift key, as QueueKey marks it, which counts as down until the next.
    private bool _isShifted;

    // Push button 2 with the shift wire, which goes with the Videoterm: on while no shift key is down.
    private bool ShiftWire => Videoterm is not null && !_isShifted;

    private byte FloatingBus() => Video.FloatingBus;

    /// <summary>
    ///  Gets whether a key is latched with its strobe set, waiting for the program to take it.
    /// </summary>
    internal bool KeyStrobe => (_keyboard & 128) != 0;

    /// <summary>
    ///  Gets the displayed text-page byte without altering the CPU memory map.
    /// </summary>
    /// <param name="row">The text row, from zero through 23.</param>
    /// <param name="column">The displayed column.</param>
    /// <returns>The character byte.</returns>
    public byte TextByte(int row, int column)
    {
        int columns = Has(Apple2Switches.Column80) ? 80 : 40;
        return row is < 0 or >= 24
            ? throw new ArgumentOutOfRangeException(nameof(row))
            : column < 0 || column >= columns
                ? throw new ArgumentOutOfRangeException(nameof(column))
                : (columns == 80 && (column & 1) == 0 ? _auxiliary : _main)[TextAddress(row, columns == 80 ? column / 2 : column)];
    }

    /// <summary>
    ///  Renders 40/80-column text from the supplied character ROM, including inverse and flashing cells.
    ///  Each output byte is a monochrome pixel; graphics-only rows remain blank in mixed mode.
    /// </summary>
    /// <returns>A 280/560 by 192 pixel image in scanline order.</returns>
    public byte[] RenderTextBitmap()
    {
        int columns = Has(Apple2Switches.Column80) ? 80 : 40;
        int width = columns * 7;
        byte[] pixels = new byte[width * 192];
        bool phase = (CycleCount / (65 * 4203)) % 2 != 0;
        for (int row = 0; row < 24; row++)
        {
            if (!Has(Apple2Switches.Text) && (!Has(Apple2Switches.Mixed) || row < 20)) { continue; }
            for (int column = 0; column < columns; column++)
            {
                int code = TextByte(row, column);
                if (code is >= 0x40 and < 0x80 && !Has(Apple2Switches.AlternateCharacters))
                {
                    code = (code & 0x3F) | (phase ? 0 : 0x80);
                }

                for (int scanline = 0; scanline < 8; scanline++)
                {
                    byte glyph = _roms.Characters[code * 8 + scanline];
                    for (int bit = 0; bit < 7; bit++)
                    {
                        pixels[(row * 8 + scanline) * width + column * 7 + bit] = (byte)(((glyph >> bit) & 1) ^ 1);
                    }
                }
            }
        }

        return pixels;
    }

    private int TextAddress(int row, int column)
    {
        int page = Has(Apple2Switches.Page2) && !Has(Apple2Switches.Store80) ? 0x800 : 0x400;
        return page + (row & 7) * 128 + (row >> 3) * 40 + column;
    }
}
