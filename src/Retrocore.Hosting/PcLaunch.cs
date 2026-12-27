// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Pc;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The launch options that an IBM PC and a PC AT have in common, and where their ROMs' dumps are.
/// </summary>
internal static class PcLaunch
{
    /// <summary>
    ///  The machines' variable.
    /// </summary>
    internal const string RomVariable = "RETROCORE_IBMPC_ROMS";

    /// <summary>
    ///  Their folder in the cache, where the plans repository's ibmpc-roms assets go.
    /// </summary>
    internal const string RomFolder = "ibmpc-roms/extract";

    // MAME's names: the color/graphics and the monochrome adapter's characters, and the enhanced one's BIOS.
    private const string CgaSet = "cga";
    private const string CgaName = "5788005.u33";
    private const string EgaSet = "ega";
    private const string EgaName = "6277356.u44";
    private const string VgaSet = "ibm_vga";
    private const string VgaName = "ibm-vga.bin";

    /// <summary>
    ///  Gets the display adapter that a launch asks for.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The adapter.</returns>
    /// <exception cref="ArgumentException">There is no such adapter.</exception>
    internal static PcAdapter AdapterOf(JsonObject args) => args.String("displayAdapter") switch
    {
        null or "" or "cga" => PcAdapter.Cga,
        "ega" => PcAdapter.Ega,
        "vga" => PcAdapter.Vga,
        "mda" => PcAdapter.Mda,
        string other => throw new ArgumentException($"displayAdapter must be cga, ega, vga or mda, not {other}.")
    };

    /// <summary>
    ///  Gets the CGA's version that a launch asks for.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The version.</returns>
    /// <exception cref="ArgumentException">There is no such version.</exception>
    internal static CgaVersion CgaVersionOf(JsonObject args) => args.String("cgaVersion") switch
    {
        null or "" or "old" => CgaVersion.Old,
        "new" => CgaVersion.New,
        string other => throw new ArgumentException($"cgaVersion must be old or new, not {other}.")
    };

    /// <summary>
    ///  Gets whether a launch asks for a mouse on the serial port.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>Whether it does.</returns>
    /// <exception cref="ArgumentException">There is no such device for the port.</exception>
    internal static bool HasMouse(JsonObject args) => args.String("serialPort") switch
    {
        null or "" or "file" => false,
        "mouse" => true,
        string other => throw new ArgumentException($"serialPort must be file or mouse, not {other}.")
    };

    /// <summary>
    ///  Gets the sound card that a launch asks for.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The card, none unless said.</returns>
    /// <exception cref="ArgumentException">There is no such card.</exception>
    internal static PcSoundCard SoundCardOf(JsonObject args) => args.String("soundCard") switch
    {
        null or "" or "none" => PcSoundCard.None,
        "adlib" => PcSoundCard.AdLib,
        string other => throw new ArgumentException($"soundCard must be none or adlib, not {other}.")
    };

    /// <summary>
    ///  Gets the hardware row of an Ad Lib card.
    /// </summary>
    /// <param name="card">The card.</param>
    /// <returns>The row.</returns>
    internal static HardwareRow SoundCardRow(AdLibCard card)
    {
        // The rhythm sounds take the last three voices.
        int rhythm = card.Chip.Register(0xBD);
        bool hasRhythm = (rhythm & 0x20) != 0;
        int voices = Enumerable.Range(0, hasRhythm ? 6 : Ym3812.Channels)
            .Count(channel => (card.Chip.Register(0xB0 + channel) & 0x20) != 0);

        string drums = hasRhythm ? $" and {int.PopCount(rhythm & 0x1F)} of 5 drums" : "";
        return new(
            "soundCard",
            "Sound card",
            $"Ad Lib, {voices} of {(hasRhythm ? 6 : Ym3812.Channels)} voices{drums} playing",
            "Ad Lib's Music Synthesizer Card, a YM3812 at ports 388h and 389h, heard with the machine's own sound. The "
                + "launch's soundCard option: none or adlib.");
    }

    /// <summary>
    ///  Gets the hardware row of a serial port.
    /// </summary>
    /// <param name="serial">The port.</param>
    /// <param name="text">What the port is, without a full stop.</param>
    /// <returns>The row.</returns>
    internal static HardwareRow SerialRow(PcSerialAdapter serial, string text) => serial.Mouse is not null
        ? new(
            "serial",
            "Serial port",
            "COM1, a mouse",
            $"{text} with a mouse of two buttons, which speaks as Microsoft's does. DOS needs a mouse driver. The "
                + "launch's serialPort option: file or mouse.")
        : new(
            "serial",
            "Serial port",
            "COM1, to a ready device",
            $"{text}. It sends to a file named with Record, holding what it sends until there is one, and takes what "
                + "the host sends at its rate.",
            [serial.Device.Id]);

