// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  The SmartPort devices chained on the disk port, UniDisk 3.5 drives, as the port's lines reach them.
/// </summary>
/// <remarks>
///  <para>
///   Phases 1 and 3 on enable the bus. The computer and a device then send packets to each other through their IWMs, under
///   the handshake of REQ, phase 0, and ACK, the port's write protection line. ACK high says that the device can take a
///   packet or has one to give, REQ high that the computer sends it or can take it, and ACK falls when it is over, then REQ [1 ch.
///   7, figures 7-13 and 7-14, which draw some of ACK's edges the other way; Apple's firmware, on both computers, looks for
///   these]. A device that a packet is not for leaves ACK high, and so does one that a damaged packet is for: the computer
///   sends it again.
///  </para>
///  <para>
///   A packet is sync bytes, $C3, the destination and the source, the packet's type and its auxiliary type, a status, the
///   contents' size as odd bytes and groups of seven, the contents, a checksum and $C8 [1 figure 7-15]. Every byte has bit 7
///   set, so those bits of the contents go in a byte ahead of them. The bits are 4 microseconds each.
///  </para>
///  <para>
///   Phases 0 and 2 on, without the bus enabled, reset it: the devices lose their units, and each Init gives the next
///   one in the chain its own. The status that it answers with is 0 when more devices follow it [1 ch. 7].
///  </para>
///  <para>
///   Reference: [1] <em>Apple IIgs Firmware Reference</em> (Apple, 1987).
///  </para>
/// </remarks>
[Stateful]
internal sealed partial class SmartPortBus
{
    private const byte PacketBegin = 0xC3;
    private const byte PacketEnd = 0xC8;
    private const byte High = 0x80;
    private const byte CommandType = 0x80;
    private const byte StatusType = 0x81;
    private const byte DataType = 0x82;
    private const byte InitCommand = 5;
    private const byte LastDevice = 0x7F;
    private const byte ChecksumFill = 0xAA;
    private const int HeaderSize = 7;
    private const int CommandSize = 9;
    private const int GroupSize = 7;

    // A bit is 28 clocks of 7.159 MHz, and an edge within half of one is still its.
    private const int BitClocks = 28;
    private const int WindowClocks = BitClocks * 3 / 2;

    // The bits that let the computer's IWM find where the bytes start, sent before $C3.
    private static readonly byte[] s_sync = [0xFF, 0x3F, 0xCF, 0xF3, 0xFC, 0xFF];

    private readonly IReadOnlyList<UniDisk35Drive> _drives;
    private readonly List<byte> _received = [];
    private SmartPortBusState _state;
    private bool _request;

    // The bits of the byte that comes in, and the clocks since its last edge.
    private byte _shift;
    private int _sinceEdge;
    private bool _isInPacket;

    // The index of the drive that a packet was for, or -1, its command, which may wait for data, and that data.
    private int _drive = -1;
    private byte[]? _command;
    private byte[] _data = [];
    private bool _hasData;

    private ulong _busyClocks;
    private byte[] _answer = [];
    private int _answerBit;
    private int _clocksToBit;

    /// <summary>
    ///  Creates the bus.
    /// </summary>
    /// <param name="drives">The devices, the nearest to the computer first.</param>
    internal SmartPortBus(IReadOnlyList<UniDisk35Drive> drives) => _drives = drives;

    private UniDisk35Drive? Called
    {
        get => _drive < 0 ? null : _drives[_drive];
        set => _drive = value is null ? -1 : value.Drive - 1;
    }

    /// <summary>
    ///  Gets ACK, the write protection line while the bus is enabled.
    /// </summary>
    internal bool Acknowledge => _state is SmartPortBusState.Ready or SmartPortBusState.Receiving or SmartPortBusState.Answering or SmartPortBusState.Sending;

    /// <summary>
    ///  Forgets the packets and the devices' units, as the bus's reset does.
    /// </summary>
    internal void Reset()
    {
        _state = SmartPortBusState.Ready;
        _request = false;
        _command = null;
        foreach (UniDisk35Drive drive in _drives) { drive.Unit = 0; }
    }

