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

    // BASIC 7.0's two chips, the second with the monitor.
    private const int BasicLowOrigin = 0x4000;
    private const int BasicHighOrigin = 0x8000;
    private const int BasicChipSize = 0x4000;

    private const string Z80Cpu = "Z80";

    // Where the Z80's BIOS is in the kernal's chip, as the 8502 sees it.
    private const int Z80BiosPlace = 0xD000;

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
    ///  <para>
    ///   The source that an SDK folder built a ROM from comes first. The user's own source of a part comes
    ///   before the SDK's, and a part with neither debugs against the listing made from its symbol file (<see cref="CommodoreSymbols.C128"/>, <see cref="CommodoreSymbols.C64"/>).
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        (string sdk, string sixtyFour) = SdkDirectories(directory);
        (int basic, int kernal) = (BasicRevision, KernalRevision);

        // BASIC 7.0's, assembled once with the BASIC thread's addresses from the same directory.
        if (sdk != _basicSdk) { SetBasicSymbols(sdk); }
        AddFolderModules(debug);
        AssemblyResult? basicSource = Users("Basic7.asm", C128MemoryArea.Basic, folder => C128SdkModules.AssembleBasicSource(folder, basic));
        if ((basicSource ?? _basicAssembly) is { } basic7)
        {
            debug.Add(new SourceMapModule(basic7, C128MemoryArea.Basic));
        }
        else
        {
            // Another ROM in one of its two sockets, or another year's, leaves the other its source.
            AddUnchanged(BasicLowRevision, BasicLowOrigin);
            AddUnchanged(basic, BasicHighOrigin);
        }

        Add("MachineLanguageMonitor", C128MemoryArea.Basic, folder => C128SdkModules.AssembleMonitorSource(folder, basic));
        Add("ScreenEditor", C128MemoryArea.Kernal, folder => C128SdkModules.AssembleScreenEditorSource(folder, kernal));
        Add("Kernal", C128MemoryArea.Kernal, folder => C128SdkModules.AssembleKernalSource(folder, kernal));

        // The BIOS is the kernal chip's $D000-$DFFF, at the Z80's $0000.
        byte[] bios = Image(C128MemoryArea.Kernal, Z80BiosPlace, C128SdkModules.Z80BiosSize);
        AssemblyResult? z80 = CommodoreSymbols.Users(
            debug,
            CommodoreSymbols.C128,
            sdk,
            Path.Join(sdk, "Z80Bios.asm"),
            C128SdkModules.AssembleZ80BiosSource,
            C128Z80MemoryArea.Bios,
            bios,
            origin: 0);

        z80 ??= Build(() => C128SdkModules.AssembleZ80BiosSource(sdk)) is { } source && Matches(source, C128MemoryArea.Kernal, Z80BiosPlace)
            ? source
            : RomListing.Find(CommodoreSymbols.C128, sdk, "Z80Bios", bios, origin: 0, Z80Cpu);

        if (z80 is not null) { debug.Add(new SourceMapModule(z80, C128Z80MemoryArea.Bios)); }

        // C64 mode: BASIC's chip and its part of the kernal's half, assembled once with the BASIC thread's addresses,
        // then the kernal.
        if (sixtyFour != _basic64Sdk) { SetBasic64Symbols(sixtyFour); }
        byte[] rom64 = Image64();
        AssemblyResult? users64 = Users64("Basic.asm", C128MemoryArea.C64Basic, folder => C64SdkModules.AssembleBasic(folder, C64KernalRevision));
        if ((users64 ?? _basic64Assembly) is { } basic64)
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

        AssemblyResult? kernal64 = Users64("Kernal.asm", C128MemoryArea.C64Kernal, folder => C64SdkModules.AssembleKernal(folder, C64KernalRevision))
            ?? Built(() => C64SdkModules.AssembleKernal(sixtyFour, C64KernalRevision), C128MemoryArea.C64Kernal)
            ?? Listing64(sixtyFour, "Kernal");

        if (kernal64 is not null) { debug.Add(new SourceMapModule(kernal64, C128MemoryArea.C64Kernal)); }

        // Adds BASIC 7.0's source for one of its two chips alone, when the machine has that one as the source builds it.
        void AddUnchanged(int revision, int origin)
        {
            if (Build(() => C128SdkModules.AssembleBasicSource(sdk, revision)) is not { } built) { return; }
            (int same, int different) = RomParts.Agreement(built, Image(C128MemoryArea.Basic, origin, BasicChipSize), origin);
            if (same == 0 || different != 0) { return; }
            SourceMapModule whole = new(built, C128MemoryArea.Basic);
            debug.Add(new RangeModule(whole, built, C128MemoryArea.Basic, origin, origin + BasicChipSize));
        }

        // Adds a part's names: from the user's source, the SDK's when it builds the chip that holds it, or its symbol file.
        void Add(string part, C128MemoryArea area, Func<string, AssemblyResult> assemble)
        {
            AssemblyResult? names = Users($"{part}.asm", area, assemble)
                ?? Built(() => assemble(sdk), area)
                ?? Listing(sdk, part, area);

            if (names is not null) { debug.Add(new SourceMapModule(names, area)); }
        }

        AssemblyResult? Built(Func<AssemblyResult> assemble, C128MemoryArea area) =>
            Build(assemble) is { } result && Matches(result, area, 0) ? result : null;

        AssemblyResult? Users(string file, C128MemoryArea area, Func<string, AssemblyResult> assemble)
        {
            (int origin, int size) = RomPlace(area);
            return CommodoreSymbols.Users(debug, CommodoreSymbols.C128, sdk, Path.Join(sdk, file), assemble, area, Image(area, origin, size), origin);
        }

        AssemblyResult? Users64(string file, C128MemoryArea area, Func<string, AssemblyResult> assemble) => CommodoreSymbols.Users(
            debug,
            CommodoreSymbols.C64,
            sixtyFour,
            Path.Join(sixtyFour, file),
            assemble,
            area,
            rom64,
            C64SdkModules.BasicOrigin);
    }

    // The addresses of BASIC 7.0's chips, which hold the monitor too, or of the kernal's.
    private static (int Origin, int Size) RomPlace(C128MemoryArea area) => area == C128MemoryArea.Basic
        ? (C128SdkModules.BasicOrigin, C128SdkModules.ScreenEditorOrigin - C128SdkModules.BasicOrigin)
        : (C128SdkModules.ScreenEditorOrigin, 0x10000 - C128SdkModules.ScreenEditorOrigin);

    // A ROM's bytes from an address, whatever is mapped there.
    private byte[] Image(C128MemoryArea area, int origin, int size)
    {
        byte[] image = new byte[size];
        for (int i = 0; i < size; i++) { image[i] = _machine.Bus.PeekRom(area, (ushort)(origin + i)) ?? 0; }
        return image;
    }

    // C64 mode's BASIC at $A000 and kernal at $E000, with zeros between them.
    private byte[] Image64()
    {
        byte[] image = new byte[0x10000 - C64SdkModules.BasicOrigin];
        Image(C128MemoryArea.C64Basic, C64SdkModules.BasicOrigin, C64SdkModules.ChipSize).CopyTo(image, 0);
        Image(C128MemoryArea.C64Kernal, C64SdkModules.KernalChipOrigin, C64SdkModules.ChipSize)
            .CopyTo(image, C64SdkModules.KernalChipOrigin - C64SdkModules.BasicOrigin);

        return image;
    }

    // The listing of a part of the 128's ROMs, from its symbol file, or null when it has none.
    private AssemblyResult? Listing(string sdk, string part, C128MemoryArea area)
    {
        (int origin, int size) = RomPlace(area);
        return RomListing.Find(CommodoreSymbols.C128, sdk, part, Image(area, origin, size), origin, CommodoreSymbols.Mos6502);
    }

    // The same for C64 mode's.
    private AssemblyResult? Listing64(string sixtyFour, string part) => RomListing.Find(
        CommodoreSymbols.C64,
        sixtyFour,
        part,
        Image64(),
        C64SdkModules.BasicOrigin,
        CommodoreSymbols.Mos6502);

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
