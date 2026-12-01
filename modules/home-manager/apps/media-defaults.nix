{
  lib,
  default,
}: desktopEntry:
lib.genAttrs [
  "application/ogg"
  "application/x-matroska"
  "audio/webm"
  "audio/x-matroska"
  "video/3gpp"
  "video/3gpp2"
  "video/mp2t"
  "video/mp4"
  "video/mpeg"
  "video/ogg"
  "video/quicktime"
  "video/webm"
  "video/x-flv"
  "video/x-m4v"
  "video/x-matroska"
  "video/x-matroska-3d"
  "video/x-ms-wmv"
  "video/x-msvideo"
  "video/x-ogm+ogg"
] (_:
    if default
    then lib.mkBefore [desktopEntry]
    else [desktopEntry])