    /// <summary>
    ///  Sets REQ, which is low while the bus is not enabled.
    /// </summary>
    /// <param name="request">Whether it is high.</param>
    internal void SetRequest(bool request)
    {
        if (request == _request) { return; }
        _request = request;
        if (request)
        {
            switch (_state)
            {
                case SmartPortBusState.Ready:
                    Receive();
                    break;
                case SmartPortBusState.Answering:
                    _state = SmartPortBusState.Sending;
                    _answerBit = 0;
                    _clocksToBit = 8 * BitClocks;
                    break;
            }

            return;
        }

        switch (_state)
        {
            case SmartPortBusState.Receiving:
                _state = SmartPortBusState.Ready;
                break;
            case SmartPortBusState.Taken when !_hasData && _command is { } command && UniDisk35Drive.TakesData(command[0]):
                _state = SmartPortBusState.Ready;
                break;
            case SmartPortBusState.Taken:
                Answer();
                break;

            // The computer gave up on the answer, and asks for it again.
            case SmartPortBusState.Sending:
                _state = SmartPortBusState.Answering;
                break;
            case SmartPortBusState.Sent:
                _state = SmartPortBusState.Ready;
                break;
        }
    }

    /// <summary>
    ///  Lets time pass, with what the computer sends in it.
    /// </summary>
    /// <param name="clocks">The clocks.</param>
    /// <param name="transition">Whether the computer's data line changes at their end.</param>
    internal void Write(int clocks, bool transition)
    {
        // What the computer sends takes the place of an answer that it didn't read, as after a reset in a call.
        if (transition && _state == SmartPortBusState.Sending) { Receive(); }

        if (_state != SmartPortBusState.Receiving)
        {
            Wait((ulong)clocks);
            return;
        }

        _sinceEdge += clocks;
        while (_sinceEdge >= WindowClocks && _shift != 0 && _state == SmartPortBusState.Receiving)
        {
            Shift(bit: 0);
            _sinceEdge -= BitClocks;
        }

        if (transition && _state == SmartPortBusState.Receiving)
        {
            Shift(bit: 1);
            _sinceEdge = 0;
        }
    }

    /// <summary>
    ///  Lets time pass, up to the next edge that a device sends.
    /// </summary>
    /// <param name="clocks">The most clocks, at least one.</param>
    /// <param name="pulse">Whether it stopped at an edge.</param>
    /// <returns>The clocks that passed.</returns>
    internal int Read(int clocks, out bool pulse)
    {
        pulse = false;
        if (_state != SmartPortBusState.Sending)
        {
            Write(clocks, transition: false);
            return clocks;
        }

        int passed = Math.Min(clocks, _clocksToBit);
        _clocksToBit -= passed;
        if (_clocksToBit != 0) { return passed; }
        if (_answerBit == _answer.Length * 8)
        {
            _state = SmartPortBusState.Sent;
            return passed;
        }

        pulse = (_answer[_answerBit / 8] & (High >> (_answerBit % 8))) != 0;
        _answerBit++;

        // The last bits are zeros, which the computer's IWM counts by the time without an edge.
        _clocksToBit = _answerBit == _answer.Length * 8 ? 2 * BitClocks : BitClocks;
        return passed;
    }

    /// <summary>
    ///  Lets time pass.
    /// </summary>
    /// <param name="clocks">The clocks.</param>
    internal void Wait(ulong clocks)
    {
        while (_state == SmartPortBusState.Sending && clocks != 0)
        {
            clocks -= (ulong)Read((int)Math.Min(clocks, int.MaxValue), out _);
        }

        if (_state != SmartPortBusState.Busy) { return; }
        if (clocks < _busyClocks)
        {
            _busyClocks -= clocks;
            return;
        }

        _busyClocks = 0;
        _state = SmartPortBusState.Answering;
    }

    private void Receive()
    {
        _state = SmartPortBusState.Receiving;
        _shift = 0;
        _sinceEdge = 0;
        _isInPacket = false;
        _received.Clear();
    }

