// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Uart6402
{
    /// <summary>
    ///  A UART's captured state, from <see cref="CaptureState"/>: its registers and the character shifting out.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It is a value only <see cref="RestoreState"/> reads. <see cref="Transmitted"/> is the board's wiring, and is
    ///   not captured.
    ///  </para>
    /// </remarks>
    public readonly struct Snapshot
    {
        /// <summary>
        ///  Whether <see cref="CaptureState"/> made it.
        /// </summary>
        internal readonly bool Valid;

        /// <summary>
        ///  The control register.
        /// </summary>
        internal readonly byte Control;

        /// <summary>
        ///  The receive buffer.
        /// </summary>
        internal readonly byte ReceiveData;

        /// <summary>
        ///  DR.
        /// </summary>
        internal readonly bool HasData;

        /// <summary>
        ///  OE.
        /// </summary>
        internal readonly bool Overrun;

        /// <summary>
        ///  FE.
        /// </summary>
        internal readonly bool FramingError;

        /// <summary>
        ///  PE.
        /// </summary>
        internal readonly bool ParityError;

        /// <summary>
        ///  The transmit buffer.
        /// </summary>
        internal readonly byte TransmitBuffer;

        /// <summary>
        ///  Whether the transmit buffer holds a character, TBRE's inverse.
        /// </summary>
        internal readonly bool TransmitFull;

        /// <summary>
        ///  The character shifting out.
        /// </summary>
        internal readonly byte ShiftData;

        /// <summary>
        ///  The 16x clocks left of the character shifting out, 0 when the shift register is idle.
        /// </summary>
        internal readonly int ShiftRemaining;

        /// <summary>
        ///  Captures a UART's state.
        /// </summary>
        /// <param name="uart">The UART.</param>
        internal Snapshot(Uart6402 uart)
        {
            Valid = true;
            Control = uart.Control;
            ReceiveData = uart.ReceiveData;
            HasData = uart.HasData;
            Overrun = uart._overrun;
            FramingError = uart._framingError;
            ParityError = uart._parityError;
            TransmitBuffer = uart._transmitBuffer;
            TransmitFull = uart._transmitFull;
            ShiftData = uart._shiftData;
            ShiftRemaining = uart._shiftRemaining;
        }
    }
}
