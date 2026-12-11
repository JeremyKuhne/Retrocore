// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  A SingleStepTests m68000 transaction's kind, by its number in the file.
/// </summary>
internal enum M68000TransactionKind : byte
{
    /// <summary>
    ///  Clocks with no bus cycle.
    /// </summary>
    Idle = 0,

    /// <summary>
    ///  A write cycle.
    /// </summary>
    Write = 1,

    /// <summary>
    ///  A read cycle.
    /// </summary>
    Read = 2,

    /// <summary>
    ///  TAS's read-modify-write cycle.
    /// </summary>
    TestAndSet = 3,

    /// <summary>
    ///  A read the 68000 starts at an odd address, without address strobe, before an address error.
    /// </summary>
    ReadAddressError = 4,

    /// <summary>
    ///  A write the 68000 starts at an odd address, without address strobe, before an address error.
    /// </summary>
    WriteAddressError = 5
}
