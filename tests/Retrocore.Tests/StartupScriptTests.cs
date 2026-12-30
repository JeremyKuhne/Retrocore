// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Text.Json.Nodes;
using Retrocore.Desktop;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The startup scripts of machine files and debug launches: how they are read, what they wait for, and that Retrocore
///  Desktop and the debug adapter type them.
/// </summary>
[TestClass]
public sealed class StartupScriptTests
{
    private static string Roms => Path.Join(AppContext.BaseDirectory, "Inputs", "Commodore");

    /// <summary>
    ///  Lines are typed one at a time, each at the machine's own prompt and with RETURN after it.
    /// </summary>
    [TestMethod]
    public void LinesAreTypedAtThePrompt()
    {
        StartupRun run = new(Script("c64", """{ "type": ["LOAD\"*\",8,1", "RUN"] }"""));

        run.Next("**** COMMODORE 64 BASIC V2 ****").Should().BeNull();
        run.Next("READY.").Should().Be("LOAD\"*\",8,1\n");
        run.Next("READY.\nLOAD\"*\",8,1\nLOADING").Should().BeNull();
        run.Next("READY.\nLOAD\"*\",8,1\nLOADING\nREADY.").Should().Be("RUN\n");
        run.Done.Should().BeTrue();
        run.Failure.Should().BeNull();
    }

    /// <summary>
    ///  Each step waits for all it names: a prompt, text anywhere, and the machine's time since the step before.
    /// </summary>
    [TestMethod]
    public void StepsWaitForWhatTheyName()
    {
        StartupRun run = new(Script("spectrum", """
            { "steps": [
              { "screen": "sinclair", "seconds": 2, "type": "a" },
              { "prompt": "Name?|Your name?", "type": "Me\n" },
              { "seconds": 5 },
              { "type": "b" }
            ] }
            """));

        run.Next("1982 Sinclair Research", now: 1).Should().BeNull("it is too early");
        run.Next("", now: 3).Should().BeNull("the text is gone");
        run.Next("1982 Sinclair Research", now: 4, typing: true).Should().BeNull("keys still go in");
        run.Next("1982 Sinclair Research", now: 4).Should().Be("a");
        run.Next("YOUR NAME? _\n", now: 5).Should().Be("Me\n");
        run.Next("", now: 9).Should().BeNull();
        run.Next("", now: 10).Should().BeNull("the step only waits");
        run.Next("", now: 10).Should().Be("b");
        run.Done.Should().BeTrue();
    }

    /// <summary>
    ///  A step can wait on at the prompt that the one before only waited for, or for an error's own text; an error at a
    ///  prompt ends the script.
    /// </summary>
    [TestMethod]
    public void PromptsAndErrors()
    {
        StartupRun run = new(Script("c64", """
            { "steps": [
              { "prompt": "READY." },
              { "prompt": "READY.", "seconds": 5, "type": "RUN\n" },
              { "screen": "DISK ERROR", "type": "R" },
              { "prompt": "READY.", "type": "LIST\n" }
            ] }
            """));

        run.Next("READY.").Should().BeNull();
        run.Next("READY.", now: 4).Should().BeNull();
        run.Next("READY.", now: 5).Should().Be("RUN\n");
        run.Next("READY.\nRUN\nDISK ERROR", now: 6).Should().Be("R");
        run.Next("?SYNTAX  ERROR\nREADY.", now: 7).Should().BeNull();
        run.Done.Should().BeTrue();

        // A command that clears the screen is not a program that has taken it.
        StartupRun clearing = new(Script("c64", """{ "type": ["PRINT CHR$(147)", "RUN"] }"""));
        clearing.Next("READY.").Should().NotBeNull();
        clearing.Next("READY.\nPRINT CHR$(147)").Should().BeNull();
        clearing.Next("").Should().BeNull();
        clearing.Next("\nREADY.").Should().Be("RUN\n");
    }

    /// <summary>
    ///  A machine file's script is typed as it is: one from someone else cannot type this computer's variables.
    /// </summary>
    [TestMethod]
    public void VariablesAreNotPutIn()
    {
        JsonNode options = JsonNode.Parse("""{ "disks": ["${env:X}/a.d64"], "startup": { "type": ["${env:X}"] } }""") ?? new JsonObject();
        JsonNode read = MachineFile.WithVariables(options, PlaceFolders.System with
        {
            Variable = _ => "secret"
        }, workspaceFolder: null);

        read["disks"]?[0]?.GetValue<string>().Should().Be("secret/a.d64");
        read["startup"]?["type"]?[0]?.GetValue<string>().Should().Be("${env:X}");
    }

    /// <summary>
    ///  A step that waits too long ends the script, which says what it was waiting for.
    /// </summary>
    [TestMethod]
    public void AStepGivesUp()
    {
        StartupRun run = new(Script("spectrum", """{ "steps": [{ "seconds": 1, "type": "a" }, { "screen": "Ready", "type": "b", "limit": 30 }] }"""));

        run.Next("", now: 20).Should().Be("a");
        run.Next("", now: 49).Should().BeNull();
        run.Done.Should().BeFalse("the limit is from the step before");
        run.Next("", now: 50).Should().BeNull();

        run.Done.Should().BeTrue();
        run.Failure.Should().Contain("step 2").And.Contain("30 seconds").And.Contain("\"Ready\"");
    }

