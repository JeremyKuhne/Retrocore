// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Imsai;

/// <summary>
///  IMSAI's MIO multiple input and output board: a cassette interface, two parallel ports, a serial port and a control
///  port.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the <i>IMSAI MIO User Manual</i> (1977), with its jumpers as the test programs have them (figure 9,
///   page 2-73): the cassette at the board's first port, then the parallel ports, the serial port and the control port.
///   The control port reads whether the serial port can send (bit 0) and has received (bit 1), whether the cassette is
///   ready (bit 2), the serial errors (bit 3), and the parallel ports' status (bit 4). Bits 6 and 7 written choose one
///   error or, both 0, all. Bits 5 to 7 are RS-232 inputs, read as 1 with nothing on them. Written, bit 7 chooses the
///   parallel port, and bits 4 to 6 control the cassette (<see cref="ImsaiCassette"/>).
///  </para>
///  <para>
///   The serial port's UART, a TMS6011, needs no setting up: jumpers give its rate and format, 8 data bits and 2 stop
///   bits. Nothing is connected to the parallel ports, so their outputs are kept and their inputs read $FF. Status bit 4
///   shows that the chosen port's output was written or, with control bit 6, that its input was read; only a device
///   would clear either (pages 2-25 and 2-26), so here they stay set until a reset.
///  </para>
/// </remarks>
public sealed class ImsaiMio : ISerialLine
{
    // The UART's 16 clocks a bit come from the CPU's.
    private const int ClocksPerSecond = ImsaiTiming.ClockHertz / 16;

    // 8 data bits, no parity and 2 stop bits.
    private const byte Format = 0x1D;
    private const byte OpenInputs = 0xE0;

    private readonly Uart6402 _uart = new();
    private readonly int _cyclesPerClock;
    private readonly byte[] _parallel = new byte[2];
    private readonly bool[] _written = new bool[2];
    private readonly bool[] _taken = new bool[2];

    private byte _control;
    private int _cycles;

    /// <summary>
    ///  Creates the board.
    /// </summary>
    /// <param name="basePort">The first of its four ports.</param>
    /// <param name="baudRate">The serial port's rate.</param>
    /// <param name="cassetteBitRate">The cassette's rate.</param>
    internal ImsaiMio(byte basePort, int baudRate, int cassetteBitRate)
    {
        BasePort = basePort;
        _cyclesPerClock = (ClocksPerSecond + (baudRate / 2)) / baudRate;
        _uart.WriteControl(Format);
        Cassette = new(cassetteBitRate, basePort);
    }

    /// <summary>
    ///  Gets the cassette rates that the manual's jumper table gives, in bits a second.
    /// </summary>
    public static IReadOnlyList<int> CassetteBitRates { get; } = [800, 1500, 1689, 2400, 4800];

    /// <summary>
    ///  Gets the board's first port.
    /// </summary>
    public byte BasePort { get; }

    /// <summary>
    ///  Gets the cassette interface and its recorder.
    /// </summary>
    public ImsaiCassette Cassette { get; }

    /// <inheritdoc/>
    public int CyclesPerCharacter => _uart.ClocksPerCharacter * _cyclesPerClock;

    /// <inheritdoc/>
    public bool CanReceive => !_uart.HasData;

    /// <inheritdoc/>
    public Action<byte>? Transmitted
    {
        get => _uart.Transmitted;
        set => _uart.Transmitted = value;
    }

    /// <summary>
    ///  Gets what a parallel port's output holds.
    /// </summary>
    /// <param name="port">The port, 0 or 1.</param>
    /// <returns>The byte.</returns>
    public byte ParallelOutput(int port) => _parallel[port];

    /// <summary>
    ///  Gets whether the board answers a port.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <returns><see langword="true"/> when it does.</returns>
    public bool Answers(byte port) => (port & 0xFC) == BasePort;

    /// <inheritdoc/>
    public void Receive(byte value) => _uart.Receive(value);

    /// <summary>
    ///  Reads a port.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <returns>The value.</returns>
    internal byte Read(byte port) => (port & 3) switch
    {
        0 => Cassette.Read(),
        1 => ReadParallel(),
        2 => _uart.ReadData(),
        _ => Peek(port)
    };

    /// <summary>
    ///  Reads a port without side effects.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <returns>The value.</returns>
    internal byte Peek(byte port) => (port & 3) switch
    {
        0 => Cassette.Data,
        1 => 0xFF,
        2 => _uart.ReceiveData,
        _ => Status
    };

    /// <summary>
    ///  Writes a port.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="value">The value.</param>
    internal void Write(byte port, byte value)
    {
        switch (port & 3)
        {
            case 0:
                Cassette.Write(value);
                break;
            case 1:
                _parallel[_control >> 7] = value;
                _written[_control >> 7] = true;
                break;
            case 2:
                _uart.WriteData(value);
                break;
            default:
                _control = value;
                Cassette.Control(value);
                break;
        }
    }

    /// <summary>
    ///  Advances the board one CPU cycle.
    /// </summary>
    internal void Tick()
    {
        Cassette.Tick();
        if (++_cycles < _cyclesPerClock) { return; }
        _cycles = 0;
        _uart.Clock();
    }

    /// <summary>
    ///  Resets the board.
    /// </summary>
    internal void Reset()
    {
        _control = 0;
        Array.Clear(_written);
        Array.Clear(_taken);
        _uart.Reset();
        Cassette.Reset();
    }

    private byte ReadParallel()
    {
        _taken[_control >> 7] = true;
        return 0xFF;
    }

    private byte Status
    {
        get
        {
            byte uart = _uart.Status;
            int errors = (_control >> 6) switch
            {
                0 => Uart6402.ParityError | Uart6402.FramingError | Uart6402.OverrunError,
                1 => Uart6402.OverrunError,
                2 => Uart6402.ParityError,
                _ => Uart6402.FramingError
            };

            int value = OpenInputs;
            if ((uart & Uart6402.TransmitBufferEmpty) != 0) { value |= 0x01; }
            if ((uart & Uart6402.DataReady) != 0) { value |= 0x02; }
            if (Cassette.Ready) { value |= 0x04; }
            if ((uart & errors) != 0) { value |= 0x08; }
            if (((_control & 0x40) == 0 ? _written : _taken)[_control >> 7]) { value |= 0x10; }
            return (byte)value;
        }
    }
}
