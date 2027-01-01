// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Devices;
using Retrocore.Machines.S100;
using Retrocore.Machines.Sol;

namespace Retrocore.Tests;

public sealed partial class SolHeliosTests
{
    /// <summary>
    ///  Minimal test card claiming a single I/O port to exercise <see cref="SolBus"/> port-overlap validation.
    /// </summary>
    /// <param name="port">The I/O port claimed by this card.</param>
    private sealed class PortClaimCard(byte port) : IS100Card
    {
        /// <inheritdoc/>
        public IReadOnlyList<IDevice> Devices => [];

        /// <inheritdoc/>
        public bool Holds => false;

        /// <inheritdoc/>
        public MemoryKind Answers(ushort address) => MemoryKind.None;

        /// <inheritdoc/>
        public byte Read(ushort address) => 0xFF;

        /// <inheritdoc/>
        public byte Peek(ushort address) => 0xFF;

        /// <inheritdoc/>
        public void Tick(ushort address, bool reading)
        {
        }

        /// <inheritdoc/>
        public bool AnswersPort(byte candidate) => candidate == port;
    }
}
