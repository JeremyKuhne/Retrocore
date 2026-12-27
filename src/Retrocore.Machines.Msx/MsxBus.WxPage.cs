// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

public sealed partial class MsxBus
{
    /// <summary>
    ///  A primary slot's mapping for one of the four 16K pages.
    /// </summary>
    /// <param name="Bytes">The direct memory, or null when the device handles its own reads.</param>
    /// <param name="Offset">The index of the page's first byte in that memory.</param>
    /// <param name="Area">The device selected at the start of the page.</param>
    private readonly record struct WxPage(byte[]? Bytes, int Offset, MsxMemoryArea Area);
}
