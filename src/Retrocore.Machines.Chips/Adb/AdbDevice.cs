// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A device on the Apple Desktop Bus: it takes commands from the line's timing and answers them the same way, asks for
///  service, and keeps the register that holds its address.
/// </summary>
/// <remarks>
///  <para>
///   The protocol is that of the <em>Apple IIGS Hardware Reference</em>, second edition (1989), chapter 6, and the
///   <em>Guide to the Macintosh Family Hardware</em>, second edition (1990), chapter 8, with the times' limits from
///   Apple's <em>Front Desk Bus</em> specification, revision B proposal (1985). A bit cell starts as the line falls,
///   and is a 1 when the line is low for less than half of it.
///  </para>
///  <para>
///   A Listen of register 3 with a handler the device knows, or 0 to keep the one it has, changes the address
///   and the service request's enable too (<em>Inside Macintosh</em>, volume V, pages 365-366). One with a
///   handler it does not know is ignored, as both books have it, which is taken to mean the whole command.
///  </para>
///  <para>
///   Not modeled: the 50 microsecond bits of the specification's high speed mode, which neither book has.
///  </para>
/// </remarks>
public abstract class AdbDevice
{
    /// <summary>
    ///  The most bytes a register holds.
    /// </summary>
    protected const int MaximumBytes = 8;

    // The times in microseconds. An answer comes 140 to 260 after the command, and a stop bit whose low lasts 140 to
    // 260 beyond its cell's end asks for service: this is the middle of each.
    private const double ResetTime = 2800;
    private const double AttentionTime = 560;
    private const double LongestCell = 130;
    private const double CellTime = 100;
    private const double ZeroLowTime = 65;
    private const double OneLowTime = 35;
    private const double TurnaroundTime = 200;
    private const double LongestTurnaround = 260;
    private const double ServiceRequestTime = 300;
    private const double CollisionTime = 15;
    private const ulong Never = ulong.MaxValue;

    private readonly byte _defaultAddress;
    private readonly byte[] _data = new byte[MaximumBytes];
    private double _ticks = 1;
    private AdbDevicePhase _phase;
    private bool _line = true;
    private ulong _fell;
    private ulong _rose;
    private byte _command;
    private int _bits;
    private int _bitCount;
    private bool _started;
    private bool _collided;
    private byte _random;

