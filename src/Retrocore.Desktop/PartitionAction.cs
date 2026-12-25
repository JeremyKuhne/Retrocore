// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  What is asked of a hard disk's list of partitions (<see cref="PartitionsView"/>).
/// </summary>
internal enum PartitionAction
{
    /// <summary>
    ///  Makes a partition in free space.
    /// </summary>
    Add,

    /// <summary>
    ///  Moves the selected partition's end.
    /// </summary>
    Resize,

    /// <summary>
    ///  Moves the selected partition.
    /// </summary>
    Move,

    /// <summary>
    ///  Gives the selected partition an empty volume.
    /// </summary>
    Format,

    /// <summary>
    ///  Deletes the selected partition.
    /// </summary>
    Delete,

    /// <summary>
    ///  Gives the selected partition another name in the table.
    /// </summary>
    Rename,

    /// <summary>
    ///  Lists what else there is to do.
    /// </summary>
    More,

    /// <summary>
    ///  Takes the last change back.
    /// </summary>
    Undo,

    /// <summary>
    ///  Makes the last change taken back again.
    /// </summary>
    Redo,

    /// <summary>
    ///  Saves the image.
    /// </summary>
    Save,

    /// <summary>
    ///  Closes the list.
    /// </summary>
    Close
}
