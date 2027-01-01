// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Devices;

namespace Retrocore.Tests;

/// <summary>
///  The Super Serial Card as a launch and Add Card install it, and as a debugger sees its firmware.
/// </summary>
[TestClass]
public sealed class SuperSerialLaunchTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  The launch puts cards in their slots with their switches, a printer on one, and their settings change.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheLaunchInstallsCards()
    {
        using DapTestClient client = new();
        Launch(client, new JsonArray(
            new JsonObject { ["slot"] = 1, ["imageWriter"] = true },
            new JsonObject { ["slot"] = 2, ["baud"] = 300 },
            new JsonObject { ["slot"] = 5, ["mode"] = "printer" }));

        JsonObject body = client.Request("retro/devices", []);
        (body.Array("devices") ?? []).OfType<JsonObject>().Select(device => device.String("id"))
            .Should().Contain(["slot1printer", "slot2serial", "slot5serial"]);

        JsonObject? cards = body.Object("configuration").Object("cards");
        cards.String("1").Should().Be("superSerialImageWriter");
        cards.String("2").Should().Be("superSerial");
        Row(client, "slot1").String("value").Should().Be("Super Serial Card and ImageWriter, 9600 baud");
        Row(client, "slot2").String("value").Should().Be("Super Serial Card, 300 baud");
        Settings(client, "slot1").Should().Equal([false, true, false, false, false], "the printer has its speed and its paper too");
        Settings(client, "slot2").Should().Equal(true, false, true);
        Settings(client, "slot5").Should().Equal(false, true, false);
        Set(client, "communications", value: false);
        Settings(client, "slot2").Should().Equal(false, true, false);
        Set(client, "lineFeeds", value: false);
        Set(client, "interrupts", value: true);
        Settings(client, "slot2").Should().Equal(false, false, true);
        Row(client, "slot2").String("value").Should().Be("Super Serial Card, 300 baud", "the rate stays");
    }

    /// <summary>
    ///  A saved machine puts back the cards it had, and a launch says what is wrong with an option.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void SavedCardsComeBackAndMistakesAreNamed()
    {
        using (DapTestClient client = new())
        {
            JsonObject arguments = Arguments(cards: null);
            arguments["machineState"] = new JsonObject
            {
                ["cards"] = new JsonObject
                {
                    ["1"] = "superSerialImageWriter",
                    ["2"] = "superSerial",
                    ["4"] = "superSerialImageWriter2"
                },
                ["settings"] = new JsonObject
                {
                    ["slot4"] = new JsonObject { ["fullSpeed"] = true, ["paperAtPerforation"] = true }
                }
            };

            Launch(client, arguments);
            JsonObject? cards = client.Request("retro/devices", []).Object("configuration").Object("cards");
            cards.String("1").Should().Be("superSerialImageWriter");
            cards.String("2").Should().Be("superSerial");
            cards.String("4").Should().Be("superSerialImageWriter2");
            Row(client, "slot4").String("value").Should().Be("Super Serial Card and ImageWriter II, 9600 baud");
            Settings(client, "slot4").Should().Equal(false, true, false, true, true);
        }

        Refused(new JsonObject { ["slot"] = 1, ["baud"] = 1000 }).Should().Contain("9600");
        Refused(new JsonObject { ["slot"] = 1, ["mode"] = "modem" }).Should().Contain("communications");
        Refused(new JsonObject { ["baud"] = 300 }).Should().Contain("slot");
        Refused(new JsonObject { ["slot"] = 3 }).Should().Contain("slot3", "a IIe has its 80-column firmware there");

        static string Refused(JsonObject card) =>
            ((Action)(() => Apple2DebugTarget.Launch(Arguments([card])))).Should().Throw<ArgumentException>().Which.Message;
    }

    /// <summary>
    ///  Removing a card closes the file its output goes to, with everything the machine sent in it, and says how much
    ///  went to no file.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void RemovingACardFinishesItsFile()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-serial-").FullName;
        try
        {
            Apple2DebugTarget target = Apple2DebugTarget.Launch(Arguments(
                [new JsonObject { ["slot"] = 1 }, new JsonObject { ["slot"] = 2 }]));

            string file = Path.Join(folder, "sent.bin");
            OutputDevice recorded = Card(target, 1);
            recorded.Attach(File.Create(file), file, "BIN");
            recorded.Send(0xC1);
            Remove(target, 1).Should().BeEmpty();
            File.ReadAllBytes(file).Should().Equal(0xC1);
            File.Delete(file);

            Card(target, 2).Send(0xC1);
            Remove(target, 2).Should().ContainSingle().Which.Should().EndWith("1 byte the machine sent went to no file.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static OutputDevice Card(Apple2DebugTarget target, int slot) =>
            target.Devices.Installed.OfType<OutputDevice>().Single(device => device.Id == $"slot{slot}serial");

        static List<string> Remove(Apple2DebugTarget target, int slot)
        {
            List<string> said = [];
            Action? removed = MediaActions.Removed([Card(target, slot).Id], target.Devices.Installed, "removeCard", said.Add);
            target.Devices.HardwareAction($"slot{slot}", "removeCard", []);
            removed?.Invoke();
            return said;
        }
    }

    /// <summary>
    ///  Breakpoints in the firmware's source stop in the card's own page and in the pages it shares, once the card is in.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheFirmwareHasItsSource()
    {
        using DapTestClient client = new();
        JsonObject arguments = Arguments(cards: null);
        arguments["model"] = "iiplus";
        Launch(client, arguments);
        client.Request("retro/hardware", new()
        {
            ["id"] = "slot2",
            ["action"] = "addSuperSerial"
        });

        // In the card's page, and the shared pages. The first instruction after each is the routine's own.
        int page = BreakAt(client, "SuperSerialPage.asm", ".proc BasicInitialize", "bit SaveRegisters::Return");
        int shared = BreakAt(client, "SuperSerialSetup.asm", ".proc SetUpCard", "pha");

        // Starting takes the first key it finds.
        client.Request("retro/type", new() { ["text"] = "\rPR#2\r" });
        client.Request("continue", new() { ["threadId"] = 1 });
        Stop(client).Should().Be(("SuperSerialPage.asm", page));
        client.Request("continue", new() { ["threadId"] = 1 });
        Stop(client).Should().Be(("SuperSerialSetup.asm", shared));
    }

    private static (string? File, int? Line) Stop(DapTestClient client)
    {
        client.Event("stopped");
        JsonObject frame = (client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .First();

        return (Path.GetFileName(frame.Object("source").String("path")), frame.Int("line"));
    }

    // Sets a breakpoint at the first line with some code after another.
    private static int BreakAt(DapTestClient client, string file, string after, string code)
    {
        string path = Path.Join(Inputs, "Apple2", "SuperSerial", file);
        string[] lines = File.ReadAllLines(path);
        int start = Array.FindIndex(lines, line => line.StartsWith(after, StringComparison.Ordinal));
        int line = Array.FindIndex(lines, start, text => text.Trim() == code) + 1;
        line.Should().BeGreaterThan(1);
        JsonObject set = client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = path },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = line })
        });

        (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue($"{file}:{line} has code");
        return line;
    }

    private static JsonObject Row(DapTestClient client, string id) =>
        (client.Request("retro/devices", []).Array("hardware") ?? []).OfType<JsonObject>().Single(row => row.String("id") == id);

    private static IEnumerable<bool?> Settings(DapTestClient client, string id) =>
        (Row(client, id).Array("settings") ?? []).OfType<JsonObject>().Select(setting => setting.Bool("value"));

    private static void Set(DapTestClient client, string setting, bool value) => client.Request("retro/hardware", new()
    {
        ["id"] = "slot2",
        ["action"] = "setSetting",
        ["setting"] = setting,
        ["value"] = value
    });

    private static JsonObject Arguments(JsonArray? cards) => new()
    {
        ["machine"] = "apple2",
        ["model"] = "iie-enhanced",
        ["sdkRoms"] = Inputs,
        ["superSerialCards"] = cards,
        ["controllers"] = false,
        ["stopOnEntry"] = true,
        ["speed"] = "max",
        ["sound"] = "off"
    };

    private static void Launch(DapTestClient client, JsonArray cards) => Launch(client, Arguments(cards));

    private static void Launch(DapTestClient client, JsonObject arguments)
    {
        client.Request("initialize", []);
        client.Request("launch", arguments);
        client.Request("configurationDone", []);
        client.Event("stopped");
    }
}
