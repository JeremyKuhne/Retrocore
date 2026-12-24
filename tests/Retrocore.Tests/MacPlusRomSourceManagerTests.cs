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
        "Dialogs", "HandleCalls", "Numbers", "Desk", "TextEdit", "Scrap", "Packages"
    ];

    private static readonly string[] s_drivers =
    [
        "Scsi", "TimeManager", "Printer", "Sound", "SonyDriver", "SonyDrives", "SonySectors", "SonyWriting",
        "SonyFormatting", "HardDisk20", "Serial", "SerialCalls"
    ];

    /// <summary>
    ///  Every routine with a <c>Keeps:</c> keeps what it says, and the calls give what they should.
    /// </summary>
    [TestMethod]
    public void ManagersKeepWhatTheirSourceSays()
    {
        MacintoshMachine machine = MacRoms.LoadMachine(MacModel.MacPlus);
        DiskCopyImage image = MacRoms.LoadDiskOrSkip("system-tools-2.0.img");

        // These leave something on the stack for their caller, go on into a program or a package, or return
        // through an address register.
        string[] names =
        [
            .. MacRomSources.Entries("macplus", s_modules).Except([
                "SetUpFolding", "EnterForPointer", "EnterForHandle", "EnterForZone", "ExitWithResult", "GetMasterPointer",
                "PushRegion", "StopIfEmpty", "UseControlPort", "BeginCall", "PushDrawnBox", "BeginDialogCall", "EnterMath",
                "LoadSeg", "CallPackage", "NoProcedure", "ClockCommand", "SendClockByte", "ReceiveClockByte"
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
        checker.Unfinished.Distinct().Should().BeEmpty();

        // Nothing calls the one, and the other is for files that no program makes.
        names.Except(checker.Returned).Should().BeEquivalentTo("IsItemEnabled", "GetBufferedData");
    }

    /// <summary>
    ///  The drivers', the SCSI Manager's and the Time Manager's routines keep what they say, and do what their calls ask.
    /// </summary>
    [TestMethod]
    public void DriversKeepWhatTheirSourceSays()
    {
        MacintoshMachine machine = MacRoms.LoadMachine(MacModel.MacPlus);

        // Those left out wait with a timer's interrupt, or return to another place than they were called from.
        string[] names =
        [
            .. MacRomSources.Entries("macplus", s_drivers).Except([
                "BeginScsiCall", "WaitWithTimer", "MoveHeads", "FindTrack0", "FindSpeeds"
            ])
        ];

        Dictionary<string, int> routines = names.ToDictionary(name => name, _ => 7);
        MacRomContractChecker checker = new(machine, MacPlusRomSourceTests.Assemble(), routines);

        // The ROM reads the disk's first two blocks, and goes to the second word: BRA to itself.
        byte[] data = new byte[1600 * DiskCopyImage.SectorSize];
        ((byte[])[0x4C, 0x4B, 0x60, 0xFE]).CopyTo(data, 0);
        data.AsSpan(1590 * DiskCopyImage.SectorSize, DiskCopyImage.SectorSize).Fill(0x5A);
        machine.Bus.Drives.Internal.Insert(DiskCopyImage.Create("", data, [], 0x22));
        machine.Bus.Drives.HasExternal = true;
        machine.Bus.Drives.External.Insert((DiskCopyImage)machine.Bus.Drives.External.CreateBlank("800K", size: null));
        machine.Bus.HardDisks[0].Mount(machine.Bus.HardDisks[0].CreateBlank("MB", 1), "disk.hda", "HDA");
        MacHardDisk20Slot hardDisk = machine.Bus.Drives.HardDisks[0];
        hardDisk.Insert((MemoryBlockDevice)hardDisk.CreateBlank("MB", 1));
        checker.RunFor(6 * MacintoshMachine.ClocksPerSecond);
        MacManagerCalls calls = new(machine, checker);
        checker.Step();
        calls.UseTasks();
        calls.UseSound();
        calls.UseSerialPorts();
        calls.UseScsi(id: 0);
        calls.UseHardDisk(drive: 3, (uint)hardDisk.BlockCount);
        calls.UseDisks();
        checker.Unfinished.Distinct().Should().BeEmpty();

        // Nothing calls the first three. The printer's need a System file with a printer's driver, and the cache is only
        // given back when memory runs out.
        names.Except(checker.Returned).Should().BeEquivalentTo(
            "ScsiInstall", "GetControlLines", "WaitForFree",
            "UseVolume", "UseVolume::SetFirst", "FindPrinterEntry",
            "GiveCacheBack", "FreeCache");
    }
}
