// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Machines.Alto;

/// <summary>
///  The Alto II's Ethernet board: the hardware under the Ethernet task, a 16-word buffer, the transmitter and the
///  receiver of the 2.94 Mb/s Ethernet.
/// </summary>
/// <remarks>
///  <para>
///   From the <i>Alto Hardware Manual</i> (May 1979), section 7, and the board's schematics, drawing 216323
///   (<see cref="AltoEthernetProms"/> says where). The board runs on the processor's 170 ns clock, and a bit is two
///   clocks.
///  </para>
///  <para>
///   <b>Commands</b> (sheets 6-8 and 12). The emulator's <c>STARTF</c> sets OCMD from BUS[15] and ICMD from BUS[14]; only
///   a reset clears them. BUS[0] boots the machine, which <see cref="AltoMachine"/> does. <c>RSNF</c> gives the host
///   address, wired on the backplane, on BUS[8-15].
///  </para>
///  <para>
///   <b>Wakeups</b> (sheet 12). The task is awake while the board has a post (a command, data late, or the transmitter
///   or the receiver done), a collision, a countdown tick, or a data request. An input request needs two words in the
///   buffer, three while the Ethernet task is running, so the checksum word stays behind; an output request needs the
///   write latch empty and the buffer not full, until <c>EEFCT</c>. <c>EWFCT</c> arms the countdown, which the next
///   memory refresh wakeup (SWAKMRT) ticks; the tick ends when the task runs.
///  </para>
///  <para>
///   <b>The buffer</b> (sheets 10, 22 and 23). A word goes in through a write latch, which loads a processor cycle later,
///   or after the read in progress. A word that arrives with the latch full is lost, and sets the data late latch
///   (IDL). The buffer holds 15 words. On the board, a buffer read that meets a write also stops the processor for a
///   cycle (ESTOP, sheet 9); that cycle is left out, and the write waits here.
///  </para>
///  <para>
///   <b>The transmitter</b> (sheets 17 to 21) starts when the buffer is full or <c>EEFCT</c> has said that it holds all
///   of the packet, and there is no carrier. It sends a sync bit, 1, the words, high-order bit first, and then, when it
///   finds the buffer empty, the checksum. The phase encoder runs from its PROMs, a clock at a time. The bits it sends
///   are put together again as words, and the packet goes on the cable when its last bit has gone; a packet that a
///   reset or a collision cuts short isn't sent.
///  </para>
///  <para>
///   <b>The receiver</b> (sheets 9, 14 and 15) waits for silence, so it doesn't start in the middle of a packet, and
///   then shifts in bits. The sync bit marks a full word as it leaves the shift register, and goes round again. The
///   carrier is a 425 ns one-shot that each bit starts again; when it runs out, and the checksum is the only word left
///   in the buffer, the receiver is done. A carrier with less than a word is ignored.
///  </para>
///  <para>
///   The checksum is a 9401's with its select pins grounded (sheet 8), CRC-16 (x^16 + x^15 + x^2 + 1), from 0 and with
///   the sync bit included. A receiver's checksum over a packet and its checksum word is 0 when they are good.
///  </para>
///  <para>
///   The cable (<see cref="Ether"/>) carries whole packets, so its stations can't collide; <see cref="Collide"/> gives
///   the transceiver's collision signal, for tests.
///  </para>
/// </remarks>
public sealed class AltoEthernet
{
    /// <summary>
    ///  The destination of a boot packet, and the address <c>SIO</c> reads without a board.
    /// </summary>
    public const int BootHost = 0xFF;

    private const int CyclesPerBit = 2;

    // The carrier's one-shot, 425 ns: 2.5 cycles, rounded up.
    private const int CarrierCycles = 3;

    // How often the cable is asked for a packet, and the least silence before one: 64 cycles, 10.9 us.
    private const int PollCycles = 64;

    // F1 functions (section 7.3).
    private const int InputLookFunction = 0xB;
    private const int PostFunction = 0xC;
    private const int CountdownWakeupFunction = 0xD;

