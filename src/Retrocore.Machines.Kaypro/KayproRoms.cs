// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Kaypro;

/// <summary>
///  A Kaypro's ROMs: the monitor ROM, 2K in the Kaypro II and 4K in the Kaypro 4, and the 2K character generator.
/// </summary>
public sealed class KayproRoms
{
    /// <summary>
    ///  The Kaypro II's monitor ROM's size.
    /// </summary>
    public const int MonitorSize = 0x800;

    /// <summary>
    ///  The Kaypro 4's monitor ROM's size.
    /// </summary>
    public const int Kaypro4MonitorSize = 0x1000;

    /// <summary>
    ///  The character generator's size: 256 characters of 8 scanlines.
    /// </summary>
    public const int CharacterGeneratorSize = 0x800;

    /// <summary>
    ///  Creates the ROM set.
    /// </summary>
    /// <param name="monitor">The monitor ROM, copied.</param>
    /// <param name="characterGenerator">The 2K character generator, copied.</param>
    /// <param name="model">The model they are for.</param>
    /// <exception cref="ArgumentException">A ROM has the wrong size.</exception>
    public KayproRoms(
        ReadOnlySpan<byte> monitor,
        ReadOnlySpan<byte> characterGenerator,
        KayproModel model = KayproModel.KayproII)
    {
        int size = MonitorSizeOf(model);
        if (monitor.Length != size)
        {
            throw new ArgumentException($"The monitor ROM is {size / 1024}K.", nameof(monitor));
        }

        if (characterGenerator.Length != CharacterGeneratorSize)
        {
            throw new ArgumentException("The character generator is 2K.", nameof(characterGenerator));
        }

        Model = model;
        Monitor = monitor.ToArray();
        CharacterGenerator = characterGenerator.ToArray();
    }

    /// <summary>
    ///  Gets the size of a model's monitor ROM.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The size.</returns>
    public static int MonitorSizeOf(KayproModel model) => model switch
    {
        KayproModel.KayproII => MonitorSize,
        KayproModel.Kaypro4 => Kaypro4MonitorSize,
        _ => throw new ArgumentOutOfRangeException(nameof(model), model, "Unknown Kaypro model.")
    };

    /// <summary>
    ///  Gets the model the ROMs are for.
    /// </summary>
    public KayproModel Model { get; }

    /// <summary>
    ///  Gets the monitor ROM.
    /// </summary>
    public ReadOnlyMemory<byte> Monitor { get; }

    /// <summary>
    ///  Gets the character generator.
    /// </summary>
    public ReadOnlyMemory<byte> CharacterGenerator { get; }
}
