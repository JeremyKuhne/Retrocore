// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.S100;

namespace Retrocore.Tests;

public sealed partial class S100CardTests
{
    /// <summary>
    ///  An S-100 bus with one card slot that separates CPU <c>DBIN</c> reads and CPU writes from DMA
    ///  <see cref="ReadDma"/> and <see cref="Deposit"/> transfers.
    /// </summary>
    /// <param name="card">The fitted S-100 card.</param>
    private sealed class TestS100Bus(IS100Card card) : IS100Bus
    {
        private readonly byte[] _memory = new byte[0x10000];

        /// <summary>
        ///  Gets the fitted card.
        /// </summary>
        public IS100Card Card { get; } = card;

        /// <summary>
        ///  Gets the number of CPU <see cref="Read"/> (<c>DBIN</c>) strobes observed.
        /// </summary>
        public int CpuReadCount { get; private set; }

        /// <summary>
        ///  Gets the number of CPU <see cref="Write"/> strobes observed.
        /// </summary>
        public int CpuWriteCount { get; private set; }

        /// <summary>
        ///  Gets the number of DMA <see cref="ReadDma"/> reads observed.
        /// </summary>
        public int DmaReadCount { get; private set; }

        /// <summary>
        ///  Gets the number of bus-master <see cref="Deposit"/> writes observed.
        /// </summary>
        public int DepositCount { get; private set; }

        /// <inheritdoc/>
        public byte Read(ushort address)
        {
            CpuReadCount++;
            return Card.Answers(address) != MemoryKind.None ? Card.Read(address) : _memory[address];
        }

        /// <inheritdoc/>
        public void Write(ushort address, byte value)
        {
            CpuWriteCount++;
            if (Card.Answers(address) == MemoryKind.None) { _memory[address] = value; }
        }

        /// <inheritdoc/>
        public byte Peek(ushort address) =>
            Card.Answers(address) != MemoryKind.None ? Card.Peek(address) : _memory[address];

        /// <inheritdoc/>
        public byte ReadDma(ushort address)
        {
            DmaReadCount++;
            return Card.Answers(address) != MemoryKind.None ? Card.Read(address) : _memory[address];
        }

        /// <inheritdoc/>
        public void Deposit(ushort address, byte value)
        {
            DepositCount++;
            if (Card.Answers(address) == MemoryKind.None) { _memory[address] = value; }
        }

        /// <summary>
        ///  Seeds RAM directly without incrementing CPU or DMA transfer counters.
        /// </summary>
        /// <param name="address">The start address.</param>
        /// <param name="bytes">The bytes to load.</param>
        public void Load(ushort address, ReadOnlySpan<byte> bytes) => bytes.CopyTo(_memory.AsSpan(address));

        /// <inheritdoc/>
        public byte In(ushort port)
        {
            byte number = (byte)port;
            return Card.AnswersPort(number) ? Card.ReadPort(number) : (byte)0xFF;
        }

        /// <inheritdoc/>
        public void Out(ushort port, byte value)
        {
            byte number = (byte)port;
            if (Card.AnswersPort(number)) { Card.WritePort(number, value); }
        }

        /// <inheritdoc/>
        public byte PeekPort(byte port) => Card.AnswersPort(port) ? Card.PeekPort(port) : (byte)0xFF;
    }
}
