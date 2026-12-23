// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  IMSAI's programs that load at address 0, whose sources the SDK has.
/// </summary>
public enum ImsaiProgram
{
    /// <summary>
    ///  The Self-Contained System, SCS-1: a monitor, an editor and an assembler.
    /// </summary>
    SelfContained,

    /// <summary>
    ///  4K BASIC.
    /// </summary>
    Basic4K,

    /// <summary>
    ///  8K BASIC.
    /// </summary>
    Basic8K,

    /// <summary>
    ///  9K BASIC, which is 8K BASIC's source with its line editor and its cassette.
    /// </summary>
    Basic9K
}