    // F2 functions.
    private const int OutputDataFunction = 0x8;
    private const int OutputStartFunction = 0x9;
    private const int ResetBranchFunction = 0xA;
    private const int EndOfTransmissionFunction = 0xB;
    private const int BranchFunction = 0xC;
    private const int CountdownBranchFunction = 0xD;
    private const int InputStartFunction = 0xE;

    // The bits that go into NEXT[6] and NEXT[7].
    private const int Next6 = 0x8;
    private const int Next7 = 0x4;

    private static readonly byte[] s_bitCount = AltoEthernetProms.BuildBitCount();
    private static readonly byte[] s_encoder = AltoEthernetProms.BuildEncoder();
    private static readonly byte[] s_wordCount = AltoEthernetProms.BuildWordCount();

    private readonly ushort[] _buffer = new ushort[16];
    private readonly List<ushort> _sentWords = [];

    private bool _taskActive;

    private bool _inputCommand;
    private bool _outputCommand;
    private bool _inputBusy;
    private bool _outputBusy;
    private bool _countdownArmed;
    private bool _countdownWake;

    // The buffer and its write latch.
    private int _read;
    private int _write;
    private ushort _latch;
    private bool _latchFull;
    private bool _writing;
    private bool _reading;
    private bool _dataLate;

    // The transmitter.
    private bool _endOfTransmission;
    private bool _outOn;
    private bool _outGo;
    private bool _outRegisterGo;
    private bool _checksumGo;
    private bool _outGone;
    private bool _load;
    private int _encoderState;
    private ushort _outShift;
    private int _sentBits;
    private int _sentShift;
    private bool _other;
    private bool _collision;

    // The receiver.
    private int _carrier;
    private bool _inOn;
    private bool _lostCarrier;
    private bool _messageInProgress;
    private bool _inGone;
    private int _inShift;

    // Both directions' checksum: one 9401.
    private int _checksum;

    // The packet passing on the cable, with its checksum.
    private ushort[]? _passing;
    private int _passingBit;
    private int _passingCycle;
    private int _silence;

    /// <summary>
    ///  Creates the board.
    /// </summary>
    /// <param name="hostAddress">The host address the backplane gives it, 1 to 254.</param>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  The address is 0, the broadcast address, or 255, the boot packets' one, or more.
    /// </exception>
    public AltoEthernet(int hostAddress)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(hostAddress, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(hostAddress, BootHost - 1);
        HostAddress = hostAddress;
    }

    /// <summary>
    ///  Gets the host address wired on the backplane.
    /// </summary>
    public int HostAddress { get; }

    /// <summary>
    ///  Gets or sets the cable, or <see langword="null"/> for a cable with no other station.
    /// </summary>
    public IAltoEther? Ether { get; set; }

    /// <summary>
    ///  Gets whether the transmitter is sending.
    /// </summary>
    public bool Transmitting => _outOn;

    /// <summary>
    ///  Gets whether the receiver is taking in a packet.
    /// </summary>
    public bool Receiving => _inOn && _carrier > 0;

    /// <summary>
    ///  Gets the Ethernet task's wakeup, bit 7.
    /// </summary>
    public ushort Wakeups =>
        (ushort)(Post || _collision || _countdownWake || InputRequest || OutputRequest ? 1 << AltoTasks.Ethernet : 0);

    /// <summary>
    ///  Gets the status byte <c>EPFCT</c> gates onto the bus, low true, with ones in its left byte.
    /// </summary>
    public ushort Status
    {
        get
        {
            int status = 0xFFFF;
            status ^= _inGone && !InShiftFull ? 0x0001 : 0;
            status ^= _outputCommand ? 0x0002 : 0;
            status ^= _inputCommand ? 0x0004 : 0;
            status ^= _checksum != 0 ? 0x0008 : 0;
            status ^= _collision ? 0x0010 : 0;
            status ^= _dataLate ? 0x0020 : 0;
            return (ushort)status;
        }
    }

    private bool Post => _dataLate || _outputCommand || _inputCommand || _outGone || _inGone;

    private int WordCount => s_wordCount[AltoEthernetProms.WordCountAddress(_read, _write)];

