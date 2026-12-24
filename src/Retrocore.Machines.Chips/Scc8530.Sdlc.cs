// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

// The SDLC mode, from Zilog's SCC Technical Manual, sections 5.3, 6.6 and 7.
public sealed partial class Scc8530
{
    /// <summary>
    ///  RR0's sync/hunt bit, set in SDLC mode while the receiver looks for a flag.
    /// </summary>
    public const byte Hunting = 0x10;

    /// <summary>
    ///  RR0's break/abort bit, set in SDLC mode from an abort to the next flag or byte.
    /// </summary>
    public const byte Abort = 0x80;

    /// <summary>
    ///  RR1's CRC error bit, which in SDLC mode counts with <see cref="EndOfFrame"/>.
    /// </summary>
    public const byte ChecksumError = 0x40;

    /// <summary>
    ///  RR1's end of frame bit, for a frame's last character: the second byte of its checksum.
    /// </summary>
    public const byte EndOfFrame = 0x80;

    private const byte SyncMode = 0x3C;
    private const byte SdlcMode = 0x20;
    private const byte AddressSearch = 0x04;
    private const byte AddressRange = 0x02;
    private const byte EnterHunt = 0x10;
    private const byte ChecksumEnable = 0x01;
    private const byte AbortOnUnderrun = 0x04;
    private const byte MarkIdle = 0x08;
    private const byte ChecksumOnes = 0x80;
    private const byte AllStations = 0xFF;
    private const byte ClocksMissing = 0xC0;
    private const int FlagBits = 8;
    private const int DpllClock = 3;

    /// <summary>
    ///  Gets or sets what receives what a channel's transmitter puts on its line in SDLC mode, as its last bit leaves:
    ///  whether it was channel B's, what it is, and the byte.
    /// </summary>
    public Action<bool, SdlcUnit, byte>? SdlcTransmitted { get; set; }

    /// <summary>
    ///  Gets whether a channel is in SDLC mode (WR4 bits 2-5).
    /// </summary>
    /// <param name="channelB">Whether it is channel B, else channel A.</param>
    /// <returns>Whether it is.</returns>
    public bool IsSdlc(bool channelB) => IsSdlc(_channels[channelB ? 1 : 0]);

    /// <summary>
    ///  Gets whether a channel is a station of SDLC frames with an address: its own (WR6), or 255, for all.
    /// </summary>
    /// <param name="channelB">Whether it is channel B, else channel A.</param>
    /// <param name="address">The address.</param>
    /// <returns>Whether it is one, even while its receiver is off.</returns>
    public bool TakesSdlc(bool channelB, byte address)
    {
        Channel state = _channels[channelB ? 1 : 0];
        return IsSdlc(state) && (address == AllStations || address == state.Write[6]);
    }

    /// <summary>
    ///  Delivers what a channel's line has carried to its receiver, in SDLC mode, as its last bit comes.
    /// </summary>
    /// <param name="channelB">Whether it is channel B, else channel A.</param>
    /// <param name="unit">What it is.</param>
    /// <param name="value">The byte of <see cref="SdlcUnit.Data"/>.</param>
    public void ReceiveSdlc(bool channelB, SdlcUnit unit, byte value = 0)
    {
        Channel state = _channels[channelB ? 1 : 0];
        bool isOn = (state.Write[3] & AutoEnables) == 0 || (state.Modem & CarrierDetect) != 0;
        if (isOn && (state.Write[14] & LocalLoopback) == 0) { Receive(state, unit, value); }
    }

    /// <summary>
    ///  Tells a channel that its line had transitions and has none now: a channel whose clock comes from the data, in
    ///  one of the FM codes, misses two clocks (RR10 bits 6 and 7, until WR14's command 2) and looks for them again.
    /// </summary>
    /// <param name="channelB">Whether it is channel B, else channel A.</param>
    public void LoseClock(bool channelB)
    {
        Channel state = _channels[channelB ? 1 : 0];
        if (state.FindsClock && state.ClockIsFm) { state.ClockStatus = ClocksMissing; }
    }

    private static bool IsSdlc(Channel state) => (state.Write[4] & SyncMode) == SdlcMode;

    // Sets or clears a bit of RR0 whose changes interrupt.
    private static void SetExternal(Channel state, byte bit, bool isSet) =>
        SetExternal(state, bit, isSet ? bit : (byte)0);

    private static void SetExternal(Channel state, byte bits, byte value)
    {
        byte modem = (byte)((state.Modem & ~bits) | value);
        byte changed = (byte)(modem ^ state.Modem);
        state.Modem = modem;
        changed &= ModemChanges(state);
        if (changed != 0 && !state.ExternalPending)
        {
            state.ExternalPending = true;
            state.LatchedModem = modem;
        }
        else if ((changed & Abort) != 0) { state.AbortChanged = true; }
    }

