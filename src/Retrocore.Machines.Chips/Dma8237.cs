// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  An Intel 8237A DMA controller: four channels, each with an address and a count, that take the bus from the processor
///  to move bytes between devices and memory.
/// </summary>
/// <remarks>
///  <para>
///   The board clocks the chip, gives it the requests and the bus, and moves the bytes. When <see cref="Clock"/> leaves
///   the chip in <see cref="Dma8237State.S4"/> it makes the transfer that <see cref="Transfer"/> names, at
///   <see cref="Address"/>, with the device on <see cref="AcknowledgedChannel"/>; a transfer from memory to memory reads
///   into <see cref="Temporary"/> in <see cref="Dma8237State.S14"/> and writes it in <see cref="Dma8237State.S24"/>. The
///   chip has 16 address lines, so the board adds the others.
///  </para>
///  <para>
///   Registers: 0 to 7 are each channel's address and then its count, a byte at a time in the order an internal
///   flip-flop gives, the low one first. A write reaches the base register too, from which autoinitialization reloads
///   the channel. Reading 8 gives the status and <c>$0D</c> the temporary register. Writing 8 sets the command, 9 one
///   channel's software request, <c>$0A</c> one channel's mask, <c>$0B</c> one channel's mode, <c>$0C</c> clears the
///   flip-flop, <c>$0D</c> resets the chip, <c>$0E</c> clears all the masks and <c>$0F</c> writes all four.
///  </para>
///  <para>
///   All this is from the data sheet in Intel's <i>Microprocessors and Peripherals Handbook</i> (1983), pages 2-88 to
///   2-102, the clocks from figures 11 to 14. A channel ends when its count goes from 0 to <c>$FFFF</c>, after one more
///   transfer than the number written. Four things are readings of it, where it is silent: the status shows a request
///   that is masked, a request that goes away before the bus comes gives the bus back, a memory-to-memory transfer's end
///   reloads channel 0 as well if that autoinitializes, and an unassigned register reads as <c>$FF</c>.
///  </para>
/// </remarks>
public sealed class Dma8237
{
    /// <summary>
    ///  The channels.
    /// </summary>
    public const int ChannelCount = 4;

    private const byte MemoryToMemory = 0x01;
    private const byte HoldSource = 0x02;
    private const byte Disabled = 0x04;
    private const byte Compressed = 0x08;
    private const byte Rotating = 0x10;
    private const byte RequestActiveLow = 0x40;
    private const byte AcknowledgeActiveHigh = 0x80;

    private const int Autoinitialize = 0x10;
    private const int Decrement = 0x20;

    private const int DemandMode = 0;
    private const int SingleMode = 1;
    private const int BlockMode = 2;
    private const int CascadeMode = 3;

    private readonly ushort[] _baseAddress = new ushort[ChannelCount];
    private readonly ushort[] _baseCount = new ushort[ChannelCount];
    private readonly ushort[] _address = new ushort[ChannelCount];
    private readonly ushort[] _count = new ushort[ChannelCount];
    private readonly byte[] _mode = new byte[ChannelCount];

    // The DREQ pins' levels, and the registers with a bit for each channel.
    private int _requestPins;
    private int _idlePins;
    private int _softwareRequests;
    private int _blockModes;
    private int _masks = 0x0F;
    private int _terminalCounts;

    private byte _command;
    private bool _highByte;

    // The highest channel in rotating priority: the one after the last served.
    private int _first;
    private int _channel;

    // The state the next clock runs, and whether SI has sampled a request, so that it raises HRQ in its next clock.
    private Dma8237State _next;
    private bool _isRequestSampled;

    // Whether something has pulled EOP low since the service began.
    private bool _isEnding;

    /// <summary>
    ///  Gets the state that the last clock ran.
    /// </summary>
    public Dma8237State State { get; private set; }

    /// <summary>
    ///  Gets whether the next clock would leave the idle state and all outputs unchanged.
    /// </summary>
    public bool IsIdle => State == Dma8237State.SI && _next == Dma8237State.SI && !_isRequestSampled && Requests == 0;

