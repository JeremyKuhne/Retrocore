// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Zilog Z8530 Serial Communications Controller: two channels, A and B, each with a control port and a data port.
///  A character the transmitter sends goes to <see cref="Transmitted"/>, and the receiver gets what a channel in local
///  loopback sends or, otherwise, what its line delivers (<see cref="ReceiveFromLine"/>).
/// </summary>
/// <remarks>
///  <para>
///   A channel's control port reaches its registers through WR0: a write to WR0 sets the register pointer in bits 0-2,
///   and command 1 (bits 3-5 <c>001</c>) adds 8 to it. The next access to the control port reads or writes the register
///   the pointer selects and returns the pointer to 0. WR2 and WR9 are shared by both channels; a read of RR2 on
///   channel A gives WR2's vector, and on channel B the vector with the highest priority interrupt pending in bits 1-3,
///   or in bits 4-6 the other way about with WR9 bit 4 set (Zilog's SCC Technical Manual, table 4-2 and section 7.2.3).
///   RR3 on channel A reads the interrupt pending bits (channel B's external/status, transmit and receive in
///   bits 0-2, channel A's in bits 3-5), and 0 on channel B. RR8 and WR8 are the data port's receive and transmit
///   buffers, RR12 and RR13 read the time constant in WR12 and WR13, and RR15 reads WR15 with its unused bits 0 and 2
///   clear; RR4-RR7 and RR9-RR11 and RR14 read as RR0-RR3, RR13, RR10 and RR15 do on the NMOS part. WR0's commands 2
///   (reset external/status interrupts), 3 (send abort), 4 (enable the interrupt on the next received character), 5
///   (reset the transmit interrupt pending) and 6 (error reset) are kept, and in SDLC mode the reset of the transmit
///   checksum and of the underrun latch; the others, and the reset of the receive checksum, do nothing.
///  </para>
///  <para>
///   Time runs in the host's ticks (<see cref="RunTo"/>). A character takes its bits' time at the transmit clock: a
///   start bit, 5-8 data bits (WR5 bits 5-6), the parity bit (WR4 bit 0) and 1, 1.5 or 2 stop bits (WR4 bits 2-3; in
///   the synchronous modes, the data and parity bits alone), each bit 1, 16, 32 or 64 clocks (WR4 bits 6-7). The
///   transmit clock (WR11 bits 3-4) is the RTxC pin, or the baud rate generator, enabled by WR14 bit 0, from PCLK or
///   RTxC (WR14 bit 1), whose output turns every <c>TC + 2</c> of its source's clocks (WR12 and WR13), a clock every
///   <c>2 * (TC + 2)</c>. A clock the chip is given no rate for (the TRxC pin, the DPLL) sends a character at once,
///   but nothing in SDLC mode.
///  </para>
///  <para>
///   A character written to the data port with the transmitter enabled (WR5 bit 3) moves at once to the transmit shift
///   register if it is idle and may send (see the modem inputs below), leaving the buffer empty; otherwise it waits in
///   the buffer, which then reads full (RR0 bit 2 clear), until the character being sent ends. Each character goes to
///   <see cref="Transmitted"/> as its own last bit leaves. All sent (RR1 bit 0) is clear while a character is being
///   sent. In local loopback (WR14 bit 4), a character arrives in the channel's receiver, if it is enabled (WR3 bit 0),
///   as it ends; otherwise, while it is enabled, characters arrive from the line (<see cref="ReceiveFromLine"/>). The
///   receiver holds three, and a fourth overruns (RR1 bit 5), replacing the last. Receive character available (RR0 bit
///   0) is set while the receiver holds one.
///  </para>
///  <para>
///   Interrupts: the transmit interrupt is pending (WR1 bit 1) when the buffer empties; the receive interrupt (WR1 bits
///   3-4) on every character (mode 2), on the first after command 4 or after WR1 enters mode 1, or only on special
///   conditions (mode 3), and on an overrun in any of them, until the receiver is emptied; the external/status
///   interrupt (WR1 bit 0) on the baud rate generator's zero count, when WR15 bit 1 enables it, which latches RR0's
///   zero count bit (1) until command 2. A new time constant restarts the generator's count, where the chip loads it
///   at the next zero count.
///   <see cref="InterruptRequest"/> is set while any is pending and WR9's master interrupt enable (bit 3) is set. An
///   interrupt acknowledge only gives the vector (<see cref="InterruptVector"/>), and the daisy chain isn't modeled:
///   the Lisa and the Macintosh autovector the controller's interrupt.
///   The modem inputs DCD and CTS (<see cref="SetModemInputs"/>) read in RR0 bits 3 and 5, set while asserted. While
///   WR1 enables external/status interrupts (bit 0), a change of one WR15 enables (bits 3 and 5) sets the interrupt, as
///   the generator's zero count does, and either latches the bits WR15 enables, which read as latched until command 2
///   while the others follow their pins; an enabled input that differs from its latched state interrupts again at
///   command 2, and a zero count that comes meanwhile latches RR0's zero count bit. With auto enables (WR3 bit 5), the
///   transmitter starts a character only while CTS is asserted, holding it in the buffer until then, and the receiver
///   takes characters from its line only while DCD is asserted; local loopback ignores both. The outputs DTR and RTS
///   are WR5's bits 7 and 1 (<see cref="DataTerminalReady"/>, <see cref="RequestToSend"/>); with auto enables in
///   the asynchronous modes, clearing the RTS bit leaves the pin asserted until all is sent. SYNC reads 0 except in
///   SDLC mode. All sent (RR1 bit 0) is clear while a character waits in the buffer, too. A transmitter that is
///   disabled holds what is in its buffer until it is enabled again. The W/REQ output is modeled as a request (<see
///   cref="Requests"/>), but not as a wait, which would hold up the processor's access.
///  </para>
///  <para>
///   In SDLC mode (WR4 bits 2-5 <c>1000</c>) the line carries flags, bytes and ones, each as a whole (<see
///   cref="SdlcTransmitted"/>, <see cref="ReceiveSdlc"/>), with the time that the zeros put into a frame take. The
///   enabled transmitter sends flags, or ones (WR10 bit 3), between frames; when a frame's data ends and the underrun
///   latch (RR0 bit 6) was reset, it sends the checksum, if it is enabled (WR5 bit 0), and a flag, or an abort (WR10
///   bit 2). The receiver hunts (RR0 bit 4) until a flag, takes the frames for its address or for all (WR3 bits 1 and
///   2) with their checksums, the last byte with RR1's end of frame and CRC error bits, and hunts again after an abort
///   (RR0 bit 7). The underrun, the hunt and the abort interrupt as the modem inputs do, but for the end of an
///   underrun, and an abort that comes or ends while another interrupt is pending has its own after that. The checksum
///   is always SDLC's (WR5 bit 2 clear); loop mode, residues, characters of fewer than 8 bits but for their time (WR3
///   and WR5), and the receiver's hold on a frame's last character until command 6, in interrupt modes 1 and 3, aren't
///   modeled, nor are the monosync and bisync modes. The phase-locked loop (WR14 bits 5-7) only counts as on or off,
///   for the receiver's clock (WR11 bits 5-6), and, in the FM codes, for RR10's missing clocks (<see
///   cref="LoseClock"/>).
///  </para>
///  <para>
///   The reset values are MAME's (<c>z80scc.cpp</c>, which takes them from the SCC user's manual) but for WR3's and
///   the hardware reset's WR9 and WR14, where MAME keeps WR9's bits 2-5 and sets WR14 to <c>$30</c>, loopback on: RR0
///   <c>$44</c> (transmit buffer empty, transmit underrun), RR1 <c>$07</c> (all sent, residue code 3), and after a
///   hardware reset WR14 <c>$20</c>, local loopback off, and WR9 <c>$C0</c> with its bits 0-1 kept; a reset clears
///   WR3's receiver enable and keeps its other bits, as the manual's table gives it, where MAME keeps the enable
///   alone. WR9's reset command bits 6-7 reset channel B (1), channel A (2) or the whole chip (3).
///  </para>
///  <para>
///   What this takes from MAME follows MAME 0.289's <c>z80scc.cpp</c> (BSD-3-Clause, copyright holder Joakim
///   Larsson Edstrom), whose license THIRD-PARTY-NOTICES carries.
///  </para>
/// </remarks>
public sealed partial class Scc8530
{
    /// <summary>
    ///  RR0's transmit buffer empty bit.
    /// </summary>
    public const byte TransmitBufferEmpty = 0x04;

