// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  A list in an <see cref="AddImagesView"/>.
/// </summary>
internal enum AddImagesTab
{
    /// <summary>
    ///  The titles that are ready to add.
    /// </summary>
    Ready,

    /// <summary>
    ///  The titles to look at first.
    /// </summary>
    Look,

    /// <summary>
    ///  The images that a library has already.
    /// </summary>
    Already,

    /// <summary>
    ///  The images that are the same as another here.
    /// </summary>
    Twice,

    /// <summary>
    ///  The files that are no image a library can take.
    /// </summary>
    Others
}
