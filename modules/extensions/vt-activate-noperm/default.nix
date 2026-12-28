{ config, lib, pkgs, ... }:
let
  cfg = config.a.extensions.vt-activate-noperm;
in {
  options.a.extensions.vt-activate-noperm = {
    enable = lib.mkEnableOption "Disable CAP_SYS_TTY_CONFIG check for VT_ACTIVATE";
  };

  config = lib.mkIf cfg.enable {
    boot.kernelPatches = [{
      name = "vt activate noperm";
      patch = ./vt-activate-noperm.patch;
    }];
  };
}