    /// <summary>
    ///  RR0's transmit underrun bit.
    /// </summary>
    public const byte TransmitUnderrun = 0x40;

    /// <summary>
    ///  RR0's receive character available bit.
    /// </summary>
    public const byte ReceiveCharacterAvailable = 0x01;

    /// <summary>
    ///  RR0's zero count bit.
    /// </summary>
    public const byte ZeroCount = 0x02;

    /// <summary>
    ///  RR1's all sent bit.
    /// </summary>
    public const byte AllSent = 0x01;

    /// <summary>
    ///  RR1's receive overrun bit.
    /// </summary>
    public const byte ReceiveOverrun = 0x20;

    /// <summary>
    ///  RR0's DCD bit, set while the channel's DCD input is asserted.
    /// </summary>
    public const byte CarrierDetect = 0x08;

    /// <summary>
    ///  RR0's CTS bit, set while the channel's CTS input is asserted.
    /// </summary>
    public const byte ClearToSend = 0x20;

    private const int ChannelCount = 2;
    private const byte ReceiveEnable = 0x01;
    private const byte TransmitEnable = 0x08;
    private const byte LocalLoopback = 0x10;
    private const byte GeneratorEnable = 0x01;
    private const byte GeneratorFromPclk = 0x02;
    private const byte MasterInterruptEnable = 0x08;
    private const byte VectorIncludesStatus = 0x01;
    private const byte StatusHigh = 0x10;
    private const byte ExternalInterruptEnable = 0x01;
    private const byte TransmitInterruptEnable = 0x02;
    private const byte ZeroCountInterruptEnable = 0x02;
    private const byte ErrorBits = 0x70;
    private const byte ExternalBits = 0xF8;
    private const byte AutoEnables = 0x20;
    private const byte StopBits = 0x0C;
    private const byte DataTerminalReadyBit = 0x80;
    private const byte RequestToSendBit = 0x02;
    private const int RegisterCount = 16;
    private const int ReceiveDepth = 3;

