// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A machine with ports that game controllers drive.
/// </summary>
internal interface IControllerTarget
{
    /// <summary>
    ///  Starts reading game controllers into the machine's ports, if it does not read them already. A launch starts them
    ///  itself, unless its <c>controllers</c> is false; a machine built off, as <see cref="OffMachine.Build"/> builds
    ///  one, reads none until it is started with this. The VIC-20's, 128's, Color Computers', Dragons' and BBC Micro's
    ///  launches start none: Retrocore Desktop does.
    /// </summary>
    void ReadControllers();
}
