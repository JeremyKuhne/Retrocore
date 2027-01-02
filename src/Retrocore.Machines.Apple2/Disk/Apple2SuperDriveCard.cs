// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6502;
using Retrocore.Cpu;
using Retrocore.Machines.Chips;
using Retrocore.Machines.States;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  Apple's Apple II 3.5 Disk Controller Card as hardware: its own 65C02, 32K of RAM and SWIM, running Apple's
///  firmware (<c>Roms/Disk35/Disk35Controller.asm</c>). <see cref="Apple2Disk35Card"/> answers the same calls without
///  them. It has two SuperDrives.
/// </summary>
/// <remarks>
///  <para>
///   The host sees the card's RAM: its $Cn page is $7B00-$7BFF, which it cannot write, and once that page has been
///   accessed, until $CFFF is, its $CC00-$CFFF is $7C00-$7FFF and its $C800-$CBFF one 1K bank of $0000-$3FFF. An access
///   to $C080, plus 16 times the slot, plus a bank's number chooses that bank. All else passes between the two
///   processors as bytes in that RAM.
///  </para>
///  <para>
///   The host's reset line resets the card's processor and SWIM and leaves its RAM. No document says so; the firmware
///   is written for it, as it finishes an eject that a reset cut short (<c>EjectDrive</c>) and keeps its units
///   when its RAM is still good (<c>WarmSignature</c>).
///  </para>
///  <para>
///   Apple published no description of the card's hardware. How the host's addresses reach the RAM, and the
///   processor's clock, two sevenths of the slot's 7 MHz one, are as MAME's a2superdrive.cpp has them. Apple's firmware
///   agrees with both: its delays count milliseconds at that rate. Two sevenths of 7 MHz is the rate of the slot's Q3
///   line, two for every cycle of the host, so the processor runs in step with the host here, or a cycle behind
///   (<see cref="Tick"/>). The SWIM's clock is the
///   card's own 15.6672 MHz crystal.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Apple2SuperDriveCard : IApple2SlotCard
{
    /// <summary>
    ///  The size of the card's EPROM, which its processor sees at $8000-$FFFF.
    /// </summary>
    public const int RomSize = 0x8000;

    private const int RamSize = 0x8000;
    private const ushort SlotPage = 0x7B00;
    private const int BankSize = 0x400;

    // The card's cycles in one of the host's.
    private const int CyclesPerHostCycle = 2;

    // The SWIM's clocks in ClockCycles of the card's: 15,667,200 and twice the host's 1,020,484 a second, over 8.
    private const ulong ClockTicks = 15_667_200 / 8;
    private const ulong ClockCycles = Apple2Machine.ReferenceHertz * CyclesPerHostCycle / 8;

    [NotState("ROM")]
    private readonly byte[] _rom;
    private readonly byte[] _ram = new byte[RamSize];
    private readonly Apple2SuperDrivePort _port;
    private int _bank;
    private int _cyclesOwed;

    // The crystal's clocks so far, and the SWIM's, which are half as many while its HDSEL output is low.
    private ulong _crystalClocks;
    private ulong _swimClocks;
    private ulong _halfClocks;

    /// <summary>
    ///  Creates a card with its power just on.
    /// </summary>
    /// <param name="slot">The slot it is in, 1 to 7.</param>
    /// <param name="rom">Its EPROM, <see cref="RomSize"/> bytes.</param>
    /// <param name="namesSlot">
    ///  Whether its drives are named by the slot too, in a machine that has other 3.5-inch drives. The card then stays in
    ///  that slot.
    /// </param>
    /// <exception cref="ArgumentException">The EPROM is not 32K.</exception>
    internal Apple2SuperDriveCard(int slot, ReadOnlySpan<byte> rom, bool namesSlot = false)
    {
        if (rom.Length != RomSize)
        {
            throw new ArgumentException("The 3.5 controller's EPROM holds 32K.", nameof(rom));
        }

        Slot = slot;
        _rom = rom.ToArray();
        _port = new(Swim);
        int? named = namesSlot ? slot : null;
        Drives = [new Apple2HardwareDisk35Drive(this, drive: 1, named), new Apple2HardwareDisk35Drive(this, drive: 2, named)];
        Processor = new(new Apple2SuperDriveBus(this), ProcessorVariant.Wdc65C02);
        Reset();
    }

    /// <summary>
    ///  Gets the slot the card is in.
    /// </summary>
    public int Slot { get; internal set; }

    /// <summary>
    ///  Gets the card's two drives, SmartPort units 1 and 2.
    /// </summary>
    public IReadOnlyList<Apple2Disk35Drive> Drives { get; }

    /// <summary>
    ///  Gets the card's processor.
    /// </summary>
    public Processor<Apple2SuperDriveBus> Processor { get; }

    /// <summary>
    ///  Gets the card's disk controller.
    /// </summary>
    public Swim Swim { get; } = new();

    /// <summary>
    ///  Gets the card's EPROM.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets the card's RAM, which its processor sees at $0000-$7FFF but for the I/O at $0A00-$0AFF.
    /// </summary>
    public ReadOnlySpan<byte> Ram => _ram;

    /// <summary>
    ///  Gets whether the card's diagnostic light is on. That a reset lights it is inferred from the firmware: its
    ///  self-test puts the light out at its end without having lit it, and the diagnostics light it before they restart
    ///  the card.
    /// </summary>
    public bool IsLit { get; internal set; }

    /// <summary>
    ///  Gets the level of the drives' head select line.
    /// </summary>
    public bool HeadSelect
    {
        get => _port.Select;
        internal set
        {
            if (value == _port.Select) { return; }
            Swim.Run(Clock);
            _port.Select = value;
        }
    }

    /// <summary>
    ///  Gets whether the card answers at $C800-$CFFF, which an access to its $Cn page gives it and one to $CFFF takes.
    /// </summary>
    internal bool HasExpansionSpace { get; private set; }

    /// <summary>
    ///  Gets the time in clocks of the SWIM's FCLK input. That is the crystal's, or half as many while HDSEL is low, so
    ///  this has to be read before each access that may change HDSEL.
    /// </summary>
    internal ulong Clock
    {
        get
        {
            ulong clocks = Processor.CycleCount * ClockTicks / ClockCycles;
            ulong divider = (ulong)_port.ClockDivider;
            _halfClocks += (clocks - _crystalClocks) * 2 / divider;
            _crystalClocks = clocks;
            _swimClocks += _halfClocks / 2;
            _halfClocks &= 1;
            return _swimClocks;
        }
    }

    /// <summary>
    ///  Gets a drive, turned to the present and with what was written to it in its disk's blocks.
    /// </summary>
    /// <param name="drive">The drive, 1 or 2.</param>
    /// <returns>The drive.</returns>
    public SonyDrive GetDrive(int drive)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(drive, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(drive, Apple2SuperDrivePort.DriveCount);
        Swim.Run(Clock);
        _port[drive].Store();
        return _port[drive];
    }

    /// <summary>
    ///  Resets the processor and the SWIM, as the host's reset line does.
    /// </summary>
    internal void Reset()
    {
        Swim.Run(Clock);
        Swim.Reset();
        Processor.Reset();
        _cyclesOwed = 0;
        IsLit = true;
        HeadSelect = false;
        _bank = 0;
        HasExpansionSpace = false;
    }

    /// <summary>
    ///  Gets or sets what a debugger does after each cycle of the card's processor.
    /// </summary>
    [NotState("The debugger's")]
    public Action? Stepped { get; set; }

    /// <summary>
    ///  Runs the card's processor for one of the host's cycles, but not past the end of an instruction: a cycle left
    ///  over runs with the host's next one, so that a debugger that stops the host between cycles finds the card at each
    ///  of its instructions. That is one cycle at most, but for the 65C02's one-cycle NOPs, which each leave another
    ///  for a longer instruction to make up. A processor that waits or is stopped finishes no instruction, so its cycles
    ///  all run.
    /// </summary>
    internal void Tick()
    {
        _cyclesOwed += CyclesPerHostCycle;
        do
        {
            Processor.StepCycle();
            Stepped?.Invoke();
            _cyclesOwed--;
        }
        while (_cyclesOwed > 0
            && !(Processor.IsInstructionBoundary && Processor.Status == ProcessorExecutionStatus.Running));
    }

    /// <summary>
    ///  Writes the card's RAM for a debugger.
    /// </summary>
    /// <param name="address">The address in the card.</param>
    /// <param name="value">The byte.</param>
    /// <returns>Whether RAM is there, rather than the EPROM or the I/O page.</returns>
    public bool Poke(ushort address, byte value)
    {
        if (!IsRam(address)) { return false; }
        _ram[address] = value;
        return true;
    }

    /// <summary>
    ///  Gets whether the card's processor has RAM at an address.
    /// </summary>
    /// <param name="address">The address in the card.</param>
    /// <returns>Whether it has.</returns>
    public static bool IsRam(ushort address) => address < RamSize && address >> 8 != Apple2SuperDriveBus.IOPage;

    /// <summary>
    ///  Chooses the bank of RAM at the host's $C800, as any access to the card's ports does.
    /// </summary>
    /// <param name="port">The port, the low four bits of the address.</param>
    internal void SelectBank(int port) => _bank = port;

    /// <summary>
    ///  Gets the card's byte at one of the host's addresses, in its $Cn page or at $C800-$CFFF.
    /// </summary>
    /// <param name="address">The host's address.</param>
    /// <returns>The byte.</returns>
    internal byte Peek(ushort address) => _ram[RamAddress(address)];

    /// <summary>
    ///  Writes the card's RAM at one of the host's addresses, $C800-$CFFF.
    /// </summary>
    /// <param name="address">The host's address.</param>
    /// <param name="value">The byte.</param>
    internal void Write(ushort address, byte value) => _ram[RamAddress(address)] = value;

    /// <summary>
    ///  Gets where the RAM at one of the host's addresses is, for a debugger.
    /// </summary>
    /// <param name="address">The host's address, $C800-$CFFF.</param>
    /// <returns>The RAM and the byte's index in it.</returns>
    internal (byte[] Memory, int Offset) HostStorage(ushort address) => (_ram, RamAddress(address));

    /// <summary>
    ///  Writes the RAM as the card's processor does.
    /// </summary>
    /// <param name="address">The address, below $8000.</param>
    /// <param name="value">The byte.</param>
    internal void WriteRam(ushort address, byte value) => _ram[address] = value;

    private int RamAddress(ushort address) => address switch
    {
        < 0xC800 => SlotPage | (address & 0xFF),
        < 0xCC00 => (_bank * BankSize) | (address & (BankSize - 1)),
        _ => 0x7000 | (address & 0xFFF)
    };

    /// <inheritdoc/>
    bool IApple2SlotCard.UsesExpansionSpace => true;

    /// <inheritdoc/>
    bool IApple2SlotCard.HasExpansionSpace
    {
        get => HasExpansionSpace;
        set => HasExpansionSpace = value;
    }

    /// <inheritdoc/>
    byte IApple2SlotCard.ReadPort(int port, byte floatingBus)
    {
        SelectBank(port);
        return floatingBus;
    }

    /// <inheritdoc/>
    void IApple2SlotCard.WritePort(int port, byte value) => SelectBank(port);

    /// <inheritdoc/>
    byte IApple2SlotCard.PeekPage(byte offset) => Peek((ushort)(0xC000 | (Slot << 8) | offset));

    /// <inheritdoc/>
    byte IApple2SlotCard.PeekExpansion(ushort address) => Peek(address);

    /// <inheritdoc/>
    (byte[] Memory, int Offset)? IApple2SlotCard.ExpansionStorage(ushort address) => HostStorage(address);

    /// <inheritdoc/>
    void IApple2SlotCard.WriteExpansion(ushort address, byte value) => Write(address, value);

    /// <inheritdoc/>
    void IApple2SlotCard.Tick() => Tick();

    /// <inheritdoc/>
    void IApple2SlotCard.Reset() => Reset();
}
