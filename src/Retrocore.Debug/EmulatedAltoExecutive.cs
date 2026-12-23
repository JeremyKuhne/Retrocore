// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Alto;
using Retrocore.Machines.Devices;
using Retrocore.Media.Volumes;

namespace Retrocore.Debug;

/// <summary>
///  The Alto's Executive running commands on an emulated Alto II, from a disk pack that holds the operating system.
/// </summary>
/// <remarks>
///  <para>
///   The commands go in the pack's <c>Rem.Cm</c>, where the Executive keeps those left to run: it reads that file when
///   it starts and takes keys once the file is used up (the Executive in the <i>Alto Subsystems</i> manual). So a boot
///   runs them, with nothing typed.
///  </para>
///  <para>
///   They are done when something takes the keys typed ahead. A key goes in the operating system's keyboard buffer,
///   whose place the static <c>OsBuffer</c> gives, and stays there while a program that asks for none runs. The word at
///   176777B points to the operating system's top statics, and <c>Sys.Bk</c> gives each one's place among them (section
///   4.6 of the <i>Alto Operating System Reference Manual</i>).
///  </para>
/// </remarks>
internal static class EmulatedAltoExecutive
{
    /// <summary>
    ///  The file that says where the operating system's statics are, for the loader.
    /// </summary>
    internal const string StaticsFile = "Sys.Bk";

    private const string CommandsFile = "Rem.Cm";

    // The Executive writes the command it is about to run here.
    private const string RunningFile = "Com.Cm";

    // The word that points to the top statics: 176777B, the last below the I/O page.
    private const int TopStatics = 0xFDFF;

    // In Sys.Bk, the top statics' places are after this base.
    private const int TopBase = 0x8000;

    // The machine runs this long between looks, half a second.
    private const int LookCycles = AltoMachine.CyclesPerSecond / 2;

    // The commands are done when this many looks in a row found the last key taken and the disk at rest.
    private const int RestingLooks = 4;

    // A program that has left the disk alone this long, without finishing, is going round for good: a minute. The
    // compiler and the loader left it alone for 2 or 3 seconds at most in the programs tried.
    private const int StuckLooks = 120;

    // The most the commands take: an hour.
    private const int MostLooks = 7_200;

    /// <summary>
    ///  Boots a pack, runs commands and gives the pack as they left it.
    /// </summary>
    /// <param name="image">The pack's image.</param>
    /// <param name="commands">The commands, as they would be typed.</param>
    /// <param name="poll">Runs now and then on the way, and throws to stop.</param>
    /// <returns>The pack's image after the commands.</returns>
    /// <exception cref="InvalidDataException">
    ///  The pack has no files of the Alto's, lacks <c>Sys.Bk</c>, never starts, or runs nothing.
    /// </exception>
    /// <exception cref="TimeoutException">A command never finished.</exception>
    internal static byte[] Run(byte[] image, IReadOnlyList<string> commands, Action? poll = null)
    {
        int buffer = StaticPlace(Encoding.Latin1.GetString(Volume(image).Read(StaticsFile)), "OsBuffer");
        // Emptied, so that a command from the pack's last use isn't taken for one of these.
        image = Volume(WithCommands(image, commands)).Write(RunningFile, [], overwrite: true);
        AltoMachine alto = new();
        DiabloDrive drive = alto.Disk.Drives[0];
        drive.Insert(DiabloPack.FromImage(image), "work", DiabloPackCodec.Name);
        alto.Boot();

        bool started = false;
        int resting = 0;
        int idle = 0;
        for (int look = 0; look < MostLooks; look++)
        {
            poll?.Invoke();
            bool ready = TryBuffer(alto, buffer, out bool empty);
            started |= ready;
            bool typed = ready && empty;
            if (typed) { alto.Keyboard.Type(' '); }
            bool disk = false;
            for (int cycle = 0; cycle < LookCycles; cycle++)
            {
                alto.Step();
                disk |= drive.Activity != DeviceActivity.Idle;
            }

            idle = disk ? 0 : idle + 1;
            bool taken = typed && !disk && TryBuffer(alto, buffer, out empty) && empty;
            resting = taken ? resting + 1 : 0;
            if (resting == RestingLooks) { return Pack(drive); }

            if (idle == StuckLooks) { break; }
        }

        string command = started ? Encoding.Latin1.GetString(Volume(Pack(drive)).Read(RunningFile)).Split('\r')[0] : "";
        throw command.Length == 0
            ? new InvalidDataException("The pack's operating system never started, or its Executive ran nothing.")
            : new TimeoutException($"The Alto never finished {command}.");
    }

