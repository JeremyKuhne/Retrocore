// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using System.Text;

namespace Retrocore.Machines.States;

/// <summary>
///  Puts a save state's values in the parts of a machine made as the one that was saved was.
/// </summary>
/// <remarks>
///  <para>
///   One that fails leaves the machine half changed, so it is for a machine that has not run yet.
///  </para>
/// </remarks>
/// <param name="state">What a <see cref="StateWriter"/> wrote.</param>
public sealed class StateReader(ReadOnlyMemory<byte> state)
{
    private readonly HashSet<object> _read = [with(ReferenceEqualityComparer.Instance)];
    private ReadOnlyMemory<byte> _rest = state;

    /// <summary>
    ///  Gets whether everything has been read.
    /// </summary>
    public bool IsAtEnd => _rest.IsEmpty;

    /// <summary>
    ///  Reads a part's values into it.
    /// </summary>
    /// <param name="part">The part, or null where this machine has none.</param>
    /// <exception cref="SaveStateException">The state is not one of a machine made as this one is.</exception>
    public void Object(object? part)
    {
        StatePart saved = (StatePart)Value<byte>();
        StatePart expected = part is null ? StatePart.None : _read.Add(part) ? StatePart.Here : StatePart.Seen;
        if (saved != expected)
        {
            throw new SaveStateException(part is null
                ? "The state has a part that this machine doesn't."
                : $"The state and this machine differ in their {part.GetType().Name}.");
        }

        if (part is null || saved != StatePart.Here) { return; }
        string name = Text() ?? "";
        ulong layout = Value<ulong>();
        if (part is not IStateful stateful || part.GetType().Name != name)
        {
            throw new SaveStateException($"The state has a {name} where this machine has a {part.GetType().Name}.");
        }

        if (stateful.StateLayout != layout)
        {
            throw new SaveStateException(
                $"The state is from another version of Retrocore, whose {name} kept its values differently.");
        }

        stateful.ReadState(this);
    }

    /// <summary>
    ///  Reads the values of each part of a list into it.
    /// </summary>
    /// <typeparam name="T">The parts' type.</typeparam>
    /// <param name="parts">The parts.</param>
    public void Objects<T>(IReadOnlyCollection<T?>? parts) where T : class
    {
        int count = parts?.Count ?? -1;
        if (Value<int>() != count) { throw new SaveStateException("The state is of a machine with other parts."); }
        if (parts is null) { return; }
        foreach (T? part in parts) { Object(part); }
    }

    /// <summary>
    ///  Reads a value.
    /// </summary>
    /// <typeparam name="T">Its type.</typeparam>
    /// <returns>The value.</returns>
    public T Value<T>() where T : unmanaged => MemoryMarshal.Read<T>(Take(Unsafe.SizeOf<T>()));

    /// <summary>
    ///  Reads a value that may be null.
    /// </summary>
    /// <typeparam name="T">Its type.</typeparam>
    /// <returns>The value.</returns>
    public T? Nullable<T>() where T : unmanaged
    {
        bool has = Value<byte>() != 0;
        T value = Value<T>();
        return has ? value : null;
    }

    /// <summary>
    ///  Reads an array.
    /// </summary>
    /// <typeparam name="T">Its values' type.</typeparam>
    /// <returns>The array, or null.</returns>
    public T[]? Values<T>() where T : unmanaged
    {
        int length = Value<int>();
        if (length == -1) { return null; }

        // Checked against what is left before anything is made for it.
        ReadOnlySpan<byte> bytes = Take(length < 0 ? -1 : (long)length * Unsafe.SizeOf<T>());
        return MemoryMarshal.Cast<byte, T>(bytes).ToArray();
    }

    /// <summary>
    ///  Reads an array's values into one of the same length.
    /// </summary>
    /// <typeparam name="T">The values' type.</typeparam>
    /// <param name="values">The array.</param>
    public void Into<T>(T[] values) where T : unmanaged
    {
        ArgumentNullException.ThrowIfNull(values);
        if (Value<int>() != values.Length)
        {
            throw new SaveStateException("The state is of a machine with memory of another size.");
        }

        Take((long)values.Length * Unsafe.SizeOf<T>()).CopyTo(MemoryMarshal.AsBytes(values.AsSpan()));
    }

    /// <summary>
    ///  Reads a queue's values in place of what it has.
    /// </summary>
    /// <typeparam name="T">The values' type.</typeparam>
    /// <param name="values">The queue.</param>
    public void Into<T>(Queue<T> values) where T : unmanaged
    {
        ArgumentNullException.ThrowIfNull(values);
        values.Clear();
        foreach (T value in Values<T>() ?? []) { values.Enqueue(value); }
    }

    /// <summary>
    ///  Reads a list's values in place of what it has.
    /// </summary>
    /// <typeparam name="T">The values' type.</typeparam>
    /// <param name="values">The list.</param>
    public void Into<T>(List<T> values) where T : unmanaged
    {
        ArgumentNullException.ThrowIfNull(values);
        values.Clear();
        values.AddRange(Values<T>() ?? []);
    }

    /// <summary>
    ///  Reads a string.
    /// </summary>
    /// <returns>The string, or null.</returns>
    public string? Text() => Values<byte>() is { } bytes ? Encoding.UTF8.GetString(bytes) : null;

    private ReadOnlySpan<byte> Take(long length)
    {
        if (length < 0 || length > _rest.Length) { throw new SaveStateException("The state's file is damaged."); }
        ReadOnlySpan<byte> taken = _rest.Span[..(int)length];
        _rest = _rest[(int)length..];
        return taken;
    }
}
