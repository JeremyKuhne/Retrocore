// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Commodore.C128;

namespace Retrocore.Hosting;

internal sealed partial class C128DebugTarget
{
    // The 64's kernal revision C64 mode's chip, 251913-01, holds.
    private const int C64KernalRevision = 3;

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   Each of the ROMs' sources whose build for the machine's year is the machine's chip, byte for byte, dumps
    ///   included, debugs against its source while the MMU maps its chip: BASIC 7.0 (<c>C128/Basic7.asm</c>) at
    ///   <c>$4000-$AFFF</c> and the monitor (<c>C128/MachineLanguageMonitor.asm</c>) at <c>$B000-$BFFF</c> while BASIC's
    ///   ROM is mapped; the screen editor (<c>C128/ScreenEditor.asm</c>) at <c>$C000-$CFFF</c> and the kernal
    ///   (<c>C128/Kernal.asm</c>) at <c>$E000-$FFFF</c> while the kernal's is. The Z80 BIOS (<c>C128/Z80Bios.asm</c>)
    ///   applies to the Z80's thread, at <c>$0000-$0FFF</c> while the Z80 reads it there in bank 0.
    ///  </para>
    ///  <para>
    ///   C64 mode's chip, 251913-01, debugs against the 64's sources for its third kernal, as on the 64: BASIC
    ///   (<c>C64/Basic.asm</c>) at <c>$A000-$BFFF</c> and its part of the kernal's half, and the kernal
    ///   (<c>C64/Kernal.asm</c>) from there to <c>$FFFF</c>, while C64 mode maps them.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        (string sdk, string sixtyFour) = SdkDirectories(directory);
        (int basic, int kernal) = RomYear == 1985 ? (2, 3) : (4, 5);

        // BASIC 7.0's, assembled once with the BASIC thread's addresses from the same directory.
        if (sdk != _basicSdk) { SetBasicSymbols(sdk); }
        if (_basicAssembly is { } basicSource) { debug.Add(new SourceMapModule(basicSource, C128MemoryArea.Basic)); }
        AddIfBuilt(() => C128SdkModules.AssembleMonitorSource(sdk, basic), C128MemoryArea.Basic);
        AddIfBuilt(() => C128SdkModules.AssembleScreenEditorSource(sdk, kernal), C128MemoryArea.Kernal);
        AddIfBuilt(() => C128SdkModules.AssembleKernalSource(sdk, kernal), C128MemoryArea.Kernal);

        // The BIOS is the kernal chip's $D000-$DFFF, at the Z80's $0000.
        if (Build(() => C128SdkModules.AssembleZ80BiosSource(sdk)) is { } bios
            && Matches(bios, C128MemoryArea.Kernal, 0xD000))
        {
            debug.Add(new SourceMapModule(bios, C128Z80MemoryArea.Bios));
        }

        // C64 mode: BASIC's chip and its part of the kernal's half, assembled once with the BASIC thread's addresses,
        // then the kernal.
        if (sixtyFour != _basic64Sdk) { SetBasic64Symbols(sixtyFour); }
        if (_basic64Assembly is { } basic64)
        {
            SourceMapModule whole = new(basic64, area: null, collapseSingleStatementMacros: true);
            int chipEnd = C64SdkModules.BasicOrigin + C64SdkModules.ChipSize;
            debug.Add(new RangeModule(whole, basic64, C128MemoryArea.C64Basic, C64SdkModules.BasicOrigin, chipEnd));
            int partEnd = C64SdkModules.BasicEnd(C64KernalRevision);
            debug.Add(new RangeModule(
                whole,
                basic64,
                C128MemoryArea.C64Kernal,
                C64SdkModules.KernalChipOrigin,
                partEnd));
        }

        AddIfBuilt(() => C64SdkModules.AssembleKernal(sixtyFour, C64KernalRevision), C128MemoryArea.C64Kernal);

        // Adds a part's source when it builds the chip that holds it.
        void AddIfBuilt(Func<AssemblyResult> assemble, C128MemoryArea area)
        {
            if (Build(assemble) is { } result && Matches(result, area, 0))
            {
                debug.Add(new SourceMapModule(result, area));
            }
        }
    }

    // A part's assembly, or null when its source is missing or has errors.
    private static AssemblyResult? Build(Func<AssemblyResult> assemble)
    {
        try
        {
            return assemble();
        }
        catch (Exception exception)
            when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            return null;
        }
    }

    // Whether an assembly of the 64's BASIC is C64 mode's, byte for byte: its chip at $A000, and its part of the
    // kernal's half from $E000, every byte of both and nothing else.
    private bool BuildsBasic64(AssemblyResult basic)
    {
        int chipEnd = C64SdkModules.BasicOrigin + C64SdkModules.ChipSize;
        int partEnd = C64SdkModules.BasicEnd(C64KernalRevision);
        int compared = 0;
        foreach (AssemblySection section in basic.Sections)
        {
            ReadOnlySpan<byte> bytes = section.Bytes.Span;
            for (int offset = 0; offset < bytes.Length; offset++)
            {
                int address = section.Origin + offset;
                C128MemoryArea? rom = address < chipEnd
                    ? C128MemoryArea.C64Basic
                    : address >= C64SdkModules.KernalChipOrigin && address < partEnd ? C128MemoryArea.C64Kernal : null;

                if (rom is not { } area) { continue; }
                if (_machine.Bus.PeekRom(area, (ushort)address) != bytes[offset]) { return false; }
                compared++;
            }
        }

        return compared == C64SdkModules.ChipSize + partEnd - C64SdkModules.KernalChipOrigin;
    }

    // Whether an assembly's one section is a ROM's bytes, its addresses moved by an offset to the ROM's.
    private bool Matches(AssemblyResult result, C128MemoryArea area, int offset) =>
        result.Sections is [AssemblySection section] && Matches(section, area, offset);

    // Whether a section is a ROM's bytes, its addresses moved by an offset to the ROM's.
    private bool Matches(AssemblySection section, C128MemoryArea area, int offset)
    {
        ReadOnlySpan<byte> bytes = section.Bytes.Span;
        for (int index = 0; index < bytes.Length; index++)
        {
            ushort address = (ushort)(section.Origin + offset + index);
            if (_machine.Bus.PeekRom(area, address) != bytes[index]) { return false; }
        }

        return bytes.Length != 0;
    }
}
