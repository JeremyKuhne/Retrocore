// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A project launch's skip of its verified tape's transfer, which completes at one ROM boundary or not at all.
/// </summary>
internal interface ITapeSkip
{
    /// <summary>
    ///  Gets the address of the instruction at which the transfer completes.
    /// </summary>
    ushort Boundary { get; }

    /// <summary>
    ///  Gets the earliest cycle the machine could reach the boundary, before which the launch need not look for it.
    /// </summary>
    ulong EarliestCycle { get; }

    /// <summary>
    ///  Completes the transfer if the machine is at the boundary in the state it was verified for.
    /// </summary>
    /// <returns>Whether the transfer ran; when it did not, the machine is unchanged.</returns>
    bool TryComplete();

    /// <summary>
    ///  Gets whether a refused transfer can no longer complete, so the launch stops looking for its boundary. By
    ///  default a transfer is tried once.
    /// </summary>
    bool Expired => true;
}
