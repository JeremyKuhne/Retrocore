// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Apple2gs;

namespace Retrocore.Hosting;

/// <summary>
///  One of the SDK's sources of an Apple IIgs ROM, but for AppleSoft's: together they are the rest of ROM 01 or 03, and
///  of ROM 00 its Monitor and 80-column firmware.
/// </summary>
/// <param name="Path">The source's root.</param>
/// <param name="Assemble">Assembles it for a ROM, at its addresses in bank <c>$00</c>.</param>
/// <param name="Bank">The address of its ROM bank, such as <c>$FF0000</c>.</param>
/// <param name="RunsInBank0">Whether bank <c>$00</c> shows it too, for programs.</param>
internal sealed record Apple2gsRomSource(
    string Path,
    Func<string, Apple2gsRomVersion, AssemblyResult> Assemble,
    int Bank,
    bool RunsInBank0 = false)
{
    // The ROM bank that bank $00 shows at $C100-$CFFF, but for cards' ROMs, and $D000-$FFFF.
    private const int FirmwareBank = 0xFF_0000;

    // The ROM bank with the rest of the Toolbox.
    private const int ToolboxBank = 0xFE_0000;

    // The bank that has ROM 03's tool sets of ROM 01's bank $FF.
    private const int Rom03ToolBank = 0xFC_0000;

    // The bank that has ROM 03's AppleTalk code.
    private const int Rom03AppleTalkBank = 0xFD_0000;

    /// <summary>
    ///  Gets a ROM's sources.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The serial and the 80-column firmware are each in two places, with zeros between them where others are, so they
    ///   come before the others.
    ///  </para>
    /// </remarks>
    /// <param name="version">The ROM.</param>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The sources, each of which may be missing from the directory.</returns>
    internal static Apple2gsRomSource[] For(Apple2gsRomVersion version, string? directory)
    {
        Apple2gsRomSource monitor = new(
            SdkModules.Apple2gsMonitorPath(directory),
            SdkModules.AssembleApple2gsMonitor,
            FirmwareBank,
            RunsInBank0: true);

        Apple2gsRomSource firmware = new(
            SdkModules.Apple2gsFirmwarePath(directory),
            SdkModules.AssembleApple2gsFirmware,
            FirmwareBank,
            RunsInBank0: true);

        if (version is not (Apple2gsRomVersion.Rom01 or Apple2gsRomVersion.Rom03)) { return [monitor, firmware]; }
        bool isRom03 = version == Apple2gsRomVersion.Rom03;
        int toolBank = isRom03 ? Rom03ToolBank : FirmwareBank;
        return
        [
            monitor,
            firmware,
            new(SdkModules.Apple2gsSerialPath(directory), SdkModules.AssembleApple2gsSerial, FirmwareBank, RunsInBank0: true),
            new(SdkModules.Apple2gsSlotsPath(directory), SdkModules.AssembleApple2gsSlots, FirmwareBank, RunsInBank0: true),
            new(SdkModules.Apple2gsDisk35Path(directory), SdkModules.AssembleApple2gsDisk35, FirmwareBank),
            new(SdkModules.Apple2gsSmartPortPath(directory), SdkModules.AssembleApple2gsSmartPort, FirmwareBank),
            new(SdkModules.Apple2gsSelfTestPath(directory), SdkModules.AssembleApple2gsSelfTest, FirmwareBank),
            new(SdkModules.Apple2gsMemoryPath(directory), SdkModules.AssembleApple2gsMemory, toolBank),
            new(
                SdkModules.Apple2gsAppleTalkPath(directory),
                SdkModules.AssembleApple2gsAppleTalk,
                isRom03 ? Rom03AppleTalkBank : FirmwareBank),
            new(SdkModules.Apple2gsSoundPath(directory), SdkModules.AssembleApple2gsSound, toolBank),
            new(SdkModules.Apple2gsAdbPath(directory), SdkModules.AssembleApple2gsAdb, toolBank),
            new(SdkModules.Apple2gsFunctionsPath(directory), SdkModules.AssembleApple2gsFunctions, FirmwareBank),
            new(SdkModules.Apple2gsToolboxPath(directory), SdkModules.AssembleApple2gsToolbox, ToolboxBank),
            .. isRom03
                ? Apple2gsToolSetSource.All.Select(
                    toolSet => new Apple2gsRomSource(toolSet.SourcePath(directory), toolSet.Assemble, toolSet.Bank))
                : []
        ];
    }
}
