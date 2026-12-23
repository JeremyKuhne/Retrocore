// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The TI-99/4 family's consoles, a launch's <c>model</c>.
/// </summary>
internal enum Ti99Model
{
    /// <summary>
    ///  The TI-99/4A (1981), <c>99-4a</c>.
    /// </summary>
    Ti994A,

    /// <summary>
    ///  The TI-99/4QI (1983), <c>99-4qi</c>: a 99/4A with another GROM 0.
    /// </summary>
    Ti994QI,

    /// <summary>
    ///  The TI-99/4 (1979), <c>99-4</c>: a 40-key keyboard, a TMS9918 and its own ROM and GROMs.
    /// </summary>
    Ti994
}
