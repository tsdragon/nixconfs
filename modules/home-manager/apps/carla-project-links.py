"""Restore the project's external links after PipeWire publishes Carla's ports."""

import json
import subprocess
import sys
import time
import xml.etree.ElementTree as ET


def main():
    root = ET.parse(sys.argv[1]).getroot()
    patchbay = root.find("ExternalPatchbay")
    if patchbay is None:
        return
    plugins = [plugin.findtext("Info/Name") for plugin in root.findall("Plugin")]
    aliases = {name: name for name in plugins}
    for position in patchbay.findall("Positions/Position"):
        index = int(position.get("pluginId", "-1"))
        if 0 <= index < len(plugins):
            aliases[position.findtext("Name")] = plugins[index]
    pending = [(link.findtext("Source"), link.findtext("Target"))
               for link in patchbay.findall("Connection")]
    deadline = time.monotonic() + 15
    while pending and time.monotonic() < deadline:
        objects = json.loads(subprocess.check_output(["pw-dump"], text=True))
        nodes = {obj["id"]: obj["info"]["props"] for obj in objects
                 if obj["type"] == "PipeWire:Interface:Node"}
        ports = [obj for obj in objects if obj["type"] == "PipeWire:Interface:Port"]
        linked = {(obj["info"]["output-port-id"], obj["info"]["input-port-id"])
                  for obj in objects if obj["type"] == "PipeWire:Interface:Link"}

        def resolve(endpoint, direction):
            if not endpoint or ":" not in endpoint:
                return None
            client, port = endpoint.split(":", 1)
            plugin = aliases.get(client)
            if plugin is None and "/" in client:
                # Carla saves groups with a per-session prefix such as "Carla.162/".
                plugin = aliases.get(client.split("/", 1)[1])
            matches = []
            for obj in ports:
                props = obj["info"]["props"]
                if props.get("port.direction") != direction:
                    continue
                node = nodes.get(props.get("node.id"), {})
                name = node.get("node.name", "")
                if plugin is not None:
                    match = (name == plugin or name.endswith("/" + plugin)) and props.get("port.name") == port
                else:
                    match = endpoint == props.get("port.alias") or (
                        client in [node.get(key) for key in ("node.name", "node.description", "node.nick")]
                        and props.get("port.name") == port)
                if match:
                    matches.append(obj["id"])
            return matches[0] if len(matches) == 1 else None

        remaining = []
        for source, target in pending:
            output = resolve(source, "out")
            input_ = resolve(target, "in")
            if output is None or input_ is None:
                remaining.append((source, target))
            elif (output, input_) not in linked:
                result = subprocess.run(["pw-link", str(output), str(input_)], capture_output=True)
                if result.returncode:
                    remaining.append((source, target))
        pending = remaining
        if pending:
            time.sleep(0.2)
    for source, target in pending:
        print(f"Carla project link unavailable: {source} -> {target}", file=sys.stderr)


if __name__ == "__main__":
    main()
