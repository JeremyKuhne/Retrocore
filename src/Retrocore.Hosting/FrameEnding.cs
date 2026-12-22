// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  How a tracked call or interrupt ended.
/// </summary>
internal enum FrameEnding
{
    /// <summary>
    ///  Its return address was popped, or its routine returned through a register that held it.
    /// </summary>
    Returned,

    /// <summary>
    ///  It was overwritten, replaced or forgotten without returning.
    /// </summary>
    Lost
}