    /// <summary>
    ///  Gets whether the PC board can skip this clock, remembering the pins the last idle check saw.
    /// </summary>
    /// <returns>Whether a clock leaves the controller unchanged.</returns>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    internal bool IsIdleForPc()
    {
        // Pin changes alone cannot make the cached answer wrong once the pins return to the same levels.
        // A clock that advances the chip or a command write invalidates it even if the pins did not change.
        if (_idlePins == _requestPins) { return true; }
        if (!IsIdle) { return false; }
        _idlePins = _requestPins;
        return true;
    }

    /// <summary>
    ///  Gets whether the chip asks for the bus (HRQ).
    /// </summary>
    public bool HoldRequest { get; private set; }

    /// <summary>
    ///  Gets or sets whether the processor has given up the bus (HLDA).
    /// </summary>
    public bool HoldAcknowledge { get; set; }

    /// <summary>
    ///  Gets or sets whether memory and the device are ready to end the transfer (READY).
    /// </summary>
    public bool Ready { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether something other than the chip pulls EOP low. A clock of it in a transfer ends the service
    ///  with that transfer.
    /// </summary>
    public bool ExternalEndOfProcess { get; set; }

    /// <summary>
    ///  Gets whether the chip pulls EOP low: this is the last transfer of the channel's count.
    /// </summary>
    public bool EndOfProcess { get; private set; }

    /// <summary>
    ///  Gets whether the chip drives the address bus (AEN).
    /// </summary>
    public bool AddressEnable => State is not (Dma8237State.SI or Dma8237State.S0 or Dma8237State.Cascade);

    /// <summary>
    ///  Gets the address the chip puts out, its high byte that of the latch it loads in S1.
    /// </summary>
    public ushort Address { get; private set; }

    /// <summary>
    ///  Gets the transfer in progress.
    /// </summary>
    public Dma8237Transfer Transfer { get; private set; }

    /// <summary>
    ///  Gets the channel whose request is acknowledged, or -1. A transfer from memory to memory acknowledges none.
    /// </summary>
    public int AcknowledgedChannel { get; private set; } = -1;

    /// <summary>
    ///  Gets or sets the temporary register, which holds a byte on its way from memory to memory.
    /// </summary>
    public byte Temporary { get; set; }

    /// <summary>
    ///  Gets the level of a DACK pin, which the command register makes active low or high.
    /// </summary>
    /// <param name="channel">The channel, 0-3.</param>
    /// <returns>Whether the pin is high.</returns>
    public bool Acknowledge(int channel)
    {
        ThrowIfNoChannel(channel);
        return (channel == AcknowledgedChannel) == ((_command & AcknowledgeActiveHigh) != 0);
    }

    /// <summary>
    ///  Sets the level of a DREQ pin, which the command register makes active high or low.
    /// </summary>
    /// <param name="channel">The channel, 0-3.</param>
    /// <param name="level">Whether the pin is high.</param>
    public void SetRequest(int channel, bool level)
    {
        ThrowIfNoChannel(channel);
        int bit = 1 << channel;
        _requestPins = level ? _requestPins | bit : _requestPins & ~bit;
    }

    /// <summary>
    ///  Does what the RESET pin and the master clear command do: clears the command, status, request and temporary
    ///  registers and the flip-flop, masks every channel and gives up the bus.
    /// </summary>
    public void Reset()
    {
        _command = 0;
        _terminalCounts = 0;
        _softwareRequests = 0;
        _masks = 0x0F;
        _highByte = false;
        _first = 0;
        Temporary = 0;
        _next = Dma8237State.SI;
        State = Dma8237State.SI;
        _isRequestSampled = false;
        _isEnding = false;
        HoldRequest = false;
        EndOfProcess = false;
        Transfer = Dma8237Transfer.None;
        AcknowledgedChannel = -1;
        _idlePins = _requestPins;
    }

    /// <summary>
    ///  Reads a register. A byte of an address or count moves the flip-flop on, and the status clears its terminal
    ///  counts.
    /// </summary>
    /// <param name="register">The register; only its low four bits count.</param>
    /// <returns>The byte.</returns>
    public byte Read(int register)
    {
        byte value = Peek(register);
        register &= 0x0F;
        if (register < 8)
        {
            _highByte = !_highByte;
        }
        else if (register == 8)
        {
            _terminalCounts = 0;
        }

        return value;
    }

    /// <summary>
    ///  Gets what <see cref="Read"/> would read, without its effects.
    /// </summary>
    /// <param name="register">The register; only its low four bits count.</param>
    /// <returns>The byte.</returns>
    public byte Peek(int register)
    {
        register &= 0x0F;
        if (register < 8)
        {
            int word = (register & 1) == 0 ? _address[register >> 1] : _count[register >> 1];
            return (byte)(_highByte ? word >> 8 : word);
        }

        return register switch
        {
            8 => (byte)(_terminalCounts | ((ActivePins | _softwareRequests) << 4)),
            0x0D => Temporary,
            _ => 0xFF
        };
    }

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">The register; only its low four bits count.</param>
    /// <param name="value">The byte.</param>
    public void Write(int register, byte value)
    {
        register &= 0x0F;
        if (register < 8)
        {
            int written = register >> 1;
            bool isAddress = (register & 1) == 0;
            SetByte(ref (isAddress ? _baseAddress : _baseCount)[written], value);
            SetByte(ref (isAddress ? _address : _count)[written], value);
            _highByte = !_highByte;
            return;
        }

        _idlePins = -1;
        int channel = value & 3;
        switch (register)
        {
            case 8:
                _command = value;
                break;
            case 9:
                _softwareRequests = WithBit(_softwareRequests, channel, (value & 4) != 0);
                break;
            case 0x0A:
                _masks = WithBit(_masks, channel, (value & 4) != 0);
                break;
            case 0x0B:
                _mode[channel] = value;
                _blockModes = WithBit(_blockModes, channel, ModeOf(channel) == BlockMode);
                break;
            case 0x0C:
                _highByte = false;
                break;
            case 0x0D:
                Reset();
                break;
            case 0x0E:
                _masks = 0;
                break;
            case 0x0F:
                _masks = value & 0x0F;
                break;
        }
    }

    /// <summary>
    ///  Runs one clock, with the inputs as they are and the outputs as they stand at its end.
    /// </summary>
    public void Clock()
    {
        if (IsIdle) { return; }
        _idlePins = -1;
        State = _next;
        EndOfProcess = false;
        _isEnding |= ExternalEndOfProcess && AddressEnable;
        switch (State)
        {
            case Dma8237State.SI:
                AcknowledgedChannel = -1;
                Transfer = Dma8237Transfer.None;
                bool isRequested = Requests != 0;
                HoldRequest = _isRequestSampled && isRequested;
                _next = HoldRequest ? Dma8237State.S0 : Dma8237State.SI;
                _isRequestSampled = isRequested && !HoldRequest;
                break;
            case Dma8237State.S0:
                WaitForBus();
                break;
            case Dma8237State.S1:
                Begin(TransferOf(_channel), _channel);
                _next = Dma8237State.S2;
                break;
            case Dma8237State.S2:
                // Later transfers of a service come here without S1.
                Begin(TransferOf(_channel), _channel);
                AcknowledgedChannel = _channel;
                _next = IsCompressed ? ReadyOr(Dma8237State.S4) : Dma8237State.S3;
                break;
            case Dma8237State.S3:
                _next = ReadyOr(Dma8237State.S4);
                break;
            case Dma8237State.SW:
                _next = ReadyOr(Transfer switch
                {
                    Dma8237Transfer.MemoryRead => Dma8237State.S14,
                    Dma8237Transfer.MemoryWrite => Dma8237State.S24,
                    _ => Dma8237State.S4
                });

                break;
            case Dma8237State.S4:
                EndTransfer();
                break;
            case Dma8237State.S11:
                Begin(Dma8237Transfer.MemoryRead, channel: 0);
                _next = Dma8237State.S12;
                break;
            case Dma8237State.S12:
                _next = Dma8237State.S13;
                break;
            case Dma8237State.S13:
                _next = ReadyOr(Dma8237State.S14);
                break;
            case Dma8237State.S14:
                if ((_command & HoldSource) == 0) { StepAddress(channel: 0); }
                _next = Dma8237State.S21;
                break;
            case Dma8237State.S21:
                Begin(Dma8237Transfer.MemoryWrite, channel: 1);
                _next = Dma8237State.S22;
                break;
            case Dma8237State.S22:
                _next = Dma8237State.S23;
                break;
            case Dma8237State.S23:
                _next = ReadyOr(Dma8237State.S24);
                break;
            case Dma8237State.S24:
                EndMemoryTransfer();
                break;
            case Dma8237State.Cascade:
                AcknowledgedChannel = _channel;
                if ((ActivePins & (1 << _channel)) == 0) { Release(); }
                break;
        }
    }

    // The bit means nothing while memory-to-memory transfers are enabled.
    private bool IsCompressed => (_command & (Compressed | MemoryToMemory)) == Compressed;

    private int ActivePins => (_command & RequestActiveLow) == 0 ? _requestPins : ~_requestPins & 0x0F;

    // The channels to serve: a pin's request that isn't masked, or the program's to a channel in block mode.
    private int Requests => (_command & Disabled) != 0 ? 0 : (ActivePins & ~_masks) | (_softwareRequests & _blockModes);

    private int ModeOf(int channel) => _mode[channel] >> 6;

    private Dma8237Transfer TransferOf(int channel) => (_mode[channel] >> 2 & 3) switch
    {
        1 => Dma8237Transfer.DeviceToMemory,
        2 => Dma8237Transfer.MemoryToDevice,

        // 0 is verify. 3 is illegal, and what the chip does with it is not in the data sheet.
        _ => Dma8237Transfer.Verify
    };

    private Dma8237State ReadyOr(Dma8237State next) => Ready ? next : Dma8237State.SW;

    private void WaitForBus()
    {
        int requests = Requests;
        if (requests == 0)
        {
            Release();
            return;
        }

        if (!HoldAcknowledge) { return; }
        _channel = (_command & Rotating) == 0 ? 0 : _first;
        while ((requests & (1 << _channel)) == 0) { _channel = (_channel + 1) % ChannelCount; }

        if (_channel == 0 && (_command & MemoryToMemory) != 0)
        {
            _next = Dma8237State.S11;
            return;
        }

        _next = ModeOf(_channel) == CascadeMode ? Dma8237State.Cascade : Dma8237State.S1;
    }

    private void Begin(Dma8237Transfer transfer, int channel)
    {
        Transfer = transfer;
        Address = _address[channel];
    }

    private void EndTransfer()
    {
        ushort address = _address[_channel];
        StepAddress(_channel);
        if (Count(_channel))
        {
            End(_channel);
            Release();
            return;
        }

        bool continues = ModeOf(_channel) switch
        {
            BlockMode => true,
            DemandMode => (ActivePins & (1 << _channel)) != 0,
            _ => false
        };

        if (!continues)
        {
            Release();
            return;
        }

        // The latch holds the address's high byte until that changes.
        _next = (address ^ _address[_channel]) > 0xFF ? Dma8237State.S1 : Dma8237State.S2;
    }

    private void EndMemoryTransfer()
    {
        StepAddress(channel: 1);
        if (!Count(channel: 1))
        {
            _next = Dma8237State.S11;
            return;
        }

        End(channel: 1);
        _softwareRequests &= ~1;
        Reload(channel: 0);
        Release();
    }

    private void StepAddress(int channel) => _address[channel] += (ushort)((_mode[channel] & Decrement) == 0 ? 1 : 0xFFFF);

    // Counts a transfer, and gives whether it is the last.
    private bool Count(int channel)
    {
        EndOfProcess = _count[channel] == 0;
        _count[channel]--;
        return EndOfProcess || _isEnding;
    }

    private void End(int channel)
    {
        int bit = 1 << channel;
        _terminalCounts |= bit;
        _softwareRequests &= ~bit;
        if (!Reload(channel)) { _masks |= bit; }
    }

    private bool Reload(int channel)
    {
        if ((_mode[channel] & Autoinitialize) == 0) { return false; }
        _address[channel] = _baseAddress[channel];
        _count[channel] = _baseCount[channel];
        return true;
    }

    // Ends the service, whose channel becomes the lowest in rotating priority.
    private void Release()
    {
        if (State != Dma8237State.S0) { _first = (_channel + 1) % ChannelCount; }
        HoldRequest = false;
        _isEnding = false;
        _next = Dma8237State.SI;
    }

    private void SetByte(ref ushort word, byte value) =>
        word = (ushort)(_highByte ? (word & 0x00FF) | (value << 8) : (word & 0xFF00) | value);

    private static void ThrowIfNoChannel(int channel)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(channel);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(channel, ChannelCount);
    }

    private static int WithBit(int bits, int index, bool value) => value ? bits | (1 << index) : bits & ~(1 << index);
}
