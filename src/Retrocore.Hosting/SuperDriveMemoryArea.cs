// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The memory the 3.5 controller's own processor runs from, as its view reports areas. One area of its own keeps its
///  firmware's debug information apart from the host's code at the same addresses.
/// </summary>
internal enum SuperDriveMemoryArea
{
    /// <summary>
    ///  The card's address space.
    /// </summary>
    Card
}
