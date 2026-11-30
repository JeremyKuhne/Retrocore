// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  What a drive held when a machine's state was captured: its medium, mount generation and version, so a restore can
///  refuse if the medium has changed since.
/// </summary>
/// <remarks>
///  <para>
///   A machine's state holds references into its media, such as the sector a disk controller is reading, which are
///   valid only while the media are unchanged.
///  </para>
/// </remarks>
public readonly struct MediumMark
{
    private readonly IMediumSlot _slot;
    private readonly string _name;
    private readonly IMedium? _medium;
    private readonly int _mountGeneration;
    private readonly long _version;

    private MediumMark(IMediumSlot slot, string name)
    {
        _slot = slot;
        _name = name;
        _medium = slot.Medium;
        _mountGeneration = slot.MountGeneration;
        _version = _medium?.Version ?? 0;
    }

    /// <summary>
    ///  Notes what a drive holds now.
    /// </summary>
    /// <param name="slot">The drive.</param>
    /// <param name="name">The drive's name, for a refusal's message.</param>
    /// <returns>The mark.</returns>
    public static MediumMark Of(IMediumSlot slot, string name)
    {
        ArgumentNullException.ThrowIfNull(slot);
        ArgumentNullException.ThrowIfNull(name);
        return new(slot, name);
    }

    /// <summary>
    ///  Gets whether the drive still holds the same medium, unchanged. A mark made with <see langword="default"/>
    ///  rather than <see cref="Of"/> has no drive and throws.
    /// </summary>
    public bool IsUnchanged => _slot.MountGeneration == _mountGeneration
        && ReferenceEquals(_slot.Medium, _medium)
        && (_medium?.Version ?? 0) == _version;

    /// <summary>
    ///  Checks that every drive still holds the same medium, unchanged, before a restore.
    /// </summary>
    /// <param name="marks">The marks taken at the capture.</param>
    /// <exception cref="InvalidOperationException">A medium has changed since the capture.</exception>
    public static void ThrowIfChanged(ReadOnlySpan<MediumMark> marks)
    {
        foreach (MediumMark mark in marks)
        {
            if (!mark.IsUnchanged)
            {
                throw new InvalidOperationException(
                    $"The medium in {mark._name} has changed since the state was captured: "
                        + "it was swapped, ejected, reinserted, written or write-protected.");
            }
        }
    }
}
