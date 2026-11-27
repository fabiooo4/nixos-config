{
  lib,
  pkgs,
  config,
  inputs,
  ...
}: {
  config = let
    cfg = config.userSettings.music.metrolist;
  in {
    home.packages = [
      inputs.metrolist.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];

    # Overwrite the old config with the nix defined one
    home.activation.metrolistSettings = lib.hm.dag.entryAfter ["writeBoundary"] ''
      install -Dm644 ${./metrolist.properties} "${config.xdg.configHome}/metrolist/settings.properties"
    '';
  };
}
