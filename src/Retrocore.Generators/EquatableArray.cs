// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Immutable;

namespace Retrocore.Generators;

/// <summary>
///  Value-equatable wrapper around <see cref="ImmutableArray{T}"/> for Roslyn incremental generator pipelines.
/// </summary>
/// <typeparam name="T">The value-equatable element type.</typeparam>
internal readonly struct EquatableArray<T> : IEquatable<EquatableArray<T>> where T : IEquatable<T>
{
    private readonly ImmutableArray<T> _values;

    /// <summary>
    ///  Wraps an immutable array for structural equality comparison.
    /// </summary>
    /// <param name="values">The elements to wrap.</param>
    internal EquatableArray(ImmutableArray<T> values) => _values = values.IsDefault ? [] : values;

    /// <summary>
    ///  Gets the underlying immutable array, never default.
    /// </summary>
    internal ImmutableArray<T> Values => _values.IsDefault ? [] : _values;

    /// <summary>
    ///  Gets the number of elements.
    /// </summary>
    internal int Length => Values.Length;

    /// <summary>
    ///  Gets the element at the specified index.
    /// </summary>
    /// <param name="index">The zero-based index.</param>
    internal T this[int index] => Values[index];

    /// <summary>
    ///  Returns an enumerator over the elements.
    /// </summary>
    /// <returns>The struct enumerator for the underlying array.</returns>
    public ImmutableArray<T>.Enumerator GetEnumerator() => Values.GetEnumerator();

    /// <inheritdoc/>
    public bool Equals(EquatableArray<T> other)
    {
        ImmutableArray<T> left = Values;
        ImmutableArray<T> right = other.Values;
        if (left.Length != right.Length) { return false; }

        for (int index = 0; index < left.Length; index++)
        {
            if (!EqualityComparer<T>.Default.Equals(left[index], right[index])) { return false; }
        }

        return true;
    }

    /// <inheritdoc/>
    public override bool Equals(object? obj) => obj is EquatableArray<T> other && Equals(other);

    /// <inheritdoc/>
    public override int GetHashCode()
    {
        unchecked
        {
            int hash = 17;
            foreach (T item in Values)
            {
                hash = (hash * 31) + (item is null ? 0 : EqualityComparer<T>.Default.GetHashCode(item));
            }

            return hash;
        }
    }

    /// <summary>
    ///  Checks structural equality of two arrays.
    /// </summary>
    /// <param name="left">The left array.</param>
    /// <param name="right">The right array.</param>
    /// <returns>Whether both arrays have equal elements in the same order.</returns>
    public static bool operator ==(EquatableArray<T> left, EquatableArray<T> right) => left.Equals(right);

    /// <summary>
    ///  Checks structural inequality of two arrays.
    /// </summary>
    /// <param name="left">The left array.</param>
    /// <param name="right">The right array.</param>
    /// <returns>Whether the arrays differ in length or any element.</returns>
    public static bool operator !=(EquatableArray<T> left, EquatableArray<T> right) => !left.Equals(right);
}