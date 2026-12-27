// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What copying a title does when the other library has it already.
/// </summary>
internal enum TitleChoice
{
    /// <summary>
    ///  The releases, images and details that the title there lacks are added to it.
    /// </summary>
    Add,

    /// <summary>
    ///  The title is not copied, and the one there stays as it is.
    /// </summary>
    Leave,

    /// <summary>
    ///  The title is copied as one of its own, beside the one there.
    /// </summary>
    Separate
}