    private readonly Channel[] _channels = [new(), new()];
    private readonly ulong _ticksPerSecond;
    private readonly ulong _pclk;
    private byte _masterControl;
    private ulong _now;
    private ulong _nextEvent = ulong.MaxValue;

    /// <summary>
    ///  Creates the SCC, reset, with no clock rates: every character is sent at once.
    /// </summary>
    public Scc8530() => Reset();

    /// <summary>
    ///  Creates the SCC, reset, with its clocks' rates.
    /// </summary>
    /// <param name="ticksPerSecond">The rate of the ticks <see cref="RunTo"/> counts.</param>
    /// <param name="pclk">PCLK's rate, in hertz.</param>
    /// <param name="rtxcA">Channel A's RTxC rate, in hertz, or 0 for none.</param>
    /// <param name="rtxcB">Channel B's RTxC rate, in hertz, or 0 for none.</param>
    public Scc8530(ulong ticksPerSecond, ulong pclk, ulong rtxcA, ulong rtxcB)
    {
        _ticksPerSecond = ticksPerSecond;
        _pclk = pclk;
        _channels[0].Rtxc = rtxcA;
        _channels[1].Rtxc = rtxcB;
        Reset();
    }

    /// <summary>
    ///  Gets WR9, the master interrupt control, which both channels share.
    /// </summary>
    public byte MasterInterruptControl => _masterControl;

    /// <summary>
    ///  Gets whether the controller requests an interrupt: one is pending and WR9 enables them.
    /// </summary>
    public bool InterruptRequest => (_masterControl & MasterInterruptEnable) != 0 && InterruptPending != 0;

    /// <summary>
    ///  Gets the vector the chip gives an interrupt acknowledge: WR2, with what interrupts in it if WR9 bit 0 is set.
    ///  The acknowledge doesn't hold the interrupts below it off, as the chip's would until WR0's command 7.
    /// </summary>
    public byte InterruptVector => (_masterControl & VectorIncludesStatus) != 0 ? VectorWithStatus : _channels[0].Write[2];

    /// <summary>
    ///  Gets the tick the controller has run to.
    /// </summary>
    public ulong Now => _now;

    /// <summary>
    ///  Gets the tick of the last timed work <see cref="RunTo"/> did, such as a character's end, which can request an
    ///  interrupt.
    /// </summary>
    public ulong LastEvent { get; private set; }

    /// <summary>
    ///  Advances the controller's time only if there is no event due by that tick.
    /// </summary>
    /// <param name="ticks">The tick to advance to.</param>
    /// <returns>Whether no timed work was due.</returns>
    public bool TryAdvanceWithoutEvent(ulong ticks)
    {
        if (ticks >= _nextEvent) { return false; }
        if (ticks > _now) { _now = ticks; }
        return true;
    }

    /// <summary>
    ///  Gets or sets what receives each character the transmitter sends, as its last bit leaves, with whether it was
    ///  channel B's.
    /// </summary>
    public Action<bool, byte>? Transmitted { get; set; }

    // RR3: channel B's pending interrupts in bits 0-2, channel A's in bits 3-5.
    private byte InterruptPending => (byte)(_channels[1].Pending | (_channels[0].Pending << 3));

    // RR2 on channel B. The status is the channel, 1 for A, and its interrupt: 0 transmit, 1 external/status, 2 receive
    // or 3 a special receive condition; with none pending, 3. A channel's receiver comes first, then its transmitter.
    private byte VectorWithStatus
    {
        get
        {
            Channel channel = _channels[_channels[0].Pending != 0 ? 0 : 1];
            int pending = channel.Pending;
            int status = (pending & 4) != 0
                ? (channel.Special & ErrorBits) != 0 || channel.FrameEndPending ? 3 : 2
                : (pending & 2) != 0 ? 0 : pending != 0 ? 1 : 3;

            if (channel == _channels[0]) { status |= 4; }
            byte vector = _channels[0].Write[2];
            return (_masterControl & StatusHigh) == 0
                ? (byte)((vector & 0xF1) | (status << 1))
                : (byte)((vector & 0x8F) | ((status & 1) << 6) | ((status & 2) << 4) | ((status & 4) << 2));
        }
    }

