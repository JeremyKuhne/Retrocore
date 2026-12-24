// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

/// <summary>
///  The switches of an <see cref="Apple2SuperSerialCard"/> that are on. Its firmware reads all but
///  <see cref="Interrupts"/>, when a program starts using the card.
/// </summary>
/// <remarks>
///  <para>
///   The manual calls the two blocks SW1 and SW2. SW1-7 and SW2-7, which choose the pin of the connector that is the
///   carrier's, are not here: what is on the line drives the carrier either way.
///  </para>
/// </remarks>
[Flags]
public enum SuperSerialSwitches
{
    /// <summary>
    ///  Every switch is off.
    /// </summary>
    None = 0,

    /// <summary>
    ///  SW1-1, the high bit of the baud rate's number, which is 0 when the switch is on.
    /// </summary>
    Baud8 = 1 << 0,

    /// <summary>
    ///  SW1-2, the next bit of the baud rate's number.
    /// </summary>
    Baud4 = 1 << 1,

    /// <summary>
    ///  SW1-3, the next bit of the baud rate's number.
    /// </summary>
    Baud2 = 1 << 2,

    /// <summary>
    ///  SW1-4, the low bit of the baud rate's number.
    /// </summary>
    Baud1 = 1 << 3,

    /// <summary>
    ///  SW1-5: on for communications, off for a printer. With <see cref="Native"/> off, on emulates the Serial
    ///  Interface Card with its P8 firmware, and off with P8A.
    /// </summary>
    Communications = 1 << 4,

    /// <summary>
    ///  SW1-6: on for the card's own two modes, off to emulate the Serial Interface Card.
    /// </summary>
    Native = 1 << 5,

    /// <summary>
    ///  SW2-1: on for one stop bit, off for two.
    /// </summary>
    OneStopBit = 1 << 6,

    /// <summary>
    ///  SW2-2: for communications, on for eight data bits and off for seven; for a printer, on for a quarter of a
    ///  second's delay after each carriage return.
    /// </summary>
    EightBitsOrDelay = 1 << 7,

    /// <summary>
    ///  SW2-3, which with <see cref="ParityOrWidthLow"/> is the parity for communications, none with both on. For a
    ///  printer it is the line's width: both on is 40 columns, with the screen showing what is printed, only SW2-3 on
    ///  72, only SW2-4 on 80, and both off 132.
    /// </summary>
    ParityOrWidthHigh = 1 << 8,

    /// <summary>
    ///  SW2-4: see <see cref="ParityOrWidthHigh"/>.
    /// </summary>
    ParityOrWidthLow = 1 << 9,

    /// <summary>
    ///  SW2-5: on to send a line feed after each carriage return.
    /// </summary>
    LineFeeds = 1 << 10,

    /// <summary>
    ///  SW2-6: on to connect the 6551's interrupt to the slot's.
    /// </summary>
    Interrupts = 1 << 11
}