    private bool InputRequest =>
        _inputBusy && (WordCount & (_taskActive ? AltoEthernetProms.ThreeOrMore : AltoEthernetProms.TwoOrMore)) != 0;

    private bool OutputRequest =>
        _outputBusy && !_endOfTransmission && !_latchFull && (WordCount & AltoEthernetProms.NotFull) != 0;

    private bool InShiftFull => (_inShift & 0x10000) != 0;

    /// <summary>
    ///  Resets the board, as the machine's reset and <c>EPFCT</c> do. A packet passing on the cable goes on.
    /// </summary>
    public void Reset()
    {
        _inputCommand = false;
        _outputCommand = false;
        _inputBusy = false;
        _outputBusy = false;
        _countdownArmed = false;
        _countdownWake = false;

        _read = 0;
        _write = 0;
        _latchFull = false;
        _writing = false;
        _reading = false;
        _dataLate = false;

        _endOfTransmission = false;
        _outOn = false;
        _outGone = false;
        _load = false;
        _other = false;
        _collision = false;
        StopEncoder();

        _inOn = false;
        _inGone = false;
        ClearReceiver();
    }

    /// <summary>
    ///  Signals a collision, as the transceiver does when what it hears isn't what the board sends. It counts only while
    ///  the transmitter is sending.
    /// </summary>
    public void Collide() => _other |= _outOn;

    /// <summary>
    ///  Notes the task whose instruction this cycle runs.
    /// </summary>
    /// <param name="task">The task.</param>
    public void BeginCycle(int task) => _taskActive = task == AltoTasks.Ethernet;

    /// <summary>
    ///  Runs the board for the rest of a processor cycle, after its instruction.
    /// </summary>
    /// <param name="refreshWakeup">
    ///  Whether the memory refresh task's wakeup pulse, SWAKMRT, comes in this cycle.
    /// </param>
    public void EndCycle(bool refreshWakeup)
    {
        ClockCable();

        if (_countdownArmed || _countdownWake)
        {
            ClockCountdown(refreshWakeup);
        }

        // The packet's words go by whether or not the receiver is on.
        if (_inputBusy)
        {
            ClockReceiver();
        }

        if (_latchFull || _reading)
        {
            ClockBuffer();
        }

        if (_outputBusy)
        {
            ClockTransmitter();
        }
    }

    /// <summary>
    ///  Gets the bus as the board drives it.
    /// </summary>
    /// <param name="functions">The instruction's task and functions.</param>
    /// <returns>
    ///  The host address for the emulator's <c>RSNF</c>; the buffer's word for <c>EIDFCT</c> and <c>EILFCT</c>, and the
    ///  status for <c>EPFCT</c>; otherwise all ones.
    /// </returns>
    public ushort ReadBus(in AltoTaskFunctions functions)
    {
        if (functions.Task == AltoTasks.Emulator)
        {
            return functions.Function1 == AltoFunction1.ReadHostNumber ? (ushort)(0xFF00 | HostAddress) : (ushort)0xFFFF;
        }

        int bus = 0xFFFF;
        if (ReadsBuffer(functions))
        {
            bus &= _buffer[_read];
        }

        if (functions.Function1 == PostFunction)
        {
            bus &= Status;
        }

        return (ushort)bus;
    }

    /// <summary>
    ///  Gets the bits the Ethernet task's branch functions OR into NEXT.
    /// </summary>
    /// <param name="functions">The instruction's task and functions.</param>
    /// <returns>The bits.</returns>
    public int NextModifier(in AltoTaskFunctions functions) => functions.Function2 switch
    {
        ResetBranchFunction => (_inputCommand ? Next6 : 0) | (_outputCommand ? Next7 : 0),
        BranchFunction => (_collision ? Next6 : 0) | (Post ? Next7 : 0),
        CountdownBranchFunction => (WordCount & AltoEthernetProms.NotEmpty) != 0 ? Next7 : 0,
        _ => 0,
    };

