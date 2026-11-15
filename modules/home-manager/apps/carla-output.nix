{pkgs, ...}: let
  microphones = pkgs.writeText "carla-microphones.xml" ''
    <Microphones>${pkgs.callPackage ./carla-microphones.nix {}}</Microphones>
  '';
in
  pkgs.writeShellApplication {
    name = "carla-output";
    runtimeInputs = with pkgs; [carla pipewire pulseaudio jq python3];
    text = ''
      export LD_LIBRARY_PATH=${pkgs.pipewire.jack}/lib
      export LV2_PATH=${pkgs.lsp-plugins}/lib/lv2
      export PIPEWIRE_PROPS='{ node.autoconnect = false node.lock-quantum = true node.lock-rate = true node.force-rate = 48000 node.force-quantum = 1024 }'
      export PIPEWIRE_LATENCY=1024/48000
      project="$HOME/.config/carla/output-eq.carxp"
      if [ ! -e "$project" ]; then
        install -Dm644 ${./carla-output.carxp} "$project"
      fi
      python3 - "$project" ${microphones} <<'PY'
      import shutil
      import sys
      import xml.etree.ElementTree as ET
      project = ET.parse(sys.argv[1])
      root = project.getroot()
      existing = {plugin.findtext("Info/Name"): plugin for plugin in root.findall("Plugin")}
      names = set(existing)
      microphones = list(ET.parse(sys.argv[2]).getroot())
      additions = [plugin for plugin in microphones
                   if plugin.findtext("Info/Name") not in names]
      if additions:
          shutil.copy2(sys.argv[1], sys.argv[1] + ".before-microphones")
          for mic in (1, 2):
              if f"Mic {mic} High-pass" not in names:
                  eq = existing.get(f"Mic {mic} EQ")
                  if eq is not None:
                      for parameter in eq.findall("Data/Parameter"):
                          if parameter.findtext("Symbol") == "ft_5":
                              parameter.find("Value").text = "0"
          for template in microphones:
              name = template.findtext("Info/Name")
              plugin = existing.get(name, template)
              if name in names:
                  root.remove(plugin)
              root.insert(list(root).index(root.find("ExternalPatchbay")), plugin)
          project.write(sys.argv[1], encoding="UTF-8", xml_declaration=True)
      PY
      if ! pactl --format=json list sinks | jq -e '.[] | select(.name == "carla_output")' >/dev/null; then
        pactl load-module module-null-sink sink_name=carla_output channels=2 channel_map=front-left,front-right 'sink_properties=node.description="Carla Output EQ" node.always-process=true' >/dev/null
      fi
      for mic in 1 2; do
        if ! pactl --format=json list sources | jq -e --arg name "carla_mic$mic" '.[] | select(.name == $name)' >/dev/null; then
          pactl load-module module-null-sink "sink_name=carla_mic$mic" channels=1 channel_map=mono "sink_properties=media.class=Audio/Source/Virtual node.description=Carla-Mic-$mic node.always-process=true" >/dev/null
          pactl set-source-volume "carla_mic$mic" 100%
        fi
      done
      carla --no-gui "$project" &
      pid=$!
      for _ in $(seq 1 100); do
        eq=""
        ports=$(pw-link -i)
        while IFS= read -r port; do
          if [[ "$port" == *"Carla Output EQ:Input L" ]]; then
            eq="''${port%:Input L}"
            break
          fi
        done <<< "$ports"
        if [[ -n "$eq" && "$ports" == *"Mic 2 Limiter:Input"* ]]; then
          pw-link 'carla_output:monitor_FL' "$eq:Input L" || true
          pw-link 'carla_output:monitor_FR' "$eq:Input R" || true
          pw-link "$eq:Output L" 'alsa_output.usb-SMSL_SMSL_USB_AUDIO-00.iec958-stereo:playback_FL' || true
          pw-link "$eq:Output R" 'alsa_output.usb-SMSL_SMSL_USB_AUDIO-00.iec958-stereo:playback_FR' || true
          pactl set-default-sink carla_output
          while read -r stream; do
            pactl move-sink-input "$stream" carla_output || true
          done < <(pactl --format=json list sink-inputs | jq -r '.[].index')
          prefix="''${eq%Carla Output EQ}"
          for mic in 1 2; do
            raw="alsa_input.usb-Focusrite_Scarlett_2i2_USB_Y8GCG8Z167C58E-00.HiFi__Mic''${mic}__source"
            name="''${prefix}Mic $mic"
            pw-link "$raw:capture_MONO" "$name High-pass:Input"
            pw-link "$name High-pass:Output" "$name Denoise:Audio In"
            pw-link "$name Denoise:Audio Out" "$name Expander:Input"
            pw-link "$name Expander:Output" "$name EQ:Input"
            pw-link "$name EQ:Output" "$name Compressor:Input"
            pw-link "$name Compressor:Output" "$name Limiter:Input"
            pw-link "$name Limiter:Output" "carla_mic$mic:input_MONO"
            source=$(pactl --format=json list sources | jq -r --arg name "$raw" '.[] | select(.name == $name) | .index')
            if [ -n "$source" ]; then
              while read -r stream; do
                pactl move-source-output "$stream" "carla_mic$mic" || true
              done < <(pactl --format=json list source-outputs | jq -r --argjson source "$source" '.[] | select(.source == $source) | .index')
            fi
          done
          break
        fi
        sleep 0.1
      done
      wait "$pid"
    '';
  }
