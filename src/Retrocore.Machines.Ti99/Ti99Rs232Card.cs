// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The Peripheral Expansion System's RS232 card: two serial ports, each a TMS 9902, and an 8-bit parallel port.
/// </summary>
/// <remarks>
///  <para>
///   From the Peripheral Expansion System Theory of Operation, §5, and the card's schematic (ti-circuit-diagrams,
///   sheets 1 and 2). The first card's CRU base is <c>&gt;1300</c>, a second's <c>&gt;1500</c>; the 9902s answer at
///   the base plus <c>&gt;40</c> and <c>&gt;80</c>, 32 bits each (§5.10.1-5.10.2). The card's own bits (§5.10.4):
///   output 0 the DSR ROM, 1 the parallel port's direction (1 input), 2 its strobe (HANDSHAKE OUT), 3 its spare
///   output, 4 a flag for software, 5 and 6 the ports' CTS outputs (pins 5 and 13, 0 active), 7 the LED; input 1 the
///   direction, 2 HANDSHAKE IN, 3 the spare input, 4 the flag, 5 and 6 the CTS outputs' sense and 7 the LED's. Input
///   bit 0 is spare, grounded at the input selector (U13, sheet 1), and reads 0. HANDSHAKE IN and the spare input
///   come straight from the parallel port's connector, so with nothing on it they read 1, as a TTL input left open
///   does (the model's reading). On sheet 1 the card's bit latch (U12) and input selector (U13) take only A12-A14,
///   so its bits 0-7 may repeat through the space its PLA (U7) gives them. U7's contents aren't given, and the model
///   doesn't repeat them: it answers the card's own bits at 0-7 and the 9902s' at <c>&gt;20</c>-<c>&gt;5F</c>, with
///   nothing from bit 8 to <c>&gt;1F</c> or from <c>&gt;60</c> (the model's reading).
///  </para>
///  <para>
///   The 4 KB DSR ROM answers in the lower half of the DSR space, <c>&gt;4000</c>-<c>&gt;4FFF</c> (§5.9), and the
///   parallel port in the upper half, any address from <c>&gt;5000</c>: a write latches its data and a read gives the
///   port's pins (§5.8), the latch as an output, and with nothing connected <c>&gt;FF</c> as an input (the model's
///   reading); a write latches it whatever the direction. The 9902s' interrupts are ORed onto INTA (§5.11), which
///   reaches the console as EXTINT. RESET clears the card's output bits, the DSR ROM's among them (§5.10.1), as it
///   clears their latch (U12, sheet 1); the 9902s have no reset pin, so RESET leaves them as they were.
///   <see cref="PowerOn"/>, the console's only reset, clears the card's bits and resets the 9902s, with DSCH clear,
///   and clears the parallel port's data latch (U10, which takes no RESET), the model's reading of their power-up
///   state.
///  </para>
/// </remarks>
public sealed class Ti99Rs232Card : Ti99PeripheralCard
{
    /// <summary>
    ///  The first card's CRU base (§5.10.1).
    /// </summary>
    public const ushort FirstCruBase = 0x1300;

    /// <summary>
    ///  A second card's CRU base (§5.10.2).
    /// </summary>
    public const ushort SecondCruBase = 0x1500;

    /// <summary>
    ///  The bytes of the DSR ROM (§5.9).
    /// </summary>
    public const int DsrRomSize = 0x1000;

    // The card's block bits: the 9902s at the base plus >40 and >80, 32 bits each.
    private const int FirstUartBit = 0x40 / 2;
    private const int SecondUartBit = 0x80 / 2;
    private const int UartBits = 32;

    private const ushort ParallelStart = 0x5000;

    private bool _input;
    private bool _strobe;
    private bool _spare;
    private bool _flag;
    private bool _firstClearToSend;
    private bool _secondClearToSend;
    private bool _led;
    private byte _parallelLatch;

    /// <summary>
    ///  Creates the card.
    /// </summary>
    /// <param name="dsrRom">The 4 KB DSR ROM.</param>
    /// <param name="second">Whether it is the second card, at CRU <c>&gt;1500</c>.</param>
    /// <exception cref="ArgumentException">The ROM is not 4 KB.</exception>
    public Ti99Rs232Card(ReadOnlyMemory<byte> dsrRom, bool second = false)
        : base(second ? SecondCruBase : FirstCruBase, CheckedRom(dsrRom))
    {
        string card = second ? "the second RS232 card" : "the RS232 card";
        string first = second ? "rs232-3" : "rs232-1";
        string other = second ? "rs232-4" : "rs232-2";
        int number = second ? 3 : 1;
        Ports =
        [
            new(first, $"RS232/{number}", $"TMS 9902 at CRU >{CruBase + 0x40:X4} on {card}"),
            new(other, $"RS232/{number + 1}", $"TMS 9902 at CRU >{CruBase + 0x80:X4} on {card}")
        ];
    }

