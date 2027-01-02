// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics.CodeAnalysis;
using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  A machine's skip of its disk transfers: as the machine runs, it completes each at one ROM boundary, takes the waits
///  out of it, or leaves it to the machine.
/// </summary>
internal interface IDiskSkip
{
    /// <summary>
    ///  Gets whether a transfer that might skip could be under way, so each instruction must be checked.
    /// </summary>
    bool MaySkip { get; }

    /// <summary>
    ///  Completes the transfer, or shortens a wait in it, if the machine is at a boundary in a state that allows it.
    /// </summary>
    /// <param name="device">
    ///  The drive whose transfer completed, or that began one whose waits are shortened; null when there is nothing new
    ///  to report.
    /// </param>
    /// <returns>Whether a transfer completed, so the machine goes on elsewhere in its program.</returns>
    bool TryComplete([NotNullWhen(returnValue: true)] out IDevice? device);

    /// <summary>
    ///  Gets whether a busy drive is at work that Skip leaves to the machine on purpose: finding a file whose transfer
    ///  can still skip, or stopping after one that did.
    /// </summary>
    /// <param name="device">The busy drive.</param>
    /// <returns>Whether its activity is part of a skipped transfer, rather than a fallback.</returns>
    bool IsPending(IDevice device);
}
