// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A debug target that writes what it keeps between sessions to a file of its own when the session ends, and at the
///  recovery journal's checkpoints when it has changed, as the Model 100 keeps its RAM image, the Lisa its disk
///  controller's RAM and the TI-99/4A and the MSX a cartridge's battery-backed RAM, and an MSX2 its clock's memory. A
///  tape's recording is not one of these: it is a changed tape, saved as a disk is and kept in the recovery journal.
/// </summary>
internal interface IRecordingTarget
{
    /// <summary>
    ///  Gets what the file is called in a message, at the start of a sentence, such as <c>The RAM image</c>.
    /// </summary>
    string RecordingName { get; }

    /// <summary>
    ///  Writes what the target keeps to its file. A save that fails can be tried again, since nothing is let go.
    /// </summary>
    /// <exception cref="IOException">The file could not be written.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be written.</exception>
    void SaveRecordings();

    /// <summary>
    ///  Writes what the target keeps to its file if it has changed since it was last written, at a checkpoint, so a
    ///  host that ends without stopping loses only what changed since.
    /// </summary>
    /// <exception cref="IOException">The file could not be written.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be written.</exception>
    void CheckpointRecordings();
}
