// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The LocalTalk connector box on a serial port of an <see cref="Scc8530"/>: it puts the computer's frames on a cable
///  and has the cable's frames come at the port as another computer beside it would send them.
/// </summary>
/// <remarks>
///  <para>
///   On a real line the sender of a packet for one node first sends a request to send, and the packet only when a
///   clearance has come back, within 200 microseconds; both have to be there while each computer waits for the other
///   with its interrupts off. A cable between programs can't answer in that time. So the box answers the computer's
///   requests itself, and asks the computer for a clearance before each packet it delivers; neither goes over the
///   cable. That a packet is lost when nobody is there to take it is then up to the protocols above, as LocalTalk
///   leaves any other lost packet to them.
///  </para>
///  <para>
///   The rest is LocalTalk's: 230,400 bits a second, a short pulse before a request, by which the others see that the
///   line is used, two flags, the frame with its checksum, a flag, and a time of ones; 400 microseconds between two
///   dialogs, a chance time after a failed one, and 32 tries (Inside AppleTalk, chapter 1, as the Macintosh's ROM has
///   it in its `.MPP` driver). The box waits 800 microseconds for a clearance, since only this computer can send one,
///   which may be busy.
///  </para>
///  <para>
///   Frames between other nodes aren't put on the port, where they would only make the computer wait.
///  </para>
/// </remarks>
public sealed class LocalTalkBox
{
    private const int BitsPerSecond = 230_400;
    private const int ByteBits = 8;
    private const int EndBits = 16;

    // Times in bits, which are 4.34 microseconds each: 100, 200, 400 and 800 microseconds.
    private const int AnswerBits = 23;
    private const int FrameGapBits = 46;
    private const int DialogGapBits = 92;
    private const int ClearanceBits = 184;

    private const int HeaderSize = 3;
    private const int ChecksumSize = 2;

    // The longest frame: the header and 600 bytes.
    private const int LongestFrame = HeaderSize + 600;
    private const int Tries = 32;

    private const byte AllNodes = 0xFF;
    private const byte ControlFrame = 0x80;
    private const byte RequestToSend = 0x84;
    private const byte ClearToSend = 0x85;

    private readonly Scc8530 _scc;
    private readonly bool _channelB;
    private readonly ulong _ticksPerSecond;
    private readonly ILocalTalkCable _cable;

    // What is still to come at the port, and how many bits each takes. A null is a line without transitions.
    private readonly Queue<(SdlcUnit? Unit, byte Value, int Bits)> _line = [];

    // The computer's frame so far, with its checksum. One that is longer than any isn't taken.
    private readonly byte[] _sent = new byte[LongestFrame + ChecksumSize];
    private int _sentLength;
    private bool _isSending;

    // The cable's frame that is being delivered, how often it may still be tried, and whether it is on the line itself,
    // not only its request.
    private byte[]? _frame;
    private int _triesLeft;
    private bool _awaitsClearance;
    private bool _isDelivering;

    // The chance time before the next try, in bits, and whether the computer has had the line since the last wait.
    private int _delay;
    private bool _wasBusy;

    private ulong _now;
    private ulong _next;
    private uint _random = 1;

    /// <summary>
    ///  Creates the box between a port and a cable.
    /// </summary>
    /// <param name="scc">The serial controller.</param>
    /// <param name="channelB">Whether the port is channel B's, else channel A's.</param>
    /// <param name="ticksPerSecond">How many of the controller's ticks a second has.</param>
    /// <param name="cable">The cable.</param>
    public LocalTalkBox(Scc8530 scc, bool channelB, ulong ticksPerSecond, ILocalTalkCable cable)
    {
        ArgumentNullException.ThrowIfNull(scc);
        ArgumentNullException.ThrowIfNull(cable);
        ArgumentOutOfRangeException.ThrowIfZero(ticksPerSecond);
        _scc = scc;
        _channelB = channelB;
        _ticksPerSecond = ticksPerSecond;
        _cable = cable;
        _now = scc.Now;
        _next = _now;
    }

    private bool DrivesLine => _scc.RequestToSend(_channelB);

    /// <summary>
    ///  Takes what the port's channel has sent, as its last bit leaves.
    /// </summary>
    /// <param name="unit">What it is.</param>
    /// <param name="value">The byte of <see cref="SdlcUnit.Data"/>.</param>
    public void Send(SdlcUnit unit, byte value)
    {
        _now = _scc.Now;
        if (!DrivesLine || unit == SdlcUnit.Mark)
        {
            _isSending = false;
            return;
        }

        if (unit == SdlcUnit.Data)
        {
            // A frame whose closing flag was still to come has met the computer's own. The ones after that don't count.
            bool isWhole = !_line.Any(item => item.Unit is SdlcUnit.Data or SdlcUnit.Flag);
            _line.Clear();
            if (isWhole) { EndDelivery(); }
            else if (_isDelivering || _awaitsClearance) { Retry(); }

            _wasBusy = true;
            WaitFor(ByteBits);
            if (_isSending && _sentLength < _sent.Length) { _sent[_sentLength++] = value; }
            else { _isSending = false; }
            return;
        }

        if (_isSending && _sentLength >= HeaderSize + ChecksumSize) { TakeFrame(); }
        _isSending = true;
        _sentLength = 0;
    }

