// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  How often the app looks for a newer version of itself without being asked.
/// </summary>
internal enum UpdateChecks
{
    /// <summary>
    ///  Only when the person asks.
    /// </summary>
    Never,

    /// <summary>
    ///  Once a day.
    /// </summary>
    Daily,

    /// <summary>
    ///  Once a week.
    /// </summary>
    Weekly
}
