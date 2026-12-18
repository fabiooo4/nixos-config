{
  pkgs,
  config,
  inputs,
  lib,
  osConfig,
  themeName,
  ...
}: {
  imports = [
    inputs.niri.homeModules.niri
  ];

  config = let
    cfg = osConfig.theme.${themeName};
    enabled = osConfig.theme.active == themeName;

    niri-toggle-focus = pkgs.writeShellScriptBin "niri-toggle-focus" ''
            RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/tmp}"
            FOCUS_DIR="$RUNTIME_DIR/niri"
            FOCUS_FILE="$FOCUS_DIR/gaps.kdl"
            CONFIG_LINK="$HOME/.config/niri/gaps.kdl"
            NIRI="${pkgs.unstable.niri}/bin/niri"
            NOCTALIA="noctalia"

            ensure_link() {
              mkdir -p "$FOCUS_DIR" "$(dirname "$CONFIG_LINK")"
              if [ ! -L "$CONFIG_LINK" ] || [ "$(readlink "$CONFIG_LINK" 2>/dev/null)" != "$FOCUS_FILE" ]; then
                rm -f "$CONFIG_LINK"
                ln -sfn "$FOCUS_FILE" "$CONFIG_LINK"
              fi
            }

            init_state() {
              mkdir -p "$FOCUS_DIR"
              ensure_link
              if [ -f "$FOCUS_FILE" ] && ${pkgs.gnugrep}/bin/grep -q "gaps 0" "$FOCUS_FILE" 2>/dev/null; then
                # Was in focus mode in this runtime session: restore Noctalia reserve space
                "$NOCTALIA" msg bar-reserve-toggle 2>/dev/null || true
              fi
              > "$FOCUS_FILE"
              "$NOCTALIA" msg bar-auto-hide-set off 2>/dev/null || true
              "$NIRI" msg action load-config-file 2>/dev/null || true
            }

            case "''${1:-}" in
              --init|--reset)
                init_state
                exit 0
                ;;
            esac

            ensure_link

            if ${pkgs.gnugrep}/bin/grep -q "gaps 0" "$FOCUS_FILE" 2>/dev/null; then
              # Disable focus mode: clear the override file and restore defaults
              > "$FOCUS_FILE"
              "$NIRI" msg action load-config-file 2>/dev/null || true
              "$NOCTALIA" msg bar-auto-hide-set off 2>/dev/null || true
              "$NOCTALIA" msg bar-reserve-toggle 2>/dev/null || true
            else
              # Enable focus mode: write all overrides
              cat > "$FOCUS_FILE" << 'EOF'
      layout {
          gaps 0
          focus-ring { off; }
          border { off; }
      }

      window-rule {
          geometry-corner-radius 0
          clip-to-geometry true
      }

      // blur { off; }
      EOF
              "$NIRI" msg action load-config-file 2>/dev/null || true
              "$NOCTALIA" msg bar-auto-hide-set smart 2>/dev/null || true
              "$NOCTALIA" msg bar-reserve-toggle 2>/dev/null || true
            fi
    '';
  in
    lib.mkIf enabled {
      # X11 app support
      home.packages = with pkgs; [
        xwayland-satellite

        # GTK support
        gtk3
        adwaita-icon-theme
      ];

      # Cursor theme
      home.pointerCursor = {
        enable = true;
        gtk.enable = true;
        x11.enable = true;
        name = cfg.cursor.name;
        package = cfg.cursor.package;
        size = cfg.cursor.size;
      };

      programs.niri = {
        package = pkgs.unstable.niri;
        enable = true;
        settings = {
          environment = {
            SHLVL = "0";
          };

          spawn-at-startup = [
            {command = ["noctalia"];}
            {command = ["xwayland-satellite"];}
            {command = ["${niri-toggle-focus}/bin/niri-toggle-focus" "--init"];}
          ];

          window-rules = [
            {
              geometry-corner-radius = let
                radius = 20.0;
              in {
                top-left = radius;
                top-right = radius;
                bottom-left = radius;
                bottom-right = radius;
              };
              clip-to-geometry = true;
              draw-border-with-background = false;
            }
          ];

          layout = {
            focus-ring = {
              enable = true;
              width = 2;
            };
          };

          # Remove window decorations
          prefer-no-csd = true;

          debug = {
            # Allows notification actions and window activation from Noctalia.
            honor-xdg-activation-with-invalid-serial = [];
          };

          # Set overview bg to blurred wallpaper
          layer-rules = [
            {
              matches = [
                {
                  namespace = "^noctalia-backdrop";
                }
              ];
              place-within-backdrop = true;
            }
          ];

          hotkey-overlay.skip-at-startup = true;

          input = {
            mod-key = "Super";
            keyboard = {
              repeat-delay = 300;
            };
            touchpad = lib.mkIf osConfig.systemSettings.touchpad.enable {
              dwt = lib.mkDefault osConfig.systemSettings.touchpad.disableWhileTyping;
              click-method = lib.mkDefault osConfig.systemSettings.touchpad.clickMethod;
              accel-speed = lib.mkIf (osConfig.systemSettings.touchpad.sensitivity != null) (
                lib.mkDefault (
                  if builtins.isString osConfig.systemSettings.touchpad.sensitivity
                  then builtins.fromJSON osConfig.systemSettings.touchpad.sensitivity
                  else osConfig.systemSettings.touchpad.sensitivity
                )
              );
              scroll-factor = lib.mkIf (osConfig.systemSettings.touchpad.scrollFactor != null) (
                lib.mkDefault osConfig.systemSettings.touchpad.scrollFactor
              );
            };
          };

          # Use wev to find keycodes
          binds = with config.lib.niri.actions; {
            # Workspace ----------------------------------------
            "Mod+O".action = toggle-overview;

            # TODO: Merge from options
            "Ctrl+Shift+Backslash".action = toggle-overview;

            "Mod+H".action = focus-column-left;
            "Mod+L".action = focus-column-right;
            "Mod+K".action = focus-window-or-workspace-up;
            "Mod+J".action = focus-window-or-workspace-down;

            "Mod+WheelScrollRight".action = focus-column-right;
            "Mod+WheelScrollLeft".action = focus-column-left;
            "Mod+WheelScrollDown" = {
              cooldown-ms = 150;
              action.focus-workspace-down = [];
            };
            "Mod+WheelScrollUp" = {
              cooldown-ms = 150;
              action.focus-workspace-up = [];
            };

            "Mod+Shift+WheelScrollDown" = {
              cooldown-ms = 150;
              action.focus-column-right = [];
            };
            "Mod+Shift+WheelScrollUp" = {
              cooldown-ms = 150;
              action.focus-column-left = [];
            };
            # Workspace ----------------------------------------

            # Window management --------------------------------
            "Mod+Q".action = close-window;

            "Mod+Shift+H".action = move-column-left;
            "Mod+Shift+L".action = move-column-right;
            "Mod+Shift+K".action = move-window-up-or-to-workspace-up;
            "Mod+Shift+J".action = move-window-down-or-to-workspace-down;

            "Mod+Return".action = maximize-column;
            "Mod+Shift+Return".action = reset-window-height;
            "Mod+Ctrl+Return".action = fullscreen-window;
            # Not yet implemented in the flake
            # Activate when this is closed: https://github.com/sodiboo/niri-flake/issues/1493
            # "Mod+Shift+Return".action = maximize-window-to-edges;

            "Mod+Backslash".action = center-window;
            "Mod+Shift+Backslash".action = expand-column-to-available-width;
            "Mod+Ctrl+Backslash".action = center-visible-columns;

            "Mod+Alt+H".action = consume-or-expel-window-left;
            "Mod+Alt+L".action = consume-or-expel-window-right;

            "Mod+Minus".action.set-column-width = "-10%";
            "Mod+Equal".action.set-column-width = "+10%";
            "Mod+Shift+Minus".action.set-window-height = "-10%";
            "Mod+Shift+Equal".action.set-window-height = "+10%";

            "Mod+BracketRight".action = switch-preset-column-width;
            "Mod+BracketLeft".action = switch-preset-column-width-back;

            "Mod+Shift+BracketRight".action = switch-preset-window-height;
            "Mod+Shift+BracketLeft".action = switch-preset-window-height-back;

            "Mod+Z".action = toggle-column-tabbed-display;

            "Mod+F".action = toggle-window-floating;
            "Mod+Shift+F".action = lib.mkForce (spawn "${niri-toggle-focus}/bin/niri-toggle-focus");
            # Window management --------------------------------

            # Utilities ----------------------------------------
            "Print".action.screenshot = [];
            "Shift+Print".action.screenshot-window = [];
            "Ctrl+Print".action.screenshot-screen = [];

            "Mod+Escape" = {
              allow-inhibiting = false;
              action = toggle-keyboard-shortcuts-inhibit;
            };

            # Audio controls
            # Handled by noctalia ipc calls
            "XF86AudioRaiseVolume" = lib.mkDefault {
              allow-when-locked = true;
              action.spawn-sh = "wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.1+ -l 1.0";
            };
            "XF86AudioLowerVolume" = lib.mkDefault {
              allow-when-locked = true;
              action.spawn-sh = "wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.1-";
            };
            "XF86AudioMute" = lib.mkDefault {
              allow-when-locked = true;
              action.spawn-sh = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle";
            };
            "XF86AudioMicMute" = lib.mkDefault {
              allow-when-locked = true;
              action.spawn-sh = "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle";
            };

            "XF86AudioPlay" = lib.mkDefault {
              allow-when-locked = true;
              action.spawn-sh = "playerctl play-pause";
            };
            "XF86AudioStop" = lib.mkDefault {
              allow-when-locked = true;
              action.spawn-sh = "playerctl stop";
            };
            "XF86AudioPrev" = lib.mkDefault {
              allow-when-locked = true;
              action.spawn-sh = "playerctl previous";
            };
            "XF86AudioNext" = lib.mkDefault {
              allow-when-locked = true;
              action.spawn-sh = "playerctl next";
            };
            # Audio controls

            # Brightness controls
            # Handled by noctalia ipc calls
            "XF86MonBrightnessUp" = lib.mkDefault {
              allow-when-locked = true;
              action.spawn = ["brightnessctl" "--class=backlight" "set" "+10%"];
            };
            "XF86MonBrightnessDown" = lib.mkDefault {
              allow-when-locked = true;
              action.spawn = ["brightnessctl" "--class=backlight" "set" "10%-"];
            };
            # Brightness controls

            # Utilities ----------------------------------------
          };
        };
      };
    };
}
