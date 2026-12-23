// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  A disk controller card that works as TI's does: a CRU strobe keeps the drives' motors on for a while, another CRU bit
///  has an access to the controller wait for it, and the controller's registers are the top 16 bytes of the DSR ROM's
///  space.
/// </summary>
/// <remarks>
///  <para>
///   The controller answers even bytes only, read at <c>&gt;5FF0</c>-<c>&gt;5FF6</c> (status, track, sector, data) and
///   written at <c>&gt;5FF8</c>-<c>&gt;5FFE</c> (command, track, sector, data).
///  </para>
///  <para>
///   CRU outputs 1, 2, 4-6 and 7 are the strobe, the wait enable, the selects of drives 1-3 and the side select.
///  </para>
/// </remarks>
public abstract class Ti99StrobedFloppyCard : Ti99FloppyCard
{
    /// <summary>
    ///  The first address of the controller's registers, the top of the DSR ROM's space.
    /// </summary>
    public const ushort RegisterStart = 0x5FF0;

    /// <summary>
    ///  The controller's clocks the drives' motors run for after the keep-alive strobe: 5 seconds.
    /// </summary>
    public const int KeepAliveClocks = 5 * ControllerHz;

    // The CRU output bits.
    private const int MotorStrobeBit = 1;
    private const int WaitEnableBit = 2;
    private const int SideBit = 7;

    // The first register of the controller's write half (A12 set).
    private const ushort WriteStart = 0x5FF8;

    // The CRU output that selects each drive.
    private readonly int[] _driveBits;
    private readonly int _outputBits;
    private ushort _outputs;
    private int _keepAlive;

    /// <summary>
    ///  Creates the card with its DSR ROM.
    /// </summary>
    /// <param name="dsrRom">The DSR ROM's image from <c>&gt;4000</c>, up to 8 KB.</param>
    /// <param name="controller">The controller.</param>
    /// <param name="connectedDrives">The drives connected to the card, from drive 1.</param>
    /// <param name="driveBits">The CRU output that selects each drive the card controls.</param>
    /// <param name="outputBits">The CRU outputs the card has, from the first.</param>
    /// <param name="driveInfo">Gets the description of a drive, by its number from 0.</param>
    private protected Ti99StrobedFloppyCard(
        ReadOnlyMemory<byte> dsrRom,
        WesternDigitalFloppyDiskController controller,
        int connectedDrives,
        int[] driveBits,
        int outputBits,
        Func<int, DeviceInfo> driveInfo)
        : base(dsrRom, controller, connectedDrives, driveBits.Length, driveInfo)
    {
        _driveBits = driveBits;
        _outputBits = outputBits;
    }

    /// <summary>
    ///  Gets the CRU outputs, the first as bit 0, as last written.
    /// </summary>
    public ushort Outputs => _outputs;

    /// <summary>
    ///  Gets whether the keep-alive has the drives' motors on.
    /// </summary>
    public override bool MotorOn => _keepAlive > 0;

    /// <summary>
    ///  Gets whether an access to the controller waits for its DRQ or IRQ.
    /// </summary>
    public bool WaitEnabled => Output(WaitEnableBit);

    /// <summary>
    ///  Gets whether the controller reads and writes double density.
    /// </summary>
    private protected virtual bool DoubleDensity => false;

    /// <summary>
    ///  Gets the bits that a byte is inverted by on its way to and from the controller.
    /// </summary>
    private protected virtual byte Inversion => 0;

    /// <inheritdoc/>
    public override byte? ReadMemory(ushort address)
    {
        if (!IsRegister(address))
        {
            return base.ReadMemory(address);
        }

        if (!IsRead(address))
        {
            return null;
        }

        Wait();
        return (byte)(Controller.Read(Register(address)) ^ Inversion);
    }

    /// <inheritdoc/>
    public override byte? PeekMemory(ushort address)
    {
        if (!IsRegister(address))
        {
            return base.PeekMemory(address);
        }

        return IsRead(address) ? (byte)(Controller.Peek(Register(address)) ^ Inversion) : null;
    }

    /// <inheritdoc/>
    public override void WriteMemory(ushort address, byte value)
    {
        if (!IsRegister(address) || (address & 1) != 0 || address < WriteStart)
        {
            return;
        }

        Wait();
        Controller.Write(Register(address), (byte)(value ^ Inversion));
    }

    /// <inheritdoc/>
    public override MemoryKind KindAt(ushort address)
    {
        if (!IsRegister(address))
        {
            return base.KindAt(address);
        }

        // The write half reads as nothing.
        return (address & 1) == 0 ? MemoryKind.Io : MemoryKind.None;
    }

    /// <inheritdoc/>
    public override void PowerOn()
    {
        base.PowerOn();
        _outputs = 0;
        _keepAlive = 0;
        Controller.Write(0, 0xD0);
        UpdateDrives();
    }

    /// <inheritdoc/>
    protected override void WriteBlockBit(int bit, bool value)
    {
        if (bit >= _outputBits)
        {
            return;
        }

        if (bit == MotorStrobeBit && value && !Output(MotorStrobeBit))
        {
            _keepAlive = KeepAliveClocks;
        }

        _outputs = value ? (ushort)(_outputs | (1 << bit)) : (ushort)(_outputs & ~(1 << bit));
        UpdateDrives();
    }

    /// <summary>
    ///  Gets a CRU output.
    /// </summary>
    /// <param name="bit">The bit in the card's block.</param>
    /// <returns>The output, as last written.</returns>
    private protected bool Output(int bit) => (_outputs & (1 << bit)) != 0;

    /// <inheritdoc/>
    private protected override void Run(long ticks)
    {
        if (_keepAlive > 0)
        {
            int run = (int)Math.Min(ticks, _keepAlive);
            base.Run(run);
            ticks -= run;
            _keepAlive -= run;
            if (_keepAlive == 0)
            {
                UpdateDrives();
            }
        }

        base.Run(ticks);
    }

    // The controller's register for an address: A13 on its A1, A14 on its A0.
    private static int Register(ushort address) => (address >> 1) & 3;

    // A read selects the controller at an even byte in its read half.
    private static bool IsRead(ushort address) => (address & 1) == 0 && address < WriteStart;

    private bool IsRegister(ushort address) => IsDsrSelected && address is >= RegisterStart and < 0x6000;

    private void Wait()
    {
        if (WaitEnabled)
        {
            WaitForController();
        }
    }

    // Selects the drive and side the outputs name, the lowest drive of several, with the motors on while the keep-alive
    // runs.
    private void UpdateDrives() => Controller.Control(
        Array.FindIndex(_driveBits, Output),
        Output(SideBit) ? 1 : 0,
        MotorOn,
        DoubleDensity);
}