    /// <summary>
    ///  Carries out an instruction's functions at its end.
    /// </summary>
    /// <param name="functions">The instruction's task and functions.</param>
    /// <param name="bus">The bus.</param>
    public void Execute(in AltoTaskFunctions functions, ushort bus)
    {
        if (functions.Task == AltoTasks.Emulator)
        {
            if (functions.Function1 == AltoFunction1.StartFunction)
            {
                _outputCommand |= (bus & 1) != 0;
                _inputCommand |= (bus & 2) != 0;
            }

            return;
        }

        // The sheet 10 multiplexer gives the buffer's read side to the processor only while the receiver is on.
        if (_inputBusy && ReadsBuffer(functions))
        {
            _reading = true;
            if (functions.BusSource == AltoBusSource.TaskSpecific4)
            {
                _read = (_read + 1) & 15;
            }
        }

        switch (functions.Function2)
        {
            case OutputDataFunction when !_inputBusy:
                _latch = bus;
                _latchFull = _outputBusy;
                break;
            case OutputStartFunction:
                _outputBusy = true;
                break;
            case EndOfTransmissionFunction:
                _endOfTransmission = true;
                break;
            case InputStartFunction:
                _inputBusy = true;
                break;
        }

        switch (functions.Function1)
        {
            case CountdownWakeupFunction:
                _countdownArmed = true;
                break;
            case PostFunction:
                Reset();
                break;
        }
    }

    private static bool ReadsBuffer(in AltoTaskFunctions functions) =>
        functions.BusSource == AltoBusSource.TaskSpecific4 || functions.Function1 == InputLookFunction;

    // The 9401: the bit and the register's high-order bit feed CRC-16's polynomial back.
    private static int NextChecksum(int checksum, int bit) =>
        ((checksum << 1) & 0xFFFF) ^ (((checksum >> 15) ^ bit) != 0 ? 0x8005 : 0);

    private static ushort Checksum(ReadOnlySpan<ushort> packet)
    {
        int checksum = NextChecksum(0, 1);
        foreach (ushort word in packet)
        {
            for (int bit = 15; bit >= 0; bit--)
            {
                checksum = NextChecksum(checksum, (word >> bit) & 1);
            }
        }

        return (ushort)checksum;
    }

    // The packet on the cable: a bit every two cycles, the sync bit first.
    private void ClockCable()
    {
        if (_carrier > 0 && --_carrier == 0)
        {
            _lostCarrier |= _inOn;
        }

        if (_passing is not { } packet)
        {
            if (Ether is null || _outOn || _carrier > 0)
            {
                _silence = 0;
            }
            else if (++_silence >= PollCycles)
            {
                _silence = 0;
                if (Ether.Receive() is { } received)
                {
                    _passing = [.. received, Checksum(received)];
                    _passingBit = 0;
                    _passingCycle = 0;
                }
            }

            return;
        }

        if (++_passingCycle < CyclesPerBit)
        {
            return;
        }

        _passingCycle = 0;
        int data = _passingBit - 1;
        int bit = data < 0 ? 1 : (packet[data >> 4] >> (15 - (data & 15))) & 1;
        _carrier = CarrierCycles;

        // Sheet 9: losing the carrier holds the receiver's clock off until the receiver is ready for another packet.
        if (_inOn && !_lostCarrier)
        {
            ReceiveBit(bit);
        }

        if (++_passingBit > packet.Length * 16)
        {
            _passing = null;
        }
    }

    // Sheet 19: 51's two flip-flops.
    private void ClockCountdown(bool refreshWakeup)
    {
        bool tick = _countdownArmed && refreshWakeup;
        _countdownArmed &= !_countdownWake;
        _countdownWake = _countdownWake ? !_taskActive : tick;
    }

    private void ClockReceiver()
    {
        if (!_inOn)
        {
            _inOn = _carrier == 0;
        }
        else if (_lostCarrier && !_messageInProgress)
        {
            _inOn = false;
            ClearReceiver();
        }
        else if (_lostCarrier && !_writing)
        {
            _inGone |= (WordCount & AltoEthernetProms.TwoOrMore) == 0;
        }
    }

