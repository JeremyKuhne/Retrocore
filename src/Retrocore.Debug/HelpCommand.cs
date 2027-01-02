// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  <c>retrocore help</c>: lists the commands, also for a command that isn't one.
/// </summary>
internal static class HelpCommand
{
    private const string Usage = """
        Usage: retrocore <command> [arguments]

          new       Start a project in a new folder (new --list has the templates)
          init      Start a project in a folder that is already there
          build     Build a project's targets
          test      Run a project's programs on the emulated machines and compare their screens
          media     List, read and change the files in disk and tape images
          library   Look after libraries of disks, tapes and cartridges
          bcpl      Build a BCPL program on an emulated Xerox Alto

          help      Show this list
          --version Show the version and its commit

        The guide: https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Sdk.md
        """;

    /// <summary>
    ///  Runs the command.
    /// </summary>
    /// <param name="args">All of the program's arguments.</param>
    /// <param name="output">Where the list goes.</param>
    /// <param name="error">Where a command that isn't one is named, and the list after it.</param>
    /// <returns>The process exit code: 0, or 2 for a command that isn't one.</returns>
    internal static int Run(string[] args, TextWriter output, TextWriter error)
    {
        if (args is [] or ["help" or "--help" or "-h" or "-?", ..])
        {
            output.WriteLine(Usage);
            return 0;
        }

        error.WriteLine($"{args[0]}: unknown command.");
        error.WriteLine(Usage);
        return 2;
    }
}
