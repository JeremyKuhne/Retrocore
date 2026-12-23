// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Apple2gs;

namespace Retrocore.Hosting;

/// <summary>
///  An Apple IIgs's ROMs, from dumps or built from the SDK's sources, which have all of ROMs 01 and 03.
/// </summary>
internal sealed class Apple2gsRomSet
{
    // The address after the ROM's last byte.
    private const int RomEnd = 0x100_0000;

    // Where AppleSoft is, in bank $FF.
    private const int AppleSoftAddress = 0xFF_0000 + SdkModules.AppleSoftOrigin;

    private readonly Dictionary<string, AssemblyResult> _assemblies = [with(StringComparer.Ordinal)];

    /// <summary>
    ///  Creates a set, as from dumps.
    /// </summary>
    /// <param name="rom">The ROM, its lowest bank first.</param>
    /// <param name="characters">The character generator.</param>
    /// <param name="adbFirmware">The keyboard microcontroller's firmware.</param>
    internal Apple2gsRomSet(byte[] rom, byte[] characters, byte[] adbFirmware)
    {
        Rom = rom;
        Characters = characters;
        AdbFirmware = adbFirmware;
    }

    /// <summary>
    ///  Gets the ROM, its lowest bank first.
    /// </summary>
    internal byte[] Rom { get; }

    /// <summary>
    ///  Gets the character generator.
    /// </summary>
    internal byte[] Characters { get; }

    /// <summary>
    ///  Gets the keyboard microcontroller's firmware.
    /// </summary>
    internal byte[] AdbFirmware { get; }

    /// <summary>
    ///  Gets whether the SDK built the set.
    /// </summary>
    internal bool IsBuilt => _assemblies.Count != 0;

    /// <summary>
    ///  Gets the assembly of a source that the SDK built the ROM from, for the debugger.
    /// </summary>
    /// <param name="path">The source's root.</param>
    /// <returns>The assembly, or null for another source.</returns>
    internal AssemblyResult? Assembly(string path) => _assemblies.GetValueOrDefault(Path.GetFullPath(path));

    /// <summary>
    ///  Gets whether the SDK has the whole source of a ROM, as it has not of ROM 00.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <returns>Whether <see cref="Build"/> builds it.</returns>
    internal static bool Has(Apple2gsRomVersion version) =>
        version is Apple2gsRomVersion.Rom01 or Apple2gsRomVersion.Rom03;

    /// <summary>
    ///  Builds the ROMs, a source on each processor at a time.
    /// </summary>
    /// <param name="version">The ROM, one that <see cref="Has"/> has.</param>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="ArgumentException">A source is missing or has errors.</exception>
    internal static Apple2gsRomSet Build(Apple2gsRomVersion version, string? directory = null)
    {
        Apple2gsRomSource[] sources = Apple2gsRomSource.For(version, directory);
        string appleSoft = SdkModules.AppleSoftPath(directory);
        string characters = SdkModules.CharacterGeneratorPath(directory);
        string microcontroller = SdkModules.Apple2gsMicrocontrollerPath(directory);
        IEnumerable<string> paths = [appleSoft, characters, microcontroller, .. sources.Select(source => source.Path)];
        if (paths.FirstOrDefault(path => !File.Exists(path)) is { } missing)
        {
            throw new ArgumentException($"The SDK's {Path.GetFileName(missing)} is missing: set sdkRoms or roms.");
        }

        Func<AssemblyResult>[] assemblers =
        [
            () => SdkModules.AssembleApple2gsAppleSoft(appleSoft),
            () => SdkModules.AssembleApple2gsCharacterGenerator(characters),
            () => SdkModules.AssembleApple2gsMicrocontroller(microcontroller, version),
            .. sources.Select(source => (Func<AssemblyResult>)(() => source.Assemble(source.Path, version)))
        ];

        AssemblyResult[] results = new AssemblyResult[assemblers.Length];
        try
        {
            Parallel.For(0, results.Length, i => results[i] = assemblers[i]());
        }
        catch (AggregateException exception) when (exception.InnerException is InvalidDataException inner)
        {
            throw new ArgumentException($"The SDK's ROM does not assemble: {inner.Message}", inner);
        }

        byte[] rom = new byte[(version == Apple2gsRomVersion.Rom03 ? 4 : 2) * Apple2gsBus.BankSize];
        Apple2gsRomSet roms = new(rom, results[1].Sections[0].Bytes.ToArray(), results[2].Sections[0].Bytes.ToArray());
        roms._assemblies.Add(Path.GetFullPath(appleSoft), results[0]);
        for (int i = 0; i < sources.Length; i++)
        {
            AssemblyResult result = results[i + 3];
            roms._assemblies.Add(Path.GetFullPath(sources[i].Path), result);
            Place(sources[i].Bank + result.Sections[0].Origin, result.Sections[0].Bytes);
        }

        Place(AppleSoftAddress, SdkModules.AppleSoftImage(results[0]));
        return roms;

        void Place(int address, ReadOnlyMemory<byte> bytes) => bytes.Span.CopyTo(rom.AsSpan()[^(RomEnd - address)..]);
    }
}
