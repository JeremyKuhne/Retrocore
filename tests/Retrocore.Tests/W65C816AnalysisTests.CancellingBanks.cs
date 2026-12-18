// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using System.Collections;

namespace Retrocore.Tests;

public sealed partial class W65C816AnalysisTests
{
    /// <summary>
    ///  Triggers cancellation when the final bank is read for discovery, after topology validation.
    /// </summary>
    /// <param name="cancellation">The analysis token's source.</param>
    /// <param name="banks">The input projects.</param>
    private sealed class CancellingBanks(CancellationTokenSource cancellation, AnalysisProject[] banks) : IReadOnlyList<AnalysisProject>
    {
        private int _lastReads;

        /// <inheritdoc/>
        public int Count => banks.Length;

        /// <inheritdoc/>
        public AnalysisProject this[int index]
        {
            get
            {
                if (index == banks.Length - 1 && ++_lastReads == 2) { cancellation.Cancel(); }
                return banks[index];
            }
        }

        /// <inheritdoc/>
        public IEnumerator<AnalysisProject> GetEnumerator() => ((IEnumerable<AnalysisProject>)banks).GetEnumerator();

        IEnumerator IEnumerable.GetEnumerator() => GetEnumerator();
    }
}
