// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Hosting;

internal sealed unsafe partial class WindowsMidiPort
{
    /// <summary>
    ///  Windows's <c>MIDIOUTCAPSW</c>.
    /// </summary>
    [StructLayout(LayoutKind.Sequential, Pack = 1)]
    private struct Capabilities
    {
        /// <summary>
        ///  The maker.
        /// </summary>
        public ushort Manufacturer;

        /// <summary>
        ///  The product.
        /// </summary>
        public ushort Product;

        /// <summary>
        ///  The driver's version.
        /// </summary>
        public uint DriverVersion;

        /// <summary>
        ///  The name, which ends with a null.
        /// </summary>
        public fixed char Name[32];

        /// <summary>
        ///  Whether it is a port or a kind of synthesizer.
        /// </summary>
        public ushort Technology;

        /// <summary>
        ///  A synthesizer's voices.
        /// </summary>
        public ushort Voices;

        /// <summary>
        ///  A synthesizer's notes at once.
        /// </summary>
        public ushort Notes;

        /// <summary>
        ///  A synthesizer's channels, a bit for each.
        /// </summary>
        public ushort Channels;

        /// <summary>
        ///  What else it can do.
        /// </summary>
        public uint Support;
    }
}
