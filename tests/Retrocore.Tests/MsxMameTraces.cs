// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Globalization;
using System.IO.Compression;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Msx;

namespace Retrocore.Tests;

/// <summary>
///  The SVI-728's ROM, MSX cartridges and tapes, and MAME's instruction traces and screens, for the MSX's tests.
/// </summary>
/// <remarks>
///  <para>
///   <c>RETROCORE_MSX_ROMS</c> names a folder with MAME's sets unzipped, each in its own folder (the plans repository's
///   <c>RetroCore/assets/msx-roms/extract</c>), which is also MAME's ROM path. <c>RETROCORE_MSX_MEDIA</c> names the
///   folder of MAME's software lists, a folder to a list and a zip to a set
///   (<c>RetroCore/assets/msx-media/extract</c>). MAME runs <c>tools/ColecoOracle.lua</c>, which traces any machine's
///   Z80 (<see cref="ColecoMameTraces"/>).
///  </para>
/// </remarks>
internal static class MsxMameTraces
{
    /// <summary>
    ///  Loads the SVI-728's ROM, or ends the test inconclusive without it.
    /// </summary>
    /// <returns>The ROM.</returns>
    public static MsxRoms LoadRomsOrSkip()
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_MSX_ROMS");
        string? path = directory is null ? null : Path.Join(directory, "svi728", "728bios.rom");
        if (path is null || !File.Exists(path))
        {
            Assert.Inconclusive("Set RETROCORE_MSX_ROMS to a folder with MAME's svi728 set unzipped.");
        }

        return new(File.ReadAllBytes(path));
    }

    /// <summary>
    ///  Loads the first image of a program from one of MAME's software lists, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="list">The list, <c>msx1_cart</c> or <c>msx1_cass</c>.</param>
    /// <param name="name">The program's name, which is its zip's.</param>
    /// <returns>The image.</returns>
    public static byte[] LoadMediaOrSkip(string list, string name)
    {
        string? media = Environment.GetEnvironmentVariable("RETROCORE_MSX_MEDIA");
        string? path = media is null ? null : Path.Join(media, list, list, name + ".zip");
        if (path is null || !File.Exists(path))
        {
            Assert.Inconclusive($"Set RETROCORE_MSX_MEDIA to a folder with MAME's {list} software list.");
        }

        // A clone's image is in a folder of its own.
        using ZipArchive zip = ZipFile.OpenRead(path);
        using Stream stream = zip.Entries.First(entry => !entry.FullName.Contains('/')).Open();
        using MemoryStream image = new();
        stream.CopyTo(image);
        return image.ToArray();
    }

    /// <summary>
    ///  Makes a machine whose Z80's registers, which come up undefined, are MAME's at power-on.
    /// </summary>
    /// <param name="roms">The ROM.</param>
    /// <returns>The machine, a PAL one, as MAME's is.</returns>
    public static MsxMachine MameStart(MsxRoms roms)
    {
        MsxMachine machine = new(roms, Tms9918Model.Tms9929A);
        machine.Processor.Registers = machine.Processor.Registers with
        {
            A = 0x00,
            F = 0x40,
            IX = 0xFFFF,
            IY = 0xFFFF,
            SP = 0x0000
        };

        return machine;
    }

    /// <summary>
    ///  Runs MAME's SVI-728 from power-on and traces the Z80.
    /// </summary>
    /// <param name="seconds">The emulated seconds to trace.</param>
    /// <returns>Each instruction's T-state count before it, then its registers and address.</returns>
    public static List<ColecoTraceRow> Trace(double seconds) =>
        Run(
            seconds,
            snapshot: false,
            cartridge: null,
            work => ColecoMameTraces.Parse(File.ReadLines(Path.Join(work, "trace.log"))));

    /// <summary>
    ///  Runs MAME's SVI-728 from power-on and takes its screen.
    /// </summary>
    /// <param name="seconds">The emulated seconds to run.</param>
    /// <param name="cartridge">The cartridge's image, or null for none.</param>
    /// <returns>The screen.</returns>
    public static PngImage Screen(double seconds, byte[]? cartridge = null) =>
        Run(
            seconds,
            snapshot: true,
            cartridge,
            work => PngImage.Load(System.IO.Directory.GetFiles(work, "*.png", SearchOption.AllDirectories).Single()));

    /// <summary>
    ///  Runs a machine and traces it as MAME's trace does, leaving out the instruction an interrupt response takes the
    ///  place of and a halted processor's waiting.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="count">The instructions to trace.</param>
    /// <returns>The trace.</returns>
    public static List<ColecoTraceRow> Trace(MsxMachine machine, int count)
    {
        List<ColecoTraceRow> rows = [];
        while (rows.Count < count)
        {
            ColecoTraceRow row = ColecoMameTraces.Row(machine.Processor.CycleCount, machine.Processor.Registers);
            StepStop stop = machine.StepInstruction().Stop;
            stop.Should().NotBe(StepStop.BudgetExhausted);
            if (stop == StepStop.Waiting)
            {
                for (int cycles = 0; machine.Processor.IsWaiting; cycles++)
                {
                    Assert.IsLessThan(80_000, cycles, "The machine halted with no interrupt to end it.");
                    machine.StepCycle();
                }

                continue;
            }

            if (stop != StepStop.InterruptEntered) { rows.Add(row); }
        }

        return rows;
    }

    // Runs MAME in a folder of its own and reads what it left there.
    private static T Run<T>(double seconds, bool snapshot, byte[]? cartridge, Func<string, T> read)
    {
        string roms = Environment.GetEnvironmentVariable("RETROCORE_MSX_ROMS")
            ?? throw new InvalidOperationException("RETROCORE_MSX_ROMS is not set.");

        string work = System.IO.Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            ProcessStartInfo start = new(ColecoMameTraces.Mame)
            {
                WorkingDirectory = work,
                UseShellExecute = false,
                RedirectStandardOutput = true
            };

            string[] arguments =
            [
                "svi728", "-rompath", roms, "-cfg_directory", work, "-nvram_directory", work,
                "-snapshot_directory", work, "-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo",
                "-debug", "-debugger", "none",
                "-seconds_to_run", ((int)seconds + 5).ToString(CultureInfo.InvariantCulture),
                "-autoboot_script", ColecoMameTraces.FindTool("ColecoOracle.lua"), "-autoboot_delay", "0"
            ];

            foreach (string argument in arguments) { start.ArgumentList.Add(argument); }
            if (cartridge is not null)
            {
                string image = Path.Join(work, "cartridge.rom");
                File.WriteAllBytes(image, cartridge);
                start.ArgumentList.Add("-cart");
                start.ArgumentList.Add(image);
            }

            start.Environment["RETRO_END"] = seconds.ToString(CultureInfo.InvariantCulture);
            start.Environment["RETRO_OUT"] = Path.Join(work, "trace.log");
            if (snapshot) { start.Environment["RETRO_SNAPSHOT"] = "1"; }
            using Process process = Process.Start(start) ?? throw new InvalidOperationException("MAME did not start.");
            process.StandardOutput.ReadToEnd();
            process.WaitForExit(300_000).Should().BeTrue("MAME finishes");
            return read(work);
        }
        finally
        {
            System.IO.Directory.Delete(work, recursive: true);
        }
    }
}
