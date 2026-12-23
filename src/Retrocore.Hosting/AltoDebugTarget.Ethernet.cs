// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.ComponentModel;

namespace Retrocore.Hosting;

// The Ethernet's cable, which the target opens and closes.
internal sealed partial class AltoDebugTarget
{
    private AltoUdpEther? _ether;

    // Connects the Ethernet board, if there is one, to a cable.
    private void Connect(bool network)
    {
        if (_machine.Ethernet is not { } board)
        {
            return;
        }

        // A socket's and the network list's errors are both this.
        try
        {
            _ether = new AltoUdpEther(network);
        }
        catch (Win32Exception e)
        {
            int port = network ? AltoUdpEther.NetworkPort : AltoUdpEther.ComputerPort;
            throw new ArgumentException($"The Ethernet can't open the network, UDP port {port}: {e.Message}", e);
        }

        board.Ether = _ether;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Disconnects the Ethernet's cable.
    ///  </para>
    /// </remarks>
    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            _ether?.Dispose();
        }
    }
}
