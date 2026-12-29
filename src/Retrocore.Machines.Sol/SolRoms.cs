// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Sol;

/// <summary>
///  The Sol's personality module ROM (<c>$C000</c>–<c>$C7FF</c>) and optional external character generator ROM
///  (<c>U25</c>) (<em>Sol Systems Manual</em>, 730000, 4th printing, Feb 1978, §8.3.3 p. VIII-12 and Figures 8-5/8-6
///  pp. VIII-30..31).
/// </summary>
public sealed record SolRoms
{
    /// <summary>
    ///  The maximum size of a personality module ROM in bytes (2 KB, <c>$C000</c>–<c>$C7FF</c>).
    /// </summary>
    public const int MaximumPersonalitySize = 0x800;

    /// <summary>
    ///  The size of a half-populated 1 KB personality module such as CONSOL (<c>$C000</c>–<c>$C3FF</c>).
    /// </summary>
    public const int HalfPersonalitySize = 0x400;

    /// <summary>
    ///  The exact size of a character generator ROM in bytes (2 KB).
    /// </summary>
    public const int CharacterGeneratorSize = 0x800;

    /// <summary>
    ///  Gets the personality module ROM bytes (1 to 2,048 bytes), copied on initialization so caller mutations do not
    ///  affect the machine.
    /// </summary>
    public ReadOnlyMemory<byte> Personality
    {
        get;
        init => field = CopyPersonality(value);
    }

    /// <summary>
    ///  Gets the optional character generator ROM bytes (2,048 bytes), copied on initialization, or empty to use the
    ///  built-in patterns selected by <see cref="SolConfiguration.CharacterSet"/>.
    /// </summary>
    public ReadOnlyMemory<byte> CharacterGenerator
    {
        get;
        init => field = CopyCharacterGenerator(value);
    }

    /// <summary>
    ///  Gets whether the personality module is 1 KB or smaller, leaving <c>$C400</c>–<c>$C7FF</c> unpopulated.
    /// </summary>
    public bool IsOneKilobytePersonality => Personality.Length <= HalfPersonalitySize;

    /// <summary>
    ///  Checks that a personality module ROM has been provided.
    /// </summary>
    /// <exception cref="ArgumentException">No personality module ROM was provided.</exception>
    public void Validate()
    {
        if (Personality.IsEmpty)
        {
            throw new ArgumentException("A personality module ROM is required.");
        }
    }

    private static ReadOnlyMemory<byte> CopyPersonality(ReadOnlyMemory<byte> value) =>
        value.IsEmpty
            ? default
            : value.Length <= MaximumPersonalitySize
                ? value.ToArray()
                : throw new ArgumentException(
                    $"The personality module ROM is at most {MaximumPersonalitySize} bytes, not {value.Length}.",
                    nameof(Personality));

    private static ReadOnlyMemory<byte> CopyCharacterGenerator(ReadOnlyMemory<byte> value) =>
        value.IsEmpty
            ? default
            : value.Length == CharacterGeneratorSize
                ? value.ToArray()
                : throw new ArgumentException(
                    $"The character generator ROM is {CharacterGeneratorSize} bytes, not {value.Length}.",
                    nameof(CharacterGenerator));
}
