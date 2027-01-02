// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;

namespace Retrocore.Tests;

/// <summary>
///  The tool's list of its commands.
/// </summary>
[TestClass]
public class HelpCommandTests
{
    /// <summary>
    ///  No command, or any way of asking for help, lists every command.
    /// </summary>
    /// <param name="arguments">The arguments, separated by spaces.</param>
    [TestMethod]
    [DataRow("")]
    [DataRow("help")]
    [DataRow("--help")]
    [DataRow("help build")]
    public void HelpListsTheCommands(string arguments)
    {
        (int exitCode, string output, string error) = Run(arguments);

        Assert.AreEqual(0, exitCode);
        Assert.AreEqual("", error);
        foreach (string command in (string[])["new", "init", "build", "test", "media", "library", "bcpl"])
        {
            Assert.Contains($"\n  {command} ", output);
        }
    }

    /// <summary>
    ///  A command that isn't one is an error that names it, with the list.
    /// </summary>
    [TestMethod]
    public void AWrongCommandIsNamed()
    {
        (int exitCode, string output, string error) = Run("biuld --all");

        Assert.AreEqual(2, exitCode);
        Assert.AreEqual("", output);
        Assert.StartsWith("biuld: unknown command.", error);
        Assert.Contains("Usage: retrocore <command>", error);
    }

    private static (int ExitCode, string Output, string Error) Run(string arguments)
    {
        using StringWriter output = new();
        using StringWriter error = new();
        int exitCode = HelpCommand.Run(arguments.Split(' ', StringSplitOptions.RemoveEmptyEntries), output, error);
        return (exitCode, output.ToString(), error.ToString());
    }
}