    /// <summary>
    ///  Runs the controller to a tick: characters end and the baud rate generators count.
    /// </summary>
    /// <param name="ticks">The tick to run to.</param>
    public void RunTo(ulong ticks)
    {
        while (_nextEvent <= ticks)
        {
            _now = _nextEvent;
            LastEvent = _now;
            for (int channel = 0; channel < ChannelCount; channel++)
            {
                Channel state = _channels[channel];
                if (state.Shifting && state.ShiftEnd <= _now)
                {
                    if (IsSdlc(state)) { EndUnit(channel); }
                    else { EndCharacter(channel); }
                }

                if (state.NextZeroCount <= _now)
                {
                    // Planned only while the interrupt is enabled; it stays pending until command 2.
                    state.NextZeroCount = ulong.MaxValue;
                    state.ZeroCountLatched = true;
                    if (!state.ExternalPending)
                    {
                        state.ExternalPending = true;
                        state.LatchedModem = state.Modem;
                    }
                }
            }

            UpdateNextEvent();
        }

        if (ticks > _now)
        {
            _now = ticks;
        }
    }

    /// <summary>
    ///  Resets the chip, as its reset input does: RD and WR together.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   WR9's hardware reset command does the same, but for WR9 itself, which keeps what the command wrote,
    ///   its unused bit 5 clear.
    ///  </para>
    /// </remarks>
    public void Reset()
    {
        // Both channels reset, then the registers whose hardware reset values differ.
        for (int channel = 0; channel < ChannelCount; channel++)
        {
            ResetChannel(channel);
            byte[] write = _channels[channel].Write;
            write[10] = 0;
            write[11] = 0x08;
            write[14] = (byte)((write[14] & 0xC0) | 0x20);
        }

        _masterControl = (byte)((_masterControl & 0x03) | 0xC0);
    }

    /// <summary>
    ///  Reads a channel's control port: the register its pointer selects, which returns the pointer to 0.
    /// </summary>
    /// <param name="channelB">Whether it is channel B's port, else channel A's.</param>
    /// <returns>The register's value.</returns>
    public byte ReadControl(bool channelB)
    {
        Channel state = _channels[channelB ? 1 : 0];
        int register = state.Pointer;
        state.Pointer = 0;
        return register switch
        {
            0 or 4 => (byte)(state.Status | (state.ZeroCountLatched ? ZeroCount : 0) | ModemStatus(state)),
            1 or 5 => (byte)(state.Special | state.FrameStatus),
            2 or 6 => channelB ? VectorWithStatus : _channels[0].Write[2],
            3 or 7 => channelB ? (byte)0 : InterruptPending,
            8 => ReadData(channelB),
            9 or 13 => state.Write[13],
            10 or 14 => state.ClockStatus,
            12 => state.Write[12],
            // Bits 0 and 2 of WR15 are unused and read 0.
            _ => (byte)(state.Write[15] & 0xFA)
        };
    }

    /// <summary>
    ///  Writes a channel's control port: WR0, or the register its pointer selects, which returns the pointer to 0.
    /// </summary>
    /// <param name="channelB">Whether it is channel B's port, else channel A's.</param>
    /// <param name="value">The value.</param>
    public void WriteControl(bool channelB, byte value)
    {
        int channel = channelB ? 1 : 0;
        Channel state = _channels[channel];
        int register = state.Pointer;
        state.Pointer = 0;
        switch (register)
        {
            case 0:
                Command(state, value);
                break;
            case 9:
                _masterControl = value;
                switch (value >> 6)
                {
                    case 1:
                        ResetChannel(1);
                        break;
                    case 2:
                        ResetChannel(0);
                        break;
                    case 3:
                        Reset();
                        _masterControl = (byte)(value & 0xDF);
                        break;
                }

                break;
            case 8:
                WriteData(channelB, value);
                break;
            case 2:
                // The interrupt vector is shared.
                _channels[0].Write[2] = value;
                _channels[1].Write[2] = value;
                break;
            default:
                bool generatorWasOn = (state.Write[14] & GeneratorEnable) != 0;
                if (register == 1 && ((value >> 3) & 3) == 1 && ((state.Write[1] >> 3) & 3) != 1)
                {
                    // Entering mode 1 interrupts on the next character, as command 4 does.
                    state.FirstCharacterArmed = true;
                }

                if (register == 5)
                {
                    state.RequestToSendHeld = (value & RequestToSendBit) == 0
                        && (state.RequestToSendHeld || (state.Write[5] & RequestToSendBit) != 0)
                        && MayHoldRequestToSend(state)
                        && (state.Special & AllSent) == 0;
                }

                byte old = state.Write[register];
                state.Write[register] = value;
                if (register == 1)
                {
                    // Turning the receive interrupts off forgets the end of a frame, and turning them on finds one that
                    // is the next to read.
                    if (ReceiveMode(state) == 0) { state.FrameEndPending = false; }
                    else if (((old >> 3) & 3) == 0) { CheckFrameEnd(state); }
                }

                if (register is 12 or 13 || (register == 14 && !generatorWasOn))
                {
                    // The generator counts from when it starts. Here a new time constant restarts the count too,
                    // where the chip loads it at the next zero count.
                    state.GeneratorStart = _now;
                }

                if (register is 1 or 4 or 11 or 12 or 13 or 14 or 15)
                {
                    ScheduleZeroCount(state);
                }

                SdlcChanged(channel, register, old, value);
                if (register is 3 or 5 or 14 && state.BufferFull && !state.Shifting && MaySend(state) && !IsSdlc(state))
                {
                    // The transmitter enabled, auto enables off or loopback on lets a held character go.
                    SendBuffer(channel);
                }

                UpdateNextEvent();
                break;
        }
    }

