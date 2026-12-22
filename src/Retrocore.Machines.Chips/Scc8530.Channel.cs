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
        ///  Whether a character is being sent.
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
        ///  RR0's DCD and CTS bits as the pins drive them now: set while a pin is asserted (low).
        /// </summary>
        public byte Modem;

        /// <summary>
        ///  RR0's DCD and CTS bits as an external/status interrupt latched them, while it is pending.
        /// </summary>
        public byte LatchedModem;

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
        ///  Gets the pending interrupts the channel's enables let through: external/status, transmit and receive in
        ///  bits 0-2.
        /// </summary>
        public int Pending
        {
            get
            {
                int external = ExternalPending && (Write[1] & ExternalInterruptEnable) != 0 ? 1 : 0;
                int transmit = TransmitPending && (Write[1] & TransmitInterruptEnable) != 0 ? 2 : 0;
                int receive = ReceivePending && (Write[1] & 0x18) != 0 ? 4 : 0;
                return external | transmit | receive;
            }
        }
    }
}