    /// <summary>
    ///  Runs the box to a time, which delivers what the cable has for the computer.
    /// </summary>
    /// <param name="now">The time, in the controller's ticks.</param>
    public void RunTo(ulong now)
    {
        while (_next <= now)
        {
            _now = _next;
            if (DrivesLine)
            {
                _wasBusy = true;
                WaitFor(ByteBits);
                continue;
            }

            bool isIdle = _wasBusy && _line.Count == 0;
            _wasBusy = false;
            if (isIdle)
            {
                WaitForIdle();
                continue;
            }

            if (_line.TryDequeue(out (SdlcUnit? Unit, byte Value, int Bits) item))
            {
                if (item.Unit is { } unit) { _scc.ReceiveSdlc(_channelB, unit, item.Value); }
                else { _scc.LoseClock(_channelB); }
                if (_line.TryPeek(out item)) { WaitFor(item.Bits); }
                else
                {
                    EndDelivery();
                    WaitForIdle();
                }
            }
            else { StartDialog(); }
        }

        _now = now;
    }

    // Starts to deliver the frame that failed before, or the cable's next.
    private void StartDialog()
    {
        if (_awaitsClearance)
        {
            // No clearance has come.
            Retry();
            return;
        }

        if (_frame is null)
        {
            _frame = _cable.Receive();
            _triesLeft = Tries;
            if (_frame is null)
            {
                WaitFor(ByteBits);
                return;
            }

            bool isRequest = _frame.Length >= HeaderSize && _frame[2] is RequestToSend or ClearToSend;
            if (_frame.Length is < HeaderSize or > LongestFrame
                || isRequest
                || !_scc.TakesSdlc(_channelB, _frame[0]))
            {
                _frame = null;
                return;
            }
        }

        _delay = 0;
        _line.Enqueue((null, 0, ByteBits));
        if ((_frame[2] & ControlFrame) != 0)
        {
            PutOnLine(_frame);
            _isDelivering = true;
        }
        else
        {
            PutOnLine([_frame[0], _frame[1], RequestToSend]);
            if (_frame[0] == AllNodes)
            {
                _line.Enqueue((null, 0, FrameGapBits));
                PutOnLine(_frame);
                _isDelivering = true;
            }
            else { _awaitsClearance = true; }
        }

        WaitFor(ByteBits);
    }

    // A frame's request got no clearance, or the request or the frame met the computer's own.
    private void Retry()
    {
        _awaitsClearance = false;
        _isDelivering = false;
        if (--_triesLeft <= 0) { _frame = null; }
        _random = (_random * 0x305 + 1) & 0xFFFF;
        _delay = (int)(_random >> 12) * AnswerBits;
        WaitForIdle();
    }

    // What was on the line has all come at the port.
    private void EndDelivery()
    {
        if (!_isDelivering) { return; }
        _isDelivering = false;
        _frame = null;
    }

    // Waits for the clearance, or until the next dialog may start, from when the line was last used.
    private void WaitForIdle() => WaitFor(_awaitsClearance ? ClearanceBits : DialogGapBits + _delay);

    // The computer has sent a frame.
    private void TakeFrame()
    {
        ushort checksum = SdlcBits.Ones;
        foreach (byte value in _sent.AsSpan(0, _sentLength)) { checksum = SdlcBits.Add(checksum, value); }
        if (checksum != SdlcBits.Good) { return; }

        ReadOnlySpan<byte> frame = _sent.AsSpan(0, _sentLength - ChecksumSize);
        switch (frame[2])
        {
            case RequestToSend:
                // One for all needs no clearance.
                if (frame[0] != AllNodes)
                {
                    PutOnLine([frame[1], frame[0], ClearToSend]);
                    WaitFor(AnswerBits);
                }

                break;
            case ClearToSend:
                if (_awaitsClearance && _frame is not null && frame[0] == _frame[1])
                {
                    PutOnLine(_frame);
                    _awaitsClearance = false;
                    _isDelivering = true;
                    WaitFor(AnswerBits);
                }

                break;
            default:
                _cable.Send(frame);
                break;
        }
    }

    // Has a frame come at the port, with what is before and after it.
    private void PutOnLine(ReadOnlySpan<byte> frame)
    {
        _line.Enqueue((SdlcUnit.Flag, 0, ByteBits));
        _line.Enqueue((SdlcUnit.Flag, 0, ByteBits));
        ushort checksum = SdlcBits.Ones;
        int ones = 0;
        foreach (byte value in frame)
        {
            checksum = SdlcBits.Add(checksum, value);
            _line.Enqueue((SdlcUnit.Data, value, SdlcBits.Count(value, ByteBits, ref ones)));
        }

        byte low = (byte)~checksum;
        byte high = (byte)(~checksum >> 8);
        _line.Enqueue((SdlcUnit.Data, low, SdlcBits.Count(low, ByteBits, ref ones)));
        _line.Enqueue((SdlcUnit.Data, high, SdlcBits.Count(high, ByteBits, ref ones)));
        _line.Enqueue((SdlcUnit.Flag, 0, ByteBits));
        _line.Enqueue((SdlcUnit.Mark, 0, EndBits));
        _line.Enqueue((null, 0, ByteBits));
    }

    private void WaitFor(int bits) =>
        _next = _now + ((ulong)bits * _ticksPerSecond + BitsPerSecond - 1) / BitsPerSecond;
}