    private static byte[] Pack(DiabloDrive drive) =>
        (drive.Pack ?? throw new InvalidOperationException("The pack left the drive.")).ToImage();

    /// <summary>
    ///  Gives a pack commands to run when it boots.
    /// </summary>
    /// <param name="image">The pack's image.</param>
    /// <param name="commands">The commands, as they would be typed.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="InvalidDataException">The pack has no files of the Alto's.</exception>
    internal static byte[] WithCommands(byte[] image, IReadOnlyList<string> commands) =>
        Volume(image).Write(
            CommandsFile,
            Encoding.ASCII.GetBytes(string.Concat(commands.Select(command => $"{command}\r"))),
            overwrite: true);

    /// <summary>
    ///  Opens a pack's files.
    /// </summary>
    /// <param name="image">The pack's image.</param>
    /// <returns>The files.</returns>
    /// <exception cref="InvalidDataException">The image is not a pack with an Alto file system.</exception>
    internal static IEditableVolume Volume(byte[] image) =>
        MediaRecognizer.Read(image, ".dsk")
            .SelectMany(reading => reading.Volumes)
            .OfType<IEditableVolume>()
            .FirstOrDefault(volume => volume.FileSystem == "Alto")
            ?? throw new InvalidDataException("The image is not an Alto disk pack with files.");

    /// <summary>
    ///  Finds one of the operating system's top statics in <c>Sys.Bk</c>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A line is a static's name, its place in octal and a code, or a place alone, the base of those after it; a
    ///   comment goes from a <c>/</c> to the line's end (section 9-8 of the <i>BCPL Reference Manual</i>).
    ///  </para>
    /// </remarks>
    /// <param name="statics">The file's text.</param>
    /// <param name="name">The static's name.</param>
    /// <returns>Its place, in words from the first of the top statics.</returns>
    /// <exception cref="InvalidDataException">The file doesn't have it there.</exception>
    internal static int StaticPlace(string statics, string name)
    {
        int start = 0;
        foreach (string line in statics.Split('\r', '\n'))
        {
            string[] words = line.Split('/')[0].Split([' ', '\t'], StringSplitOptions.RemoveEmptyEntries);
            if (words.Length == 1 && TryOctal(words[0], out int place))
            {
                start = place;
            }
            else if (words.Length > 1 && words[0] == name && TryOctal(words[1], out place) && start + place >= TopBase)
            {
                return start + place - TopBase;
            }
        }

        throw new InvalidDataException($"The pack's {StaticsFile} doesn't say where {name} is.");
    }

    private static bool TryOctal(string text, out int value)
    {
        value = 0;
        foreach (char digit in text)
        {
            if (digit is < '0' or > '7' || value > 0xFFFF) { return false; }
            value = (value * 8) + digit - '0';
        }

        return true;
    }

    // Whether the operating system is up, with its keyboard buffer in place, and whether the buffer is empty. The
    // buffer's first words are its first address, the one after its last, where the next key goes and where the next is
    // taken.
    private static bool TryBuffer(AltoMachine alto, int place, out bool empty)
    {
        ReadOnlySpan<ushort> memory = alto.Memory.Bank(0);
        int buffer = memory[(memory[TopStatics] + place) & 0xFFFF];
        int first = memory[buffer];
        int end = memory[(buffer + 1) & 0xFFFF];
        int next = memory[(buffer + 2) & 0xFFFF];
        int taken = memory[(buffer + 3) & 0xFFFF];
        empty = next == taken;
        return memory[TopStatics] != 0 && first < end && next >= first && next < end && taken >= first && taken < end;
    }
}
