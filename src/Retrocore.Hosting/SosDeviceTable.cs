// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Where a release of SOS's kernel has its device manager's system device table.
/// </summary>
/// <param name="Highest">The address of the byte that holds the highest device number plus one.</param>
/// <param name="DibLow">The address of the low bytes of the addresses of each device's name, in its DIB.</param>
/// <param name="DibHigh">The address of the high bytes.</param>
/// <param name="Bank">The address of each device's bank.</param>
internal readonly record struct SosDeviceTable(ushort Highest, ushort DibLow, ushort DibHigh, ushort Bank);