    /// <summary>
    ///  Creates the device.
    /// </summary>
    /// <param name="address">The address it has after a reset: 2 for keyboards, 3 for mice.</param>
    protected AdbDevice(byte address)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan(address, 15);
        _defaultAddress = address;
        Address = address;
    }

    /// <summary>
    ///  Gets the address it answers to, which the host can change.
    /// </summary>
    public byte Address { get; private set; }

    /// <summary>
    ///  Gets the handler: the number that says how the device's data is to be read.
    /// </summary>
    public byte Handler { get; private set; } = 1;

    /// <summary>
    ///  Gets whether it may ask for service.
    /// </summary>
    public bool ServiceRequestEnabled { get; private set; } = true;

    /// <summary>
    ///  Gets whether it pulls the line low.
    /// </summary>
    internal bool PullsLow { get; private set; }

    /// <summary>
    ///  Gets or sets what is called before the host's user changes the device: a key, a button or a movement. The machine
    ///  that has the device sets it.
    /// </summary>
    public Action? Changing { get; set; }

    /// <summary>
    ///  Gets when the device next acts if the line stays as it is.
    /// </summary>
    internal ulong Deadline { get; private set; } = Never;

    /// <summary>
    ///  Gets whether it has data to send.
    /// </summary>
    protected abstract bool HasData { get; }

    /// <summary>
    ///  Gets whether its activator, the mouse's button or a key, is held: the host can move such a device alone.
    /// </summary>
    protected virtual bool Activated => false;

    /// <summary>
    ///  Gets register 3's bit 14, an exceptional event, which is set in a device with no use for it.
    /// </summary>
    protected virtual bool ExceptionalEvent => true;

    /// <summary>
    ///  Gives the bytes a Talk of register 0 to 2 answers with.
    /// </summary>
    /// <param name="register">The register.</param>
    /// <param name="data">Receives the bytes.</param>
    /// <returns>How many, 2 to 8, or 0 to not answer.</returns>
    protected abstract int Talk(int register, Span<byte> data);

    /// <summary>
    ///  Called once a Talk's answer has been sent whole, so that the data need not be kept.
    /// </summary>
    /// <param name="register">The register.</param>
    protected virtual void Sent(int register)
    {
    }

    /// <summary>
    ///  Takes the bytes a Listen of register 0 to 2 sent.
    /// </summary>
    /// <param name="register">The register.</param>
    /// <param name="data">The bytes.</param>
    protected virtual void Listen(int register, ReadOnlySpan<byte> data)
    {
    }

    /// <summary>
    ///  Drops the data waiting to be sent, for the Flush command, a reset and power-up.
    /// </summary>
    protected abstract void Flush();

    /// <summary>
    ///  Gets whether the device works by a handler, so that the host can choose it.
    /// </summary>
    /// <param name="handler">The handler.</param>
    /// <returns><see langword="true"/> if it does.</returns>
    protected virtual bool Supports(byte handler) => handler == 1;

    /// <summary>
    ///  Connects the device to a bus.
    /// </summary>
    /// <param name="ticksPerMicrosecond">How fast the bus's time counts.</param>
    /// <param name="place">Its place among the bus's devices, from 0, by which its random numbers differ.</param>
    internal void PowerUp(double ticksPerMicrosecond, int place)
    {
        _ticks = ticksPerMicrosecond;
        _random = (byte)((place << 4) | 7);
        Reset();
    }

    /// <summary>
    ///  Brings the device to a time.
    /// </summary>
    /// <param name="now">The time.</param>
    /// <param name="line">The line's level.</param>
    internal void Run(ulong now, bool line)
    {
        if (line != _line)
        {
            _line = line;
            if (line) { Rise(now); } else { Fall(now); }
        }

        if (now >= Deadline)
        {
            Deadline = Never;
            Expire(now);
        }
    }

    /// <summary>
    ///  Takes the state of another device of its kind.
    /// </summary>
    /// <param name="other">The other device.</param>
    internal virtual void CopyFrom(AdbDevice other)
    {
        Address = other.Address;
        Handler = other.Handler;
        ServiceRequestEnabled = other.ServiceRequestEnabled;
        PullsLow = other.PullsLow;
        Deadline = other.Deadline;
        other._data.CopyTo(_data, 0);
        _phase = other._phase;
        _line = other._line;
        _fell = other._fell;
        _rose = other._rose;
        _command = other._command;
        _bits = other._bits;
        _bitCount = other._bitCount;
        _started = other._started;
        _collided = other._collided;
        _random = other._random;
    }

    private ulong After(ulong time, double microseconds) => time + (ulong)(microseconds * _ticks);

    private void Reset()
    {
        Address = _defaultAddress;
        Handler = 1;
        ServiceRequestEnabled = true;
        _collided = false;
        GoIdle();
        Flush();
    }

    private void GoIdle()
    {
        _phase = AdbDevicePhase.Idle;
        Deadline = Never;
        PullsLow = false;
    }

    private void Fall(ulong now)
    {
        // The cell that ends here was a 1 if the line was low for less than half of it.
        bool bit = 2 * (_rose - _fell) < now - _fell;
        _fell = now;
        switch (_phase)
        {
            case AdbDevicePhase.Sync:
                _phase = AdbDevicePhase.Command;
                Deadline = Never;
                _bits = 0;
                _bitCount = 0;
                break;
            case AdbDevicePhase.Command:
                Deadline = Never;
                _bits = (_bits << 1) | (bit ? 1 : 0);
                if (++_bitCount == 8) { BeginStop(now); }
                break;
            case AdbDevicePhase.Listening:
                Deadline = Never;
                if (_started) { TakeBit(bit); }
                _started = true;
                break;
            case AdbDevicePhase.Turnaround:
                // Another device answers first.
                Collide();
                break;
            case AdbDevicePhase.Sending when !PullsLow:
                Collide();
                break;
        }
    }

    private void Rise(ulong now)
    {
        ulong low = now - _fell;
        _rose = now;
        if (low >= After(0, ResetTime))
        {
            Reset();
        }
        else if (low >= After(0, AttentionTime))
        {
            // An Attention soon after a Listen's data ends the stop bit, which would else have ended by itself.
            if (_phase == AdbDevicePhase.Listening)
            {
                _bitCount--;
                EndListen();
            }

            GoIdle();
            _phase = AdbDevicePhase.Sync;
            Deadline = After(now, LongestCell);
        }
        else if (_phase is AdbDevicePhase.Command or AdbDevicePhase.Listening)
        {
            Deadline = After(now, LongestCell);
        }
        else if (_phase == AdbDevicePhase.Stop)
        {
            Execute(now);
        }
        else if (_phase == AdbDevicePhase.Sending && low > After(0, LowTime + CollisionTime))
        {
            // Another device held the line after this one let it go.
            Collide();
        }
    }

    private void Expire(ulong now)
    {
        switch (_phase)
        {
            case AdbDevicePhase.Stop:
                PullsLow = false;
                break;
            case AdbDevicePhase.Turnaround:
                _phase = AdbDevicePhase.Sending;
                BeginBit(now);
                break;
            case AdbDevicePhase.Sending when PullsLow:
                PullsLow = false;
                Deadline = After(now, CellTime - LowTime);
                break;
            case AdbDevicePhase.Sending when !_line:
                Collide();
                break;
            case AdbDevicePhase.Sending:
                if (_bitCount == _bits + 1)
                {
                    GoIdle();
                    _collided = false;
                    if ((_command & 3) != 3) { Sent(_command & 3); }
                    break;
                }

                _bitCount++;
                BeginBit(now);
                break;
            case AdbDevicePhase.Listening:
                EndListen();
                break;
            default:
                // The line stayed high for longer than a bit: the command is incomplete.
                GoIdle();
                break;
        }
    }

    // The command is whole as its stop bit begins, which a device with data lengthens unless it is being asked for it.
    private void BeginStop(ulong now)
    {
        _command = (byte)_bits;
        _phase = AdbDevicePhase.Stop;
        bool asked = _command >> 4 == Address && (_command & 0x0C) == 0x0C;
        if (HasData && ServiceRequestEnabled && !asked)
        {
            PullsLow = true;
            Deadline = After(now, ServiceRequestTime);
        }
    }

    private void Execute(ulong now)
    {
        GoIdle();
        bool addressed = _command >> 4 == Address;
        int register = _command & 3;
        switch (_command & 0x0C)
        {
            case 0x00 when register == 0:
                Reset();
                break;
            case 0x00 when register == 1 && addressed:
                Flush();
                break;
            case 0x08 when addressed:
                _phase = AdbDevicePhase.Listening;
                Deadline = After(now, LongestTurnaround);
                _started = false;
                _bitCount = 0;
                break;
            case 0x0C when addressed:
                int length = register == 3 ? TalkStatus() : Talk(register, _data);
                if (length == 0) { break; }

                // From here _bits is how many bits of data there are, and _bitCount which is being sent: 0 is the start
                // bit, and the one after the last the stop bit.
                _phase = AdbDevicePhase.Turnaround;
                Deadline = After(now, TurnaroundTime);
                _bits = length * 8;
                _bitCount = 0;
                break;
        }
    }

    // The bit being sent: the start bit is a 1 and the stop bit a 0.
    private bool IsZero =>
        _bitCount > _bits
            || (_bitCount != 0 && (_data[(_bitCount - 1) >> 3] & (0x80 >> ((_bitCount - 1) & 7))) == 0);

    private double LowTime => IsZero ? ZeroLowTime : OneLowTime;

    private void BeginBit(ulong now)
    {
        PullsLow = true;
        Deadline = After(now, LowTime);
    }

    private void Collide()
    {
        _collided = true;
        GoIdle();
    }

    private void TakeBit(bool bit)
    {
        // The start bit is counted but not kept.
        int index = _bitCount++ - 1;
        if (index < 0 || index >= MaximumBytes * 8) { return; }

        byte mask = (byte)(0x80 >> (index & 7));
        _data[index >> 3] = (byte)(bit ? _data[index >> 3] | mask : _data[index >> 3] & ~mask);
    }

    private void EndListen()
    {
        int bits = _bitCount - 1;
        GoIdle();
        if (bits < 16 || bits > MaximumBytes * 8 || (bits & 7) != 0) { return; }

        if ((_command & 3) == 3)
        {
            ListenStatus(_data[0], _data[1]);
        }
        else
        {
            Listen(_command & 3, _data.AsSpan(0, bits >> 3));
        }
    }

    // Register 3. The address sent is a random one, so that two devices at one address collide. The devices'
    // numbers start multiples of 16 apart and each step keeps them so: devices asked as often never agree.
    private int TalkStatus()
    {
        _random = (byte)((_random * 5) + 1);
        _data[0] = (byte)((ExceptionalEvent ? 0x40 : 0) | (ServiceRequestEnabled ? 0x20 : 0) | (_random >> 4));
        _data[1] = Handler;
        return 2;
    }

    private void ListenStatus(byte high, byte handler)
    {
        byte address = (byte)(high & 0x0F);
        switch (handler)
        {
            case 0xFD:
                if (Activated) { Address = address; }
                break;
            case 0xFE:
                if (!_collided) { Address = address; }
                break;
            case 0xFF:
                // The self-test passes.
                break;
            default:
                if (handler != 0 && !Supports(handler)) { break; }
                if (handler != 0) { Handler = handler; }
                Address = address;
                ServiceRequestEnabled = (high & 0x20) != 0;
                break;
        }
    }
}
