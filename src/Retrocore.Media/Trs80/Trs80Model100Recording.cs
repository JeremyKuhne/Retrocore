// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Trs80;

/// <summary>
///  A file as it is found on a Model 100's tape.
/// </summary>
/// <param name="File">The file. The bytes of one whose data does not read are its header's ten after the name.</param>
/// <param name="IsWhole">Whether its data reads.</param>
/// <param name="Start">
///  The 80C85's cycles from the tape's start to the header's leader, with the motor's wait before it.
/// </param>
/// <param name="HeaderEnd">The cycles to the end of the header and the zeros after it.</param>
/// <param name="Name">The six bytes of its name on the tape, which can be others than a new file's has.</param>
internal sealed record Trs80Model100Recording(Trs80Model100TapeFile File, bool IsWhole, long Start, long HeaderEnd, byte[] Name)
{
    /// <summary>
    ///  Gets whether a block that is no part of the file, such as one of a file whose header does not read, is between
    ///  it and the next one, or before the first.
    /// </summary>
    internal bool HasOthers { get; init; }
}
