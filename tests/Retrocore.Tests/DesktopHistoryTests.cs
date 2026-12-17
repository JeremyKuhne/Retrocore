// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Retrocore Desktop's History picker: a drive's disk's versions, and its damaged versions among them by time, each
///  with what can be done with it; a damaged version can only be deleted.
/// </summary>
[TestClass]
public sealed class DesktopHistoryTests
{
    /// <summary>
    ///  The picker lists the versions and the damaged versions newest first; a damaged one says why, and offers Delete
    ///  alone, while a readable one offers restore, pin and delete.
    /// </summary>
    [TestMethod]
    public void ADamagedVersionIsListedByTimeWithDeleteAlone()
    {
        JsonObject list = new()
        {
            ["versions"] = new JsonArray(
                Version("20261204T105230000-00000003", "2026-12-04T10:52:30.0000000Z", "checkpoint", pinned: true),
                Version("20261204T100000000-00000001", "2026-12-04T10:00:00.0000000Z", "inserted", pinned: false)),
            ["damaged"] = new JsonArray(
                Damaged("20261204T110000000-00000004", "2026-12-04T11:00:00.0000000Z", "It names no chunks."),
                Damaged("20261204T106000000-00000002", when: null, "It is torn.")),
        };

        List<QuickPickItem<JsonObject>> items = MachinePane.HistoryItems(list);
        string[] newestFirst = ["20261204T110000000-00000004", "20261204T106000000-00000002", "20261204T105230000-00000003", "20261204T100000000-00000001"];
        items.Select(item => item.Value?["id"]?.GetValue<string>()).Should().Equal(newestFirst);
        items[0].Description.Should().Be("damaged · It names no chunks.");
        items[0].Icon.Should().Be("error");
        items[1].Label.Should().Be("20261204T106000000-00000002", "a damaged version whose id says no time, as minute 60, shows its id");
        items[2].Description.Should().Be("checkpoint · pinned");

        MachinePane.VersionActions(items[0].Value ?? []).Select(action => action.Value).Should().Equal("delete");
        MachinePane.VersionActions(items[1].Value ?? []).Select(action => action.Value).Should().Equal("delete");
        MachinePane.VersionActions(items[2].Value ?? []).Select(action => action.Label).Should().Equal("Restore to Drive", "Unpin", "Delete");
        MachinePane.VersionActions(items[3].Value ?? []).Select(action => action.Label).Should().Equal("Restore to Drive", "Pin", "Delete");
    }

    /// <summary>
    ///  A history with only damaged versions still lists them, so each can be deleted; one with none lists nothing.
    /// </summary>
    [TestMethod]
    public void AHistoryOfOnlyDamagedVersionsListsThem()
    {
        MachinePane.HistoryItems(new JsonObject { ["versions"] = new JsonArray() }).Should().BeEmpty();
        MachinePane.HistoryItems(new JsonObject
        {
            ["versions"] = new JsonArray(),
            ["damaged"] = new JsonArray(Damaged("20261204T110000000-00000004", when: null, "It is torn.")),
        }).Should().ContainSingle().Which.Description.Should().Be("damaged · It is torn.");
    }

    /// <summary>
    ///  A destination conflict's Save As keeps the record action, including when only the answer names it.
    /// </summary>
    [TestMethod]
    public void RecordConflictSaveAsKeepsTheRecordAction()
    {
        MachinePane.DestinationAction(new JsonObject { ["action"] = "record" }, []).Should().Be("record");
        MachinePane.DestinationAction(answer: null, new JsonObject { ["action"] = "record" }).Should().Be("record");
        MachinePane.DestinationAction(new JsonObject { ["action"] = "save" }, []).Should().Be("save");
    }

    /// <summary>
    ///  A recording's Save As drops old-path authorization and only permits an absent new path; a disk save still
    ///  names the revision chosen for it.
    /// </summary>
    [TestMethod]
    public void RecordSaveAsDropsOldAuthorizationAndRequiresAnAbsentPath()
    {
        JsonObject original = new()
        {
            ["action"] = "record",
            ["path"] = "old.cas",
            ["discard"] = true,
            ["makeWritable"] = true,
            ["overwrite"] = new JsonObject { ["sha256"] = "old" },
        };

        FileRevision appeared = new(3, DateTime.UtcNow, "outside");
        JsonObject recording = MachinePane.DestinationRequest(original, "record", "new.cas", 3, ejected: null, appeared);
        recording.String("path").Should().Be("new.cas");
        recording.Bool("discard").Should().BeTrue("the mounted tape's discard still belongs to the action");
        recording.Int("generation").Should().Be(3);
        recording["makeWritable"].Should().BeNull();
        recording.Object("overwrite").Should().NotBeNull();
        recording.Object("overwrite")?.String("sha256").Should().BeNull("a file appearing after the picker is not authorized");
        original.Bool("makeWritable").Should().BeTrue("the original request is not changed");

        JsonObject disk = MachinePane.DestinationRequest(original, "save", "new.dsk", 4, ejected: null, appeared);
        disk.Object("overwrite")?.String("sha256").Should().Be("outside");
        disk["makeWritable"].Should().BeNull();
        disk["discard"].Should().BeNull();
    }

    private static JsonObject Version(string id, string when, string why, bool pinned) => new()
    {
        ["id"] = id,
        ["when"] = when,
        ["why"] = why,
        ["pinned"] = pinned,
    };

    private static JsonObject Damaged(string id, string? when, string reason) => new()
    {
        ["id"] = id,
        ["when"] = when,
        ["reason"] = reason,
    };
}
