// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.S100;

namespace Retrocore.Tests;

public sealed partial class S100CardTests
{
    /// <summary>
    ///  A minimal S-100 bus that leaves <see cref="IS100Bus.ReadDma"/> and <see cref="IS100Bus.Deposit"/> on their
    ///  interface defaults so tests can verify fallback delegation.
    /// </summary>
    private sealed class DefaultDmaBus : IS100Bus
    {
        private readonly byte[] _memory = new byte[0x10000];

        /// <summary>
        ///  Gets the number of calls to <see cref="Read"/>.
        /// </summary>
        public int ReadCalls { get; private set; }

        /// <summary>
        ///  Gets the number of calls to <see cref="Write"/>.
        /// </summary>
        public int WriteCalls { get; private set; }

        /// <inheritdoc/>
        public byte Read(ushort address)
        {
            ReadCalls++;
            return _memory[address];
        }

        /// <inheritdoc/>
        public void Write(ushort address, byte value)
        {
            WriteCalls++;
            _memory[address] = value;
        }

        /// <inheritdoc/>
        public byte Peek(ushort address) => _memory[address];

        /// <inheritdoc/>
        public byte In(ushort port) => 0xFF;

        /// <inheritdoc/>
        public void Out(ushort port, byte value)
        {
        }

        /// <inheritdoc/>
        public byte PeekPort(byte port) => 0xFF;
    }
}
