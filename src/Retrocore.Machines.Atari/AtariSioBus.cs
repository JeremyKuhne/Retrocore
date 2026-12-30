// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Atari;

/// <summary>
///  The serial (SIO) bus: POKEY's serial output and input, the PIA's command line (CB2) and the devices that answer
///  command frames.
/// </summary>
/// <remarks>
///  <para>
///   The protocol and its timing follow the Altirra Hardware Reference Manual, 9.1. The computer lowers the command
///   line and sends a five-byte command frame (device, command, AUX1, AUX2, carry-wrapped checksum), then raises it.
///   The addressed device answers about 0.6 ms later with an ACK (<c>$41</c>) or a NAK (<c>$4E</c>). A write's data
///   frame then comes from the computer, and the device ACKs it about 1 ms after its last byte. After the command
///   runs, and at least 250 µs after the ACK, the device sends Complete (<c>$43</c>) or Error (<c>$45</c>, or
///   its own <see cref="IAtariSioDevice.FailureReply"/>), and a read's data frame straight after it.
///  </para>
///  <para>
///   The device's bytes reach POKEY whole, one each 932 cycles of the NTSC clock (19,200 baud with a start and a stop
///   bit), as <see cref="Pokey.ReceiveByte"/> takes them. The times scale to the PAL machine's clock, as the devices'
///   clocks are their own.
///  </para>
/// </remarks>
public sealed class AtariSioBus
{
    // In NTSC cycles: one byte at 19,200 baud (ten bits), and the device's delays.
    private const int NtscByteCycles = 932;
    private const int NtscAckCycles = 1_100;
    private const int NtscDataAckCycles = 1_800;
    private const int NtscCompleteCycles = 500;

    // From the last byte of a frame until a port joined to the bus passes characters on: 5 ms, for the program to be
    // ready for them.
    private const int NtscJoinCycles = 8_949;

    private readonly Pokey _pokey;
    private readonly AtariBus _bus;
    private readonly List<IAtariSioDevice> _devices = [];
    private readonly Queue<(long Due, byte Value)> _replies = new();
    private readonly byte[] _frame = new byte[5];
    private readonly List<byte> _dataIn = [];

    private bool _command;
    private readonly Pia6821 _pia;
    private uint _piaVersion;
    private int _frameLength;
    private IAtariSioDevice? _device;
    private byte _commandByte;
    private ushort _aux;
    private int _dataLength;
    private long _nextFree;
    private long _nextReply = long.MaxValue;

    // The 850's port in concurrent I/O, and the cycle from which its line's characters come.
    private AtariSerialPort? _joined;
    private long _joinedFrom;

    private long ByteCycles => _bus.FromNtscCycles(NtscByteCycles);

    private long AckCycles => _bus.FromNtscCycles(NtscAckCycles);

    private long DataAckCycles => _bus.FromNtscCycles(NtscDataAckCycles);

    private long CompleteCycles => _bus.FromNtscCycles(NtscCompleteCycles);

    /// <summary>
    ///  Constructs the bus.
    /// </summary>
    /// <param name="bus">The machine's bus, for the clock and the PIA.</param>
    internal AtariSioBus(AtariBus bus)
    {
        _bus = bus;
        _pokey = bus.Pokey;
        _pia = bus.Pia;
        _pokey.SerialByteSent = Sent;
    }

    /// <summary>
    ///  Gets the devices on the bus.
    /// </summary>
    internal IReadOnlyList<IAtariSioDevice> Devices => _devices;

    /// <summary>
    ///  Gets whether the command line is asserted (CB2 low).
    /// </summary>
    public bool CommandLine => _command;

    /// <summary>
    ///  Puts a device on the bus.
    /// </summary>
    /// <param name="device">The device.</param>
    internal void Attach(IAtariSioDevice device)
    {
        ArgumentNullException.ThrowIfNull(device);
        _devices.Add(device);
    }

    /// <summary>
    ///  Joins one of the 850's serial ports to the bus, once the command that asks for it is over, until the command
    ///  line is next asserted.
    /// </summary>
    /// <param name="port">The port.</param>
    internal void Join(AtariSerialPort port)
    {
        _joined = port;
        _joinedFrom = long.MaxValue;
    }

    /// <summary>
    ///  Gets the next cycle on which the bus does something if the PIA isn't written to.
    /// </summary>
    internal long NextEvent => _joined is null ? _nextReply : Math.Min(_nextReply, _joinedFrom);

    /// <summary>
    ///  Gets the 850's serial port that is joined to the bus, or null.
    /// </summary>
    internal AtariSerialPort? Joined => _joined;

    /// <summary>
    ///  Drops what is under way, as power-on does.
    /// </summary>
    internal void PowerOn()
    {
        _replies.Clear();
        _nextReply = long.MaxValue;
        _nextFree = 0;
        _joined = null;
        _device = null;
        _frameLength = 0;
        _dataLength = 0;
    }

