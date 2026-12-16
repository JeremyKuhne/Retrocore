// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  One track of a Digital Data Pack: its magnetization along the tape, kept as the places where the flux changes.
/// </summary>
/// <remarks>
///  <para>
///   A place on the tape is measured in tape units: the length that passes the head in one E cycle (a microsecond) at
///   the normal speed of 20 inches per second, so a bit cell, 70 µs, is 70 units. The bits are bi-phase mark
///   (Technical Reference Manual, 2.3.5): the flux changes at every cell's start, and a 1 changes it again within the
///   cell, at 31 µs as MAME's <c>adam_cas.cpp</c> puts it.
///  </para>
/// </remarks>
internal sealed class AdamTapeTrack
{
    /// <summary>
    ///  The length of a bit cell, in tape units.
    /// </summary>
    public const int CellLength = 70;

    /// <summary>
    ///  Where a 1's second flux change falls in its cell, in tape units.
    /// </summary>
    public const int OneChange = 31;

    /// <summary>
    ///  The tape's length, in tape units: 300 feet at 20 inches per second (section 2.3.4).
    /// </summary>
    public const int Length = 180_000_000;

    private readonly List<int> _changes;
    private bool _firstNegative;
    private int _cursor;
    private int _cursorPosition;

    /// <summary>
    ///  Creates a track from its flux changes.
    /// </summary>
    /// <param name="firstNegative">Whether the flux is negative at the tape's start.</param>
    /// <param name="changes">The places the flux changes, rising, each over 0.</param>
    public AdamTapeTrack(bool firstNegative, List<int> changes)
    {
        _firstNegative = firstNegative;
        _changes = changes;
    }

    /// <summary>
    ///  Gets the places the flux changes.
    /// </summary>
    public IReadOnlyList<int> Changes => _changes;

    /// <summary>
    ///  Gets whether the flux is negative at a place.
    /// </summary>
    /// <param name="position">The place, in tape units.</param>
    /// <returns><see langword="true"/> where it is negative.</returns>
    public bool IsNegative(int position)
    {
        // The cursor counts the changes at or before the last place asked for; the tape moves a few units at a time.
        if (position < _cursorPosition)
        {
            while (_cursor > 0 && _changes[_cursor - 1] > position) { _cursor--; }
        }
        else
        {
            while (_cursor < _changes.Count && _changes[_cursor] <= position) { _cursor++; }
        }

        _cursorPosition = position;
        return _firstNegative ^ ((_cursor & 1) != 0);
    }

    /// <summary>
    ///  Records over part of the track.
    /// </summary>
    /// <param name="start">The first place written.</param>
    /// <param name="end">The place after the last written.</param>
    /// <param name="startNegative">Whether the written flux is negative at <paramref name="start"/>.</param>
    /// <param name="changes">The places the written flux changes, rising, between the two.</param>
    public void Write(int start, int end, bool startNegative, IReadOnlyList<int> changes)
    {
        if (end <= start) { return; }
        bool afterNegative = IsNegative(end);
        bool endNegative = startNegative ^ ((changes.Count & 1) != 0);
        List<int> written = [];
        if (start <= 0)
        {
            _firstNegative = startNegative;
        }
        else if (IsNegative(start - 1) != startNegative)
        {
            written.Add(start);
        }

        written.AddRange(changes);
        if (endNegative != afterNegative) { written.Add(end); }

        int first = LowerBound(Math.Max(start, 1));
        int last = LowerBound(end + 1);
        _changes.RemoveRange(first, last - first);
        _changes.InsertRange(first, written);
        _cursor = 0;
        _cursorPosition = 0;
    }

    // The index of the first change at or after a place.
    private int LowerBound(int position)
    {
        int index = _changes.BinarySearch(position);
        if (index < 0) { return ~index; }
        while (index > 0 && _changes[index - 1] == position) { index--; }
        return index;
    }
}
