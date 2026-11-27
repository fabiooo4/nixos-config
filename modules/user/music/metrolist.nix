{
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
  };
}
