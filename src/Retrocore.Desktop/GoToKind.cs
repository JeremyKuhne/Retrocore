// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  What a row of <see cref="GoTo"/> is.
/// </summary>
internal enum GoToKind
{
    /// <summary>
    ///  A machine file.
    /// </summary>
    Machine,

    /// <summary>
    ///  A title of a library.
    /// </summary>
    Title,

    /// <summary>
    ///  An image's file.
    /// </summary>
    Image,

    /// <summary>
    ///  The disk or tape in a drive of the machine shown.
    /// </summary>
    Drive,

    /// <summary>
    ///  Every title that has the words typed.
    /// </summary>
    Titles
}
