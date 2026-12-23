// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Globalization;
using System.Runtime.InteropServices;

namespace Retrocore.Hosting;

/// <summary>
///  Bytes being edited in hex: a file's, which can grow and shrink, or a sector's, which has one length. Each change can
///  be undone, and made again.
/// </summary>
internal sealed class ByteDocument
{
    private readonly List<byte> _bytes;
    private SortedSet<int> _marks = [];

    // The changes, each with where it is, and the bytes that were there and are there since.
    private readonly Stack<(int Offset, byte[] Old, byte[] New)> _done = new();
    private readonly Stack<(int Offset, byte[] Old, byte[] New)> _undone = new();

    // How many steps the bytes stored last have, or -1 when no undo leads there.
    private int _stored;

    /// <summary>
    ///  Starts with some bytes.
    /// </summary>
    /// <param name="contents">The bytes.</param>
    /// <param name="isFixed">Whether there are always as many.</param>
    internal ByteDocument(ReadOnlySpan<byte> contents, bool isFixed = false)
    {
        _bytes = [.. contents];
        IsFixed = isFixed;
    }

    /// <summary>
    ///  Gets whether the number of bytes stays as it is.
    /// </summary>
    internal bool IsFixed { get; }

    /// <summary>
    ///  Gets the number of bytes.
    /// </summary>
    internal int Length => _bytes.Count;

    /// <summary>
    ///  Gets the bytes, until the next change.
    /// </summary>
    internal ReadOnlySpan<byte> Bytes => CollectionsMarshal.AsSpan(_bytes);

    /// <summary>
    ///  Gets whether there are changes since the bytes were read or last stored.
    /// </summary>
    internal bool IsChanged => _stored != _done.Count;

    /// <summary>
    ///  Gets how many times the bytes have changed, by which one who shows them knows that they have.
    /// </summary>
    internal int Version { get; private set; }

    /// <summary>
    ///  Gets the places that are marked, such as where an instruction starts. They move with the bytes there, stay where
    ///  those are typed over, and go when those are deleted.
    /// </summary>
    internal IReadOnlySet<int> Marks => _marks;

    /// <summary>
    ///  Marks a place, or takes its mark away.
    /// </summary>
    /// <param name="offset">The place.</param>
    internal void ToggleMark(int offset)
    {
        if (!_marks.Remove(offset)) { _marks.Add(offset); }
    }

    /// <summary>
    ///  Puts bytes in the place of others: over them, between them, or in none's place to delete them.
    /// </summary>
    /// <param name="offset">The first byte's offset.</param>
    /// <param name="count">How many are replaced.</param>
    /// <param name="with">The bytes that replace them.</param>
    /// <param name="joins">
    ///  Whether it goes on with the change before it when that left these same bytes, as a byte's second digit does.
    /// </param>
    /// <returns>Whether they were replaced: not where the length is fixed and would change, or none would.</returns>
    internal bool Replace(int offset, int count, ReadOnlySpan<byte> with, bool joins = false)
    {
        if ((IsFixed && count != with.Length) || (count == 0 && with.IsEmpty)) { return false; }
        byte[] old = Bytes.Slice(offset, count).ToArray();
        if (_stored > _done.Count) { _stored = -1; }
        _undone.Clear();
        if (joins && IsChanged && _done.TryPeek(out var last) && last.Offset == offset && last.New.Length == count)
        {
            old = _done.Pop().Old;
        }

        _done.Push((offset, old, with.ToArray()));
        Put(offset, count, with);
        return true;
    }

    /// <summary>
    ///  Takes back the last change.
    /// </summary>
    /// <returns>Where the bytes are that it put back, or null when there is none.</returns>
    internal (int Offset, int Length)? Undo()
    {
        if (!_done.TryPop(out var step)) { return null; }
        _undone.Push(step);
        Put(step.Offset, step.New.Length, step.Old);
        return (step.Offset, step.Old.Length);
    }

    /// <summary>
    ///  Makes the change again that was taken back last.
    /// </summary>
    /// <returns>Where the bytes are that it put there, or null when there is none.</returns>
    internal (int Offset, int Length)? Redo()
    {
        if (!_undone.TryPop(out var step)) { return null; }
        _done.Push(step);
        Put(step.Offset, step.Old.Length, step.New);
        return (step.Offset, step.New.Length);
    }

