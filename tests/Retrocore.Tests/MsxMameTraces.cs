// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Globalization;
using System.IO.Compression;
using System.Text;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Msx;
using Retrocore.Media.Fat;
using Retrocore.Media.Volumes;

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
    // The SDK's builds of the later computers' ROMs, which several tests run.
    private static readonly Lazy<MsxRoms> s_nms8250 = new(() => MsxSdkModules.Build(Inputs, MsxModel.Nms8250));
    private static readonly Lazy<MsxRoms> s_fsA1wx = new(() => MsxSdkModules.Build(Inputs, MsxModel.FsA1wx));
    private static readonly Lazy<MsxRoms> s_fsA1st = new(() => MsxSdkModules.Build(Inputs, MsxModel.FsA1st));

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs");

    private static bool HasSet(string name) =>
        Environment.GetEnvironmentVariable("RETROCORE_MSX_ROMS") is { } folder && Directory.Exists(Path.Join(folder, name));

    /// <summary>
    ///  Loads the SVI-728's ROM: the dump, or without it the SDK's build.
    /// </summary>
    /// <returns>The ROM.</returns>
    public static MsxRoms LoadRoms()
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_MSX_ROMS");
        string? path = directory is null ? null : Path.Join(directory, "svi728", "728bios.rom");
        return File.Exists(path)
            ? new(File.ReadAllBytes(path))
            : MsxSdkModules.Build(Path.Join(AppContext.BaseDirectory, "Inputs"));
    }

    /// <summary>
    ///  Loads the dump of the SVI-728's ROM, for a comparison with it or with MAME, or ends the test inconclusive without
    ///  it.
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
    ///  Loads a program's image, its chips' one after another, from one of MAME's software lists, or ends the test
    ///  inconclusive without it.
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

        // A clone's image is in a folder of its own. R-Type's is on two chips, the larger first.
        using ZipArchive zip = ZipFile.OpenRead(path);
        using MemoryStream image = new();
        foreach (ZipArchiveEntry chip in zip.Entries
            .Where(entry => !entry.FullName.Contains('/'))
            .OrderByDescending(entry => entry.Length))
        {
            using Stream stream = chip.Open();
            stream.CopyTo(image);
        }

        return image.ToArray();
    }

    /// <summary>
    ///  Loads the disk interface's ROM: the dump of National's FS-CF351, or without it the SDK's build.
    /// </summary>
    /// <returns>The interface, with no disks.</returns>
    public static MsxDiskInterface LoadDiskInterface()
    {
        string? path = DiskInterfacePath;
        return new(File.Exists(path)
            ? File.ReadAllBytes(path)
            : MsxSdkModules.BuildDiskRom(Path.Join(AppContext.BaseDirectory, "Inputs"), MsxModel.Svi728));
    }

    /// <summary>
    ///  Ends the test inconclusive without the dump of the disk interface's ROM, which MAME needs.
    /// </summary>
    public static void SkipWithoutDiskInterface()
    {
        if (!File.Exists(DiskInterfacePath))
        {
            Assert.Inconclusive("Set RETROCORE_MSX_ROMS to a folder with MAME's fscf351 set unzipped.");
        }
    }

    private static string? DiskInterfacePath => Environment.GetEnvironmentVariable("RETROCORE_MSX_ROMS") is { } folder
        ? Path.Join(folder, "fscf351", "fs_cf351.rom")
        : null;

    /// <summary>
    ///  Loads an MSX-DOS disk from MAME's software list, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="version">Part of its image's name.</param>
    /// <returns>The image.</returns>
    public static byte[] LoadDosOrSkip(string version)
    {
        string? media = Environment.GetEnvironmentVariable("RETROCORE_MSX_MEDIA");
        string? path = media is null ? null : Path.Join(media, "msx1_flop", "msx1_flop", "msxdos.zip");
        if (path is null || !File.Exists(path))
        {
            Assert.Inconclusive("Set RETROCORE_MSX_MEDIA to a folder with MAME's msx1_flop software list.");
        }

        using ZipArchive zip = ZipFile.OpenRead(path);
        using Stream stream = zip.Entries.Single(entry => entry.Name.Contains(version)).Open();
        using MemoryStream image = new();
        stream.CopyTo(image);
        return image.ToArray();
    }

    /// <summary>
    ///  Reads the <c>.cas</c> tapes of MAME's cassette software list, or ends the test inconclusive without it.
    /// </summary>
    /// <returns>The tapes.</returns>
    public static IReadOnlyList<byte[]> TapesOrSkip()
    {
        string? media = Environment.GetEnvironmentVariable("RETROCORE_MSX_MEDIA");
        string? folder = media is null ? null : Path.Join(media, "msx1_cass", "msx1_cass");
        if (folder is null || !Directory.Exists(folder))
        {
            Assert.Inconclusive("Set RETROCORE_MSX_MEDIA to a folder with MAME's msx1_cass software list.");
        }

        List<byte[]> tapes = [];
        foreach (string path in Directory.EnumerateFiles(folder, "*.zip").Order(StringComparer.Ordinal))
        {
            using ZipArchive zip = ZipFile.OpenRead(path);
            foreach (ZipArchiveEntry entry in zip.Entries.Where(entry => entry.Name.EndsWith(".cas", StringComparison.OrdinalIgnoreCase)))
            {
                using Stream stream = entry.Open();
                using MemoryStream tape = new();
                stream.CopyTo(tape);
                tapes.Add(tape.ToArray());
            }
        }

        return tapes;
    }

    /// <summary>
    ///  Gets the memory of a machine's video display processor.
    /// </summary>
    /// <param name="bus">The machine's bus.</param>
    /// <returns>The memory.</returns>
    public static Span<byte> VideoMemory(MsxBus bus) =>
        bus.Tms9918 is { } video ? video.Memory : bus.V9938 is { } newer ? newer.Memory : [];

    /// <summary>
    ///  Makes a machine whose Z80's registers, which come up undefined, are MAME's at power-on.
    /// </summary>
    /// <param name="roms">The ROM.</param>
    /// <param name="diskInterface">The disk interface, or null for none.</param>
    /// <returns>The machine, a PAL one, as MAME's is.</returns>
    public static MsxMachine MameStart(MsxRoms roms, MsxDiskInterface? diskInterface = null)
    {
        return PowerOn(new(roms, Tms9918Model.Tms9929A, diskInterface));
    }

    /// <summary>
    ///  Loads the NMS 8250's ROMs, or ends the test inconclusive without them.
    /// </summary>
    /// <returns>The BIOS and BASIC with their extension, and the disk interface with its ROM and no disks.</returns>
    public static (MsxRoms Roms, MsxDiskInterface Disks) LoadNmsOrSkip()
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_MSX_ROMS");
        string? folder = directory is null ? null : Path.Join(directory, "nms8250");
        if (folder is null || !Directory.Exists(folder))
        {
            Assert.Inconclusive("Set RETROCORE_MSX_ROMS to a folder with MAME's nms8250 set unzipped.");
        }

        byte[] Rom(string name) => File.ReadAllBytes(Path.Join(folder, name));
        return (new(Rom("d23c256eac.ic119"), Rom("d23128ec.ic118")), new(Rom("v1.08.ic117"), MsxModel.Nms8250));
    }

    /// <summary>
    ///  Loads a CX5M's ROMs: each dump, or without it the SDK's build.
    /// </summary>
    /// <returns>The PAL machine's BIOS and BASIC, and the FM unit with its own.</returns>
    public static (MsxRoms Roms, MsxFmUnit Unit) LoadCx5m()
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_MSX_ROMS");
        string? bios = directory is null ? null : Path.Join(directory, "yis503f", "yis503f.rom");
        string? unit = directory is null ? null : Path.Join(directory, "msx_cart_sfg05", "sfg05a.rom");
        string sources = Path.Join(AppContext.BaseDirectory, "Inputs");
        return (
            File.Exists(bios) ? new(File.ReadAllBytes(bios)) : MsxSdkModules.Build(sources, MsxModel.Cx5m, pal: true),
            File.Exists(unit) ? new(File.ReadAllBytes(unit)) : MsxSdkModules.BuildFmUnit(sources));
    }

    /// <summary>
    ///  Loads the dumps of a CX5M's ROMs, for a comparison with MAME, or ends the test inconclusive without them.
    /// </summary>
    /// <param name="pal">Whether they are the PAL machine's, which are the YIS503F's, or the CX5MU's.</param>
    /// <returns>The BIOS and BASIC, and the FM unit with its own.</returns>
    public static (MsxRoms Roms, MsxFmUnit Unit) LoadCx5mOrSkip(bool pal = true)
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_MSX_ROMS");
        string file = pal ? Path.Join("yis503f", "yis503f.rom") : Path.Join("cx5mu", "ym2301-23907.tmm23256p-2011");
        string? bios = directory is null ? null : Path.Join(directory, file);
        string? unit = directory is null ? null : Path.Join(directory, "msx_cart_sfg05", "sfg05a.rom");
        if (!File.Exists(bios) || !File.Exists(unit))
        {
            Assert.Inconclusive("Set RETROCORE_MSX_ROMS to a folder with MAME's yis503f, cx5mu and msx_cart_sfg05 sets unzipped.");
        }

        return (new(File.ReadAllBytes(bios)), new(File.ReadAllBytes(unit)));
    }

    /// <summary>
    ///  Makes a CX5MU that starts as MAME's does.
    /// </summary>
    /// <param name="roms">The ROM.</param>
    /// <param name="unit">The FM unit, or null for none.</param>
    /// <returns>The machine.</returns>
    public static MsxMachine MameStartCx5mu(MsxRoms roms, MsxFmUnit? unit) =>
        PowerOn(MsxMachine.CreateCx5m(roms, unit, Tms9918Model.Tms9918A));

    /// <summary>
    ///  Makes an NMS 8250 that starts as MAME's does.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The registers of the Z80 and of the clock chip come up undefined, and so does where the V9938 is in its frame,
    ///   whose reset pin the board leaves open: MAME's is 66 lines on.
    ///  </para>
    /// </remarks>
    /// <param name="roms">The ROMs.</param>
    /// <param name="disks">The disk interface.</param>
    /// <returns>The machine.</returns>
    public static MsxMachine MameStartNms(MsxRoms roms, MsxDiskInterface disks)
    {
        MsxMachine machine = PowerOn(MsxMachine.CreateNms8250(roms, disks));
        machine.Bus.V9938?.Run(66 * V9938.ClocksPerLine);
        machine.Bus.Clock?.Write(0xD, 0);
        return machine;
    }

    /// <summary>
    ///  Loads the FS-A1WX's ROMs, or ends the test inconclusive without them.
    /// </summary>
    /// <returns>Its ROMs, and the disk interface with its own and no disk.</returns>
    public static (MsxRoms Roms, MsxTc8566DiskInterface Disks) LoadWxOrSkip()
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_MSX_ROMS");
        string? folder = directory is null ? null : Path.Join(directory, "fsa1wx");
        if (folder is null || !Directory.Exists(folder))
        {
            Assert.Inconclusive("Set RETROCORE_MSX_ROMS to a folder with MAME's fsa1wx set unzipped.");
        }

        byte[] Rom(string name) => File.ReadAllBytes(Path.Join(folder, $"a1wx{name}.rom"));
        return (
            new(Rom("bios"), Rom("ext"), Rom("kdr"), Rom("musp"), Rom("firm"), Rom("kfn")),
            new(Rom("disk")));
    }

    /// <summary>
    ///  Loads the FS-A1ST's ROMs from the folder <c>RETROCORE_MSX_ROMS</c> names, or skips the test.
    /// </summary>
    /// <returns>The ROMs.</returns>
    public static MsxRoms LoadStOrSkip()
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_MSX_ROMS");
        string? folder = directory is null ? null : Path.Join(directory, "fsa1st");
        if (folder is null || !Directory.Exists(folder))
        {
            Assert.Inconclusive("Set RETROCORE_MSX_ROMS to a folder with MAME's fsa1st set unzipped.");
        }

        return MsxRoms.CreateFsA1st(
            File.ReadAllBytes(Path.Join(folder, "a1stfirm.rom")),
            File.ReadAllBytes(Path.Join(folder, "a1stkfn.rom")));
    }

    /// <summary>
    ///  Loads the NMS 8250's ROMs: the dumps, or without them the SDK's build.
    /// </summary>
    /// <returns>The ROMs, and the disk interface with its own.</returns>
    public static (MsxRoms Roms, MsxDiskInterface Disks) LoadNms() => HasSet("nms8250")
        ? LoadNmsOrSkip()
        : (s_nms8250.Value, new(MsxSdkModules.BuildDiskRom(Inputs, MsxModel.Nms8250), MsxModel.Nms8250));

    /// <summary>
    ///  Loads the FS-A1WX's ROMs: the dumps, or without them the SDK's build, which has no built-in programs.
    /// </summary>
    /// <returns>The ROMs, and the disk interface with its own.</returns>
    public static (MsxRoms Roms, MsxTc8566DiskInterface Disks) LoadWx() => HasSet("fsa1wx")
        ? LoadWxOrSkip()
        : (s_fsA1wx.Value, new(MsxSdkModules.BuildDiskRom(Inputs, MsxModel.FsA1wx)));

    /// <summary>
    ///  Loads the FS-A1ST's ROMs: the dumps, or without them the SDK's build, which has no built-in programs.
    /// </summary>
    /// <returns>The ROMs.</returns>
    public static MsxRoms LoadSt() => HasSet("fsa1st") ? LoadStOrSkip() : s_fsA1st.Value;

    /// <summary>
    ///  Makes an FS-A1WX that starts as MAME's does.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    /// <param name="disks">The disk interface.</param>
    /// <returns>The machine.</returns>
    public static MsxMachine MameStartWx(MsxRoms roms, MsxTc8566DiskInterface disks)
    {
        MsxMachine machine = PowerOn(MsxMachine.CreateFsA1wx(roms, disks));
        machine.Bus.Clock?.Write(0xD, 0);
        return machine;
    }

    private static MsxMachine PowerOn(MsxMachine machine)
    {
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
    ///  Runs one of MAME's MSX machines from power-on and traces the Z80.
    /// </summary>
    /// <param name="seconds">The emulated seconds to trace.</param>
    /// <param name="system">The machine.</param>
    /// <returns>Each instruction's T-state count before it, then its registers and address.</returns>
    public static List<ColecoTraceRow> Trace(double seconds, string system = "svi728") =>
        Run(
            system,
            seconds,
            snapshot: false,
            cartridge: null,
            disk: null,
            work => ColecoMameTraces.Parse(File.ReadLines(Path.Join(work, "trace.log"))));

    /// <summary>
    ///  Runs one of MAME's MSX machines from power-on and takes its screen.
    /// </summary>
    /// <param name="seconds">The emulated seconds to run.</param>
    /// <param name="cartridge">The cartridge's name in MAME's <c>msx1_cart</c> list, or null for none.</param>
    /// <param name="disk">The image of a disk for the drive, or null for none.</param>
    /// <param name="system">The machine.</param>
    /// <param name="second">The second cartridge's name, or null for none.</param>
    /// <param name="programs">Whether an FS-A1WX's program switch is on.</param>
    /// <param name="typed">What is typed at the fifth second, or null for nothing.</param>
    /// <returns>The screen.</returns>
    public static PngImage Screen(
        double seconds,
        string? cartridge = null,
        byte[]? disk = null,
        string system = "svi728",
        string? second = null,
        bool programs = false,
        string? typed = null)
    {
        return Run(
            system,
            seconds,
            snapshot: true,
            cartridge,
            disk,
            work => PngImage.Load(System.IO.Directory.GetFiles(work, "*.png", SearchOption.AllDirectories).Single()),
            second,
            programs,
            typed);
    }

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

    /// <summary>
    ///  Makes a disk whose program Disk BASIC runs as it starts.
    /// </summary>
    /// <param name="program">The program's text.</param>
    /// <returns>The image.</returns>
    public static byte[] ProgramDisk(string program)
    {
        byte[] blank = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msx"), ".dsk");
        FatVolume volume = FatVolume.Read(blank, FatMedium.Floppy) ?? throw new AssertFailedException();
        return volume.Write("AUTOEXEC.BAS", Encoding.ASCII.GetBytes(program.Replace("\n", "\r\n") + "\x1A"));
    }

    /// <summary>
    ///  Counts the dots that differ from MAME's picture, which has its lights at the left and less of the border.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The V9938's data book has the text modes' picture start 36 clocks, 18 of these dots, after the others', and MAME
    ///   16.
    ///  </para>
    /// </remarks>
    /// <param name="video">The V9938 or V9958.</param>
    /// <param name="expected">MAME's picture.</param>
    /// <param name="isText">Whether the screen is a text mode's.</param>
    /// <param name="tolerance">How far a dot's red, green or blue may be from MAME's, of 255.</param>
    /// <returns>The number.</returns>
    public static int Differences(IVideoSource video, PngImage expected, bool isText, int tolerance = 0)
    {
        const int Lights = 40;
        const int Top = 10;
        int left = isText ? 14 : 12;
        byte[] pixels = new byte[video.Width * video.Height * 4];
        video.Render(pixels, scanned: true);
        HashSet<int> colors = [];
        int differences = 0;
        for (int y = 0; y < expected.Height; y++)
        {
            for (int x = Lights; x < expected.Width; x++)
            {
                int offset = (((y + Top) * video.Width) + x - Lights + left) * 4;
                int color = (pixels[offset] << 16) | (pixels[offset + 1] << 8) | pixels[offset + 2];
                colors.Add(color);
                if (!IsNear(color, expected[x, y], tolerance)) { differences++; }
            }
        }

        colors.Count.Should().BeGreaterThan(1, "something shows");
        return differences;
    }

    private static bool IsNear(int color, int expected, int tolerance)
    {
        for (int shift = 0; shift < 24; shift += 8)
        {
            if (Math.Abs(((color >> shift) & 0xFF) - ((expected >> shift) & 0xFF)) > tolerance) { return false; }
        }

        return true;
    }

    // The folder with MAME's software lists: beside its program, or where Linux packages keep it.
    private static string HashFolder()
    {
        string? beside = Path.GetDirectoryName(ColecoMameTraces.Mame);
        string[] folders = [Path.Join(beside, "hash"), "/usr/share/games/mame/hash"];
        if (folders.FirstOrDefault(folder => File.Exists(Path.Join(folder, "msx1_cart.xml"))) is { } found)
        {
            return found;
        }

        Assert.Inconclusive("MAME's hash/msx1_cart.xml is missing.");
        return "";
    }

    // Sets the FS-A1WX's program switch, which MAME has on, and gives its YM2413 a file of tones, which it asks for and
    // which only the sound needs.
    private static string PrepareWx(string work, bool programs)
    {
        File.WriteAllText(
            Path.Join(work, "fsa1wx.cfg"),
            $"""
            <?xml version="1.0"?>
            <mameconfig version="10"><system name="fsa1wx"><input>
            <port tag=":matsushita:CONFIG" type="CONFIG" mask="128" defvalue="0" value="{(programs ? 0 : 128)}"/>
            </input></system></mameconfig>
            """);

        string tones = Path.Join(work, "tones");
        File.WriteAllBytes(
            Path.Join(System.IO.Directory.CreateDirectory(Path.Join(tones, "ym2413")).FullName, "ym2413_instruments.bin"),
            new byte[144]);

        return tones;
    }

    // Runs MAME in a folder of its own and reads what it left there.
    private static T Run<T>(
        string system,
        double seconds,
        bool snapshot,
        string? cartridge,
        byte[]? disk,
        Func<string, T> read,
        string? second = null,
        bool programs = false,
        string? typed = null)
    {
        string roms = Environment.GetEnvironmentVariable("RETROCORE_MSX_ROMS")
            ?? throw new InvalidOperationException("RETROCORE_MSX_ROMS is not set.");

        // A list's name for a cartridge says which board it is on; MAME finds its image on the same path.
        if (cartridge is not null || second is not null)
        {
            roms += ";" + Path.Join(Environment.GetEnvironmentVariable("RETROCORE_MSX_MEDIA"), "msx1_cart");
        }

        string work = System.IO.Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            if (system == "fsa1wx") { roms += ";" + PrepareWx(work, programs); }
            ProcessStartInfo start = new(ColecoMameTraces.Mame)
            {
                WorkingDirectory = work,
                UseShellExecute = false,
                RedirectStandardOutput = true
            };

            string[] arguments =
            [
                system, "-rompath", roms, "-cfg_directory", work, "-nvram_directory", work,
                "-snapshot_directory", work, "-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo",
                "-debug", "-debugger", "none",
                "-seconds_to_run", ((int)seconds + 5).ToString(CultureInfo.InvariantCulture),
                "-autoboot_script", ColecoMameTraces.FindTool("ColecoOracle.lua"), "-autoboot_delay", "0"
            ];

            foreach (string argument in arguments) { start.ArgumentList.Add(argument); }
            if (cartridge is not null || second is not null)
            {
                start.ArgumentList.Add("-hashpath");
                start.ArgumentList.Add(HashFolder());
            }

            // The option has a number on a machine with two slots.
            if (cartridge is not null)
            {
                start.ArgumentList.Add(system == "svi728" ? "-cart" : "-cart1");
                start.ArgumentList.Add(cartridge);
            }

            if (second is not null)
            {
                start.ArgumentList.Add("-cart2");
                start.ArgumentList.Add(second);
            }

            // The FM unit, with the second of its programs in MAME, for the board with the YM2151. MAME's doesn't answer
            // above $8000 as the schematic's does, so a trace of the BIOS's search for RAM is without it.
            if (system == "cx5mu")
            {
                start.ArgumentList.Add("-module");
                start.ArgumentList.Add(typed is null ? "" : "sfg05,bios=1");
            }

            if (disk is not null)
            {
                string image = Path.Join(work, "disk.dsk");
                File.WriteAllBytes(image, disk);
                start.ArgumentList.Add("-flop");
                start.ArgumentList.Add(image);
            }

            start.Environment["RETRO_END"] = seconds.ToString(CultureInfo.InvariantCulture);
            start.Environment["RETRO_OUT"] = Path.Join(work, "trace.log");
            if (snapshot) { start.Environment["RETRO_SNAPSHOT"] = "1"; }
            if (typed is not null) { start.Environment["RETRO_POST"] = typed; }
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
