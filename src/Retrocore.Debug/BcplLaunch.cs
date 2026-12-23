// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

/// <summary>
///  The program a launch's <c>bcpl</c> option builds for the Xerox Alto, as <c>retrocore bcpl</c> does, with the tools
///  on the pack that the launch puts in drive 0.
/// </summary>
/// <param name="Source">The program's first file.</param>
/// <param name="Image">A copy of the pack with the program on it, which starts it as it boots.</param>
/// <param name="Names">The names in its load map, with its source lines.</param>
internal sealed record BcplLaunch(string Source, byte[] Image, BcplMapModule Names)
{
    /// <summary>
    ///  Builds the launch's program.
    /// </summary>
    /// <param name="args">The launch: <c>bcpl</c>, the files, and <c>disks</c>, the pack with the tools first.</param>
    /// <param name="say">Tells the person what is going on.</param>
    /// <param name="poll">Runs now and then on the way, and throws to stop.</param>
    /// <returns>The program, or null for a launch without the option.</returns>
    /// <exception cref="ArgumentException">
    ///  The launch isn't an Alto's, gives another program, <c>bootKeys</c> or no pack, a file's name isn't one the
    ///  Alto takes, or the first file is assembly.
    /// </exception>
    /// <exception cref="InvalidDataException">The program has errors, or the pack doesn't have the tools.</exception>
    /// <exception cref="IOException">A file doesn't read, or the pack has no room.</exception>
    /// <exception cref="TimeoutException">A tool never finished.</exception>
    internal static BcplLaunch? Build(JsonObject args, Action<string> say, Action poll)
    {
        if (args["bcpl"] is null) { return null; }
        string[] files = args.FilePaths("bcpl");
        if (files.Length == 0)
        {
            throw new ArgumentException("bcpl is the list of the program's files, the first one first.");
        }

        if (args.String("machine") != DebugMachines.Alto)
        {
            throw new ArgumentException("bcpl builds programs for the alto.");
        }

        foreach (string other in (string[])["source", "program", "basic", "debugFile", "bootKeys"])
        {
            if (args[other] is not null)
            {
                throw new ArgumentException($"bcpl starts its own program, so the launch can't give {other} too.");
            }
        }

        string pack = args.ImagePaths("disks", "tdisk4.dsk").FirstOrDefault()
            ?? throw new ArgumentException("bcpl needs a pack with the BCPL compiler and loader first in disks.");

        string name = Path.GetFileNameWithoutExtension(files[0]);
        say($"Building {name} with the BCPL compiler on {Path.GetFileName(pack)}, which takes a while.");
        byte[] image = File.ReadAllBytes(pack);
        BcplProgram program = EmulatedBcplTools.Build(image, name, files, lines: true, poll);
        return program.Errors.Count == 0
            ? new(files[0], program.PutOn(image, name, start: true), new(program.Map, program.Lines))
            : throw new InvalidDataException(string.Join('\n', program.Errors));
    }
}
