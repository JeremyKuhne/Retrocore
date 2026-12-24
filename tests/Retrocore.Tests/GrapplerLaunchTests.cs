// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The Grappler+ as a launch and Add Card install it, and as a debugger sees its firmware.
/// </summary>
[TestClass]
public sealed class GrapplerLaunchTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  The launch puts cards in their slots with their switches, and the switches change.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheLaunchInstallsCards()
    {
        using DapTestClient client = new();
        Launch(client, Arguments(new JsonArray(
            new JsonObject { ["slot"] = 1, ["printer"] = "okidata84", ["sevenBits"] = true },
            new JsonObject { ["slot"] = 2 })));

        JsonObject body = client.Request("retro/devices", []);
        (body.Array("devices") ?? []).OfType<JsonObject>().Select(device => device.String("id"))
            .Should().Contain(["slot1printer", "slot2printer"]);

        body.Object("configuration").Object("cards").String("1").Should().Be("grappler");
        Row(client, "slot1").String("value").Should().Be("Grappler+ for an Okidata 84");
        Settings(client, "slot1").Should().Equal(true, false, false, true);
        Row(client, "slot2").String("value").Should().Be("Grappler+ for an Epson");
        Settings(client, "slot2").Should().Equal(false, true, true, true);
        Set(client, "switch4", value: false);
        Set(client, "switch1", value: true);
        Row(client, "slot2").String("value").Should().Be("Grappler+ for a C.Itoh or NEC 8023");
        Settings(client, "slot2").Should().Equal(true, true, true, false);
        client.Request("retro/hardware", new() { ["id"] = "slot2", ["action"] = "removeCard" });
        client.Request("retro/devices", []).Object("configuration").Object("cards").String("2").Should().Be("empty");
    }

    /// <summary>
    ///  A saved machine puts back the card it had, and a launch says what is wrong with an option.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void SavedCardsComeBackAndMistakesAreNamed()
    {
        using (DapTestClient client = new())
        {
            JsonObject arguments = Arguments(cards: null);
            arguments["machineState"] = new JsonObject { ["cards"] = new JsonObject { ["1"] = "grappler" } };
            Launch(client, arguments);
            client.Request("retro/devices", []).Object("configuration").Object("cards").String("1").Should().Be("grappler");
        }

        string small = Path.GetTempFileName();
        try
        {
            Refused(new JsonObject { ["slot"] = 1, ["rom"] = small }).Should().Contain("4 KB");
        }
        finally
        {
            File.Delete(small);
        }

        Refused(new JsonObject { ["slot"] = 1, ["rom"] = small }).Should().Contain("not found");
        Refused(new JsonObject { ["slot"] = 1, ["printer"] = "laser" }).Should().Contain("cItoh");
        Refused(new JsonObject { ["printer"] = "epson" }).Should().Contain("slot");

        static string Refused(JsonObject card) =>
            ((Action)(() => Apple2DebugTarget.Launch(Arguments([card])))).Should().Throw<ArgumentException>().Which.Message;
    }

    /// <summary>
    ///  A ROM the launch names runs instead of the SDK's firmware.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheLaunchTakesARom()
    {
        string path = Path.GetTempFileName();
        try
        {
            byte[] rom = new byte[0x1000];
            rom[0] = 0x60;
            rom[1] = 0xA5;
            File.WriteAllBytes(path, rom);
            JsonObject card = new() { ["slot"] = 1, ["rom"] = path };
            Apple2DebugTarget target = Apple2DebugTarget.Launch(Arguments([card]));
            target.Memory.Read(0xC101).Should().Be(0xA5u);
        }
        finally
        {
            File.Delete(path);
        }
    }

    /// <summary>
    ///  Breakpoints in the firmware's source stop in the card's own page and in each of its banks, once the card is in,
    ///  also with a Super Serial Card beside it, whose firmware shares the addresses.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheFirmwareHasItsSource()
    {
        using DapTestClient client = new();
        JsonObject arguments = Arguments(cards: null);
        arguments["model"] = "iiplus";
        arguments["superSerialCards"] = new JsonArray(new JsonObject { ["slot"] = 1 });
        Launch(client, arguments);
        client.Request("retro/hardware", new()
        {
            ["id"] = "slot2",
            ["action"] = "addGrappler"
        });

        int page = BreakAt(client, "GrapplerPage.asm", ".proc FindSlot", "cld");
        int bank1 = BreakAt(client, "GrapplerCard.asm", ".proc PrintPicture", "sta SelectBank2,y");
        int bank2 = BreakAt(client, "GrapplerBank2.asm", ".proc PrintPictureEntry", "jmp PrintAny");

        // Starting takes the first key it finds.
        client.Request("retro/type", new() { ["text"] = "\rPR#2\r\tG\r" });
        client.Request("continue", new() { ["threadId"] = 1 });
        Stop(client).Should().Be(("GrapplerPage.asm", page));
        BreakAt(client, "GrapplerPage.asm", after: null, code: null);
        client.Request("continue", new() { ["threadId"] = 1 });
        Stop(client).Should().Be(("GrapplerCard.asm", bank1));
        client.Request("continue", new() { ["threadId"] = 1 });
        Stop(client).Should().Be(("GrapplerBank2.asm", bank2));
    }

    private static (string? File, int? Line) Stop(DapTestClient client)
    {
        client.Event("stopped");
        JsonObject frame = (client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .First();

        return (Path.GetFileName(frame.Object("source").String("path")), frame.Int("line"));
    }

    // Sets a breakpoint at the first line with some code after another, or takes a file's away.
    private static int BreakAt(DapTestClient client, string file, string? after, string? code)
    {
        string path = Path.Join(Inputs, "Grappler", file);
        JsonArray breakpoints = [];
        int line = 0;
        if (after is not null)
        {
            string[] lines = File.ReadAllLines(path);
            int start = Array.FindIndex(lines, text => text.StartsWith(after, StringComparison.Ordinal));
            line = Array.FindIndex(lines, start, text => text.Trim() == code) + 1;
            line.Should().BeGreaterThan(1);
            breakpoints.Add(new JsonObject { ["line"] = line });
        }

        JsonObject set = client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = path },
            ["breakpoints"] = breakpoints
        });

        (set.Array("breakpoints") ?? []).OfType<JsonObject>().Should().OnlyContain(point => (bool?)point["verified"] == true, $"{file}:{line} has code");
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
        ["grapplerCards"] = cards,
        ["controllers"] = false,
        ["stopOnEntry"] = true,
        ["speed"] = "max",
        ["sound"] = "off"
    };

    private static void Launch(DapTestClient client, JsonObject arguments)
    {
        client.Request("initialize", []);
        client.Request("launch", arguments);
        client.Request("configurationDone", []);
        client.Event("stopped");
    }
}
