// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using Retrocore.Machines.States;

namespace Retrocore.Machines.Chips.Scsi;

/// <summary>
///  A device that takes commands on a <see cref="ScsiBus"/>: its selection, the phases it leads the initiator through,
///  and the messages. What the commands do is for the type of device.
/// </summary>
/// <remarks>
///  <para>
///   The target answers its selection with BSY, takes a message if the initiator asserts ATN, and then a command, whose
///   length its operation code's group gives. The command's data follows, a status byte, and the Command Complete
///   message, after which the bus is free [1, sections 5 and 6]. A command with the link bit that succeeds has the
///   Intermediate status and a Linked Command Complete message instead, and the target asks for the next command [1,
///   section 6.2.6].
///  </para>
///  <para>
///   Of the messages it takes Identify, Abort, No Operation, Message Reject and Bus Device Reset, and rejects others.
///   It doesn't disconnect during a command, even where the initiator's Identify allows it. It answers at once; a
///   disk's seeks and turns take no time.
///  </para>
///  <para>
///   Reference: [1] <em>Small Computer System Interface (SCSI)</em>, ANSI X3.131-1986.
///  </para>
/// </remarks>
[Stateful]
public abstract partial class ScsiTarget : IScsiDevice
{
    private const int LongestCommand = 12;

    // The messages.
    private const byte CommandComplete = 0x00;
    private const byte Abort = 0x06;
    private const byte MessageReject = 0x07;
    private const byte NoOperation = 0x08;
    private const byte LinkedCommandComplete = 0x0A;
    private const byte LinkedCommandCompleteFlag = 0x0B;
    private const byte BusDeviceReset = 0x0C;
    private const byte Identify = 0x80;
    private const byte UnitMask = 0x07;

    // The control byte's bits.
    private const byte Link = 0x01;
    private const byte Flag = 0x02;

    // The statuses.
    private const byte CheckCondition = 0x02;
    private const byte Intermediate = 0x10;

    // The phases, as their signals.
    private const ScsiSignals DataOut = ScsiSignals.None;
    private const ScsiSignals DataIn = ScsiSignals.Input;
    private const ScsiSignals Command = ScsiSignals.Control;
    private const ScsiSignals Status = ScsiSignals.Control | ScsiSignals.Input;
    private const ScsiSignals MessageOut = ScsiSignals.Control | ScsiSignals.Message;
    private const ScsiSignals MessageIn = ScsiSignals.Control | ScsiSignals.Message | ScsiSignals.Input;

    private readonly byte[] _command = new byte[LongestCommand];
    private bool _isSelected;
    private bool _isConnected;
    private ScsiSignals _phase;

    // The phase a message interrupted, and null after a message that ends the connection.
    private ScsiSignals? _next;
    private int _position;
    private byte _received;
    private byte _status;
    private byte _message;
    private int? _identified;