    /// <inheritdoc/>
    public override Ti99MemoryArea DsrArea => Ti99MemoryArea.Rs232Dsr;

    /// <summary>
    ///  Gets the two serial ports, the 9902 at the base plus <c>&gt;40</c> first.
    /// </summary>
    public IReadOnlyList<Ti99SerialPort> Ports { get; }

    /// <summary>
    ///  Gets whether the LED is on (output bit 7).
    /// </summary>
    public bool IsLedOn => _led;

    /// <summary>
    ///  Gets the parallel port's data latch.
    /// </summary>
    public byte ParallelData => _parallelLatch;

    /// <summary>
    ///  Gets the parallel port's HANDSHAKE OUT (output bit 2).
    /// </summary>
    public bool ParallelStrobe => _strobe;

    /// <summary>
    ///  Gets the parallel port's spare output (output bit 3).
    /// </summary>
    public bool ParallelSpare => _spare;

    /// <summary>
    ///  Gets whether the parallel port is an input (output bit 1).
    /// </summary>
    public bool IsParallelInput => _input;

    /// <summary>
    ///  Gets whether INTA is active: either 9902's INT (§5.11).
    /// </summary>
    public override bool Interrupt => Ports[0].Uart.Interrupt || Ports[1].Uart.Interrupt;

    /// <inheritdoc/>
    public override byte? PeekMemory(ushort address)
    {
        if (IsDsrSelected && address >= ParallelStart && address < DsrStart + DsrSpace)
        {
            return _input ? (byte)0xFF : _parallelLatch;
        }

        return base.PeekMemory(address);
    }

    /// <inheritdoc/>
    public override MemoryKind KindAt(ushort address) =>
        IsDsrSelected && address is >= ParallelStart and < DsrStart + DsrSpace ? MemoryKind.Io : base.KindAt(address);

    /// <inheritdoc/>
    public override void WriteMemory(ushort address, byte value)
    {
        if (IsDsrSelected && address >= ParallelStart && address < DsrStart + DsrSpace)
        {
            _parallelLatch = value;
        }
    }

    /// <inheritdoc/>
    public override void Advance(long clocks)
    {
        Ports[0].Advance(clocks);
        Ports[1].Advance(clocks);
    }

    /// <inheritdoc/>
    public override void PowerOn()
    {
        base.PowerOn();
        _input = false;
        _strobe = false;
        _spare = false;
        _flag = false;
        _firstClearToSend = false;
        _secondClearToSend = false;
        _led = false;
        _parallelLatch = 0;
        Ports[0].PowerOn();
        Ports[1].PowerOn();
    }

    /// <inheritdoc/>
    protected override bool? ReadBlockBit(int bit) => bit switch
    {
        1 => _input,
        2 or 3 => true,
        4 => _flag,
        5 => _firstClearToSend,
        6 => _secondClearToSend,
        7 => _led,
        < 8 => false,
        >= FirstUartBit and < FirstUartBit + UartBits => Ports[0].Uart.ReadBit(bit - FirstUartBit),
        >= SecondUartBit and < SecondUartBit + UartBits => Ports[1].Uart.ReadBit(bit - SecondUartBit),
        _ => null
    };

    /// <inheritdoc/>
    protected override void WriteBlockBit(int bit, bool value)
    {
        switch (bit)
        {
            case 1:
                _input = value;
                break;
            case 2:
                _strobe = value;
                break;
            case 3:
                _spare = value;
                break;
            case 4:
                _flag = value;
                break;
            case 5:
                _firstClearToSend = value;
                break;
            case 6:
                _secondClearToSend = value;
                break;
            case 7:
                _led = value;
                break;
            case >= FirstUartBit and < FirstUartBit + UartBits:
                Ports[0].Uart.WriteBit(bit - FirstUartBit, value);
                break;
            case >= SecondUartBit and < SecondUartBit + UartBits:
                Ports[1].Uart.WriteBit(bit - SecondUartBit, value);
                break;
        }
    }

    private static ReadOnlyMemory<byte> CheckedRom(ReadOnlyMemory<byte> dsrRom) => dsrRom.Length == DsrRomSize
        ? dsrRom
        : throw new ArgumentException(
            $"The RS232 card's DSR ROM is {DsrRomSize} bytes, not {dsrRom.Length}.",
            nameof(dsrRom));
}
