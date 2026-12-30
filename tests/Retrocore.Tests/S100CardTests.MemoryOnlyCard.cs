// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Devices;
using Retrocore.Machines.S100;

namespace Retrocore.Tests;

public sealed partial class S100CardTests
{
    /// <summary>
    ///  A minimal memory-only S-100 card that relies on <see cref="IS100Card"/>'s default port, reset and DMA members.
    /// </summary>
    private sealed class MemoryOnlyCard : IS100Card
    {
        /// <inheritdoc/>
        public IReadOnlyList<IDevice> Devices => [];

        /// <inheritdoc/>
        public bool Holds => false;

        /// <inheritdoc/>
        public MemoryKind Answers(ushort address) => (address & 0xFF00) == 0xE800 ? MemoryKind.Rom : MemoryKind.None;

        /// <inheritdoc/>
        public byte Read(ushort address) => Peek(address);

        /// <inheritdoc/>
        public byte Peek(ushort address) => (byte)(address & 0xFF);

        /// <inheritdoc/>
        public void Tick(ushort address, bool reading)
        {
        }
    }
}
