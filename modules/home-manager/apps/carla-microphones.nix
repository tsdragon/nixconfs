{
  pkgs,
  lib,
  ...
}: let
  parameters = field: controls:
    lib.concatStringsSep "\n" (lib.mapAttrsToList (key: value: "<Parameter><${field}>${key}</${field}><Value>${toString value}</Value></Parameter>")
      controls);
  lv2 = name: label: controls: ''
    <Plugin>
      <Info>
        <Type>LV2</Type>
        <Name>${name}</Name>
        <URI>http://lsp-plug.in/plugins/lv2/${label}</URI>
      </Info>
      <Data>
        <Active>Yes</Active>
        ${parameters "Symbol" ({
        enabled = 1;
        g_in = 1;
        g_out = 1;
      }
      // controls)}
      </Data>
    </Plugin>
  '';
  # EasyEffects input settings; LSP gain controls use linear amplitude, not dB.
  dynamics = {
    scm = 0; # Peak detection.
    scr = 10;
    sla = 0;
    scp = 1;
    scl = 0;
    shpm = 0;
    slpm = 0;
    rrl = 0;
    rt = 100;
    hold = 0;
    kn = "0.5011872336272722"; # -6 dB.
    cdr = 0;
    cwt = 1;
    cdw = 100;
  };
  frequencies = [
    22.40
    27.80
    34.51
    42.82
    53.14
    65.95
    81.83
    101.55
    126
    156.38
    194.06
    240.81
    298.834
    370.834
    460.182
    571.057
    708.647
    879.387
    1091.26
    1354.19
    1680.47
    2085.35
    2587.79
    3211.29
    3985.01
    4945.15
    6136.63
    7615.17
    9449.96
    11726.8
    14552.2
    18058.4
  ];
  gains = {
    "6" = "0.3894933077036545"; # -8.19 dB.
    "7" = "1.383566378971781"; # +2.82 dB.
    "8" = "1.3243415351946646"; # +2.44 dB.
    "9" = "0.9965520801347684"; # -0.03 dB.
    "10" = "0.8912509381337456"; # -1 dB.
    "11" = "1.0244717803103813"; # +0.21 dB.
    "14" = "0.10826797151272997"; # -19.31 dB.
  };
  equalizer =
    {mode = 0;}
    // lib.foldl' (controls: band: let
      i = toString band;
    in
      controls
      // {
        "ft_${i}" =
          if band == 5
          then 0
          else 1;
        "fm_${i}" = 0; # RLC (BT).
        "s_${i}" = 0; # x1.
        "f_${i}" = builtins.elemAt frequencies band;
        # The high-pass is now a separate stage before denoising.
        "g_${i}" = gains.${i} or 1;
        "q_${i}" = "4.36";
      }) {} (lib.range 0 31);
in
  # Plugin fragments only; the launcher wires Scarlett 1/2 independently.
  # Omit the bypassed de-esser and neutral stereo tools for these mono stacks.
  lib.concatMapStrings (mic: let
    name = "Mic ${toString mic}";
  in ''
    ${lv2 "${name} High-pass" "para_equalizer_x16_mono" ({mode = 0;}
      // lib.genAttrs (map (i: "ft_${toString i}") (lib.range 1 15)) (_: 0)
      // {
        ft_0 = 2;
        fm_0 = 0; # RLC (BT), matching the former EQ high-pass band.
        s_0 = 0;
        f_0 = builtins.elemAt frequencies 5;
        g_0 = 1;
        q_0 = "4.36";
      })}
    <Plugin>
      <Info>
        <Type>LADSPA</Type>
        <Name>${name} Denoise</Name>
        <Binary>${pkgs.deepfilternet}/lib/ladspa/libdeep_filter_ladspa.so</Binary>
        <Label>deep_filter_mono</Label>
        <UniqueID>7843795</UniqueID>
      </Info>
      <Data>
        <Active>Yes</Active>
        ${parameters "Index" {
      # Carla indexes controls only; LADSPA audio ports 0/1 are excluded.
      "0" = 50; # Attenuation limit (dB).
      "1" = -10; # Minimum processing threshold (dB).
      "2" = 30; # Maximum ERB processing threshold (dB).
      "3" = 20; # Maximum DF processing threshold (dB).
      "4" = 0; # Minimum processing buffer (frames).
      "5" = "0.019999999552965164"; # Post-filter beta.
    }}
      </Data>
    </Plugin>
    ${lv2 "${name} Expander" "expander_mono" (dynamics
      // {
        em = 0;
        sci = 0;
        al = "0.0031622776601683794"; # -50 dB.
        at = 20;
        er = 4;
        mk = 1;
      })}
    ${lv2 "${name} EQ" "para_equalizer_x32_mono" equalizer}
    ${lv2 "${name} Compressor" "compressor_mono" (dynamics
      // {
        cm = 0;
        sct = 0;
        al = "0.005623413251903491"; # -45 dB.
        at = 1;
        cr = 4;
        mk = "31.622776601683793"; # +30 dB.
      })}
    ${lv2 "${name} Limiter" "limiter_mono" {
      th = "0.8912509381337456"; # -1 dB.
      boost = 0;
      mode = 0; # Herm Thin.
      lk = 5;
      at = 5;
      rt = 5;
      alr = 1;
      alr_at = 5;
      alr_rt = 50;
      ovs = 0;
      dith = 0;
    }}
  '') [1 2]