    // The shift register's bit 16 is the sync bit past a full word; the next bit starts it round again.
    private void ReceiveBit(int bit)
    {
        _checksum = NextChecksum(_checksum, bit);
        _inShift = InShiftFull ? 2 | bit : (_inShift << 1) | bit;
        if (InShiftFull)
        {
            _messageInProgress = true;
            if (_latchFull)
            {
                // The latch keeps the word it has (sheets 10 and 23), and this one is lost.
                _dataLate = true;
            }
            else
            {
                _latch = (ushort)_inShift;
                _latchFull = true;
            }
        }
    }

    // Sheet 10: the latch's word is written in the cycle after it is seen, unless the buffer is being read.
    private void ClockBuffer()
    {
        bool reading = _reading || (_outputBusy && _load);
        _reading = false;
        if (_writing)
        {
            if (!reading)
            {
                _buffer[_write] = _latch;
                _write = (_write + 1) & 15;
                _latchFull = false;
                _writing = false;
            }
        }
        else
        {
            _writing = _latchFull && (WordCount & AltoEthernetProms.NotFull) != 0;
        }
    }

    // Sheets 17 to 19 and 21, a transmit clock.
    private void ClockTransmitter()
    {
        _collision |= _other;
        if (!_outOn && _outGo && (_encoderState & AltoEthernetProms.EncoderClock) == 0)
        {
            Sent();
            StopEncoder();
        }

        bool empty = (WordCount & AltoEthernetProms.NotEmpty) == 0;
        bool full = (WordCount & AltoEthernetProms.NotFull) == 0;
        bool load = _load;

        // 17's 74174, whose outputs go back to the PROMs' address lines: XDATA and XCLOCK, and the bit count.
        int outputBit = !_outRegisterGo ? 1 : _checksumGo ? _checksum >> 15 : _outShift >> 15;
        bool clock = (_encoderState & AltoEthernetProms.EncoderClock) != 0;
        int address = (_encoderState & 0xF0) | (outputBit << 2);
        address |= _outGo ? 1 : 0;
        address |= (_encoderState & AltoEthernetProms.EncoderData) != 0 ? 2 : 0;
        address |= clock ? 8 : 0;
        int outputs = s_encoder[address];
        int next = outputs & (AltoEthernetProms.EncoderData | AltoEthernetProms.EncoderClock);
        _encoderState = (s_bitCount[address] << 4) | next;
        _load = (outputs & AltoEthernetProms.EncoderLoadNot) == 0;

        if (!clock && (outputs & AltoEthernetProms.EncoderClock) != 0)
        {
            SendBit(outputBit);
        }

        _outRegisterGo = _outGo;
        _outGo |= _outOn;
        if (_outOn)
        {
            if (_checksumGo && load)
            {
                _outOn = false;
                _outGone = true;
            }
        }
        else
        {
            _outOn = !_outGone && (_endOfTransmission || full) && _carrier == 0 && _passing is null;
        }

        _checksumGo |= load && empty;
        if (load)
        {
            _read = (_read + 1) & 15;
        }

        if (_load)
        {
            _outShift = _buffer[_read];
        }
    }

    // A bit on the cable, as XCLOCK rises: it goes into the checksum, or the checksum moves up.
    private void SendBit(int bit)
    {
        _carrier = CarrierCycles;
        _checksum = _checksumGo ? (_checksum << 1) & 0xFFFF : NextChecksum(_checksum, bit);
        _outShift <<= 1;
        _sentShift = (_sentShift << 1) | bit;
        if ((_sentBits & 15) == 0 && _sentBits > 0)
        {
            _sentWords.Add((ushort)_sentShift);
        }

        _sentBits++;
    }

    // The packet has gone: all of it but its checksum word goes to the other stations.
    private void Sent()
    {
        if (_sentWords.Count > 1 && !_collision)
        {
            Ether?.Send(_sentWords.ToArray().AsSpan(0, _sentWords.Count - 1));
        }
    }

    private void StopEncoder()
    {
        _outGo = false;
        _outRegisterGo = false;
        _checksumGo = false;
        _encoderState = 0;
        _sentWords.Clear();
        _sentBits = 0;
        _sentShift = 0;
    }

    private void ClearReceiver()
    {
        _lostCarrier = false;
        _messageInProgress = false;
        _inShift = 0;
        _checksum = 0;
    }
}