    // Does what a write of WR3, WR4, WR5, or of the clock's registers changes in SDLC mode.
    private void SdlcChanged(int channel, int register, byte old, byte value)
    {
        Channel state = _channels[channel];
        if (register == 4 && ((old & SyncMode) == SdlcMode) != IsSdlc(state))
        {
            // What was being sent in the other mode is lost.
            state.Shifting = state.BufferFull = state.FlagNext = state.RequestToSendHeld = false;
            state.ChecksumLeft = 0;
            state.Status |= TransmitBufferEmpty;
            state.Special |= AllSent;

            // So is what is known of the frames received. The asynchronous modes have the underrun
            // bit always set.
            state.FrameEndPending = false;
            state.LastStatus = 0;
            Array.Clear(state.ReceiveStatus);
            state.Modem |= TransmitUnderrun;
        }

        if (register == 14) { ClockCommand(state, value >> 5); }
        if (register == 5 && (value & TransmitEnable) == 0) { SetExternal(state, TransmitUnderrun, isSet: true); }
        if (!IsSdlc(state))
        {
            if (register == 4)
            {
                SetExternal(state, Hunting | Abort, value: 0);
            }

            return;
        }

        if (register == 4 || (register == 3 && ((value & EnterHunt) != 0 || (value & ReceiveEnable) == 0)))
        {
            Hunt(state);
        }

        if (MaySend(state) && !state.Shifting) { StartIdle(channel); }
    }

    // WR14's commands for the digital phase-locked loop, in bits 5-7. Which clock it runs on isn't consulted.
    private static void ClockCommand(Channel state, int command)
    {
        switch (command)
        {
            case 1:
                state.FindsClock = true;
                state.ClockStatus = 0;
                break;
            case 2:
                state.ClockStatus = 0;
                break;
            case 3:
                state.FindsClock = false;
                state.ClockStatus = 0;
                break;
            case 6:
                state.ClockIsFm = true;
                break;
            case 7:
                state.ClockIsFm = false;
                break;
        }
    }

    // WR0's commands in bits 6 and 7. The receiver's checksum starts anew at each flag, so its command isn't needed.
    private static void ChecksumCommand(Channel state, int command)
    {
        if (!IsSdlc(state) || (state.Write[5] & TransmitEnable) == 0) { return; }
        switch (command)
        {
            case 2:
                state.SentChecksum = ChecksumStart(state);
                break;
            case 3:
                // Only the underrun, which sets it, interrupts; WR0's command 2 leaves it out too.
                state.Modem &= unchecked((byte)~TransmitUnderrun);
                break;
        }
    }

    // WR0's command 3: ones in place of what is being sent, and the buffer is emptied.
    private void SendAbort(int channel)
    {
        Channel state = _channels[channel];
        SetExternal(state, TransmitUnderrun, isSet: true);
        if (!IsSdlc(state) || !MaySend(state)) { return; }
        state.ChecksumLeft = 0;
        state.BufferFull = false;
        state.FlagNext = true;
        state.Status |= TransmitBufferEmpty;
        StartUnit(channel, SdlcUnit.Mark);
        UpdateNextEvent();
    }

    private static ushort ChecksumStart(Channel state) =>
        (state.Write[10] & ChecksumOnes) != 0 ? SdlcBits.Ones : (ushort)0;

    private void StartIdle(int channel) =>
        StartUnit(channel, (_channels[channel].Write[10] & MarkIdle) != 0 ? SdlcUnit.Mark : SdlcUnit.Flag);

    // Starts a flag, a character or ones. Without a clock nothing leaves.
    private void StartUnit(int channel, SdlcUnit unit, byte value = 0)
    {
        Channel state = _channels[channel];
        int bits = FlagBits;
        if (unit == SdlcUnit.Data)
        {
            bits = SdlcBits.Count(value, state.ChecksumLeft != 0 ? FlagBits : DataBits(state), ref state.SentOnes);
        }
        else { state.SentOnes = 0; }

        ulong ticks = TransmitTicks(state, 2 * (ulong)bits);
        state.Unit = unit;
        state.Shifter = value;
        state.Shifting = ticks != 0;
        state.ShiftEnd = _now + ticks;
    }

