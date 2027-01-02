// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Media;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using System.Diagnostics;
using System.Globalization;
using System.Text.Json.Nodes;
using Velopack;

namespace Retrocore.Desktop;

/// <summary>
///  Starts Retrocore Desktop: <c>retrocore-desktop [machine file or image] [--model id] [--fullscreen] [--machine json] [--start] [--media path] [--smoke-seconds n]</c>.
/// </summary>
internal static class Program
{
    /// <summary>
    ///  Runs the app.
    /// </summary>
    /// <param name="args">
    ///  A machine file to open, as the file association gives it, or a disk, tape, cartridge or program, which starts in
    ///  the machine it is for, as one dropped on the window does; <c>--model</c>, the id of the machine that starts with
    ///  the image instead, or several with commas between; <c>--launcher</c>, for a launcher that starts games, to start the image in a machine kept for
    ///  it, which it goes back to the next time; <c>--fullscreen</c>, to open in full screen; <c>--machine</c>, a launch
    ///  configuration as JSON, set up as a new quick start when no file is given or the file cannot be shown;
    ///  <c>--start</c>, to start the machine as the app opens; <c>--media</c>, an image to show in the image explorer;
    ///  and <c>--smoke-seconds</c>, to run for that long, report and exit, or <c>--startup-report</c>, to report ordinary
    ///  startup and exit after the first display callback (first machine picture with <c>--start</c>), or
    ///  <c>--rom-report</c>, to build the machine of an id, report the time its ROMs took and exit. A file or
    ///  <c>--machine</c> opens the machine's view; without either, the machine shown last opens, or, when there is none
    ///  or another window has it, the Machine Library, with the last quick start that is free, or a new one of the Apple
    ///  IIe, set up behind it. Either way the machine waits, off, for Start, unless <c>--start</c> is given.
    /// </param>
    /// <returns>
    ///  The application exit code, or 1 for bad arguments, a failed tour check or a launcher's game that did not start.
    /// </returns>
    [STAThread]
    internal static int Main(string[] args)
    {
        long main = Stopwatch.GetTimestamp();

        // The installer runs the app for a moment as it installs, updates or removes it, which ends here. A newer version
        // waits for the person to install it, not for the next start.
        VelopackApp installed = VelopackApp.Build().SetAutoApplyOnStartup(autoApply: false);
        if (OperatingSystem.IsWindows())
        {
            installed.OnBeforeUninstallFastCallback(_ => FileAssociation.RemoveInstalled());
        }

        installed.Run();
        CrashReport.Start();
        JsonObject configuration = MachineCatalog.Configuration(MachineCatalog.Machines[0]);
        bool named = false;
        bool start = false;
        bool startupReport = false;
        CatalogMachine? romReport = null;
        string? open = null;
        double? smokeSeconds = null;
        string? tour = null;
        string? tourDisk = null;
        string? media = null;
        string? mediaTour = null;
        string? libraryTour = null;
        string? basicTour = null;
        string? composition = null;
        string? theme = null;
        int? zoom = null;
        PictureScaling? scaling = null;
        bool scanLines = false;
        bool lcd = false;
        PictureMask? mask = null;
        PicturePersistence? persistence = null;
        double? benchmarkSeconds = null;
        double? speed = null;
        bool? fastDrives = null;
        string? modelId = null;
        bool fullScreen = false;
        bool launcher = false;
        for (int index = 0; index < args.Length; index++)
        {
            string? value = index + 1 < args.Length ? args[index + 1] : null;
            switch (args[index])
            {
                case "--machine" when value is not null && ParseObject(value) is JsonObject machine:
                    configuration = machine;
                    named = true;
                    index++;
                    break;
                case "--model" when value is not null:
                    modelId = value;
                    index++;
                    break;
                case "--launcher":
                    launcher = true;
                    break;
                case "--fullscreen":
                    fullScreen = true;
                    break;
                case "--start":
                    start = true;
                    break;
                case "--startup-report":
                    startupReport = true;
                    break;
                case "--rom-report" when value is not null && MachineCatalog.ById(value) is { } reported:
                    romReport = reported;
                    index++;
                    break;
                case "--smoke-seconds" when value is not null && double.TryParse(value, NumberStyles.Float, CultureInfo.InvariantCulture, out double seconds) && double.IsFinite(seconds) && seconds > 0:
                    smokeSeconds = seconds;
                    index++;
                    break;
                case "--tour" when value is not null:
                    tour = value;
                    index++;
                    break;
                case "--tour-disk" when value is not null:
                    tourDisk = Path.GetFullPath(value);
                    index++;
                    break;
                case "--media" when value is not null:
                    media = Path.GetFullPath(value);
                    index++;
                    break;
                case "--media-tour" when value is not null:
                    mediaTour = value;
                    index++;
                    break;
                case "--basic-tour" when value is not null:
                    basicTour = value;
                    index++;
                    break;
                case "--library-tour" when value is not null:
                    libraryTour = value;
                    index++;
                    break;
                case "--composition" when value is "lowLatency" or "default":
                    composition = value;
                    index++;
                    break;
                case "--theme" when value is "system" or "light" or "dark":
                    theme = value;
                    index++;
                    break;
                case "--benchmark" when value is not null && double.TryParse(value, NumberStyles.Float, CultureInfo.InvariantCulture, out double length) && double.IsFinite(length) && length is > 0 and <= 3600:
                    benchmarkSeconds = length;
                    index++;
                    break;
                case "--speed" when value is "0" or "1" or "2" or "4" or "8":
                    speed = double.Parse(value, System.Globalization.CultureInfo.InvariantCulture);
                    index++;
                    break;
                case "--fast-drives" when value is "on" or "off":
                    fastDrives = value == "on";
                    index++;
                    break;
                case "--zoom" when value is not null && int.TryParse(value, out int percent):
                    zoom = percent;
                    index++;
                    break;
                case "--scale" when DesktopSettings.ReadScaling(value) is { } scale:
                    scaling = scale;
                    index++;
                    break;
                case "--scanlines":
                    scanLines = true;
                    break;
                case "--lcd":
                    lcd = true;
                    break;
                case "--mask" when DesktopSettings.ReadMask(value) is { } phosphors:
                    mask = phosphors;
                    index++;
                    break;
                case "--persistence" when DesktopSettings.ReadPersistence(value) is { } lingers:
                    persistence = lingers;
                    index++;
                    break;
                case { } file when open is null && !file.StartsWith("--", StringComparison.Ordinal):
                    open = file;
                    break;
                default:
                    Console.Error.WriteLine($"Unknown or incomplete option {args[index]}. Usage: retrocore-desktop [machine file or image] [--model id[,id...]] [--fullscreen] [--launcher] [--machine json] [--start] [--startup-report] [--rom-report id] [--smoke-seconds n] [--composition lowLatency|default] [--theme system|light|dark] [--zoom n] [--scale sharp|fit|authentic] [--scanlines] [--mask grille|shadow] [--persistence none|steady|short|long] [--lcd] [--speed 0|1|2|4|8] [--fast-drives on|off] [--benchmark n] [--media path] [--tour folder [--tour-disk image]] [--media-tour folder] [--library-tour folder] [--basic-tour folder]");
                    return 1;
            }
        }

        string[] modelIds = modelId?.Split(',') ?? [];
        if (modelIds.FirstOrDefault(id => MachineCatalog.ById(id) is null) is { } unknown)
        {
            Console.Error.WriteLine($"There is no machine model {unknown}. The models are {string.Join(", ", MachineCatalog.Machines.Select(machine => machine.Id))}.");
            return 1;
        }

        CatalogMachine[]? models = modelId is null ? null : [.. modelIds.Select(MachineCatalog.ById).OfType<CatalogMachine>()];
        if (models is not null && (open is null || open.EndsWith(".retrocore", StringComparison.OrdinalIgnoreCase)))
        {
            Console.Error.WriteLine("--model says which machine starts with a disk, tape, cartridge or program, so it needs one.");
            return 1;
        }

        if (launcher && (open is null || open.EndsWith(".retrocore", StringComparison.OrdinalIgnoreCase)))
        {
            Console.Error.WriteLine("--launcher starts a disk, tape, cartridge or program in a machine kept for it, so it needs one.");
            return 1;
        }

        bool trial = smokeSeconds is not null || tour is not null || mediaTour is not null || basicTour is not null;
        if (romReport is not null && (trial || libraryTour is not null || benchmarkSeconds is not null))
        {
            Console.Error.WriteLine("--rom-report builds one machine and cannot be combined with smoke, tour or benchmark runs.");
            return 1;
        }

        if (startupReport && (trial || libraryTour is not null || benchmarkSeconds is not null || romReport is not null))
        {
            Console.Error.WriteLine("--startup-report measures ordinary startup and cannot be combined with smoke, tour, benchmark or ROM report runs.");
            return 1;
        }

        // A benchmark assembles its machine's ROMs and leaves none in the program's folder: it checks a program before
        // it is packed, and trains its profile.
        if (benchmarkSeconds is { } benchmark)
        {
            return Benchmark.Run(configuration, benchmark);
        }

        bool isSealed = AppImage.File is not null || MacApp.Has(AppContext.BaseDirectory);
        SdkRomCache.Current = isSealed ? SdkRomCache.In(RetrocorePlaces.Current.LocalData) : SdkRomCache.BesideProgram();
        if (romReport is not null) { return RomReport.Run(romReport); }

        // This is before the settings and the machine are read, so nothing is held, or grows old, while it waits. A run
        // that ends by itself, such as a smoke run, says so and ends, as it may be on a Mac that never has a display: with
        // none awake, Avalonia would abort it as it starts.
        if (OperatingSystem.IsMacOS())
        {
            if ((trial || libraryTour is not null || startupReport) && !MacApp.HasDisplay())
            {
                Console.Error.WriteLine("No display is awake, and this run needs one.");
                return 1;
            }

            MacApp.WaitForDisplay(
                MacApp.HasDisplay,
                () => Console.Error.WriteLine("No display is awake. Retrocore Desktop opens once one is."),
                () => Thread.Sleep(250));
        }

        // The libraries' tour has a machine file, as only that has a folder for copies of an archive's images; it and the
        // settings are in the tour's own folders.
        if (libraryTour is not null)
        {
            try
            {
                LibraryTour.UsePlaces(libraryTour);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                Console.Error.WriteLine(exception.Message);
                return 1;
            }
        }

        // A smoke run neither reads nor writes the user's settings, so it measures the same every time.
        if (startupReport) { RomBuildTimes.Start(); }
        StartupTimes? startup = startupReport ? new(main) : null;
        DesktopSettings settings = DesktopSettings.Load(trial ? null : DesktopSettings.DefaultPath);
        startup?.Settings = Stopwatch.GetTimestamp();
        if (theme is not null) { settings.ThemeName = theme; }
        if (fastDrives is { } fast)
        {
            settings.TapeSpeed = settings.DiskSpeed = fast ? MediaSpeed.Fast : MediaSpeed.Normal;
        }

        if (zoom is { } zoomPercent)
        {
            settings.Zoom = Math.Clamp(zoomPercent, DesktopSettings.MinimumZoom, DesktopSettings.MaximumZoom);
        }

        if (scaling is { } pictureScaling) { settings.Scaling = pictureScaling; }
        if (!trial && libraryTour is null) { FileAssociation.RegisterPublished(); }

        // The media history's settings are the ones the hosts share, in settings.json, which owns them.
        MediaHistory.ReadsSettings = !trial;
        MediaHistory.Configure();

        // A smoke run or tour shows the configuration, kept nowhere. Otherwise the machine is a machine file: the one the
        // command line opens, a new quick start of the configuration it names, or the one shown last; the one shown
        // before another is set aside with its journal, which is offered as the app starts until the person decides for
        // what it keeps.
        string? game = open is not null && !open.EndsWith(".retrocore", StringComparison.OrdinalIgnoreCase) ? Path.GetFullPath(open) : null;
        if (game is not null) { open = null; }
        DesktopMachines? machines = trial ? null : launcher ? DesktopMachines.ForLauncher(RetrocorePlaces.Current) : DesktopMachines.Load(RetrocorePlaces.Current);
        string? last = machines?.MachineFile;

        // A machine file that another window has is shown there.
        if (machines is not null
            && open is not null
            && MachineSession.ElsewhereId(open) is { } elsewhere
            && WindowCaller.Call(elsewhere).GetAwaiter().GetResult())
        {
            return 0;
        }

        using MachineSession session = machines is null
            ? new(configuration, settings)
            : new(settings, machines, open, named ? configuration : null);

        startup?.Machine = Stopwatch.GetTimestamp();
        if (speed is { } times) { session.Host.Speed = times; }

        // For the machine shown first; a game's file on the command line can start another once the window opens.
        if (scanLines) { settings.ScanLines.Add(session.Host.KeyMapName); }
        if (lcd) { settings.Crystals.Add(session.Host.KeyMapName); }
        if (mask is { } tube) { settings.Masks[session.Host.KeyMapName] = tube; }
        if (persistence is PicturePersistence.None) { settings.Persistence.Remove(session.Host.KeyMapName); }
        else if (persistence is { } kept) { settings.Persistence[session.Host.KeyMapName] = kept; }

        // A smoke run and a tour run the machine they are given; otherwise it waits, off, unless --start asks.
        // The app opens at the machine shown last, or in the library when there is none or another window has it.
        bool isLast = last is not null && session.MachineFile is { } shown && DesktopMachines.PathComparer.Equals(shown, last);
        PaneView first = open is null && !named && !isLast ? PaneView.Library : PaneView.Machine;
        bool launched = !launcher;
        AppUpdates updates = trial || libraryTour is not null ? new(manager: null, record: null) : AppUpdates.OfThisCopy();
        AppBuilder builder = AppBuilder.Configure(() => new DesktopApp(
            session,
            settings,
            smokeSeconds,
            tour is null ? null : (tour, tourDisk),
            (start && !launcher) || trial || libraryTour is not null,
            first,
            media,
            mediaTour,
            libraryTour,
            game,
            models,
            fullScreen,
            launcher ? started => launched = started : null,
            startup,
            basicTour,
            updates)
        {
            Name = "Retrocore Desktop"
        }).UsePlatformDetect();

        // On Windows, a low-latency DXGI swap chain paces frames to the display's vertical blank; Avalonia's default
        // composition keeps to its own timer. It is not the default, as a G-Sync display flickers with it while a window
        // is resized or a second one draws.
        if (composition is null ? settings.LowLatency : composition == "lowLatency")
        {
            builder = builder.With(new Win32PlatformOptions
            {
                RenderingMode = [Win32RenderingMode.AngleEgl],
                CompositionMode = [Win32CompositionMode.LowLatencyDxgiSwapChain, Win32CompositionMode.WinUIComposition],
            });
        }

        // Avalonia's default on a Mac is Helvetica, whose letters sit high in their line, so text beside an icon or in a
        // button looks off center. Helvetica Neue's are centered. So are the system font's, but Avalonia draws that one
        // without the letter spacing its small sizes need, and it looks cramped.
        if (AppKeys.IsMac)
        {
            builder = builder.With(new FontManagerOptions { DefaultFamilyName = "Helvetica Neue" });
        }

        int code = builder.StartWithClassicDesktopLifetime(args: []);
        updates.InstallAfterExit();
        return code == 0 && !launched ? 1 : code;
    }

    // A JSON object, or null for anything else, malformed JSON among it.
    private static JsonObject? ParseObject(string json)
    {
        try
        {
            return JsonNode.Parse(json) as JsonObject;
        }
        catch (System.Text.Json.JsonException)
        {
            return null;
        }
    }
}