    /// <summary>
    ///  A script that cannot be understood is refused, with what is wrong, rather than typed in part.
    /// </summary>
    /// <param name="startup">The script.</param>
    /// <param name="message">What the refusal names.</param>
    [TestMethod]
    [DataRow("""["RUN"]""", "object")]
    [DataRow("""{}""", "either type")]
    [DataRow("""{ "type": [] }""", "either type")]
    [DataRow("""{ "type": ["RUN"], "steps": [{ "type": "a" }] }""", "either type")]
    [DataRow("""{ "type": [1] }""", "type[0]")]
    [DataRow("""{ "steps": [{}] }""", "steps[0]")]
    [DataRow("""{ "steps": [{ "type": "a" }, { "press": "F1" }] }""", "press")]
    [DataRow("""{ "steps": [{ "seconds": -1 }] }""", "seconds")]
    [DataRow("""{ "steps": [{ "seconds": 5, "limit": 5 }] }""", "limit")]
    [DataRow("""{ "steps": [{ "screen": "" }] }""", "steps[0].screen")]
    public void MistakesAreRefused(string startup, string message)
    {
        Action read = () => Script("c64", startup);
        read.Should().Throw<ArgumentException>().Which.Message.Should().Contain(message);
    }

    /// <summary>
    ///  A machine without a prompt takes steps only, and one without a script has none.
    /// </summary>
    [TestMethod]
    public void AMachineWithoutAPromptTakesSteps()
    {
        Action read = () => Script("macplus", """{ "type": ["RUN"] }""");
        read.Should().Throw<ArgumentException>().Which.Message.Should().Contain("steps");
        Script("macplus", """{ "steps": [{ "seconds": 10, "type": "a" }] }""").Steps.Should().ContainSingle();
        StartupScript.Read(new JsonObject { ["machine"] = "c64" }).Should().BeNull();
    }

    /// <summary>
    ///  The debug adapter types a launch's script, and typing takes over from one.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheDebugAdapterRunsTheScript()
    {
        using (DapTestClient client = new())
        {
            Launch(client, """{ "type": ["PRINT 6*7", "PRINT \"DO\";\"NE\""] }""");
            Shown(() => Text(client), "DONE").Should().Contain("PRINT 6*7").And.Contain(" 42");
        }

        using (DapTestClient client = new())
        {
            Launch(client, """{ "steps": [{ "prompt": "READY.", "type": "?1\n" }, { "screen": "HELD", "type": "?\"NOT\"\n" }] }""");
            Shown(() => Text(client), "?1");
            client.Request("retro/type", new JsonObject { ["text"] = "?\"HE\";\"LD\"\n" });
            Shown(() => Text(client), "HELD");
            client.Request("retro/type", new JsonObject { ["text"] = "?\"EN\";\"D\"\n" });
            Shown(() => Text(client), "END").Should().NotContain("NOT");
        }

        using DapTestClient refused = new();
        refused.Request("initialize", []);
        refused.Fails("launch", Machine("""{ "type": "RUN" }""")).Should().Contain("startup");
    }

    /// <summary>
    ///  Retrocore Desktop's machine has its script each time it starts, and types it.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void DesktopRunsTheScript()
    {
        string root = Directory.CreateTempSubdirectory("retrocore-startup-").FullName;
        try
        {
            DesktopUser user = DesktopUser.In(root);
            using MachineSession session = new(user.Settings, user.Machines, named: Machine("""{ "type": ["PRINT 6*7"] }"""));
            session.Host.SoundOn = false;
            session.Host.Speed = 0;
            session.TakeStartup().Should().BeNull("it is off");
            session.Start();
            StartupRun run = session.TakeStartup() ?? throw new AssertFailedException("No script.");
            session.TakeStartup().Should().BeNull("it runs once");

            Shown(
                () =>
                {
                    session.Host.Type(run);
                    return session.Host.ScreenText();
                },
                " 42").Should().Contain("PRINT 6*7");

            run.Done.Should().BeTrue();
            session.Stop();
            session.Start();
            session.TakeStartup().Should().NotBeNull();
            session.Stop();
        }
        finally
        {
            Directory.Delete(root, recursive: true);
        }
    }

    private static StartupScript Script(string machine, string startup) =>
        StartupScript.Read(new JsonObject { ["machine"] = machine, ["startup"] = JsonNode.Parse(startup) })
            ?? throw new AssertFailedException("No script.");

    private static JsonObject Machine(string startup) => new()
    {
        ["machine"] = "c64",
        ["sdkRoms"] = Roms,
        ["controllers"] = false,
        ["sound"] = "off",
        ["speed"] = "max",
        ["stopOnEntry"] = false,
        ["startup"] = JsonNode.Parse(startup)
    };

    private static void Launch(DapTestClient client, string startup)
    {
        client.Request("initialize", []);
        client.Request("launch", Machine(startup));
        client.Request("configurationDone", []);
    }

    private static string Text(DapTestClient client) =>
        string.Join('\n', (client.Request("retro/text", [])["rows"] as JsonArray ?? []).Select(row => row?.GetValue<string>()));

    // The screen once it shows some text.
    private static string Shown(Func<string> screen, string text)
    {
        Stopwatch watch = Stopwatch.StartNew();
        string now = screen();
        while (!now.Contains(text, StringComparison.Ordinal) && watch.Elapsed < TimeSpan.FromSeconds(60))
        {
            Thread.Sleep(20);
            now = screen();
        }

        now.Should().Contain(text);
        return now;
    }
}