    /// <summary>
    ///  Reads a channel's data port, its receive buffer: the oldest character received, which clears RR0's receive
    ///  character available bit and the receive interrupt once the receiver is empty.
    /// </summary>
    /// <param name="channelB">Whether it is channel B's port, else channel A's.</param>
    /// <returns>The received character, or the last one again.</returns>
    public byte ReadData(bool channelB)
    {
        Channel state = _channels[channelB ? 1 : 0];
        if (state.Received > 0)
        {
            state.LastReceived = state.Receive[0];
            state.Receive[0] = state.Receive[1];
            state.Receive[1] = state.Receive[2];
            state.LastStatus = state.ReceiveStatus[0];
            state.ReceiveStatus[0] = state.ReceiveStatus[1];
            state.ReceiveStatus[1] = state.ReceiveStatus[2];
            state.Received--;
            if (ReceiveMode(state) == 2) { state.FrameEndPending = false; }
            CheckFrameEnd(state);
        }

        if (state.Received == 0)
        {
            state.Status &= unchecked((byte)~ReceiveCharacterAvailable);
            state.ReceivePending = false;
        }

        return state.LastReceived;
    }

    /// <summary>
    ///  Writes a channel's data port, its transmit buffer (see <see cref="Transmitted"/>), if the transmitter is
    ///  enabled.
    /// </summary>
    /// <param name="channelB">Whether it is channel B's port, else channel A's.</param>
    /// <param name="value">The character.</param>
    public void WriteData(bool channelB, byte value)
    {
        int channel = channelB ? 1 : 0;
        Channel state = _channels[channel];
        if ((state.Write[5] & TransmitEnable) == 0) { return; }
        state.TransmitPending = false;
        if (state.Shifting || !MaySend(state) || IsSdlc(state))
        {
            state.Buffer = value;
            state.BufferFull = true;

            // RR1's all sent is always set in SDLC mode.
            if (!IsSdlc(state)) { state.Special &= unchecked((byte)~AllSent); }
            state.Status &= unchecked((byte)~TransmitBufferEmpty);
            return;
        }

        StartCharacter(channel, value);
        BufferEmptied(state);
        UpdateNextEvent();
    }

    /// <summary>
    ///  Gets whether a channel's W/REQ output is asserted, low, as a request: with WR1's bits 7 and 6 set, while the
    ///  receiver holds a character (bit 5 set) or the transmit buffer is empty (bit 5 clear), whether the receiver or
    ///  the transmitter is enabled or not (Zilog's SCC Technical Manual, sections 4.3.4 and 4.3.6).
    /// </summary>
    /// <param name="channelB">Whether it is channel B, else channel A.</param>
    /// <returns>Whether it requests a character.</returns>
    public bool Requests(bool channelB)
    {
        const int RequestEnabled = 0xC0;
        const int RequestOnReceive = 0x20;
        Channel state = _channels[channelB ? 1 : 0];
        int mode = state.Write[1];
        if ((mode & RequestEnabled) != RequestEnabled) { return false; }
        return (mode & RequestOnReceive) != 0
            ? state.Received != 0
            : (state.Status & TransmitBufferEmpty) != 0;
    }

    /// <summary>
    ///  Gets a write register's value.
    /// </summary>
    /// <param name="channelB">Whether it is channel B's register, else channel A's.</param>
    /// <param name="register">The register, 1-15; 9 is <see cref="MasterInterruptControl"/>.</param>
    /// <returns>The value.</returns>
    public byte WriteRegister(bool channelB, int register)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(register, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(register, RegisterCount - 1);
        return register == 9 ? _masterControl : _channels[channelB ? 1 : 0].Write[register];
    }

