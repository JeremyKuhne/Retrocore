// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  What a <see cref="ShrinkItThread"/> is of, by the numbers NuFX gives it.
/// </summary>
internal enum ShrinkItThreadClass
{
    /// <summary>
    ///  A comment or an icon.
    /// </summary>
    Message = 0,

    /// <summary>
    ///  Something for the program that unpacks the archive to do, such as to make a directory.
    /// </summary>
    Control = 1,

    /// <summary>
    ///  A file's fork or a disk's blocks.
    /// </summary>
    Data = 2,

    /// <summary>
    ///  The file's name.
    /// </summary>
    FileName = 3
}
