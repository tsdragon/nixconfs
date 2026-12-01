{pkgs, ...}:
pkgs.writeShellApplication {
  name = "carla-output";
  runtimeInputs = with pkgs; [carla pipewire pulseaudio jq systemd util-linux python3];
  text = ''
    mode="''${1:-start}"
    case "$mode" in
      start|stop|restart|status)
        exec systemctl --user "$mode" carla-output.service
        ;;
      edit)
        exec 8>"$XDG_RUNTIME_DIR/carla-output-edit.lock"
        flock -n 8 || { printf 'Carla editor is already open.\n' >&2; exit 1; }
        systemctl --user stop carla-output.service
        trap 'systemctl --user start carla-output.service' EXIT
        "$0" gui
        exit
        ;;
      run|gui) ;;
      *)
        printf 'Usage: carla-output [start|stop|restart|status|edit]\n' >&2
        exit 2
        ;;
    esac

    exec 9>"$XDG_RUNTIME_DIR/carla-output-engine.lock"
    flock -n 9 || { printf 'Carla audio engine is already running.\n' >&2; exit 1; }

    export LD_LIBRARY_PATH=${pkgs.pipewire.jack}/lib
    export LV2_PATH="$HOME/.lv2:${pkgs.lsp-plugins}/lib/lv2:${pkgs.x42-plugins}/lib/lv2:${pkgs.zam-plugins}/lib/lv2:/run/current-system/sw/lib/lv2"
    export LADSPA_PATH="''${XDG_DATA_HOME:-$HOME/.local/share}/carla/ladspa:$HOME/.ladspa:/run/current-system/sw/lib/ladspa"
    export PIPEWIRE_PROPS='{ node.autoconnect = false node.lock-quantum = true node.lock-rate = true node.force-rate = 48000 node.force-quantum = 1024 }'
    export PIPEWIRE_LATENCY=1024/48000
    project="''${XDG_CONFIG_HOME:-$HOME/.config}/carla/output-eq.carxp"
    mkdir -p "$(dirname "$project")"
    if [[ "$mode" == run && ! -f "$project" ]]; then
      printf 'Carla project missing: %s. Use carla-output edit to create and save it.\n' "$project" >&2
      exit 1
    fi

    if ! pactl --format=json list sinks | jq -e '.[] | select(.name == "carla_output")' >/dev/null; then
      pactl load-module module-null-sink sink_name=carla_output channels=2 channel_map=front-left,front-right 'sink_properties=node.description="Carla" node.always-process=true' >/dev/null
    fi
    for mic in 1 2; do
      if ! pactl --format=json list sources | jq -e --arg name "carla_mic$mic" '.[] | select(.name == $name)' >/dev/null; then
        pactl load-module module-null-sink "sink_name=carla_mic$mic" channels=1 channel_map=mono "sink_properties=media.class=Audio/Source/Virtual node.description=Carla-Mic-$mic node.always-process=true" >/dev/null
        pactl set-source-volume "carla_mic$mic" 100%
      fi
    done
    pactl set-default-sink carla_output
    # Preserve the user's choice between the two processed mics across restarts.
    case "$(pactl get-default-source)" in
      carla_mic1|carla_mic2) ;;
      *) pactl set-default-source carla_mic2 ;;
    esac

    args=()
    if [[ "$mode" == run ]]; then
      args+=(--no-gui)
    fi
    if [[ -f "$project" ]]; then
      args+=("$project")
      # Carla can load the project before PipeWire has published all plugin ports.
      python3 ${./carla-project-links.py} "$project" 8>&- 9>&- &
    else
      printf 'Save the new Carla project as %s before closing.\n' "$project"
    fi
    exec carla-jack-multi "''${args[@]}"
  '';
}
