// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips.Scsi;

namespace Retrocore.Machines.AtariST;

/// <summary>
///  A hard disk on the ST's hard disk port, the Atari Computer System Interface (ACSI): the adapter that answers the
///  port, and the SCSI disk behind it.
/// </summary>
/// <remarks>
///  <para>
///   The ST sends a command of six bytes, the first with the A1 line low. That byte's top three bits are the number of
///   the controller it is for, and the rest are a SCSI operation code of group 0; the other five are as in SCSI. The
///   controller pulls its interrupt request line low when it is ready for the next byte. After the last it moves the
///   command's data with data requests, one byte each, and pulls the interrupt line low once it has the status byte,
///   whose read frees the bus. A chip select or an acknowledge takes the request away [1, section 2].
///  </para>
///  <para>
///   Atari's driver of 1985 is for an Adaptec controller behind an adapter, and its listing says to send that
///   controller's Request Sense command to learn more about an error [1, listing "ahdx.s"]. So the disk here is a SCSI
///   one with SCSI's status byte, <c>$02</c> for an error, rather than the error codes the document lists for later
///   controllers. The adapter is the initiator of a bus with that disk alone.
///  </para>
///  <para>
///   A command's first byte makes the adapter give up any command it was doing: the document leaves that open. The
///   machine sends it as a first byte only while no adapter is waiting for the rest of a command (<see
///   cref="StDma"/>), so a program that stops partway through a command's bytes has to reset the port. The adapter
///   answers a byte at once, and the disk takes no time to find a sector.
///  </para>
///  <para>
///   Reference: [1] <em>Application Notes on the Atari Computer System Interface (ACSI)</em> (Atari, 27 September
///   1985).
///  </para>
/// </remarks>
public sealed class AcsiHostAdapter : IScsiDevice
{
    private const int CommandLength = 6;
    private const int NumberShift = 5;
    private const byte OperationMask = 0x1F;

    private readonly ScsiBus _bus = new();
    private readonly ScsiHardDisk _disk;
    private readonly byte[] _command = new byte[CommandLength];
    private int _received;
    private int _sent;
    private byte _status;

    /// <summary>
    ///  Creates the adapter.
    /// </summary>
    /// <param name="number">Its number on the port, 0-7.</param>
    /// <param name="disk">The disk; the adapter doesn't answer the port while it has no blocks.</param>
    public AcsiHostAdapter(int number, ScsiHardDisk disk)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(number);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(number, 7);
        ArgumentNullException.ThrowIfNull(disk);
        Number = number;
        _disk = disk;
        _bus.Add(this);
        _bus.Add(disk);
    }

    /// <summary>
    ///  Gets the number on the port.
    /// </summary>
    public int Number { get; }

    /// <summary>
    ///  Gets whether the interrupt request line is low: the adapter is ready for a command's next byte, or has its
    ///  status.
    /// </summary>
    public bool InterruptRequest { get; private set; }

    /// <summary>
    ///  Gets whether the adapter has a command's first byte and not its last.
    /// </summary>
    internal bool IsTakingCommand => _received is > 0 and < CommandLength;

    /// <summary>
    ///  Gets whether the data request line is low: the adapter has a byte of data, or is ready for one.
    /// </summary>
    public bool DataRequest { get; private set; }

    /// <inheritdoc/>
    public ScsiSignals Signals { get; private set; }

    /// <inheritdoc/>
    public byte? Data { get; private set; }

    /// <summary>
    ///  Forgets the command and resets the disk, as the port's reset line does.
    /// </summary>
    public void Reset()
    {
        InterruptRequest = false;
        DataRequest = false;
        _received = 0;
        Drive(ScsiSignals.Reset);
        Drive(ScsiSignals.None);
    }

    /// <summary>
    ///  Takes a byte the ST writes with the port's chip select.
    /// </summary>
    /// <param name="value">The byte.</param>
    /// <param name="isFirst">Whether the A1 line is low, as for a command's first byte.</param>
    public void Write(byte value, bool isFirst)
    {
        if (isFirst)
        {
            if (_received == CommandLength) { Reset(); }
            _received = 0;
            InterruptRequest = false;
            if (value >> NumberShift != Number || _disk.Blocks is null) { return; }
            value &= OperationMask;
        }
        else if (_received is 0 or CommandLength)
        {
            return;
        }

        _command[_received++] = value;
        InterruptRequest = _received < CommandLength;
        if (!InterruptRequest) { Execute(); }
    }

    /// <summary>
    ///  Reads the status with the port's chip select, which ends the command.
    /// </summary>
    /// <returns>The byte, or null when the adapter has no status to give and so drives nothing.</returns>
    public byte? Read()
    {
        if (Peek() is not { } status) { return null; }
        InterruptRequest = false;
        _received = 0;
        return status;
    }

    /// <summary>
    ///  Gets what <see cref="Read"/> would give, without its effects.
    /// </summary>
    /// <returns>The byte, or null.</returns>
    public byte? Peek() => InterruptRequest && _received == CommandLength ? _status : null;

    /// <summary>
    ///  Takes a byte of data from the adapter with the port's acknowledge, while <see cref="DataRequest"/>.
    /// </summary>
    /// <returns>The byte.</returns>
    public byte ReadData()
    {
        byte value = Receive();
        Settle();
        return value;
    }

    /// <summary>
    ///  Gives the adapter a byte of data with the port's acknowledge, while <see cref="DataRequest"/>.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void WriteData(byte value)
    {
        Send(value);
        Settle();
    }

    /// <inheritdoc/>
    void IScsiDevice.BusChanged(ScsiBus bus)
    {
        // The adapter looks at the bus once the disk has answered it.
    }

    // Selects the disk and has it do the command.
    private void Execute()
    {
        _sent = 0;
        Drive(ScsiSignals.Select, (byte)(1 << _disk.Id));
        bool isAnswered = (_bus.Signals & ScsiSignals.Busy) != 0;
        Drive(ScsiSignals.None);
        if (isAnswered)
        {
            Settle();
            return;
        }

        // The disk was taken away since the first byte: as if it had not been there.
        _received = 0;
    }

    // Goes through the phases that need nothing from the ST, to the next byte of data or the command's end.
    private void Settle()
    {
        DataRequest = false;
        while ((_bus.Signals & ScsiSignals.Request) != 0)
        {
            switch (_bus.Signals & ScsiSignals.Phase)
            {
                case ScsiSignals.Control when _sent < CommandLength:
                    Send(_command[_sent++]);
                    break;
                case ScsiSignals.Control:
                    // A linked command's next, which the port has no way to give.
                    Drive(ScsiSignals.Reset);
                    Drive(ScsiSignals.None);
                    break;
                case ScsiSignals.Control | ScsiSignals.Input:
                    _status = Receive();
                    break;
                case ScsiSignals.Control | ScsiSignals.Message | ScsiSignals.Input:
                    Receive();
                    break;
                default:
                    DataRequest = true;
                    return;
            }
        }

        InterruptRequest = true;
    }

    private void Send(byte value)
    {
        Drive(ScsiSignals.Acknowledge, value);
        Drive(ScsiSignals.None);
    }

    private byte Receive()
    {
        byte value = _bus.Data;
        Drive(ScsiSignals.Acknowledge);
        Drive(ScsiSignals.None);
        return value;
    }

    private void Drive(ScsiSignals signals, byte? data = null)
    {
        (Signals, Data) = (signals, data);
        _bus.Update();
    }
}
