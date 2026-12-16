// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The Coleco Adam's ROMs: OS7, SmartWriter, EOS and the ADAMnet master's and keyboard's 6801 mask ROMs.
/// </summary>
public sealed class AdamRoms
{
    /// <summary>
    ///  The size of SmartWriter: three 8K ROMs (U8, U20 and U21).
    /// </summary>
    public const int SmartWriterSize = 0x6000;

    /// <summary>
    ///  The size of the EOS ROM (U22), two 8K halves.
    /// </summary>
    public const int EosSize = 0x4000;

    /// <summary>
    ///  The size of a 6801's mask ROM.
    /// </summary>
    public const int MicrocontrollerSize = 0x800;

    /// <summary>
    ///  Creates the set.
    /// </summary>
    /// <param name="os7">OS7, the ColecoVision's 8K ROM (U2).</param>
    /// <param name="smartWriter">SmartWriter: the three 8K ROMs in order.</param>
    /// <param name="eos">The EOS ROM, 16K.</param>
    /// <param name="master">The ADAMnet master 6801's ROM (U6).</param>
    /// <param name="keyboard">The keyboard 6801's ROM (its U2).</param>
    /// <exception cref="ArgumentException">A ROM has the wrong size.</exception>
    public AdamRoms(
        ReadOnlySpan<byte> os7,
        ReadOnlySpan<byte> smartWriter,
        ReadOnlySpan<byte> eos,
        ReadOnlySpan<byte> master,
        ReadOnlySpan<byte> keyboard)
    {
        Check(os7, ColecoRoms.Os7Size, nameof(os7));
        Check(smartWriter, SmartWriterSize, nameof(smartWriter));
        Check(eos, EosSize, nameof(eos));
        Check(master, MicrocontrollerSize, nameof(master));
        Check(keyboard, MicrocontrollerSize, nameof(keyboard));
        Os7 = os7.ToArray();
        SmartWriter = smartWriter.ToArray();
        Eos = eos.ToArray();
        Master = master.ToArray();
        Keyboard = keyboard.ToArray();
    }

    /// <summary>
    ///  Gets OS7.
    /// </summary>
    public ReadOnlyMemory<byte> Os7 { get; }

    /// <summary>
    ///  Gets SmartWriter.
    /// </summary>
    public ReadOnlyMemory<byte> SmartWriter { get; }

    /// <summary>
    ///  Gets EOS.
    /// </summary>
    public ReadOnlyMemory<byte> Eos { get; }

    /// <summary>
    ///  Gets the ADAMnet master's ROM.
    /// </summary>
    public ReadOnlyMemory<byte> Master { get; }

    /// <summary>
    ///  Gets the keyboard's ROM.
    /// </summary>
    public ReadOnlyMemory<byte> Keyboard { get; }

    private static void Check(ReadOnlySpan<byte> rom, int size, string name)
    {
        if (rom.Length != size)
        {
            throw new ArgumentException($"The ROM is {size} bytes.", name);
        }
    }
}
