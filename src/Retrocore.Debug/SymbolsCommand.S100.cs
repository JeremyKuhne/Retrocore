// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Imsai;
using Retrocore.Machines.S100;
using Retrocore.Machines.Sol;

namespace Retrocore.Debug;

// The ROMs of the 8080's S-100 machines and of the cards they share.
internal static partial class SymbolsCommand
{
    private static void WriteS100Cards(string folder)
    {
        SymbolFileWriter writer = new(folder, Path.Join(SdkModules.RomDirectory, "S100"));
        writer.Write(
            "North Star single density controller's boot PROM",
            AltairSdkModules.AssembleNorthStar(),
            NorthStarController.BootAddress,
            NorthStarController.PromSize,
            "NorthStarBoot.NorthStarMdsA.asm",
            banked: true);

        writer.Write(
            "North Star double density controller's boot PROM",
            AltairSdkModules.AssembleNorthStarDoubleDensity(),
            NorthStarDoubleDensityController.BootAddress,
            NorthStarDoubleDensityController.PromSize,
            "NorthStarDoubleDensityBoot.NorthStarMdsAD.asm",
            banked: true);
    }

    private static void WriteAltair(string folder)
    {
        SymbolFileWriter writer = new(folder, AltairSdkModules.RomDirectory) { HasLineComments = true };
        foreach (AltairProm prom in AltairProm.All)
        {
            writer.Write(
                $"Altair 8800's {prom.Name} PROM",
                prom.Assemble(prom.SourceIn(directory: null)),
                prom.Address,
                prom.Size,
                $"{Path.GetFileNameWithoutExtension(prom.Source)}.AltairProm.asm",
                banked: true);
        }
    }

    private static void WriteSol(string folder) => new SymbolFileWriter(folder, SolSdkModules.RomDirectory).Write(
        "Sol's SOLOS ROM",
        SolSdkModules.AssembleSolos(),
        SolBus.PersonalityBase,
        SolBus.PersonalitySize,
        "Solos.SolosRom.asm",
        banked: true);

    private static void WriteImsai(string folder)
    {
        // These locations are only put in a register or a table, which doesn't tell them from numbers.
        SymbolFileWriter writer = new(folder, ImsaiSdkModules.RomDirectory)
        {
            Historical = ["BOOT_ADDRESS", "FIRMWARE", "MONITOR_STACK"]
        };

        writer.Write(
            "IMSAI VIO-C's firmware",
            ImsaiSdkModules.AssembleVioFirmware(),
            ImsaiVio.BaseAddress + ImsaiVio.ScreenSize,
            ImsaiVio.FirmwareSize,
            "Viorom.ImsaiVio.asm",
            banked: true);

        writer.Write(
            "IMSAI FIF's firmware",
            ImsaiSdkModules.AssembleFirmware(),
            origin: 0,
            ImsaiFloppyController.FirmwareSize,
            "Fifware.ImsaiFif.asm",
            banked: true);
    }
}
