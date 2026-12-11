// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu;

/// <summary>
///  How a bus ended a <see cref="ISignaledBus{TAddress, TData, TAccess}"/> cycle.
/// </summary>
public enum BusEnding : byte
{
    /// <summary>
    ///  The bus acknowledged the cycle and it completed: DTACK on the 68000.
    /// </summary>
    Acknowledged,

    /// <summary>
    ///  A 6800-family peripheral answered, and the cycle completes in step with the E clock: VPA on the 68000. During
    ///  an interrupt acknowledge it asks for the autovector instead of reading a vector number.
    /// </summary>
    Peripheral,

    /// <summary>
    ///  The bus ended the cycle with an error, and the CPU abandons it: BERR on the 68000, which takes a bus error
    ///  exception, or, during an interrupt acknowledge, a spurious interrupt. The value of a read is not used.
    /// </summary>
    BusError
}
