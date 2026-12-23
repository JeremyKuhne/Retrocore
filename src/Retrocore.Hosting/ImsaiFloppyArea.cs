// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The memory the FIF's own 8080 runs from, as its view reports areas: apart from the computer's, so its firmware's
///  debug information does not describe the computer's code at the same addresses.
/// </summary>
internal enum ImsaiFloppyArea
{
    /// <summary>
    ///  The IFM board's address space.
    /// </summary>
    Controller = 1
}
