// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Hosting;

internal sealed unsafe partial class WindowsMidiPort
{
    /// <summary>
    ///  Windows's <c>MIDIHDR</c>, whose header file packs it.
    /// </summary>
    [StructLayout(LayoutKind.Sequential, Pack = 1)]
    private struct Header
    {
        /// <summary>
        ///  The message.
        /// </summary>
        public byte* Data;

        /// <summary>
        ///  The buffer's length.
        /// </summary>
        public uint Length;

        /// <summary>
        ///  The message's length in the buffer.
        /// </summary>
        public uint Recorded;

        /// <summary>
        ///  The program's own value.
        /// </summary>
        public nuint User;

        /// <summary>
        ///  What the device has done with it.
        /// </summary>
        public uint Flags;

        /// <summary>
        ///  Kept for the driver.
        /// </summary>
        public nuint Next;

        /// <summary>
        ///  Kept for the driver.
        /// </summary>
        public nuint Reserved;

        /// <summary>
        ///  Where a callback happens in a stream.
        /// </summary>
        public uint Offset;

        /// <summary>
        ///  Kept for the driver.
        /// </summary>
        public fixed ulong MoreReserved[8];
    }
}
