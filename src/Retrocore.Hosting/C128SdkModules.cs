// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting;

/// <summary>
///  Assembles the SDK's sources for the 128's ROMs: so far the character ROM, 390059-01, BASIC 7.0, <c>$4000-$AFFF</c>
///  of 318018 and 318019, the Z80 BIOS,
///  <c>$D000-$DFFF</c> of the kernal chip (318020-03 and -05 alike), the screen editor, <c>$C000-$CFFF</c> of the kernal
///  chip, the kernal, <c>$E000-$FFFF</c> of the kernal chip, and the monitor, <c>$B000-$BFFF</c> of 318019; and the
///  1571's DOS, 310654, <c>$8000-$FFFF</c> in the drive.
/// </summary>
internal static class C128SdkModules
{
    /// <summary>
    ///  The size of the character ROM: the 64's sets, then the 128's.
    /// </summary>
    internal const int CharacterRomSize = 0x2000;

    /// <summary>
    ///  The size of the Z80 BIOS, which the Z80 sees at <c>$0000</c>.
    /// </summary>
    internal const int Z80BiosSize = 0x1000;

    /// <summary>
    ///  Where BASIC starts, at the lower BASIC chip, 318018.
    /// </summary>
    internal const int BasicOrigin = 0x4000;

    /// <summary>
    ///  The size of BASIC: all of 318018 and the first 12K of 318019.
    /// </summary>
    internal const int BasicSize = 0x7000;

    /// <summary>
    ///  Where the 1571's DOS starts in the drive.
    /// </summary>
    internal const int DosOrigin = 0x8000;

    /// <summary>
    ///  The size of the 1571's DOS, all of 310654.
    /// </summary>
    internal const int DosSize = 0x8000;

    /// <summary>
    ///  Where the monitor starts, the last 4K of 318019.
    /// </summary>
    internal const int MonitorOrigin = 0xB000;

    /// <summary>
    ///  The size of the monitor.
    /// </summary>
    internal const int MonitorSize = 0x1000;

    /// <summary>
    ///  Where the screen editor starts, the first 4K of 318020.
    /// </summary>
    internal const int ScreenEditorOrigin = 0xC000;

    /// <summary>
    ///  The size of the screen editor.
    /// </summary>
    internal const int ScreenEditorSize = 0x1000;

    /// <summary>
    ///  Where the kernal starts, the last 8K of 318020.
    /// </summary>
    internal const int KernalOrigin = 0xE000;

    /// <summary>
    ///  The size of the kernal.
    /// </summary>
    internal const int KernalSize = 0x2000;

    /// <summary>
    ///  Gets the 128's sources' directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Pet", "C128");