    /// <summary>
    ///  Gets the EGA's monitor that a launch asks for.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The monitor.</returns>
    /// <exception cref="ArgumentException">There is no such monitor.</exception>
    internal static EgaMonitor MonitorOf(JsonObject args) => args.String("monitor") switch
    {
        null or "" or "enhanced" => EgaMonitor.Enhanced,
        "color" => EgaMonitor.Color,
        "monochrome" => EgaMonitor.Monochrome,
        string other => throw new ArgumentException($"monitor must be enhanced, color or monochrome, not {other}.")
    };

    /// <summary>
    ///  Gets the EGA's memory that a launch asks for.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The kilobytes.</returns>
    /// <exception cref="ArgumentException">An EGA can't have that much.</exception>
    internal static int EgaKilobytesOf(JsonObject args)
    {
        int kilobytes = args.Int("egaKilobytes") ?? 256;
        return kilobytes is 64 or 128 or 256
            ? kilobytes
            : throw new ArgumentException($"egaKilobytes is 64, 128 or 256, not {kilobytes}.");
    }

    /// <summary>
    ///  Gets the VGA's monitor that a launch asks for.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The monitor.</returns>
    /// <exception cref="ArgumentException">There is no such monitor.</exception>
    internal static VgaMonitor VgaMonitorOf(JsonObject args) => args.String("vgaMonitor") switch
    {
        null or "" or "color" => VgaMonitor.Color,
        "monochrome" => VgaMonitor.Monochrome,
        string other => throw new ArgumentException($"vgaMonitor must be color or monochrome, not {other}.")
    };

    /// <summary>
    ///  Gets the VGA's BIOS for a launch that asks for one, from where the machine's dumps are looked for, whichever ROMs
    ///  the machine itself runs.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The BIOS, or none with another adapter.</returns>
    /// <exception cref="MissingRomsException">It isn't there, and the SDK doesn't build it.</exception>
    /// <exception cref="ArgumentException">
    ///  The file in a folder that the launch names can't be read or isn't a VGA's BIOS.
    /// </exception>
    internal static byte[] VgaBiosOf(JsonObject args)
    {
        if (AdapterOf(args) != PcAdapter.Vga) { return []; }
        foreach (string folder in LaunchRoms.Folders(args, RomVariable, RomFolder))
        {
            bool named = LaunchRoms.IsNamed(args, RomVariable, folder);
            if (LaunchRoms.LoadFrom(folder, named, LoadVgaBios) is { } bios) { return bios; }
        }

        throw new MissingRomsException(
            $"{VgaName} is missing, or isn't 24K or 32K; a VGA needs its BIOS, MAME's {VgaSet} set unzipped, where the "
                + $"machine's other dumps go: romDirectory, else {RomVariable}, else the cache's {RomFolder}. The SDK "
                + "doesn't build it.");
    }

    // MAME's file has 8K of zeros after the 24K.
    private static byte[]? LoadVgaBios(string folder)
    {
        string path = Chip(folder, VgaSet, VgaName);
        if (!File.Exists(path)) { return null; }
        byte[] bios = LaunchRoms.Load(() => File.ReadAllBytes(path), $"MAME's {VgaSet} set");
        return bios.Length is PcRoms.VgaBiosSize or 0x8000
            ? bios
            : throw new ArgumentException($"{path} isn't a VGA's BIOS: it has {bios.Length} bytes, not 24K or 32K.");
    }

    /// <summary>
    ///  Gets the set and the dump of an adapter's ROM: an EGA's BIOS, or the characters, which are the same part in a
    ///  CGA and an MDA. A VGA's is <see cref="VgaBiosOf"/>'s.
    /// </summary>
    /// <param name="adapter">The adapter.</param>
    /// <returns>MAME's names for them.</returns>
    internal static (string Set, string Name) CardOf(PcAdapter adapter) =>
        adapter == PcAdapter.Ega ? (EgaSet, EgaName) : (CgaSet, CgaName);

    /// <summary>
    ///  Finds a dump in a folder, or in its set's folder there.
    /// </summary>
    /// <param name="directory">The folder.</param>
    /// <param name="set">The set.</param>
    /// <param name="name">The dump.</param>
    /// <returns>Its path, or where it would be.</returns>
    internal static string Chip(string directory, string set, string name) =>
        Trs80Model3DebugTarget.Find(directory, [set], name) ?? Path.Join(directory, name);
}
