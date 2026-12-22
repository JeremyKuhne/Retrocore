// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Mk68901 : ISerialLine
{
    // Receiver status bits (figure 18).
    private const byte ReceiveBufferFull = 0x80;
    private const byte Overrun = 0x40;
    private const byte FoundOrBreak = 0x08;
    private const byte SyncStrip = 0x02;
    private const byte ReceiverEnable = 0x01;

    // Transmitter status bits (figure 19).
    private const byte TransmitBufferEmpty = 0x80;
    private const byte Underrun = 0x40;
    private const byte AutoTurnaround = 0x20;
    private const byte EndOfTransmission = 0x10;
    private const byte SendBreak = 0x08;
    private const byte OutputState = 0x06;
    private const byte TransmitterEnable = 0x01;

    private byte _syncCharacter;
    private byte _usartControl;
    private byte _receiverStatus;
    private byte _transmitterStatus = TransmitBufferEmpty;
    private byte _receiveBuffer;
    private byte _transmitBuffer;

    // A character was lost while the buffer was full: the overrun flag waits for the buffer to be read.
    private bool _overrunWaiting;

    // Whether the line from outside is in a break, and whether the receiver's input is, which loopback takes from the
    // transmitter.
    private bool _outsideInBreak;
    private bool _lineInBreak;

    // The break flag waits for a full buffer to be read, and stays until the break has ended and the status has been
    // read since the flag was set.
    private bool _breakWaiting;
    private bool _breakRead;

    // What the transmitter is sending, and the serial clocks left of it.
    private Sending _sending;
    private long _sendingClocks;
    private byte _shiftRegister;

    // Whether an underrun may be reported: once for each character loaded.
    private bool _underrunArmed;

    /// <inheritdoc/>
    public Action<byte>? Transmitted { get; set; }

    /// <summary>
    ///  Gets the timer clocks one character takes, start, parity and stop bits included, or 0 while timer D isn't
    ///  running or the format is synchronous.
    /// </summary>
    public int CyclesPerCharacter => (int)(CharacterClocks * 2 * _timerD.Period);

    /// <inheritdoc/>
    public bool CanReceive =>
        IsReceiving
            && !IsLoopback
            && (_receiverStatus & (ReceiveBufferFull | Overrun)) == 0
            && !_overrunWaiting;

    /// <summary>
    ///  Gets whether the transmitter is holding its output in a break.
    /// </summary>
    public bool IsSendingBreak => _sending == Sending.Break && !IsLoopback;

    private bool IsReceiving =>
        (_receiverStatus & ReceiverEnable) != 0
            && CharacterClocks != 0
            && _timerD.Period != 0;

    // High and low both set connect the transmitter to the receiver, and, in the model's reading, not to its output.
    private bool IsLoopback => (_transmitterStatus & OutputState) == OutputState;

    private bool IsTransmitterEnabled => (_transmitterStatus & TransmitterEnable) != 0;

    private int WordLength => 8 - ((_usartControl >> 5) & 3);

    private int WordMask => (1 << WordLength) - 1;

    // A sync word shorter than 8 bits has its parity bit with it, if parity is enabled.
    private int SyncMask => (1 << Math.Min(8, WordLength + ((_usartControl >> 2) & 1))) - 1;

    // The serial clocks in a bit.
    private int BitClocks => (_usartControl & 0x80) != 0 ? 16 : 1;

    // The serial clocks in a character: a start bit, the word, a parity bit if enabled, and 1, 1.5 or 2 stop bits (the
    // half is lost with one clock to a bit). 0 for the synchronous format.
    private int CharacterClocks
    {
        get
        {
            int format = (_usartControl >> 3) & 3;
            if (format == 0) { return 0; }
            int parity = (_usartControl >> 2) & 1;
            return ((2 * (1 + WordLength + parity)) + format + 1) * BitClocks / 2;
        }
    }

    // The timer clocks to the transmitter's next step: the end of what it is sending, or, idle, the clock at which it
    // starts on something.
    private long ClocksToTransmitterEvent
    {
        get
        {
            long period = _timerD.Period;
            long edges = _sending != Sending.Nothing ? _sendingClocks : CanStart ? 1 : 0;
            if (period == 0 || edges == 0) { return long.MaxValue; }

            // The clock rises at every other time-out, the next one if the output is low.
            long timeouts = (2 * edges) - (_timerD.Output ? 0 : 1);
            return _timerD.ClocksToTimeout + ((timeouts - 1) * period);
        }
    }

    private bool CanStart =>
        IsTransmitterEnabled
            && CharacterClocks != 0
            && (_transmitterStatus & (SendBreak | TransmitBufferEmpty)) != TransmitBufferEmpty;

    /// <inheritdoc/>
    public void Receive(byte value)
    {
        if (!IsLoopback) { ReceiveCharacter(value); }
    }

    /// <summary>
    ///  Starts or ends a break on the line from outside: the line at 0 for longer than a character. The receiver
    ///  doesn't hear that line in loopback.
    /// </summary>
    /// <param name="active">Whether the line is in a break.</param>
    public void ReceiveBreak(bool active)
    {
        _outsideInBreak = active;
        FollowLine();
    }

    private void ResetSerial()
    {
        _syncCharacter = _usartControl = _receiverStatus = 0;
        _transmitterStatus &= unchecked((byte)~(Underrun | SendBreak | TransmitterEnable));
        _overrunWaiting = _breakWaiting = _breakRead = false;

        // A character the reset leaves in the buffer still has its underrun to come.
        _underrunArmed = (_transmitterStatus & TransmitBufferEmpty) == 0;
        _sending = Sending.Nothing;
        _sendingClocks = 0;
        FollowLine();
    }

    // Takes the receiver's input from the line, or in loopback from the transmitter.
    private void FollowLine() => SetLineBreak(IsLoopback ? _sending == Sending.Break : _outsideInBreak);

    private void ReceiveCharacter(byte value)
    {
        if (!IsReceiving) { return; }

        // After an overrun the receiver assembles nothing until the status has been read.
        if ((_receiverStatus & Overrun) != 0 || _overrunWaiting) { return; }
        if ((_receiverStatus & ReceiveBufferFull) != 0)
        {
            _overrunWaiting = true;
            return;
        }

        _receiveBuffer = (byte)(value & WordMask);
        _receiverStatus |= ReceiveBufferFull;
        Latch(ReceiveFullChannel);
    }

    private void SetLineBreak(bool active)
    {
        if (active == _lineInBreak) { return; }
        _lineInBreak = active;
        if (active)
        {
            if (!IsReceiving) { return; }
            if ((_receiverStatus & ReceiveBufferFull) != 0)
            {
                _breakWaiting = true;
                return;
            }

            SetBreakFlag();
        }
        else if (_breakRead)
        {
            EndBreakFlag();
        }
    }

    private void SetBreakFlag()
    {
        _receiverStatus |= FoundOrBreak;
        _breakRead = false;
        LatchReceiveError();
    }

    // A break interrupts again as its flag clears.
    private void EndBreakFlag()
    {
        _receiverStatus &= unchecked((byte)~FoundOrBreak);
        _breakRead = false;
        LatchReceiveError();
    }

    // An error takes the full channel while the error channel is disabled.
    private void LatchReceiveError() =>
        Latch((_enabled & (1 << ReceiveErrorChannel)) != 0 ? ReceiveErrorChannel : ReceiveFullChannel);

    private void AfterReceiverStatusRead()
    {
        _receiverStatus &= unchecked((byte)~Overrun);
        if ((_receiverStatus & FoundOrBreak) == 0 || CharacterClocks == 0) { return; }
        _breakRead = true;
        if (!_lineInBreak) { EndBreakFlag(); }
    }

    private void AfterReceiveBufferRead()
    {
        _receiverStatus &= unchecked((byte)~ReceiveBufferFull);
        bool overrun = _overrunWaiting;
        _overrunWaiting = false;
        if (_breakWaiting)
        {
            _breakWaiting = false;
            SetBreakFlag();
        }

        if (overrun)
        {
            _receiverStatus |= Overrun;
            LatchReceiveError();
        }
    }

    private void WriteReceiverStatus(byte value)
    {
        // Found/search can be written only for the synchronous format, where it is a control bit too.
        byte writable = SyncStrip | ReceiverEnable;
        if (CharacterClocks == 0) { writable |= FoundOrBreak; }
        _receiverStatus = (byte)((_receiverStatus & ~writable) | (value & writable));
        if ((value & ReceiverEnable) != 0) { return; }

        // Off, the receiver has no flags.
        _receiverStatus &= SyncStrip;
        _overrunWaiting = _breakWaiting = _breakRead = false;
    }

    private void WriteTransmitterStatus(byte value)
    {
        const byte Control = AutoTurnaround | OutputState | TransmitterEnable;
        bool wasEnabled = IsTransmitterEnabled;
        _transmitterStatus = (byte)((_transmitterStatus & ~(Control | SendBreak)) | (value & Control));

        // A break can be asked for only once the transmitter is running.
        if (wasEnabled && IsTransmitterEnabled) { _transmitterStatus |= (byte)(value & SendBreak); }

        if (IsTransmitterEnabled)
        {
            if (!wasEnabled)
            {
                // One bit always goes ahead of the first character.
                _transmitterStatus &= unchecked((byte)~EndOfTransmission);
                if (_sending == Sending.Nothing)
                {
                    _sending = Sending.Mark;
                    _sendingClocks = BitClocks;
                }
            }
            else if (_sending == Sending.Break && (_transmitterStatus & SendBreak) == 0)
            {
                EndSentBreak();
                SetUnderrunIfEmpty();
            }
        }
        else if (wasEnabled)
        {
            _transmitterStatus &= unchecked((byte)~Underrun);
            if (_sending is Sending.Nothing or Sending.Mark)
            {
                _sending = Sending.Nothing;
                EndTransmission();
            }
        }

        // Loopback may have been turned on or off.
        FollowLine();
    }

    private void WriteTransmitBuffer(byte value)
    {
        _transmitBuffer = value;
        _transmitterStatus &= unchecked((byte)~TransmitBufferEmpty);
        _underrunArmed = true;
    }

    private void AdvanceTransmitter(long clocks)
    {
        while (clocks > 0)
        {
            if (_sending == Sending.Nothing)
            {
                // An idle transmitter starts at the next clock.
                if (!CanStart) { return; }
                clocks--;
                StartNext();
                continue;
            }

            if (clocks < _sendingClocks)
            {
                _sendingClocks -= clocks;
                return;
            }

            clocks -= _sendingClocks;
            FinishSending();
        }
    }

    // Starts on what waits: a break before the character in the buffer.
    private void StartNext()
    {
        _sendingClocks = CharacterClocks;
        if ((_transmitterStatus & SendBreak) != 0)
        {
            _sending = Sending.Break;
            FollowLine();
            return;
        }

        _sending = Sending.Character;
        _shiftRegister = (byte)(_transmitBuffer & WordMask);
        _transmitterStatus |= TransmitBufferEmpty;
        Latch(TransmitEmptyChannel);
    }

    private void FinishSending()
    {
        Sending sent = _sending;
        _sending = Sending.Nothing;
        _sendingClocks = 0;
        if (sent == Sending.Character)
        {
            if (IsLoopback) { ReceiveCharacter(_shiftRegister); }
            else { Transmitted?.Invoke(_shiftRegister); }
        }

        if (!IsTransmitterEnabled)
        {
            if (sent == Sending.Break) { EndSentBreak(); }
            EndTransmission();
            return;
        }

        if (sent == Sending.Break && (_transmitterStatus & SendBreak) == 0)
        {
            // The transmitter was turned off and on again within the character.
            EndSentBreak();
        }
        else if (sent == Sending.Break)
        {
            // Each character's time in a break interrupts, so that software can time it, unless an error holds the
            // channel's signal already.
            if (!HasTransmitError) { Latch(TransmitErrorChannel); }
            _sending = Sending.Break;
            _sendingClocks = Math.Max(1, CharacterClocks);
            return;
        }

        if (CanStart) { StartNext(); }
        else if (sent != Sending.Mark) { SetUnderrunIfEmpty(); }
    }

    private void EndSentBreak()
    {
        _sending = Sending.Nothing;
        _sendingClocks = 0;
        _underrunArmed = true;
        FollowLine();
    }

    private bool HasTransmitError => (_transmitterStatus & (Underrun | EndOfTransmission)) != 0;

    private void SetUnderrunIfEmpty()
    {
        if ((_transmitterStatus & TransmitBufferEmpty) == 0 || !_underrunArmed) { return; }
        _underrunArmed = false;
        SetTransmitError(Underrun);
    }

    private void EndTransmission()
    {
        SetTransmitError(EndOfTransmission);
        if ((_transmitterStatus & AutoTurnaround) != 0) { _receiverStatus |= ReceiverEnable; }
    }

    // The channel sees either flag, and latches as the first of them sets.
    private void SetTransmitError(byte flag)
    {
        bool latches = !HasTransmitError;
        _transmitterStatus |= flag;
        if (latches) { Latch(TransmitErrorChannel); }
    }
}
