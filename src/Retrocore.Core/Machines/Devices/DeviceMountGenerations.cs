// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  Gives out process-wide mount generations for devices, including cartridge slots and writable media drives.
/// </summary>
public static class DeviceMountGenerations
{
    private static int s_last;

    /// <summary>
    ///  Gets a generation no device mount in the process has had, even one on a device built again.
    /// </summary>
    /// <returns>The generation.</returns>
    public static int Next() => Interlocked.Increment(ref s_last);
}