    private void Shift(int bit)
    {
        _shift = (byte)((_shift << 1) | bit);
        if ((_shift & High) == 0) { return; }
        byte value = _shift;
        _shift = 0;
        if (!_isInPacket)
        {
            _isInPacket = value == PacketBegin;
            return;
        }

        _received.Add(value);
        if (_received.Count < HeaderSize) { return; }
        int odd = _received[5] & ~High;
        int groups = _received[6] & ~High;
        int size = HeaderSize + (odd == 0 ? 0 : odd + 1) + (groups * (GroupSize + 1)) + 3;
        if (_received.Count < size) { return; }
        _isInPacket = false;
        if (Decode(odd, groups) is { } contents) { Take(contents); }
        _received.Clear();
    }

    // The contents of the packet, or null for a damaged one.
    private byte[]? Decode(int odd, int groups)
    {
        byte[] contents = new byte[odd + (groups * GroupSize)];
        int from = HeaderSize;
        int to = 0;
        if (odd != 0) { Group(odd); }
        for (int i = 0; i < groups; i++) { Group(GroupSize); }
        byte checksum = 0;
        foreach (byte value in _received.Take(HeaderSize)) { checksum ^= value; }
        foreach (byte value in contents) { checksum ^= value; }
        int sent = _received[from] & ((_received[from + 1] << 1) | 1);
        return sent == checksum && _received[from + 2] == PacketEnd ? contents : null;

        void Group(int count)
        {
            byte highBits = _received[from++];
            for (int i = 0; i < count; i++)
            {
                highBits <<= 1;
                contents[to++] = (byte)((_received[from++] & ~High) | (highBits & High));
            }
        }
    }

    // Takes a packet that is for one of the drives, and lowers ACK.
    private void Take(byte[] contents)
    {
        int unit = _received[0] & ~High;
        if (_received[2] == DataType)
        {
            if (_command is null || Called?.Unit != unit) { return; }
            _data = contents;
            _hasData = true;
            _state = SmartPortBusState.Taken;
            return;
        }

        if ((_received[2] & ~0x40) != CommandType || contents.Length < CommandSize) { return; }
        UniDisk35Drive? drive = _drives.FirstOrDefault(drive => drive.Unit == unit);
        if (drive is null && contents[0] == InitCommand)
        {
            drive = _drives.FirstOrDefault(drive => drive.Unit == 0);
            drive?.Unit = unit;
        }

        if (drive is null) { return; }
        Called = drive;
        _command = contents;
        _data = [];
        _hasData = false;
        _state = SmartPortBusState.Taken;
    }

    // Does the call, and makes the packet that answers it.
    private void Answer()
    {
        if (Called is not { } drive || _command is not { } command)
        {
            _state = SmartPortBusState.Ready;
            return;
        }

        byte status = drive == _drives[^1] ? LastDevice : (byte)0;
        byte[] contents = [];
        _busyClocks = BitClocks;
        if (command[0] != InitCommand) { (status, contents, _busyClocks) = drive.Call(command, _data); }
        _command = null;
        _answer = Encode(drive.Unit, contents.Length == 0 ? StatusType : DataType, status, contents);
        _state = SmartPortBusState.Busy;
    }

    private static byte[] Encode(int unit, byte type, byte status, ReadOnlySpan<byte> contents)
    {
        int odd = contents.Length % GroupSize;
        byte[] header =
        [
            High,
            (byte)(High | unit),
            type,
            High,
            (byte)(High | status),
            (byte)(High | odd),
            (byte)(High | (contents.Length / GroupSize))
        ];

        byte checksum = 0;
        foreach (byte value in header) { checksum ^= value; }
        foreach (byte value in contents) { checksum ^= value; }
        List<byte> packet = [.. s_sync, PacketBegin, .. header];
        if (odd != 0) { Group(contents[..odd]); }
        for (int i = odd; i < contents.Length; i += GroupSize) { Group(contents.Slice(i, GroupSize)); }
        packet.Add((byte)(checksum | ChecksumFill));
        packet.Add((byte)((checksum >> 1) | ChecksumFill));
        packet.Add(PacketEnd);
        return [.. packet];

        void Group(ReadOnlySpan<byte> bytes)
        {
            int highBits = High;
            for (int i = 0; i < bytes.Length; i++) { highBits |= (bytes[i] & High) >> (i + 1); }
            packet.Add((byte)highBits);
            foreach (byte value in bytes)
            {
                packet.Add((byte)(value | High));
            }
        }
    }
}
