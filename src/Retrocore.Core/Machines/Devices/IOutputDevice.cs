// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  A device the machine sends bytes out through, such as a printer or a serial port, whose bytes the host sends to a
///  file.
/// </summary>
/// <remarks>
///  <para>
///   Its <see cref="IDevice.Media"/> is the file it sends to, or null when there is none; until there is one, the
///   bytes are held, none lost, and go into the file first when one is named.
///  </para>
/// </remarks>
public interface IOutputDevice : IDevice
{
    /// <summary>
    ///  Gets the bytes the machine has sent that no file has taken yet.
    /// </summary>
    ReadOnlySpan<byte> Held { get; }

    /// <summary>
    ///  Gets how many bytes have gone into the file it sends to, or 0 when there is none.
    /// </summary>
    long Written { get; }
}
