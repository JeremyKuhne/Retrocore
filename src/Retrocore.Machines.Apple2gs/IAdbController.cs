// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  The keyboard microcontroller's place behind the <see cref="AdbGlu"/>: its firmware running
///  (<see cref="AdbMicrocontroller"/>) or a stand-in for it (<see cref="AdbStandIn"/>).
/// </summary>
internal interface IAdbController
{
    /// <summary>
    ///  Gets how many typed keys the 65C816 has yet to take.
    /// </summary>
    int KeysWaiting { get; }

    /// <summary>
    ///  Gets whether it holds the machine in reset.
    /// </summary>
    bool HoldsReset { get; }

    /// <summary>
    ///  Gets the earliest clock period at which the controller can do work.
    /// </summary>
    ulong Next { get; }

    /// <summary>
    ///  Types a key, which waits for those before it to be taken.
    /// </summary>
    /// <param name="code">The key's ASCII code.</param>
    void Type(byte code);

    /// <summary>
    ///  Tells it that the machine's reset line fell.
    /// </summary>
    void Reset();

    /// <summary>
    ///  Goes back to a time if it has run ahead of it, as something it can see is about to change.
    /// </summary>
    /// <param name="now">The time it was last brought to, or would have been if it had asked for every cycle.</param>
    void Settle(ulong now);

    /// <summary>
    ///  Brings it to a time.
    /// </summary>
    /// <param name="now">The time in clock periods.</param>
    void Run(ulong now);
}
