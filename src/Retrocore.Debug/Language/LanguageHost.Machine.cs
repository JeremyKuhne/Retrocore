// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Debug.Language;

internal static partial class LanguageHost
{
    // A machine set up while it is off, for the Machine and Drives views with no debug session.
    static partial void ServeMachine(JsonRpcServer server)
    {
        server.OnRequest("retrocore/machine/describe", parameters => OffMachine.Describe(parameters ?? []));
        server.OnRequest("retrocore/machine/change", parameters => OffMachine.Change(parameters ?? []));
        server.OnRequest("retrocore/machine/blankKept", parameters => OffMachine.BlankKept(parameters ?? []));
        server.OnRequest("retrocore/machine/history", parameters => OffMachine.History(parameters ?? []));

        // The machine files: the data folders', the workspace's and the recent quick starts, with the ones starred.
        server.OnRequest("retrocore/machines/list", parameters => MachineLibrary.Current.List(parameters ?? []));
        server.OnRequest("retrocore/machines/create", parameters => MachineLibrary.Current.Create(parameters ?? []));
        server.OnRequest("retrocore/machines/update", parameters => MachineLibrary.Current.Update(parameters ?? []));
        server.OnRequest("retrocore/machines/keep", parameters => MachineLibrary.Current.Keep(parameters ?? []));
        server.OnRequest("retrocore/machines/used", parameters => MachineLibrary.Current.Used(parameters ?? []));
        server.OnRequest("retrocore/machines/star", parameters => MachineLibrary.Current.Star(parameters ?? []));

        // The libraries, and their images a drive takes and a machine runs, from each library's index.
        server.OnRequest("retrocore/libraries/list", parameters => MediaLibraries.List(parameters ?? []));
        server.OnRequest("retrocore/libraries/images", parameters => MediaLibraries.Images(parameters ?? []));

        // The Libraries view: the titles, how each starts, a machine made to start one, and what goes with them.
        server.OnRequest("retrocore/libraries/titles", parameters => TitleRequests.Titles(parameters ?? []));
        server.OnRequest("retrocore/libraries/title", parameters => TitleRequests.Title(parameters ?? []));
        server.OnRequest("retrocore/libraries/start", parameters => TitleRequests.Start(parameters ?? []));
        server.OnRequest("retrocore/libraries/extra", parameters => TitleRequests.Extra(parameters ?? []));
        server.OnRequest("retrocore/libraries/add", parameters => TitleRequests.Add(parameters ?? []));

        // The Disk Images view: images' contents, files copied out of them, and changes, which stay here until saved.
        MediaImages images = new();
        server.OnRequest("retrocore/media/open", parameters => images.Open(parameters ?? []));
        server.OnRequest("retrocore/media/list", parameters => images.List(parameters ?? []));
        server.OnRequest("retrocore/media/view", parameters => images.View(parameters ?? []));
        server.OnRequest("retrocore/media/disassemble", parameters => images.Disassemble(parameters ?? []));
        server.OnRequest("retrocore/media/find", parameters => images.Find(parameters ?? []));
        server.OnRequest("retrocore/media/copy", parameters => images.Copy(parameters ?? []));
        server.OnRequest("retrocore/media/close", parameters => images.Close(parameters ?? []));
        server.OnRequest("retrocore/media/add", parameters => images.Add(parameters ?? []));
        server.OnRequest("retrocore/media/write", parameters => images.Write(parameters ?? []));
        server.OnRequest("retrocore/media/change", parameters => images.Change(parameters ?? []));
        server.OnRequest("retrocore/media/step", parameters => images.Step(parameters ?? []));
        server.OnRequest("retrocore/media/save", parameters => images.Save(parameters ?? []));
        server.OnRequest("retrocore/media/kinds", (JsonObject? _) => (JsonNode?)MediaImages.Kinds());
        server.OnRequest("retrocore/media/report", parameters => images.Report(parameters ?? []));
        server.OnRequest("retrocore/media/faults", parameters => images.Faults(parameters ?? []));
        server.OnRequest("retrocore/media/deleted", parameters => images.Deleted(parameters ?? []));
        server.OnRequest("retrocore/media/formats", parameters => images.Formats(parameters ?? []));
        server.OnRequest("retrocore/media/convert", parameters => images.ConvertTo(parameters ?? []));
        server.OnRequest("retrocore/media/formatKinds", parameters => images.FormatKinds(parameters ?? []));
        server.OnRequest("retrocore/media/tool", parameters => images.Tool(parameters ?? []));
        server.OnRequest("retrocore/media/partitions", parameters => images.Partitions(parameters ?? []));
        server.OnRequest("retrocore/media/partition", parameters => images.Partition(parameters ?? []));
        server.OnRequest("retrocore/media/partitionOut", parameters => images.PartitionOut(parameters ?? []));
        server.OnRequest("retrocore/media/create", parameters => images.Create(parameters ?? []));

        // The roaming settings, which own the media history's settings; the extension's Drives view writes them here.
        string settings = RetrocorePlaces.Current.Settings;
        server.OnRequest("retrocore/settings/get", (JsonObject? _) => (JsonNode?)SharedSettings.Describe(settings));
        server.OnRequest("retrocore/settings/set", parameters => SharedSettings.Set(settings, parameters ?? []));
    }
}
