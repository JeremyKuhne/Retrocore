// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Tpdd;

namespace Retrocore.Machines.Chips.Tpdd;

public sealed partial class TpddDrive
{
    /// <summary>
    ///  A drive's captured state, from <see cref="CaptureState"/>: its mode, the request it is taking, what is
    ///  referenced and open, and its RAM.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It is a value only <see cref="RestoreState"/> reads. The disk or folder in the drive is the host's medium, and
    ///   is not captured, nor are the bytes the drive has sent that the line has not yet delivered.
    ///  </para>
    /// </remarks>
    public sealed class Snapshot
    {
        /// <summary>
        ///  Gets the drive's model.
        /// </summary>
        internal TpddModel Model { get; init; }

        /// <summary>
        ///  Gets whether the TPDD is in its FDC-emulation mode.
        /// </summary>
        internal bool Fdc { get; init; }

        /// <summary>
        ///  Gets the preamble's Z's counted so far.
        /// </summary>
        internal int Syncs { get; init; }

        /// <summary>
        ///  Gets the bytes of the request taken so far.
        /// </summary>
        internal int Received { get; init; }

        /// <summary>
        ///  Gets the request's bytes.
        /// </summary>
        internal byte[] Request { get; init; } = [];

        /// <summary>
        ///  Gets the referenced file's name.
        /// </summary>
        internal byte[] Reference { get; init; } = [];

        /// <summary>
        ///  Gets the referenced file's attribute.
        /// </summary>
        internal byte ReferenceAttribute { get; init; }

        /// <summary>
        ///  Gets the referenced file's bank.
        /// </summary>
        internal int ReferenceBank { get; init; }

        /// <summary>
        ///  Gets whether a file is referenced.
        /// </summary>
        internal bool Referenced { get; init; }

        /// <summary>
        ///  Gets each bank's place in its listing.
        /// </summary>
        internal int[] Cursor { get; init; } = [];

        /// <summary>
        ///  Gets how the open file is open, or 0.
        /// </summary>
        internal byte OpenMode { get; init; }

        /// <summary>
        ///  Gets the file open to read.
        /// </summary>
        internal byte[] ReadData { get; init; } = [];

        /// <summary>
        ///  Gets where the next read starts.
        /// </summary>
        internal int ReadOffset { get; init; }

        /// <summary>
        ///  Gets the FDC-emulation mode's line so far.
        /// </summary>
        internal string Line { get; init; } = "";

        /// <summary>
        ///  Gets the data an FDC-emulation command has taken so far.
        /// </summary>
        internal byte[] FdcData { get; init; } = [];

        /// <summary>
        ///  Gets the FDC-emulation command waiting for the computer.
        /// </summary>
        internal char FdcCommand { get; init; }

        /// <summary>
        ///  Gets its sector.
        /// </summary>
        internal int FdcSector { get; init; }

        /// <summary>
        ///  Gets its logical sector.
        /// </summary>
        internal int FdcLogical { get; init; }

        /// <summary>
        ///  Gets the bytes it awaits.
        /// </summary>
        internal int FdcAwaiting { get; init; }

        /// <summary>
        ///  Gets the TPDD-2's RAM, its sector buffer.
        /// </summary>
        internal byte[] Ram { get; init; } = [];

        /// <summary>
        ///  Gets whether the TPDD's listing is in progress.
        /// </summary>
        internal bool Listing { get; init; }

        /// <summary>
        ///  Gets whether the TPDD's listing is past the files with the asked-for attribute.
        /// </summary>
        internal bool SecondPass { get; init; }

        /// <summary>
        ///  Gets the requests that read.
        /// </summary>
        internal long Reads { get; init; }

        /// <summary>
        ///  Gets the requests that wrote.
        /// </summary>
        internal long Writes { get; init; }
    }
}
