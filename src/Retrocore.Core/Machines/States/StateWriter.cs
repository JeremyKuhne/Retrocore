// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers;
using System.Runtime.InteropServices;
using System.Text;

namespace Retrocore.Machines.States;

/// <summary>
///  Writes the values of a machine's parts for a save state.
/// </summary>
/// <remarks>
///  <para>
///   An object reached twice is written once. So parts may refer to each other, and to what holds them.
///  </para>
/// </remarks>
public sealed class StateWriter
{
    private readonly ArrayBufferWriter<byte> _output = new();
    private readonly HashSet<object> _written = [with(ReferenceEqualityComparer.Instance)];

    /// <summary>
    ///  Gets what has been written.
    /// </summary>
    public ReadOnlyMemory<byte> Written => _output.WrittenMemory;

    /// <summary>
    ///  Writes a part, unless it has been written already.
    /// </summary>
    /// <param name="part">The part, or null.</param>
    /// <exception cref="SaveStateException">The part's state cannot be saved yet.</exception>
    public void Object(object? part)
    {
        if (part is null)
        {
            Value((byte)StatePart.None);
            return;
        }

        if (!_written.Add(part))
        {
            Value((byte)StatePart.Seen);
            return;
        }

        if (part is not IStateful stateful)
        {
            throw new SaveStateException($"The state of {part.GetType().Name} can't be saved yet.");
        }

        Value((byte)StatePart.Here);
        Text(part.GetType().Name);
        Value(stateful.StateLayout);
        stateful.WriteState(this);
    }

    /// <summary>
    ///  Writes each part of a list, and how many there are.
    /// </summary>
    /// <typeparam name="T">The parts' type.</typeparam>
    /// <param name="parts">The parts.</param>
    public void Objects<T>(IReadOnlyCollection<T?>? parts) where T : class
    {
        Value(parts?.Count ?? -1);
        if (parts is null) { return; }
        foreach (T? part in parts) { Object(part); }
    }

    /// <summary>
    ///  Writes a value.
    /// </summary>
    /// <typeparam name="T">Its type.</typeparam>
    /// <param name="value">The value.</param>
    public void Value<T>(T value) where T : unmanaged => _output.Write(MemoryMarshal.AsBytes(new ReadOnlySpan<T>(in value)));

    /// <summary>
    ///  Writes a value that may be null.
    /// </summary>
    /// <typeparam name="T">Its type.</typeparam>
    /// <param name="value">The value.</param>
    public void Value<T>(T? value) where T : unmanaged
    {
        Value(value.HasValue);
        Value(value.GetValueOrDefault());
    }

    /// <summary>
    ///  Writes the values of an array, and how many there are.
    /// </summary>
    /// <typeparam name="T">The values' type.</typeparam>
    /// <param name="values">The array, or null.</param>
    public void Values<T>(T[]? values) where T : unmanaged
    {
        Value(values?.Length ?? -1);
        _output.Write(MemoryMarshal.AsBytes(values.AsSpan()));
    }

    /// <summary>
    ///  Writes the values of a queue or list, and how many there are.
    /// </summary>
    /// <typeparam name="T">The values' type.</typeparam>
    /// <param name="values">The queue or list.</param>
    public void Values<T>(IReadOnlyCollection<T> values) where T : unmanaged
    {
        ArgumentNullException.ThrowIfNull(values);
        Values([.. values]);
    }

    /// <summary>
    ///  Writes a string.
    /// </summary>
    /// <param name="text">The string, or null.</param>
    public void Text(string? text) => Values(text is null ? null : Encoding.UTF8.GetBytes(text));
}
