// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Memory that can be a processor's beside the machine's own, whose code only the modules naming its area describe,
///  such as one of the Adam's 6801s: a module with no area is the machine CPU's, wherever its addresses fall.
/// </summary>
internal interface IAreaScopedMemory
{
    /// <summary>
    ///  Gets whether only the modules naming its area describe this memory.
    /// </summary>
    bool ScopesAreas { get; }
}
