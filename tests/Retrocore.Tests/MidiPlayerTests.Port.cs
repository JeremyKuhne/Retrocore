// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Diagnostics;

namespace Retrocore.Tests;

public partial class MidiPlayerTests
{
    /// <summary>
    ///  A device that keeps what it gets and when.
    /// </summary>
    private sealed class Port : IMidiPort
    {
        private readonly List<(string Text, double At)> _messages = [];

        /// <inheritdoc/>
        public string Name => "Test";

        /// <summary>
        ///  Gets what has come.
        /// </summary>
        internal IReadOnlyList<(string Text, double At)> Messages
        {
            get
            {
                lock (_messages) { return [.. _messages]; }
            }
        }

        /// <inheritdoc/>
        public void Send(ReadOnlySpan<byte> message)
        {
            lock (_messages)
            {
                _messages.Add((Convert.ToHexString(message), (double)Stopwatch.GetTimestamp() / Stopwatch.Frequency));
            }
        }

        /// <summary>
        ///  Waits for messages.
        /// </summary>
        /// <param name="count">How many there are to be.</param>
        internal void WaitFor(int count) =>
            SpinWait.SpinUntil(() => Messages.Count >= count, TimeSpan.FromSeconds(20)).Should().BeTrue();

        /// <inheritdoc/>
        public void Dispose()
        {
        }
    }
}
