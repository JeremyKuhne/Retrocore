// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  What a host can do to a device's media.
/// </summary>
[Flags]
public enum MediaOperations : byte
{
    /// <summary>
    ///  The media is fixed, as when it is given at power-up.
    /// </summary>
    None = 0,

    /// <summary>
    ///  Media can be inserted.
    /// </summary>
    Insert = 1,

    /// <summary>
    ///  Media can be ejected.
    /// </summary>
    Eject = 2,

    /// <summary>
    ///  Blank media can be inserted to record onto, as a tape.
    /// </summary>
    Record = 4,

    /// <summary>
    ///  The media's write protection can be changed, as by covering a disk's notch.
    /// </summary>
    WriteProtect = 8,

    /// <summary>
    ///  The media, with what the machine wrote to it, can be saved to an image file.
    /// </summary>
    Save = 16,

    /// <summary>
    ///  The deck has keys pressed on the tape in it, PLAY, STOP and REWIND, and RECORD records onto that tape, or a
    ///  blank one, in place, as a Datasette's do; a recorder without them records to a file named first.
    /// </summary>
    Keys = 32,

    /// <summary>
    ///  A folder on the host can be inserted as the medium, its files the medium's, as a disk drive served by a host
    ///  serves one.
    /// </summary>
    Folder = 64,

    /// <summary>
    ///  The paper can be moved to the start of the next page, as with a printer's knob.
    /// </summary>
    NextPage = 128
}
