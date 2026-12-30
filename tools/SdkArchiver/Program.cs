// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Writes the SDK's archive: <c>SdkArchiver &lt;archive&gt; &lt;list&gt;</c>.
/// </summary>
internal static class Program
{
    /// <summary>
    ///  Writes the archive.
    /// </summary>
    /// <param name="args">
    ///  The archive to write, and a text file with a line for each file: its path as published, in the <c>Sdk</c>
    ///  folder, a bar and where it is.
    /// </param>
    /// <returns>0, or 1 when the arguments are not those.</returns>
    internal static int Main(string[] args)
    {
        if (args is not [string archive, string list])
        {
            Console.Error.WriteLine("Usage: SdkArchiver <archive> <list>");
            return 1;
        }

        List<(string Name, string Path)> files = [];
        foreach (string line in File.ReadLines(list))
        {
            string[] parts = line.Replace('\\', '/').Split('|');
            if (parts is not [['S', 'd', 'k', '/', .. string name], string path])
            {
                Console.Error.WriteLine($"Not a file of the SDK: {line}");
                return 1;
            }

            files.Add((name, path));
        }

        SdkArchive.Write(archive, files);
        Console.Out.WriteLine($"{files.Count} files, {new FileInfo(archive).Length:N0} bytes: {archive}");
        return 0;
    }
}
