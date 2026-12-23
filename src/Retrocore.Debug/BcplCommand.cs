// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Debug;

/// <summary>
///  Builds a BCPL program for the Xerox Alto from sources on the host, with the Alto's own compiler and loader
///  (<see cref="EmulatedBcplTools"/>), and puts it on a disk pack.
/// </summary>
/// <remarks>
///  <para>
///   <c>retrocore bcpl pack source...</c> writes a copy of the pack with the program, its load map and its symbols on
///   it. The pack must have the operating system, <c>BCPL.RUN</c>, <c>BLDR.RUN</c> and <c>Sys.Bk</c>. The program has
///   the first file's name, or <c>--name</c>'s, and so does the new pack, in the current folder, unless <c>--output</c>
///   says another. With <c>--start</c> the new pack starts the program the first time it boots.
///  </para>
/// </remarks>
internal static class BcplCommand
{
    private const string Usage = "Usage: retrocore bcpl <pack> <source or .br file>... [--name <program>]"
        + " [--output <new pack>] [--start] [--overwrite]";

    /// <summary>
    ///  Runs the command.
    /// </summary>
    /// <param name="args">The arguments after <c>bcpl</c>.</param>
    /// <param name="output">Where the result goes.</param>
    /// <param name="error">Where problems go.</param>
    /// <returns>The process exit code: 0, 1 when something failed, or 2 for arguments it does not take.</returns>
    internal static int Run(string[] args, TextWriter output, TextWriter error)
    {
        List<string> names = [];
        string? name = null;
        string? to = null;
        bool start = false;
        bool overwrite = false;
        for (int index = 0; index < args.Length; index++)
        {
            switch (args[index])
            {
                case "--name" when index + 1 < args.Length:
                    name = args[++index];
                    break;
                case "--output" when index + 1 < args.Length:
                    to = args[++index];
                    break;
                case "--start":
                    start = true;
                    break;
                case "--overwrite":
                    overwrite = true;
                    break;
                case string argument when !argument.StartsWith("--", StringComparison.Ordinal):
                    names.Add(argument);
                    break;
                default:
                    error.WriteLine(Usage);
                    return 2;
            }
        }

        if (names.Count < 2)
        {
            error.WriteLine(Usage);
            return 2;
        }

        string pack = names[0];
        List<string> files = names[1..];
        name ??= Path.GetFileNameWithoutExtension(files[0]);
        to ??= $"{name}.dsk";
        try
        {
            if (File.Exists(to) && !overwrite)
            {
                throw new IOException($"{to} exists. Use --overwrite to replace it.");
            }

            if (Path.GetFullPath(to).Equals(Path.GetFullPath(pack), StringComparison.OrdinalIgnoreCase))
            {
                throw new IOException("The new pack can't replace the one with the tools.");
            }

            byte[] image = File.ReadAllBytes(pack);
            BcplProgram program = EmulatedBcplTools.Build(image, name, files);
            foreach (BcplError problem in program.Errors) { error.WriteLine(problem); }
            if (program.Errors.Count != 0) { return 1; }

            foreach ((string file, byte[] contents) in program.Files)
            {
                image = EmulatedAltoExecutive.Volume(image).Write(file, contents, overwrite: true);
            }

            if (start) { image = EmulatedAltoExecutive.WithCommands(image, [name]); }
            NewImageFile.Save(to, () => image, overwrite);
            output.WriteLine($"Wrote {name}.RUN, {program.Files[$"{name}.RUN"].Length} bytes, on {to}.");
            return 0;
        }
        catch (Exception exception) when (exception is ArgumentException
            or InvalidDataException
            or IOException
            or NotSupportedException
            or TimeoutException
            or UnauthorizedAccessException)
        {
            error.WriteLine(exception.Message);
            return 1;
        }
    }
}
