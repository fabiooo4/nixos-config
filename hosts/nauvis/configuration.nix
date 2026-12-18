{
  lib,
  pkgs,
  config,
  ...
}: {
  config = {
    theme = {
      active = "niri-noctalia";
    };

    systemSettings = {
      users = ["fabibo"];
      adminUsers = ["fabibo"];

      nvidia.enable = true;
      flatpak.enable = true;

      drawingTablet.enable = true;
      rgb.enable = true;

      networking = {
        bluetooth.enable = true;
        tailscale.enable = true;
      };

      # TODO: Move to gnome theme
      remaps = lib.mkIf (config.theme.active == "gnome-default") {
        keymap = [
          {
            name = "Super to Logitech G2 Key G8";
            remap = {
              "Ctrl_L-Shift_L-backslash" = "super_l";
            };
          }
        ];
      };
    };
  };
}
