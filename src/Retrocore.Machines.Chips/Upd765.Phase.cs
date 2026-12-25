// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Upd765
{
    /// <summary>
    ///  Where the controller is in a command.
    /// </summary>
    private enum Phase
    {
        /// <summary>
        ///  Taking a command's bytes, or waiting for its first.
        /// </summary>
        Command,

        /// <summary>
        ///  Waiting for the head to load.
        /// </summary>
        Loading,

        /// <summary>
        ///  Waiting for the index hole, which read a track and format a track start from.
        /// </summary>
        AwaitingIndex,

        /// <summary>
        ///  Looking for an ID field.
        /// </summary>
        Searching,

        /// <summary>
        ///  Reading the ID field that read ID found.
        /// </summary>
        ReadingId,

        /// <summary>
        ///  Reading a sector's data.
        /// </summary>
        Reading,

        /// <summary>
        ///  Writing a sector's data.
        /// </summary>
        Writing,

        /// <summary>
        ///  Comparing a sector's data with the program's.
        /// </summary>
        Scanning,

        /// <summary>
        ///  Passing the CRC after a sector's data.
        /// </summary>
        Ending,

        /// <summary>
        ///  Writing a track's fields.
        /// </summary>
        Formatting,

        /// <summary>
        ///  Giving the results.
        /// </summary>
        Result
    }
}
