// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

// The controllers, as ColecoControllerInput holds them.
internal sealed partial class ColecoDebugTarget
{
    /// <summary>
    ///  Sets the buttons the game controllers hold: see <see cref="ColecoControllerInput.ApplyControllers"/>.
    /// </summary>
    /// <param name="controllers">The connected controllers; more than two are ignored.</param>
    internal void ApplyControllers(IReadOnlyList<ControllerState> controllers) => _input.ApplyControllers(controllers);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Stops reading game controllers and lets go of the buttons they held.
    ///  </para>
    /// </remarks>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        _input.Dispose();
    }
}