    /// <summary>
    ///  Gets whether a channel's receiver takes a character from its line now: it is enabled (WR3 bit 0), not in local
    ///  loopback (WR14 bit 4), which takes it off the line, sees DCD asserted if auto enables are on (WR3 bit 5), and
    ///  holds none, as a line with flow control waits for.
    /// </summary>
    /// <param name="channelB">Whether it is channel B, else channel A.</param>
    /// <returns>Whether the receiver takes a character.</returns>
    public bool CanReceive(bool channelB)
    {
        Channel state = _channels[channelB ? 1 : 0];
        return LineReceives(state) && state.Received == 0;
    }

    /// <summary>
    ///  Delivers a character from a channel's line to its receiver, whole: the line's sender keeps the character's
    ///  time. A receiver that is disabled, in local loopback or held off by auto enables loses it, so a sender that
    ///  holds characters back checks <see cref="CanReceive"/> first; a receiver that holds three overruns, as a
    ///  character that loops back does.
    /// </summary>
    /// <param name="channelB">Whether it is channel B, else channel A.</param>
    /// <param name="value">The character.</param>
    public void ReceiveFromLine(bool channelB, byte value)
    {
        Channel state = _channels[channelB ? 1 : 0];
        if (!LineReceives(state)) { return; }
        Receive(state, value);
    }

    /// <summary>
    ///  Drives a channel's modem inputs. A change of DCD or CTS whose interrupt WR15 enables (bit 3, bit 5) sets the
    ///  external/status interrupt, if WR1 enables it (bit 0) and it isn't already pending, and latches the enabled bits
    ///  of RR0 as they are then until command 2. A character held for CTS goes once it is asserted.
    /// </summary>
    /// <param name="channelB">Whether it is channel B, else channel A.</param>
    /// <param name="carrierDetect">Whether DCD is asserted.</param>
    /// <param name="clearToSend">Whether CTS is asserted.</param>
    public void SetModemInputs(bool channelB, bool carrierDetect, bool clearToSend)
    {
        int channel = channelB ? 1 : 0;
        Channel state = _channels[channel];
        byte modem = (byte)((carrierDetect ? CarrierDetect : 0) | (clearToSend ? ClearToSend : 0));
        SetExternal(state, CarrierDetect | ClearToSend, modem);
        if (!state.Shifting && MaySend(state))
        {
            if (IsSdlc(state)) { StartIdle(channel); }
            else if (state.BufferFull) { SendBuffer(channel); }
        }

        UpdateNextEvent();
    }

    /// <summary>
    ///  Gets whether a channel's DTR output is asserted (WR5 bit 7).
    /// </summary>
    /// <param name="channelB">Whether it is channel B, else channel A.</param>
    /// <returns>Whether DTR is asserted.</returns>
    public bool DataTerminalReady(bool channelB) => (_channels[channelB ? 1 : 0].Write[5] & DataTerminalReadyBit) != 0;

    /// <summary>
    ///  Gets whether a channel's RTS output is asserted: while WR5 bit 1 is set and, with auto enables in the
    ///  asynchronous modes, from when the bit is cleared until all is sent, so the pin can turn off a line driver
    ///  (Zilog's SCC Technical Manual, sections 1.4.3 and 5.1.2).
    /// </summary>
    /// <param name="channelB">Whether it is channel B, else channel A.</param>
    /// <returns>Whether RTS is asserted.</returns>
    public bool RequestToSend(bool channelB)
    {
        Channel state = _channels[channelB ? 1 : 0];
        return (state.Write[5] & RequestToSendBit) != 0
            || (state.RequestToSendHeld && MayHoldRequestToSend(state));
    }

    // Whether the receiver takes characters from its line: enabled, not in local loopback, and with auto enables
    // (WR3 bit 5) only while DCD is asserted.
    private static bool LineReceives(Channel state) =>
        (state.Write[3] & ReceiveEnable) != 0
            && !IsSdlc(state)
            && (state.Write[14] & LocalLoopback) == 0
            && ((state.Write[3] & AutoEnables) == 0 || (state.Modem & CarrierDetect) != 0);

    /// <summary>
    ///  Gets the ticks a character takes on a channel as its registers are set now, or 0 if its transmit clock has no
    ///  rate.
    /// </summary>
    /// <param name="channelB">Whether it is channel B, else channel A.</param>
    /// <returns>The ticks, rounded up.</returns>
    public ulong CharacterTicks(bool channelB)
    {
        Channel state = _channels[channelB ? 1 : 0];
        int stopHalves = ((state.Write[4] >> 2) & 3) switch { 0 => 0, 1 => 2, 2 => 3, _ => 4 };
        int start = stopHalves == 0 ? 0 : 1;
        return TransmitTicks(state, (ulong)(2 * (start + DataBits(state) + (state.Write[4] & 1)) + stopHalves));
    }

    private static int DataBits(Channel state) =>
        ((state.Write[5] >> 5) & 3) switch { 0 => 5, 1 => 7, 2 => 6, _ => 8 };

