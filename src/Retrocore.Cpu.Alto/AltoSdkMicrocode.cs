// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Reflection;

namespace Retrocore.Cpu.Alto;

/// <summary>
///  The SDK's microcode sources, in Mu's language (<c>Roms/</c>), from which <see cref="AltoMicroassembler"/> builds
///  ROM0, ROM1 and the constant ROM without the dumped PROMs.
/// </summary>
/// <remarks>
///  <para>
///   <c>AltoIIRom0.mu</c> holds ROM0's microcode and <c>AltoIIRom1.mu</c> ROM1's, the Mesa emulator of the 2K ROM
///   configuration. Both include <c>AltoII.Definitions.mu</c>, Retrocore's symbols for the manual's names, and
///   <c>AltoII.Constants.mu</c>, the constant ROM they share. A location no statement or constant
///   takes is left unprogrammed, as the dumped PROMs leave it: every output 0, which is
///   <see cref="AltoProms.MicrocodeComplementedBits"/> as a microinstruction and 177777B as a constant.
///  </para>
///  <para>
///   <c>AltoIRom0.mu</c> holds the Alto I's ROM0, with the same definitions and constants. Its PROMs give ones where
///   they are unprogrammed.
///  </para>
/// </remarks>
public static class AltoSdkMicrocode
{
    /// <summary>
    ///  The name of ROM0's source.
    /// </summary>
    public const string Rom0Source = "AltoIIRom0.mu";

    /// <summary>
    ///  The name of ROM1's source.
    /// </summary>
    public const string Rom1Source = "AltoIIRom1.mu";

    /// <summary>
    ///  The name of the Alto I's ROM0 source.
    /// </summary>
    public const string AltoIRom0Source = "AltoIRom0.mu";

    private const string ResourcePrefix = "Retrocore.Cpu.Alto.Roms.";

    /// <summary>
    ///  Reads one of the SDK's microcode sources by name.
    /// </summary>
    /// <param name="name">The source's file name, such as <see cref="Rom0Source"/>.</param>
    /// <returns>The source's text, or <see langword="null"/> if there is no such source.</returns>
    public static string? ReadSource(string name)
    {
        ArgumentNullException.ThrowIfNull(name);

        using Stream? stream = Assembly.GetExecutingAssembly().GetManifestResourceStream(ResourcePrefix + name);
        if (stream is null)
        {
            return null;
        }

        using StreamReader reader = new(stream);
        return reader.ReadToEnd();
    }

    /// <summary>
    ///  Assembles ROM0's source.
    /// </summary>
    /// <returns>The assembly, with its diagnostics.</returns>
    public static AltoMicroassembly AssembleRom0() => AltoMicroassembler.Assemble(Rom0Source, ReadSource);

    /// <summary>
    ///  Assembles ROM1's source.
    /// </summary>
    /// <returns>The assembly, with its diagnostics.</returns>
    public static AltoMicroassembly AssembleRom1() => AltoMicroassembler.Assemble(Rom1Source, ReadSource);

    /// <summary>
    ///  Assembles the Alto I's ROM0 source.
    /// </summary>
    /// <returns>The assembly, with its diagnostics.</returns>
    public static AltoMicroassembly AssembleAltoIRom0() => AltoMicroassembler.Assemble(AltoIRom0Source, ReadSource);

    /// <summary>
    ///  Gets the 1K microinstructions an assembly puts in a ROM, its unused locations unprogrammed.
    /// </summary>
    /// <param name="assembly">The assembly.</param>
    /// <param name="model">The model, whose PROMs give zeros (the Alto II) or ones (the Alto I) there.</param>
    /// <returns>The microinstructions in logical form.</returns>
    public static uint[] RomImage(AltoMicroassembly assembly, AltoModel model = AltoModel.AltoII)
    {
        ArgumentNullException.ThrowIfNull(assembly);

        uint unprogrammed = model == AltoModel.AltoI
            ? ~AltoProms.MicrocodeComplementedBits
            : AltoProms.MicrocodeComplementedBits;

        uint[] image = new uint[AltoProms.MicrocodeWords];
        for (int address = 0; address < image.Length; address++)
        {
            image[address] = assembly.Sources[address] is null
                ? unprogrammed
                : assembly.Microcode[address];
        }

        return image;
    }

    /// <summary>
    ///  Gets the constant ROM an assembly declares, its unused locations unprogrammed.
    /// </summary>
    /// <param name="assembly">The assembly.</param>
    /// <returns>The 256 constants.</returns>
    public static ushort[] ConstantImage(AltoMicroassembly assembly)
    {
        ArgumentNullException.ThrowIfNull(assembly);

        ushort[] image = new ushort[AltoProms.ConstantWords];
        for (int address = 0; address < image.Length; address++)
        {
            image[address] = assembly.ConstantsUsed[address] ? assembly.Constants[address] : (ushort)0xFFFF;
        }

        return image;
    }
}
