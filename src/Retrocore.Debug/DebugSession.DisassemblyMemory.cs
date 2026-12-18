// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Debug;

internal sealed partial class DebugSession
{
    /// <summary>
    ///  Mapped memory whose source-byte comparisons are shared only within one disassembly request.
    /// </summary>
    /// <param name="memory">The memory view held stable by the session's request lock.</param>
    private sealed class DisassemblyMemory(IDebugMemory memory) : IDebugMemory, IAreaScopedMemory
    {
        /// <inheritdoc/>
        public bool ScopesAreas => memory is IAreaScopedMemory { ScopesAreas: true };

        /// <inheritdoc/>
        public byte Peek(uint address) => memory.Peek(address);

        /// <inheritdoc/>
        public Enum ReadArea(uint address) => memory.ReadArea(address);

        /// <inheritdoc/>
        public Dictionary<object, bool>? Findings { get; } = [with(ReferenceEqualityComparer.Instance)];
    }
}
