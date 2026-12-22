// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What copying does with a file whose name is taken where it goes.
/// </summary>
public enum NameTaken
{
    /// <summary>
    ///  Leaves the file that is there, and reports the new one as not copied.
    /// </summary>
    Refuse,

    /// <summary>
    ///  Replaces the file that is there. A directory does not replace a file, nor a file a directory.
    /// </summary>
    Replace,

    /// <summary>
    ///  Copies under the name with a number, before its type or extension so that the copy keeps it.
    /// </summary>
    KeepBoth,

    /// <summary>
    ///  Leaves the file that is there, and says nothing.
    /// </summary>
    Skip
}
