// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Hosting;

/// <summary>
///  A machine whose state can be saved, and put in another built the same way.
/// </summary>
internal interface IStateTarget
{
    /// <summary>
    ///  Gets what holds the machine's state.
    /// </summary>
    /// <exception cref="SaveStateException">This model's state cannot be saved yet.</exception>
    IStateful StatefulMachine { get; }

    /// <summary>
    ///  Gets the SHA-256 of its ROMs, which a state is only good with.
    /// </summary>
    string RomHash { get; }

    /// <summary>
    ///  Lets go of what the host holds down, and of what it worked out from the machine, as a state has just been put in it.
    /// </summary>
    void StateLoaded();
}
