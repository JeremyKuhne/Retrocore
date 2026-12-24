// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Scc8530
{
    /// <summary>
    ///  A channel's registers and state.
    /// </summary>
    private sealed class Channel
    {
        /// <summary>
        ///  The write registers, WR0-WR15, but for WR9, which both channels share.
        /// </summary>
        public readonly byte[] Write = new byte[RegisterCount];

        /// <summary>
        ///  The receiver's characters, oldest first.
        /// </summary>
        public readonly byte[] Receive = new byte[ReceiveDepth];

        /// <summary>
        ///  RR1's end of frame and CRC error bits for each of <see cref="Receive"/>.
        /// </summary>
        public readonly byte[] ReceiveStatus = new byte[ReceiveDepth];

        /// <summary>
        ///  The RTxC pin's rate, in hertz, or 0 for none.
        /// </summary>
        public ulong Rtxc;

        /// <summary>
        ///  The register the next control access reaches.
        /// </summary>
        public int Pointer;

        /// <summary>
        ///  RR0, but for the latched zero count bit.
        /// </summary>
        public byte Status;

        /// <summary>
        ///  RR1.
        /// </summary>
        public byte Special;

        /// <summary>
        ///  How many characters the receiver holds.
        /// </summary>
        public int Received;

        /// <summary>
        ///  The character read last, which an empty receiver reads again.
        /// </summary>
        public byte LastReceived;

        /// <summary>
        ///  <see cref="ReceiveStatus"/> of the character read last, until WR0's command 6.
        /// </summary>
        public byte LastStatus;

        /// <summary>
        ///  Whether a character, or in SDLC mode a flag or ones, is being sent.
        /// </summary>
        public bool Shifting;

        /// <summary>
        ///  The character being sent.
        /// </summary>
        public byte Shifter;

        /// <summary>
        ///  The tick the character being sent ends.
        /// </summary>
        public ulong ShiftEnd;

        /// <summary>
        ///  Whether a character waits in the transmit buffer.
        /// </summary>
        public bool BufferFull;

        /// <summary>
        ///  Whether WR5's RTS bit was cleared while auto enables hold the pin asserted until all is sent.
        /// </summary>
        public bool RequestToSendHeld;

        /// <summary>
        ///  The character waiting in the transmit buffer.
        /// </summary>
        public byte Buffer;

        /// <summary>
        ///  Whether the transmit interrupt is pending.
        /// </summary>
        public bool TransmitPending;

        /// <summary>
        ///  Whether the receive interrupt is pending.
        /// </summary>
        public bool ReceivePending;

        /// <summary>
        ///  Whether the external/status interrupt is pending.
        /// </summary>
        public bool ExternalPending;

        /// <summary>
        ///  Whether RR0's zero count bit is latched set.
        /// </summary>
        public bool ZeroCountLatched;

        /// <summary>
        ///  RR0's bits whose changes interrupt, as they are now: DCD and CTS, set while the pins are asserted (low),
        ///  and hunting, transmit underrun and abort.
        /// </summary>
        public byte Modem;

        /// <summary>
        ///  <see cref="Modem"/> as an external/status interrupt latched them, while it is pending.
        /// </summary>
        public byte LatchedModem;

        /// <summary>
        ///  Whether an abort came or ended while an external/status interrupt was pending, for another after it.
        /// </summary>
        public bool AbortChanged;

        /// <summary>
        ///  Whether the next character received sets the receive interrupt in mode 1.
        /// </summary>
        public bool FirstCharacterArmed;

        /// <summary>
        ///  The tick the baud rate generator started counting from.
        /// </summary>
        public ulong GeneratorStart;

        /// <summary>
        ///  The tick of the generator's next zero count that interrupts, or the largest tick for none.
        /// </summary>
        public ulong NextZeroCount = ulong.MaxValue;

        /// <summary>
        ///  Whether a frame's end interrupts, until WR0's command 6, or in mode 2 until the character is read.
        /// </summary>
        public bool FrameEndPending;

        /// <summary>
        ///  What is being sent in SDLC mode, with <see cref="Shifter"/> for data.
        /// </summary>
        public SdlcUnit Unit;

        /// <summary>
        ///  How many bytes of a frame's checksum are left to send, with the one being sent.
        /// </summary>
        public int ChecksumLeft;

        /// <summary>
        ///  Whether the ones being sent end a frame that ran out, so that a flag, or what WR10 has between frames, comes before
        ///  the next.
        /// </summary>
        public bool FlagNext;

        /// <summary>
        ///  The checksum of what has been sent of a frame.
        /// </summary>
        public ushort SentChecksum;

        /// <summary>
        ///  How many ones the frame that is sent had last.
        /// </summary>
        public int SentOnes;

        /// <summary>
        ///  How many bytes of a frame have come.
        /// </summary>
        public int FrameLength;

        /// <summary>
        ///  Whether the frame that comes is for another station.
        /// </summary>
        public bool FrameIsOthers;

        /// <summary>
        ///  The checksum of what has come of a frame.
        /// </summary>
        public ushort ReceivedChecksum;

        /// <summary>
        ///  The frame's last byte that has come, which the receiver doesn't hold yet.
        /// </summary>
        public byte Assembled;

        /// <summary>
        ///  Whether the digital phase-locked loop is enabled, which gets the receiver's clock from the data.
        /// </summary>
        public bool FindsClock;

        /// <summary>
        ///  Whether the loop is for the FM codes, which have a clock in each bit.
        /// </summary>
        public bool ClockIsFm;

        /// <summary>
        ///  RR10's bits for missing clocks.
        /// </summary>
        public byte ClockStatus;

        /// <summary>
        ///  Gets RR1's end of frame and CRC error bits: the oldest character's, or the last one's that was read.
        /// </summary>
        public byte FrameStatus => Received > 0 ? ReceiveStatus[0] : LastStatus;

        /// <summary>
        ///  Gets the pending interrupts the channel's enables let through: external/status, transmit and receive in
        ///  bits 0-2.
        /// </summary>
        public int Pending
        {
            get
            {
                int external = ExternalPending && (Write[1] & ExternalInterruptEnable) != 0 ? 1 : 0;
                int transmit = TransmitPending && (Write[1] & TransmitInterruptEnable) != 0 ? 2 : 0;
                int receive = (ReceivePending || FrameEndPending) && (Write[1] & 0x18) != 0 ? 4 : 0;
                return external | transmit | receive;
            }
        }
    }
}
