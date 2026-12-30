// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Language;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  In each build of the Apple II's ROM and DOS sources that build several variants with <c>.if</c>, every link in a
///  comment the build assembles reaches a definition the build assembles (see <see cref="BuildLinkTests"/>): the
///  Monitor's four models, the IIe firmware's two, the character generator's three, and the DOS masters and running
///  copies of each year.
/// </summary>
[TestClass]
public sealed class RomBuildLinkTests
{
    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  The Monitor's links reach what the model's build assembles.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(Apple2Model.II)]
    [DataRow(Apple2Model.IIPlus)]
    [DataRow(Apple2Model.IIe)]
    [DataRow(Apple2Model.IIeEnhanced)]
    public void MonitorLinksOnlyWhatItsBuildAssembles(Apple2Model model)
    {
        string path = Path.Join(s_inputs, "Apple2", "System", "Monitor.asm");
        AssemblyResult result = SdkModules.AssembleSystem(path, SdkModules.MonitorOrigin, SdkModules.MonitorSize, model);
        BuildLinkTests.AssertLinksAssembled(result, "Monitor", model.DocumentationName(), model == Apple2Model.IIeEnhanced);
    }

    /// <summary>
    ///  The Monitor's links reach what the build of each Apple IIc ROM, or the IIc Plus's, assembles.
    /// </summary>
    /// <param name="romVersion">The ROM's version byte.</param>
    [TestMethod]
    [DataRow((byte)0xFF)]
    [DataRow((byte)0x00)]
    [DataRow((byte)0x03)]
    [DataRow((byte)0x04)]
    [DataRow((byte)0x05)]
    public void Apple2cMonitorLinksOnlyWhatItsBuildAssembles(byte romVersion)
    {
        AssemblyResult result = SdkModules.AssembleApple2cMonitor(Path.Join(s_inputs, "Apple2", "System", "Monitor.asm"), romVersion);
        Apple2Model model = romVersion == 5 ? Apple2Model.IIcPlus : Apple2Model.IIc;
        BuildLinkTests.AssertLinksAssembled(result, "Monitor", model.DocumentationName(), sdkBuild: false);
    }

    /// <summary>
    ///  The IIc firmware's links reach what the build of each Apple IIc ROM, or the IIc Plus's, assembles.
    /// </summary>
    /// <param name="romVersion">The ROM's version byte.</param>
    [TestMethod]
    [DataRow((byte)0xFF)]
    [DataRow((byte)0x00)]
    [DataRow((byte)0x03)]
    [DataRow((byte)0x04)]
    [DataRow((byte)0x05)]
    public void Apple2cFirmwareLinksOnlyWhatItsBuildAssembles(byte romVersion)
    {
        AssemblyResult result = SdkModules.AssembleApple2cFirmware(SdkModules.Apple2cFirmwarePath(s_inputs), romVersion);
        BuildLinkTests.AssertLinksAssembled(result, "Apple2cFirmware", sdkBuild: true);
    }

    /// <summary>
    ///  The links of the IIc ROMs' second bank reach what the build of each ROM assembles.
    /// </summary>
    /// <param name="romVersion">The ROM's version byte.</param>
    [TestMethod]
    [DataRow((byte)0x00)]
    [DataRow((byte)0x03)]
    [DataRow((byte)0x04)]
    [DataRow((byte)0x05)]
    public void Apple2cSecondBankLinksOnlyWhatItsBuildAssembles(byte romVersion)
    {
        AssemblyResult result = SdkModules.AssembleApple2cSecondBank(SdkModules.Apple2cSecondBankPath(s_inputs), romVersion);
        BuildLinkTests.AssertLinksAssembled(result, "Apple2cSecondBank", sdkBuild: true);
    }

    /// <summary>
    ///  The IIe firmware's links reach what the model's build assembles.
    /// </summary>
    /// <param name="model">The original or Enhanced IIe.</param>
    [TestMethod]
    [DataRow(Apple2Model.IIe)]
    [DataRow(Apple2Model.IIeEnhanced)]
    public void FirmwareLinksOnlyWhatItsBuildAssembles(Apple2Model model)
    {
        string path = SdkModules.FirmwarePath(model, s_inputs);
        AssemblyResult result = SdkModules.AssembleSystem(path, SdkModules.FirmwareOrigin, SdkModules.FirmwareSize, model);
        BuildLinkTests.AssertLinksAssembled(result, "Firmware", model.IsEnhanced() ? "Enhanced" : "Original", sdkBuild: true);
    }

    /// <summary>
    ///  The character generator's links reach what the model's chip assembles.
    /// </summary>
    /// <param name="model">The II's board, the original IIe's chip or the Enhanced IIe's.</param>
    [TestMethod]
    [DataRow(Apple2Model.II)]
    [DataRow(Apple2Model.IIe)]
    [DataRow(Apple2Model.IIeEnhanced)]
    public void CharacterGeneratorLinksOnlyWhatItsBuildAssembles(Apple2Model model)
    {
        AssemblyResult result = SdkModules.AssembleCharacterGenerator(SdkModules.CharacterGeneratorPath(s_inputs), model);
        BuildLinkTests.AssertLinksAssembled(result, "Video", sdkBuild: model == Apple2Model.IIeEnhanced);
    }

    /// <summary>
    ///  DOS's links reach what each build assembles: the master's image or the running copy, of each year.
    /// </summary>
    /// <param name="file">DOS 3.3's or DOS 3.2's root.</param>
    /// <param name="master">Whether the build is the System Master's image.</param>
    /// <param name="year">The DOS 3.3 to build; DOS 3.2 ignores it.</param>
    [TestMethod]
    [DataRow("Dos33.asm", true, 1983)]
    [DataRow("Dos33.asm", false, 1983)]
    [DataRow("Dos33.asm", true, 1980)]
    [DataRow("Dos33.asm", false, 1980)]
    [DataRow("Dos32.asm", true, 1983)]
    [DataRow("Dos32.asm", false, 1983)]
    public void DosLinksOnlyWhatItsBuildAssembles(string file, bool master, int year)
    {
        AssemblyResult result = SdkModules.AssembleDos(SdkModules.DosPath(file, s_inputs), master, year);
        BuildLinkTests.AssertLinksAssembled(result, SourceAnalysis.ModuleOf(file), sdkBuild: master && year == 1983);
    }
}
