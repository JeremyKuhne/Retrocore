// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Macintosh;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  Verifies what the native source of the Macintosh Plus's ROM says of its Toolbox managers: calls them on the running
///  machine as a program does, and checks at each return that the routine kept the registers its <c>Keeps:</c> lists.
/// </summary>
[TestClass]
public sealed class MacPlusRomSourceManagerTests
{
    private static readonly string[] s_modules =
    [
        "Segments", "Utilities", "Memory", "BlockMove", "ToolEvents", "Windows", "Menus", "Controls", "Resources",
        "Dialogs", "HandleCalls", "Numbers", "Desk", "TextEdit", "Packages"
    ];

    /// <summary>
    ///  Every routine with a <c>Keeps:</c> keeps what it says, and the calls give what they should.
    /// </summary>
    [TestMethod]
    public void ManagersKeepWhatTheirSourceSays()
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.MacPlus);
        DiskCopyImage image = MacRoms.LoadDiskOrSkip("system-tools-2.0.img");

        // These leave something on the stack for their caller, or go on into a program or a package.
        string[] names =
        [
            .. s_modules.SelectMany(MacPlusRomSourceTests.RoutinesWithKeeps).Except([
                "SetUpFolding", "EnterForPointer", "EnterForHandle", "EnterForZone", "ExitWithResult", "GetMasterPointer",
                "PushRegion", "StopIfEmpty", "UseControlPort", "BeginCall", "PushDrawnBox", "BeginDialogCall", "EnterMath",
                "LoadSeg", "CallPackage", "NoProcedure"
            ])
        ];

        Dictionary<string, int> routines = names.ToDictionary(name => name, _ => 7);
        MacRomContractChecker checker = new(machine, MacPlusRomSourceTests.Assemble(), routines);
        machine.Bus.Drives.Internal.Insert(DiskCopyImage.Create("", image.Data.ToArray(), [], image.FormatByte));

        // What the ROM's vectors are before a System changes them.
        machine.Run(5 * MacintoshMachine.ClocksPerSecond);
        checker.RunTo("StartFromDisk");
        MacManagerCalls calls = new(machine, checker);
        calls.Start(calls.ReadVectors());
        calls.UseMemory();
        calls.UseNumbers();
        calls.UseUtilities();
        calls.UseResources();
        calls.UseWindows();
        calls.UseMenus();
        calls.UseControls();
        calls.UseText();
        calls.UseDialogs();
        calls.UseScrap();
        calls.UseAccessories();
        checker.Running.Should().Be(0);

        // Nothing calls the one, and the other is for files that no program makes.
        names.Except(checker.Returned).Should().BeEquivalentTo("IsItemEnabled", "GetBufferedData");
    }
}