    /// <summary>
    ///  Takes note that the bytes are stored, and what they read as now: a file system can add to them, as CP/M fills a
    ///  file's last record, and a DOS text file reads without the zeros after its end. The changes before that can then
    ///  no longer be undone; they can when the bytes are the same.
    /// </summary>
    /// <param name="contents">The bytes as they are stored.</param>
    internal void Stored(ReadOnlySpan<byte> contents)
    {
        if (!Bytes.SequenceEqual(contents))
        {
            _bytes.Clear();
            _bytes.AddRange(contents);
            _done.Clear();
            _undone.Clear();
            _marks.RemoveWhere(mark => mark >= Length);
            Version++;
        }

        _stored = _done.Count;
    }

    /// <summary>
    ///  Finds bytes, from an offset on and then from the start.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <param name="mask">The bits that are compared: text is found whether or not its top bits are set.</param>
    /// <param name="from">The offset to start at.</param>
    /// <returns>Their offset, or -1.</returns>
    internal int Find(ReadOnlySpan<byte> bytes, byte mask, int from)
    {
        int places = Length - bytes.Length + 1;
        if (bytes.IsEmpty || places <= 0) { return -1; }
        for (int tried = 0; tried < places; tried++)
        {
            int at = (Math.Min(from, places) + tried) % places;
            int same = 0;
            while (same < bytes.Length && ((_bytes[at + same] ^ bytes[same]) & mask) == 0) { same++; }
            if (same == bytes.Length) { return at; }
        }

        return -1;
    }

    /// <summary>
    ///  Reads bytes as they are typed: hex digits in twos, with or without spaces and <c>$</c> before them, or text in
    ///  quotes.
    /// </summary>
    /// <param name="typed">What was typed.</param>
    /// <returns>The bytes, and the bits that matter to find them, or null when it is neither.</returns>
    internal static (byte[] Bytes, byte Mask)? Parse(string typed)
    {
        ReadOnlySpan<char> text = typed.AsSpan().Trim();
        if (text.Length > 2 && text[0] is '"' or '\'' && text[^1] == text[0])
        {
            text = text[1..^1];
            return text.ContainsAnyExceptInRange(' ', '~') ? null : (System.Text.Encoding.ASCII.GetBytes(text.ToString()), 0x7F);
        }

        List<byte> bytes = [];
        foreach (Range range in text.SplitAny(" ,\t\r\n"))
        {
            ReadOnlySpan<char> part = text[range];
            if (part.StartsWith("$")) { part = part[1..]; }
            if (part.Length % 2 != 0) { return null; }
            for (int index = 0; index < part.Length; index += 2)
            {
                if (!byte.TryParse(part.Slice(index, 2), NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture, out byte value))
                {
                    return null;
                }

                bytes.Add(value);
            }
        }

        return bytes.Count == 0 ? null : ([.. bytes], 0xFF);
    }

    /// <summary>
    ///  Says what the byte at an offset is, and the word that starts there.
    /// </summary>
    /// <param name="offset">The offset.</param>
    /// <param name="bigEndian">Whether a word has its high byte first, as the 6809's have.</param>
    /// <returns>What to show.</returns>
    internal string Describe(int offset, bool bigEndian)
    {
        string at = $"Offset {offset:N0} (${offset:X}) of {Length:N0}";
        ReadOnlySpan<byte> bytes = Bytes[offset..];
        if (bytes.IsEmpty) { return at; }
        byte value = bytes[0];
        string signed = value >= 0x80 ? $" or {(sbyte)value}" : "";
        string character = (value & 0x7F) is >= 0x20 and < 0x7F ? $"  '{(char)(value & 0x7F)}'" : "";
        string said = $"{at}  ·  ${value:X2}  {value}{signed}  %{value:B8}{character}";
        if (bytes.Length < 2) { return said; }
        ushort word = bigEndian ? BinaryPrimitives.ReadUInt16BigEndian(bytes) : BinaryPrimitives.ReadUInt16LittleEndian(bytes);
        return $"{said}  ·  Word ${word:X4}  {word}";
    }

    private void Put(int offset, int count, ReadOnlySpan<byte> with)
    {
        Version++;
        if (with.Length != count && _marks.Count != 0)
        {
            int by = with.Length - count;
            int kept = offset + Math.Min(count, with.Length);
            _marks = [.. _marks.Where(mark => mark < kept || mark >= offset + count).Select(mark => mark < kept ? mark : mark + by)];
        }

        int over = Math.Min(count, with.Length);
        with[..over].CopyTo(CollectionsMarshal.AsSpan(_bytes)[offset..]);
        if (count > over) { _bytes.RemoveRange(offset + over, count - over); }
        if (with.Length > over) { _bytes.InsertRange(offset + over, with[over..]); }
    }
}