    /// <summary>
    ///  Assembles the character ROM, 390059-01.
    /// </summary>
    /// <param name="directory">The 128's sources' directory.</param>
    /// <returns>The ROM's bytes.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] AssembleCharacters(string directory) => C64SdkModules.Assemble(
        Path.Join(directory, "CharacterGenerator.asm"),
        0,
        CharacterRomSize,
        []).Sections[0].Bytes.ToArray();

    /// <summary>
    ///  Assembles the Z80 BIOS, <c>$D000-$DFFF</c> of the kernal chip, 318020.
    /// </summary>
    /// <param name="directory">The 128's sources' directory.</param>
    /// <returns>The ROM's bytes.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or doesn't fill <c>$0000-$0FFF</c>.</exception>
    internal static byte[] AssembleZ80Bios(string directory)
    {
        AssemblyResult result = C64SdkModules.Assemble(Path.Join(directory, "Z80Bios.asm"), 0, Z80BiosSize, []);
        return result.Sections is [{ Origin: 0, Size: Z80BiosSize } section]
            ? section.Bytes.ToArray()
            : throw new InvalidDataException("The Z80 BIOS's source must fill $0000-$0FFF.");
    }

    /// <summary>
    ///  Assembles the monitor, <c>$B000-$BFFF</c> of 318019.
    /// </summary>
    /// <param name="directory">The 128's sources' directory.</param>
    /// <param name="revision">The chip's revision, 2 or 4.</param>
    /// <returns>The ROM's bytes.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or doesn't fill <c>$B000-$BFFF</c>.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 2 or 4.</exception>
    internal static byte[] AssembleMonitor(string directory, int revision)
    {
        if (revision is not (2 or 4))
        {
            throw new ArgumentOutOfRangeException(nameof(revision), revision, "The monitor's revision is 2 or 4.");
        }

        Dictionary<string, long> symbols = new() { ["REVISION"] = revision };
        AssemblyResult result = C64SdkModules.Assemble(
            Path.Join(directory, "MachineLanguageMonitor.asm"),
            MonitorOrigin,
            MonitorSize,
            symbols);

        if (result.Sections is not [AssemblySection section] || section.Origin != MonitorOrigin || section.Size != MonitorSize)
        {
            throw new InvalidDataException("The monitor's source must fill $B000-$BFFF.");
        }

        return section.Bytes.ToArray();
    }

    /// <summary>
    ///  Assembles the screen editor, <c>$C000-$CFFF</c> of the kernal chip, 318020.
    /// </summary>
    /// <param name="directory">The 128's sources' directory.</param>
    /// <param name="revision">The chip's revision, 3 or 5.</param>
    /// <returns>The ROM's bytes.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or doesn't fill <c>$C000-$CFFF</c>.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 3 or 5.</exception>
    internal static byte[] AssembleScreenEditor(string directory, int revision)
    {
        if (revision is not (3 or 5))
        {
            throw new ArgumentOutOfRangeException(nameof(revision), revision, "The screen editor's revision is 3 or 5.");
        }

        Dictionary<string, long> symbols = new() { ["REVISION"] = revision };
        AssemblyResult result = C64SdkModules.Assemble(
            Path.Join(directory, "ScreenEditor.asm"),
            ScreenEditorOrigin,
            ScreenEditorSize,
            symbols);

        if (result.Sections is not [AssemblySection section]
            || section.Origin != ScreenEditorOrigin
            || section.Size != ScreenEditorSize)
        {
            throw new InvalidDataException("The screen editor's source must fill $C000-$CFFF.");
        }

        return section.Bytes.ToArray();
    }

    /// <summary>
    ///  Assembles the kernal, <c>$E000-$FFFF</c> of the kernal chip, 318020.
    /// </summary>
    /// <param name="directory">The 128's sources' directory.</param>
    /// <param name="revision">The chip's revision, 3 or 5.</param>
    /// <returns>The ROM's bytes.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or doesn't fill <c>$E000-$FFFF</c>.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 3 or 5.</exception>
    internal static byte[] AssembleKernal(string directory, int revision)
    {
        if (revision is not (3 or 5))
        {
            throw new ArgumentOutOfRangeException(nameof(revision), revision, "The kernal's revision is 3 or 5.");
        }

        Dictionary<string, long> symbols = new() { ["REVISION"] = revision };
        AssemblyResult result = C64SdkModules.Assemble(
            Path.Join(directory, "Kernal.asm"),
            KernalOrigin,
            KernalSize,
            symbols);

        if (result.Sections is not [AssemblySection section]
            || section.Origin != KernalOrigin
            || section.Size != KernalSize)
        {
            throw new InvalidDataException("The kernal's source must fill $E000-$FFFF.");
        }

        return section.Bytes.ToArray();
    }

    /// <summary>
    ///  Assembles BASIC 7.0, <c>$4000-$AFFF</c>: 318018 and the first 12K of 318019.
    /// </summary>
    /// <param name="directory">The directory holding the sources.</param>
    /// <param name="revision">The chips' revision, 2 or 4.</param>
    /// <returns>The 28K image.</returns>
    internal static byte[] AssembleBasic(string directory, int revision)
    {
        if (revision is not (2 or 4))
        {
            throw new ArgumentOutOfRangeException(nameof(revision), revision, "BASIC's revision is 2 or 4.");
        }

        Dictionary<string, long> symbols = new() { ["REVISION"] = revision };
        AssemblyResult result = C64SdkModules.Assemble(
            Path.Join(directory, "Basic7.asm"),
            BasicOrigin,
            BasicSize,
            symbols);

        if (result.Sections is not [AssemblySection section]
            || section.Origin != BasicOrigin
            || section.Size != BasicSize)
        {
            throw new InvalidDataException("BASIC's source must fill $4000-$AFFF.");
        }

        return section.Bytes.ToArray();
    }

    /// <summary>
    ///  Assembles the 1571's DOS 3.0, <c>Dos1571.asm</c>, from the drives' sources (<c>Pet/Serial</c>).
    /// </summary>
    /// <param name="directory">The directory holding the sources.</param>
    /// <param name="revision">310654's revision, 3 or 5.</param>
    /// <returns>The 32K image.</returns>
    internal static byte[] AssembleDos(string directory, int revision)
    {
        if (revision is not (3 or 5))
        {
            throw new ArgumentOutOfRangeException(nameof(revision), revision, "The 1571's DOS revision is 3 or 5.");
        }

        Dictionary<string, long> symbols = new() { ["REVISION"] = revision };
        AssemblyResult result = C64SdkModules.Assemble(Path.Join(directory, "Dos1571.asm"), DosOrigin, DosSize, symbols);

        if (result.Sections is not [AssemblySection section]
            || section.Origin != DosOrigin
            || section.Size != DosSize)
        {
            throw new InvalidDataException("The 1571 DOS's source must fill $8000-$FFFF.");
        }

        return section.Bytes.ToArray();
    }
}