    /// <summary>
    ///  Gets the carry-wrapped checksum of a frame, as the SIO protocol adds it.
    /// </summary>
    /// <param name="data">The frame's bytes.</param>
    /// <returns>The checksum.</returns>
    public static byte Checksum(ReadOnlySpan<byte> data)
    {
        int sum = 0;
        foreach (byte value in data)
        {
            sum += value;
            if (sum > 0xFF) { sum = (sum & 0xFF) + 1; }
        }

        return (byte)sum;
    }

    /// <summary>
    ///  Advances a machine cycle: the command line is sampled and a due reply byte reaches POKEY.
    /// </summary>
    internal void Tick()
    {
        uint version = _pia.OutputVersion;
        if (version != _piaVersion) { SampleCommand(version); }

        long now = _bus.Cycles;
        if (now >= _nextReply) { ReceiveReply(); }
        if (_joined is { } port && now >= _joinedFrom) { port.Sender.Advance(1); }
    }

    private void SampleCommand(uint version)
    {
        _piaVersion = version;
        // CB2 is the command line, active low; it is high unless the PIA drives it as an output low.
        bool command = (_pia.ControlB & 0x30) == 0x30 && !_pia.CB2Output;
        if (command != _command)
        {
            _command = command;
            if (command)
            {
                // A new command frame starts; whatever was under way is abandoned.
                _frameLength = 0;
                _device = null;
                _dataLength = 0;
                _replies.Clear();
                _nextReply = long.MaxValue;
                _nextFree = 0;
                _joined = null;
            }
            else
            {
                EndCommandFrame();
            }
        }
    }

    private void ReceiveReply()
    {
        _pokey.ReceiveByte(_replies.Dequeue().Value);
        _nextReply = _replies.TryPeek(out var next) ? next.Due : long.MaxValue;
    }

    // A byte the computer has shifted out.
    private void Sent(byte value)
    {
        _bus.Cassette.Sent(value);
        if (_command)
        {
            if (_frameLength < _frame.Length) { _frame[_frameLength++] = value; }
            return;
        }

        if (_joined is { } port)
        {
            port.FromComputer(value);
            return;
        }

        if (_device is null || _dataLength == 0) { return; }
        _dataIn.Add(value);
        if (_dataIn.Count == _dataLength + 1) { EndDataFrame(); }
    }

    private void EndCommandFrame()
    {
        if (_frameLength != 5 || Checksum(_frame.AsSpan(0, 4)) != _frame[4]) { return; }
        IAtariSioDevice? device = _devices.Find(d => d.DeviceId == _frame[0]);
        if (device?.Answers(_frame[1]) != true) { return; }

        _commandByte = _frame[1];
        _aux = (ushort)(_frame[2] | (_frame[3] << 8));
        int? accepted = device.Accept(_commandByte, _aux);
        long now = _bus.Cycles;
        if (accepted is not int length)
        {
            Reply(now + AckCycles, 0x4E);
            return;
        }

        Reply(now + AckCycles, 0x41);
        _device = device;
        _dataIn.Clear();
        _dataLength = length;
        if (length == 0) { Run([]); }
    }

    private void EndDataFrame()
    {
        int length = _dataLength;
        _dataLength = 0;
        byte[] data = [.. _dataIn];
        if (Checksum(data.AsSpan(0, length)) != data[length])
        {
            Reply(_bus.Cycles + DataAckCycles, 0x4E);
            _device = null;
            return;
        }

        Reply(_bus.Cycles + DataAckCycles, 0x41);
        Run(data.AsSpan(0, length));
    }

    // Runs the command once its frames are in, and queues Complete or the device's failure and any data frame.
    private void Run(ReadOnlySpan<byte> data)
    {
        if (_device is not IAtariSioDevice device) { return; }
        (bool success, byte[] result, int cycles) = device.Execute(_commandByte, _aux, data, _bus.Cycles);
        Reply(_nextFree + CompleteCycles + cycles, success ? (byte)0x43 : device.FailureReply);
        if (result.Length != 0)
        {
            foreach (byte value in result) { Reply(0, value); }
            Reply(0, Checksum(result));
        }

        if (_joined is not null) { _joinedFrom = _nextFree + _bus.FromNtscCycles(NtscJoinCycles); }
        _device = null;
    }

    // Queues a byte to arrive no sooner than a cycle and a byte after the last.
    private void Reply(long earliest, byte value)
    {
        long due = Math.Max(earliest, _nextFree) + ByteCycles;
        if (_replies.Count == 0)
        {
            due = Math.Max(due, _bus.Cycles + ByteCycles);
            _nextReply = due;
        }

        _replies.Enqueue((due, value));
        _nextFree = due;
    }
}
