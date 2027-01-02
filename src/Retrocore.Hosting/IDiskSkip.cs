// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics.CodeAnalysis;
using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  A machine's skip of its disk transfers: it completes each at one ROM boundary, as the machine runs, or leaves it to
///  the machine.
/// </summary>
internal interface IDiskSkip
{
    /// <summary>
    ///  Gets whether a transfer that might skip could be under way, so each instruction must be checked.
    /// </summary>
    bool MaySkip { get; }

    /// <summary>
    ///  Completes the transfer if the machine is at the boundary in a state it can complete it from.
    /// </summary>
    /// <param name="device">The drive whose transfer completed.</param>
    /// <returns>Whether the transfer ran; when it did not, the machine is unchanged.</returns>
    bool TryComplete([NotNullWhen(returnValue: true)] out IDevice? device);

    /// <summary>
    ///  Gets whether a busy drive is at work that Skip leaves to the machine on purpose: finding a file whose transfer
    ///  can still skip, or stopping after one that did.
    /// </summary>
    /// <param name="device">The busy drive.</param>
    /// <returns>Whether its activity is part of a skipped transfer, rather than a fallback.</returns>
    bool IsPending(IDevice device);
}
