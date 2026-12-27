// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  What is done with details that wait to be reviewed.
/// </summary>
internal enum ReviewAction
{
    /// <summary>
    ///  They are right.
    /// </summary>
    Accept,

    /// <summary>
    ///  One is something else, which is typed.
    /// </summary>
    Edit,

    /// <summary>
    ///  They are wrong, and the entries are to have none.
    /// </summary>
    Clear
}
