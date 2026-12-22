// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The versions of Intel's 8251 that differ to a program.
/// </summary>
public enum Usart8251Model
{
    /// <summary>
    ///  The 8251 of 1975. Its TxRDY status bit is the TxRDY pin, and disabling the transmitter keeps a waiting
    ///  character from going out. That the pin is low while the transmitter is disabled or CTS is off is the 8251A
    ///  data sheet's; the 8251's does not say.
    /// </summary>
    I8251,

    /// <summary>
    ///  The 8251A. Its TxRDY status bit shows only whether the transmit buffer is empty, and a character that
    ///  could go out when the transmitter was disabled (it was enabled, with CTS asserted) still does.
    /// </summary>
    I8251A
}
