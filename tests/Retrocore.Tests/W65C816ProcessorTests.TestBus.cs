// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;

namespace Retrocore.Tests;

public sealed partial class W65C816ProcessorTests
{
    /// <summary>
    ///  A sparse, isolated RAM image that exposes each completed bus request to its test.
    /// </summary>
    /// <param name="bytes">The bytes supplied by the test.</param>
    internal sealed class TestBus(IEnumerable<(uint Address, byte Value)> bytes) : ISignaledBus<uint, byte, W65C816BusAccess>
    {
        private readonly Dictionary<uint, byte> _bytes = bytes.ToDictionary(entry => entry.Address, entry => entry.Value);

        /// <summary>
        ///  Gets the count of calls from the CPU, not the number of input clocks.
        /// </summary>
        internal int Transfers { get; private set; }

        /// <summary>
        ///  Gets or sets the delay to return once on the next access.
        /// </summary>
        internal byte NextWait { get; set; }

        /// <summary>
        ///  Reads a byte without counting a CPU transfer.
        /// </summary>
        /// <param name="address">The address supplied by the test or written by the CPU.</param>
        /// <returns>The initialized byte.</returns>
        internal byte ValueAt(uint address) => _bytes.TryGetValue(address, out byte value)
            ? value
            : throw new AssertFailedException($"The test did not supply a byte at ${address:X6}.");

        /// <inheritdoc/>
        public BusResponse Read(uint address, W65C816BusAccess access, out byte value)
        {
            value = ValueAt(address);
            return Acknowledge();
        }

        /// <inheritdoc/>
        public BusResponse Write(uint address, W65C816BusAccess access, byte value)
        {
            _bytes[address] = value;
            return Acknowledge();
        }

        private BusResponse Acknowledge()
        {
            Transfers++;
            byte clocks = NextWait;
            NextWait = 0;
            return new(BusEnding.Acknowledged, clocks);
        }
    }
}
