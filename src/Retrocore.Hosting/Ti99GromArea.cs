// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The TI-99/4A's GROMs, whose address space is their own, apart from the processor's; the sources of the GPL in them
///  name it.
/// </summary>
internal enum Ti99GromArea
{
    /// <summary>
    ///  The console's GROMs and a cartridge's.
    /// </summary>
    Grom
}
