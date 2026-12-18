// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Debug;

internal sealed partial class DebugSession
{
    /// <summary>
    ///  Memory for one listing: each byte of a memory view's 64K window read once, and whether it can be read at all,
    ///  as Retrocore Memory's grid shows, so a long data statement checked at each of its bytes reads memory only once.
    /// </summary>
    /// <param name="memory">The memory debug modules read, for its areas.</param>
    /// <param name="read">Reads a byte of the listing's space, or null where it cannot be read.</param>
    /// <param name="origin">Where the window starts: $0000 in a 16-bit space.</param>
    private sealed class ListingMemory(IDebugMemory memory, Func<long, byte?> read, long origin) : IDebugMemory, IAreaScopedMemory
    {
        // Each window address's byte plus one, -1 where it cannot be read, or 0 where it is not read yet.
        private readonly short[] _bytes = new short[ViewSize];

        /// <inheritdoc/>
        public bool ScopesAreas => memory is IAreaScopedMemory { ScopesAreas: true };

        /// <summary>
        ///  Gets where the window starts.
        /// </summary>
        public long Origin { get; } = origin;

        /// <summary>
        ///  Gets the address just past the window.
        /// </summary>
        public long End => Origin + ViewSize;

        /// <inheritdoc/>
        /// <remarks>
        ///  <para>
        ///   A byte outside the window, as a module can check, is read as it is asked for.
        ///  </para>
        /// </remarks>
        public byte Peek(uint address) => (byte)Math.Max(0, InWindow(address) ? Read(address) : read(address) ?? 0);

        /// <summary>
        ///  Gets whether a byte of the window can be read.
        /// </summary>
        /// <param name="address">The address, which may be outside the window.</param>
        /// <returns>Whether the byte is in the window and can be read.</returns>
        public bool Readable(long address) => InWindow(address) && Read(address) >= 0;

        /// <summary>
        ///  Gets whether an address is in the window.
        /// </summary>
        /// <param name="address">The address.</param>
        /// <returns>Whether it is.</returns>
        public bool InWindow(long address) => address >= Origin && address < End;

        /// <inheritdoc/>
        public Enum ReadArea(uint address) => memory.ReadArea(address);

        /// <inheritdoc/>
        public Enum WriteArea(uint address) => memory.WriteArea(address);

        /// <inheritdoc/>
        /// <remarks>
        ///  <para>
        ///   A listing's bytes are read once, so what a module finds holds for the rest of the request.
        ///  </para>
        /// </remarks>
        public Dictionary<object, bool>? Findings { get; } = [with(ReferenceEqualityComparer.Instance)];

        // The byte at an address of the window, or -1 where it cannot be read.
        private int Read(long address)
        {
            int index = (int)(address - Origin);
            if (_bytes[index] == 0) { _bytes[index] = read(address) is { } value ? (short)(value + 1) : (short)-1; }
            return _bytes[index] < 0 ? -1 : _bytes[index] - 1;
        }
    }
}