    // The ticks a number of half bits takes at the transmit clock, rounded up, or 0 if that has no rate.
    private ulong TransmitTicks(Channel state, ulong halfBits)
    {
        byte[] write = state.Write;
        ulong clocksPerBit = (write[4] >> 6) switch { 0 => 1u, 1 => 16u, 2 => 32u, _ => 64u };
        ulong rate;
        switch ((write[11] >> 3) & 3)
        {
            case 0:
                rate = state.Rtxc;
                break;
            case 2:
                if ((write[14] & GeneratorEnable) == 0) { return 0; }
                rate = GeneratorRate(state);
                clocksPerBit *= 2 * GeneratorCount(state);
                break;
            default:
                return 0;
        }

        if (rate == 0 || _ticksPerSecond == 0) { return 0; }

        ulong cycles = halfBits * clocksPerBit * _ticksPerSecond;
        ulong divisor = 2 * rate;
        return (cycles + divisor - 1) / divisor;
    }

    private ulong GeneratorRate(Channel state) => (state.Write[14] & GeneratorFromPclk) != 0 ? _pclk : state.Rtxc;

    // The generator's source clocks from one zero count to the next.
    private static ulong GeneratorCount(Channel state) => (ulong)(state.Write[12] | (state.Write[13] << 8)) + 2;

    private void Command(Channel state, byte value)
    {
        state.Pointer = value & 7;
        ChecksumCommand(state, value >> 6);
        switch ((value >> 3) & 7)
        {
            case 1:
                state.Pointer |= 8;
                break;
            case 2:
                bool wasPending = state.ExternalPending;
                state.ExternalPending = false;
                state.ZeroCountLatched = false;
                int changed = ModemChanges(state) & (state.LatchedModem ^ state.Modem);
                if ((state.Modem & TransmitUnderrun) == 0) { changed &= ~TransmitUnderrun; }
                if (wasPending && (changed != 0 || state.AbortChanged))
                {
                    // An enabled input that differs from its latched state interrupts again.
                    state.ExternalPending = true;
                    state.LatchedModem = state.Modem;
                }

                state.AbortChanged = false;

                ScheduleZeroCount(state);
                UpdateNextEvent();
                break;
            case 3:
                SendAbort(state == _channels[0] ? 0 : 1);
                break;
            case 4:
                state.FirstCharacterArmed = true;
                break;
            case 5:
                state.TransmitPending = false;
                break;
            case 6:
                state.Special &= unchecked((byte)~ErrorBits);

                // This resets the status of the frame's end that was read, or else of the character to read next.
                if ((state.LastStatus & EndOfFrame) == 0) { state.ReceiveStatus[0] = 0; }
                state.LastStatus = 0;
                state.FrameEndPending = false;
                break;
        }
    }

    private void StartCharacter(int channel, byte value)
    {
        Channel state = _channels[channel];
        state.Shifting = true;
        state.Shifter = value;
        state.Special &= unchecked((byte)~AllSent);
        state.ShiftEnd = _now + CharacterTicks(channel == 1);
        if (state.ShiftEnd == _now)
        {
            EndCharacter(channel);
        }
    }

    // RTS waits for the transmitter with auto enables (WR3 bit 5) in the asynchronous modes (WR4 bits 2-3 not 0).
    private static bool MayHoldRequestToSend(Channel state) =>
        (state.Write[3] & AutoEnables) != 0 && (state.Write[4] & StopBits) != 0;

    private void EndCharacter(int channel)
    {
        Channel state = _channels[channel];
        state.Shifting = false;
        Transmitted?.Invoke(channel == 1, state.Shifter);
        if ((state.Write[14] & LocalLoopback) != 0 && (state.Write[3] & ReceiveEnable) != 0)
        {
            Receive(state, state.Shifter);
        }

        if (state.BufferFull && MaySend(state))
        {
            SendBuffer(channel);
        }
        else if (!state.BufferFull)
        {
            state.Special |= AllSent;
            state.RequestToSendHeld = false;
        }
    }

    // Moves the character waiting in the transmit buffer to the shift register.
    private void SendBuffer(int channel)
    {
        Channel state = _channels[channel];
        state.BufferFull = false;
        state.Status |= TransmitBufferEmpty;
        BufferEmptied(state);
        StartCharacter(channel, state.Buffer);
    }

    // The transmitter sends while it is enabled (WR5 bit 3) and, with auto enables (WR3 bit 5), only while CTS is
    // asserted, except in local loopback, which takes the channel off its line.
    private static bool MaySend(Channel state) =>
        (state.Write[5] & TransmitEnable) != 0
            && ((state.Write[3] & AutoEnables) == 0
                || (state.Write[14] & LocalLoopback) != 0
                || (state.Modem & ClearToSend) != 0);