    private void EndUnit(int channel)
    {
        Channel state = _channels[channel];
        state.Shifting = false;
        SdlcUnit unit = state.Unit;
        SdlcTransmitted?.Invoke(channel == 1, unit, state.Shifter);
        if ((state.Write[14] & LocalLoopback) != 0) { Receive(state, unit, state.Shifter); }

        if (state.ChecksumLeft != 0)
        {
            if (--state.ChecksumLeft != 0 && MaySend(state))
            {
                StartUnit(channel, SdlcUnit.Data, (byte)(~state.SentChecksum >> 8));
                return;
            }

            // Once the transmitter is disabled, the rest comes from the flag's register.
            state.ChecksumLeft = 0;

            if (!state.BufferFull)
            {
                state.Status |= TransmitBufferEmpty;
                BufferEmptied(state);
            }

            StartUnit(channel, SdlcUnit.Flag);
            return;
        }

        bool flagIsNext = state.FlagNext;
        state.FlagNext = false;
        if (!MaySend(state))
        {
            // The line is left at ones, of which one byte's time is enough to tell the receivers.
            if (unit != SdlcUnit.Mark) { StartUnit(channel, SdlcUnit.Mark); }
        }
        else if (flagIsNext) { StartIdle(channel); }
        else if (state.BufferFull)
        {
            state.BufferFull = false;
            state.Status |= TransmitBufferEmpty;
            BufferEmptied(state);
            if ((state.Write[5] & ChecksumEnable) != 0)
            {
                state.SentChecksum = SdlcBits.Add(state.SentChecksum, state.Buffer);
            }

            StartUnit(channel, SdlcUnit.Data, state.Buffer);
        }
        else if (unit == SdlcUnit.Data && (state.Modem & TransmitUnderrun) == 0) { EndFrame(channel); }
        else if (unit == SdlcUnit.Data) { StartUnit(channel, SdlcUnit.Flag); }
        else { StartIdle(channel); }
    }

    // The transmitter has nothing more to send, and the underrun latch was reset. With WR10's abort on underrun an
    // abort goes out, and what is sent between frames after it; otherwise the checksum if WR5 enables it, and a flag.
    private void EndFrame(int channel)
    {
        Channel state = _channels[channel];
        SetExternal(state, TransmitUnderrun, isSet: true);
        if ((state.Write[10] & AbortOnUnderrun) != 0)
        {
            state.FlagNext = true;
            StartUnit(channel, SdlcUnit.Mark);
            return;
        }

        if ((state.Write[5] & ChecksumEnable) == 0)
        {
            StartUnit(channel, SdlcUnit.Flag);
            return;
        }

        state.Status &= unchecked((byte)~TransmitBufferEmpty);
        state.ChecksumLeft = 2;
        StartUnit(channel, SdlcUnit.Data, (byte)~state.SentChecksum);
    }

    private static void Hunt(Channel state)
    {
        state.FrameLength = 0;
        SetExternal(state, Hunting, isSet: true);
    }

    // Takes what comes on the line, or from the transmitter in local loopback.
    private static void Receive(Channel state, SdlcUnit unit, byte value)
    {

        // The phase-locked loop only listens to the line, not to the transmitter in local loopback.
        bool hasClock = ((state.Write[11] >> 5) & 3) != DpllClock
            || (state.FindsClock && (state.Write[14] & LocalLoopback) == 0);

        if (!IsSdlc(state) || !hasClock || (state.Write[3] & ReceiveEnable) == 0) { return; }
        switch (unit)
        {
            case SdlcUnit.Mark:
                SetExternal(state, Hunting | Abort, Hunting | Abort);
                state.FrameLength = 0;
                break;
            case SdlcUnit.Flag:
                SetExternal(state, Hunting | Abort, value: 0);
                if (state.FrameLength > 0 && !state.FrameIsOthers)
                {
                    bool isGood = state.ReceivedChecksum == SdlcBits.Good;
                    Receive(state, state.Assembled, (byte)(EndOfFrame | (isGood ? 0 : ChecksumError)));
                }

                state.FrameLength = 0;
                break;
            default:
                SetExternal(state, Abort, isSet: false);
                if ((state.Modem & Hunting) == 0) { TakeByte(state, value); }
                break;
        }
    }

    // A frame's byte goes to the processor when the next one, or the flag, has shown whether it is the last.
    private static void TakeByte(Channel state, byte value)
    {
        if (state.FrameLength++ == 0)
        {
            state.ReceivedChecksum = ChecksumStart(state);
            state.FrameIsOthers = (state.Write[3] & AddressSearch) != 0
                && value != AllStations
                && ((value ^ state.Write[6]) & ((state.Write[3] & AddressRange) != 0 ? 0xF0 : 0xFF)) != 0;
        }
        else if (!state.FrameIsOthers) { Receive(state, state.Assembled, ChecksumError); }

        state.Assembled = value;
        state.ReceivedChecksum = SdlcBits.Add(state.ReceivedChecksum, value);
    }
}
