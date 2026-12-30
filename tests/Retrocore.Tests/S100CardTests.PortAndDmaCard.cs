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
    ///  A port-addressed S-100 DMA controller card that asserts <c>HOLD*</c>, waits for <c>HLDA</c>, and copies a
    ///  burst of bytes one byte per granted clock state through <see cref="IS100Bus.ReadDma"/> and
    ///  <see cref="IS100Bus.Deposit"/>.
    /// </summary>
    private sealed class PortAndDmaCard : IS100Card
    {
        /// <summary>
        ///  The command (write) and status (read) port.
        /// </summary>
        public const byte CommandStatusPort = 0xF0;

        /// <summary>
        ///  The DMA source address low-byte port.
        /// </summary>
        public const byte SourceLowPort = 0xF1;

        /// <summary>
        ///  The DMA source address high-byte port.
        /// </summary>
        public const byte SourceHighPort = 0xF2;

        /// <summary>
        ///  The DMA destination address low-byte port.
        /// </summary>
        public const byte DestinationLowPort = 0xF3;

        /// <summary>
        ///  The DMA destination address high-byte port.
        /// </summary>
        public const byte DestinationHighPort = 0xF4;

        /// <summary>
        ///  The DMA byte-count port.
        /// </summary>
        public const byte LengthPort = 0xF5;

        /// <summary>
        ///  Status bit set while <see cref="RequestsHold"/> is active.
        /// </summary>
        public const byte BusyBit = 0x01;

        /// <summary>
        ///  Read-cleared status bit latched when a DMA burst completes.
        /// </summary>
        public const byte DoneLatchBit = 0x80;

        /// <summary>
        ///  Command value that starts a configured DMA burst.
        /// </summary>
        public const byte StartCopyCommand = 0x01;

        private ushort _source;
        private ushort _destination;
        private byte _configuredLength;
        private byte _remaining;
        private int _ticksUntilHold;
        private bool _doneLatch;

        /// <summary>
        ///  Gets the number of <see cref="StepDma"/> clocks observed while <see cref="RequestsHold"/> was active
        ///  before the processor asserted <c>HLDA</c>.
        /// </summary>
        public int StepsWaitingForGrant { get; private set; }

        /// <summary>
        ///  Gets the number of bytes transferred while <c>HLDA</c> was active.
        /// </summary>
        public int BytesTransferred { get; private set; }

        /// <inheritdoc/>
        public IReadOnlyList<IDevice> Devices => [];

        /// <inheritdoc/>
        public bool Holds => false;

        /// <inheritdoc/>
        public bool RequestsHold => _remaining > 0;

        /// <inheritdoc/>
        public MemoryKind Answers(ushort address) => MemoryKind.None;

        /// <inheritdoc/>
        public byte Read(ushort address) => 0xFF;

        /// <inheritdoc/>
        public byte Peek(ushort address) => 0xFF;

        /// <inheritdoc/>
        public void Tick(ushort address, bool reading)
        {
            if (_ticksUntilHold > 0 && --_ticksUntilHold == 0)
            {
                _doneLatch = false;
                _remaining = _configuredLength;
            }
        }

        /// <inheritdoc/>
        public bool AnswersPort(byte port) => port is >= CommandStatusPort and <= LengthPort;

        /// <inheritdoc/>
        public byte PeekPort(byte port) => port switch
        {
            CommandStatusPort => (byte)((RequestsHold ? BusyBit : 0) | (_doneLatch ? DoneLatchBit : 0)),
            SourceLowPort => (byte)_source,
            SourceHighPort => (byte)(_source >> 8),
            DestinationLowPort => (byte)_destination,
            DestinationHighPort => (byte)(_destination >> 8),
            LengthPort => RequestsHold ? _remaining : _configuredLength,
            _ => 0xFF
        };

        /// <inheritdoc/>
        public byte ReadPort(byte port)
        {
            byte value = PeekPort(port);
            if (port == CommandStatusPort) { _doneLatch = false; }
            return value;
        }

        /// <inheritdoc/>
        public void WritePort(byte port, byte value)
        {
            switch (port)
            {
                case CommandStatusPort when value == StartCopyCommand:
                    _doneLatch = false;
                    _remaining = _configuredLength;
                    break;
                case SourceLowPort:
                    _source = (ushort)((_source & 0xFF00) | value);
                    break;
                case SourceHighPort:
                    _source = (ushort)((_source & 0x00FF) | (value << 8));
                    break;
                case DestinationLowPort:
                    _destination = (ushort)((_destination & 0xFF00) | value);
                    break;
                case DestinationHighPort:
                    _destination = (ushort)((_destination & 0x00FF) | (value << 8));
                    break;
                case LengthPort:
                    _configuredLength = value;
                    break;
            }
        }

        /// <inheritdoc/>
        public void Reset()
        {
            _source = 0;
            _destination = 0;
            _configuredLength = 0;
            _remaining = 0;
            _ticksUntilHold = 0;
            _doneLatch = false;
            StepsWaitingForGrant = 0;
            BytesTransferred = 0;
        }

        /// <summary>
        ///  Schedules a DMA burst to assert <see cref="RequestsHold"/> after a fixed number of <see cref="Tick"/>
        ///  clocks, modelling an asynchronous controller such as a disk sector reaching its data field mid-instruction.
        /// </summary>
        /// <param name="source">The starting source address.</param>
        /// <param name="destination">The starting destination address.</param>
        /// <param name="length">The number of bytes to copy.</param>
        /// <param name="ticksUntilHold">The <see cref="Tick"/> calls before <see cref="RequestsHold"/> asserts.</param>
        public void ScheduleBurst(ushort source, ushort destination, byte length, int ticksUntilHold)
        {
            _source = source;
            _destination = destination;
            _configuredLength = length;
            _remaining = 0;
            _ticksUntilHold = ticksUntilHold;
            _doneLatch = false;
        }

        /// <inheritdoc/>
        public void StepDma(bool busReleased, IS100Bus bus)
        {
            if (_remaining == 0) { return; }
            if (!busReleased)
            {
                StepsWaitingForGrant++;
                return;
            }

            byte data = bus.ReadDma(_source++);
            bus.Deposit(_destination++, (byte)(data ^ 0xFF));
            BytesTransferred++;
            _remaining--;
            if (_remaining == 0) { _doneLatch = true; }
        }
    }
}