    /// <summary>
    ///  Creates a target.
    /// </summary>
    /// <param name="id">Its SCSI ID, 0-7.</param>
    protected ScsiTarget(int id)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(id);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(id, 7);
        Id = id;
    }

    /// <summary>
    ///  Gets the SCSI ID: the number of the data line that selects the target.
    /// </summary>
    public int Id { get; }

    /// <summary>
    ///  Gets whether the target is on the bus for a command.
    /// </summary>
    public bool IsConnected => _isConnected;

    /// <inheritdoc/>
    public ScsiSignals Signals { get; private set; }

    /// <inheritdoc/>
    public byte? Data { get; private set; }

    /// <summary>
    ///  Gets whether the target is powered, and so answers its selection.
    /// </summary>
    protected virtual bool IsReady => true;

    /// <summary>
    ///  Gets the logical unit the initiator identified, or else the command's own.
    /// </summary>
    protected int LogicalUnit => _identified ?? (_command[1] >> 5);

    /// <summary>
    ///  Gets the data moving to or from the initiator; <see cref="Length"/> says how much of it.
    /// </summary>
    protected byte[] Buffer { get; } = new byte[512];

    /// <summary>
    ///  Gets or sets the bytes of <see cref="Buffer"/> to move.
    /// </summary>
    protected int Length { get; set; }

    /// <summary>
    ///  Starts a command.
    /// </summary>
    /// <param name="command">Its bytes, 6, 10 or 12.</param>
    /// <returns>What it does first. For data, <see cref="Buffer"/> and <see cref="Length"/>, not 0, are set.</returns>
    protected abstract ScsiTransfer Execute(ReadOnlySpan<byte> command);

    /// <summary>
    ///  Goes on with a command whose <see cref="Buffer"/> has moved.
    /// </summary>
    /// <param name="command">The command's bytes.</param>
    /// <returns>What it does next, as <see cref="Execute"/>.</returns>
    protected abstract ScsiTransfer Continue(ReadOnlySpan<byte> command);

    /// <summary>
    ///  Forgets the command and returns the device's modes to their defaults, as the bus's reset does.
    /// </summary>
    protected virtual void Reset()
    {
    }

    /// <summary>
    ///  Ends the command with the Check Condition status, once <see cref="Execute"/> or <see cref="Continue"/> returns
    ///  <see cref="ScsiTransfer.None"/>.
    /// </summary>
    protected void Fail() => _status = CheckCondition;

    /// <inheritdoc/>
    public void BusChanged(ScsiBus bus)
    {
        ArgumentNullException.ThrowIfNull(bus);
        ScsiSignals signals = bus.Signals;
        if ((signals & ScsiSignals.Reset) != 0)
        {
            Release();
            Reset();
            return;
        }

        if (!_isConnected)
        {
            Connect(signals, bus.Data);
            return;
        }

        bool attention = (signals & ScsiSignals.Attention) != 0;
        bool acknowledged = (signals & ScsiSignals.Acknowledge) != 0;
        if ((Signals & ScsiSignals.Request) == 0)
        {
            // The byte has moved, and the initiator has let go of it.
            if (!acknowledged) { Advance(attention); }
        }
        else if (acknowledged)
        {
            _received = bus.Data;
            Signals &= ~ScsiSignals.Request;
        }
    }

    // Answers a selection with the target's ID, and starts once the initiator has seen the answer.
    private void Connect(ScsiSignals signals, byte data)
    {
        if (_isSelected)
        {
            if ((signals & ScsiSignals.Select) != 0) { return; }
            _isSelected = false;
            _isConnected = true;
            _identified = null;
            _position = 0;
            _phase = Command;
            Ask((signals & ScsiSignals.Attention) != 0);
            return;
        }

        // An initiator that is alone may leave out its own ID, but more than two aren't a selection.
        const ScsiSignals Selection = ScsiSignals.Select | ScsiSignals.Busy | ScsiSignals.Input;
        if ((signals & Selection) != ScsiSignals.Select
            || (data & (1 << Id)) == 0
            || BitOperations.PopCount(data) > 2
            || !IsReady)
        {
            return;
        }

        _isSelected = true;
        Signals = ScsiSignals.Busy;
    }

    // Lets go of the bus.
    private void Release()
    {
        _isSelected = false;
        _isConnected = false;
        Signals = ScsiSignals.None;
        Data = null;
    }

    // Uses the byte that has moved, and asks for the next or lets go of the bus.
    private void Advance(bool attention)
    {
        switch (_phase)
        {
            case Command:
                _command[_position++] = _received;
                if (_position < CommandLength(_command[0])) { break; }
                _position = 0;
                _status = 0;
                Follow(Execute(_command.AsSpan(0, CommandLength(_command[0]))));
                break;
            case DataIn:
            case DataOut:
                if (_phase == DataOut) { Buffer[_position] = _received; }
                if (++_position < Length) { break; }
                _position = 0;
                Follow(Continue(_command.AsSpan(0, CommandLength(_command[0]))));
                break;
            case Status:
                byte control = _command[CommandLength(_command[0]) - 1];
                bool linked = _status == Intermediate;
                _message = !linked
                    ? CommandComplete
                    : (control & Flag) != 0 ? LinkedCommandCompleteFlag : LinkedCommandComplete;

                _phase = MessageIn;
                _next = linked ? Command : null;
                break;
            case MessageIn when _next is { } next:
                _phase = next;
                break;
            case MessageIn when attention:
                // The initiator has an answer to the last message.
                _phase = MessageOut;
                break;
            case MessageIn:
                Release();
                return;
            case MessageOut:
                if (!TakeMessage()) { return; }
                if (_phase != MessageOut || attention) { break; }
                if (_next is not { } resumed)
                {
                    Release();
                    return;
                }

                _phase = resumed;
                break;
        }

        Ask(attention);
    }

    // Takes a message, and says whether the connection goes on.
    private bool TakeMessage()
    {
        switch (_received)
        {
            case >= Identify:
                _identified = _received & UnitMask;
                return true;
            case NoOperation:
            case MessageReject:
                return true;
            case Abort:
                Release();
                return false;
            case BusDeviceReset:
                Release();
                Reset();
                return false;
            default:
                // Rejected, before any more of it is taken; then on with the phase the message interrupted.
                _message = MessageReject;
                _phase = MessageIn;
                return true;
        }
    }

    private void Follow(ScsiTransfer transfer)
    {
        switch (transfer)
        {
            case ScsiTransfer.In:
                _phase = DataIn;
                break;
            case ScsiTransfer.Out:
                _phase = DataOut;
                break;
            default:
                _phase = Status;
                bool linked = (_command[CommandLength(_command[0]) - 1] & Link) != 0;
                if (linked && _status == 0) { _status = Intermediate; }
                break;
        }
    }

    // Asks for the phase's next byte, or sends it; first for a message, if the initiator has one.
    private void Ask(bool attention)
    {
        if (attention && _phase is not (MessageOut or MessageIn))
        {
            _next = _phase;
            _phase = MessageOut;
        }

        Data = _phase switch
        {
            DataIn => Buffer[_position],
            Status => _status,
            MessageIn => _message,
            _ => null
        };

        Signals = ScsiSignals.Busy | ScsiSignals.Request | _phase;
    }

    // The operation code's top three bits are its group: 0 has six bytes, 1 ten and 5 twelve. The standard gives the
    // others no length; six here.
    private static int CommandLength(byte operation) => (operation >> 5) switch
    {
        1 => 10,
        5 => 12,
        _ => 6
    };
}