    // The bits of RR0 whose changes interrupt: those WR15 enables, while WR1 enables external/status interrupts.
    private static byte ModemChanges(Channel state) => (state.Write[1] & ExternalInterruptEnable) != 0
        ? (byte)(state.Write[15] & ExternalBits)
        : (byte)0;

    // RR0's bits whose changes interrupt: while an external/status interrupt is pending, those WR15 enables as it
    // latched them; otherwise, and the others, as they are now.
    private static byte ModemStatus(Channel state)
    {
        if (!state.ExternalPending) { return state.Modem; }
        byte latched = (byte)(state.Write[15] & ExternalBits);
        return (byte)((state.LatchedModem & latched) | (state.Modem & ~latched));
    }

    private static void BufferEmptied(Channel state)
    {
        if ((state.Write[1] & TransmitInterruptEnable) != 0)
        {
            state.TransmitPending = true;
        }
    }

    private static void Receive(Channel state, byte value, byte frameStatus = 0)
    {
        int mode = ReceiveMode(state);
        if (state.Received == ReceiveDepth)
        {
            state.Receive[ReceiveDepth - 1] = value;
            state.ReceiveStatus[ReceiveDepth - 1] = frameStatus;
            state.Special |= ReceiveOverrun;
            state.ReceivePending |= mode != 0;
            return;
        }

        state.ReceiveStatus[state.Received] = frameStatus;
        state.Receive[state.Received++] = value;
        state.Status |= ReceiveCharacterAvailable;
        CheckFrameEnd(state);
        if (mode == 2 || (mode == 1 && state.FirstCharacterArmed))
        {
            state.ReceivePending = true;
            state.FirstCharacterArmed = false;
        }
    }

    private static int ReceiveMode(Channel state) => (state.Write[1] >> 3) & 3;

    // A frame's last character interrupts when it is the next to read.
    private static void CheckFrameEnd(Channel state) => state.FrameEndPending |=
        ReceiveMode(state) != 0 && state.Received > 0 && (state.ReceiveStatus[0] & EndOfFrame) != 0;

    // Plans the generator's next zero count, when its interrupt is enabled and RR0's zero count bit isn't already
    // latched; one that comes while a modem input's interrupt is pending latches the bit without interrupting again.
    private void ScheduleZeroCount(Channel state)
    {
        state.NextZeroCount = ulong.MaxValue;
        byte[] write = state.Write;
        if (state.ZeroCountLatched
            || (write[14] & GeneratorEnable) == 0
            || (write[15] & ZeroCountInterruptEnable) == 0
            || (write[1] & ExternalInterruptEnable) == 0)
        {
            return;
        }

        ulong rate = GeneratorRate(state);
        if (rate == 0 || _ticksPerSecond == 0) { return; }

        // The zero counts since the generator started, in its source's clocks.
        UInt128 count = GeneratorCount(state);
        UInt128 elapsed = (UInt128)(_now - state.GeneratorStart) * rate / _ticksPerSecond;
        UInt128 next = (elapsed / count + 1) * count;
        state.NextZeroCount = state.GeneratorStart + (ulong)((next * _ticksPerSecond + rate - 1) / rate);
    }

    private void UpdateNextEvent()
    {
        ulong next = ulong.MaxValue;
        foreach (Channel state in _channels)
        {
            if (state.Shifting) { next = Math.Min(next, state.ShiftEnd); }
            next = Math.Min(next, state.NextZeroCount);
        }

        _nextEvent = next;
    }

    // A channel reset, as MAME's z80scc.cpp does it, but for WR3: the SCC user's manual's reset table gives it
    // XXXXXXX0, the receiver disabled and the rest kept, where MAME keeps only the receiver's enable.
    private void ResetChannel(int channel)
    {
        Channel state = _channels[channel];
        byte[] write = state.Write;
        state.Pointer = 0;
        write[1] &= 0x24;
        write[3] &= 0xFE;
        write[4] = 0x04;
        write[5] = 0;
        write[10] &= 0x60;
        write[14] = (byte)((write[14] & 0xC3) | 0x20);
        write[15] = 0xF8;
        _masterControl &= 0xDF;
        state.Status = TransmitBufferEmpty;
        state.Modem = (byte)((state.Modem & (CarrierDetect | ClearToSend)) | TransmitUnderrun);
        state.Special = 0x06 | AllSent;
        state.Shifting = state.BufferFull = state.RequestToSendHeld = false;
        state.Received = state.ChecksumLeft = state.FrameLength = 0;
        state.LastStatus = state.ClockStatus = 0;
        state.FrameEndPending = state.FindsClock = state.ClockIsFm = state.FlagNext = state.AbortChanged = false;
        state.TransmitPending = state.ReceivePending = state.ExternalPending = false;
        state.ZeroCountLatched = state.FirstCharacterArmed = false;
        state.NextZeroCount = ulong.MaxValue;
        UpdateNextEvent();
    }
}
