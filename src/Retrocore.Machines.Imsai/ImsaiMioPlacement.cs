// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Imsai;

/// <summary>
///  Where an IMSAI's MIO board is.
/// </summary>
public enum ImsaiMioPlacement
{
    /// <summary>
    ///  There is none.
    /// </summary>
    None,

    /// <summary>
    ///  At port $40, beside the SIO 2, which has the terminal. The board manual's test programs expect it there.
    /// </summary>
    Second,

    /// <summary>
    ///  At port 0 in the SIO 2's place, with the terminal on its serial port, as 9K BASIC expects.
    /// </summary>
    Terminal
}
