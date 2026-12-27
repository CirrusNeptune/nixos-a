{ config, lib, pkgs, ... }:
let
  cfg = config.a.services.homeassistant;

  tty0UdevRule = pkgs.writeTextFile {
    name = "tty0-udev-rule";
    text = ''KERNEL=="tty0", SUBSYSTEM=="tty", MODE="0660"'';
    destination = "/etc/udev/rules.d/51-tty0.rules";
  };

  zwaUdevRule = pkgs.writeTextFile {
    name = "zwa-udev-rule";
    text = ''KERNEL=="ttyACM[0-9]*", SUBSYSTEM=="tty", ATTRS{idVendor}=="303a", ATTRS{idProduct}=="4001", SYMLINK="ttyZWA"'';
    destination = "/etc/udev/rules.d/99-zwa.rules";
  };

  haImage = pkgs.dockerTools.pullImage {
    imageName = "ghcr.io/cirrusneptune/homeassistant-mowbark";
    imageDigest = "sha256:8c50f99082e8d3c85d701aba62364d292b1ed3d63ad8ce7612869a88751bea19";
    sha256 = "sha256-wW6TLGI6oyHHQVdeyDYBOZDFVTxkxESpzSX2T8O8rtM=";
    finalImageTag = "a";
    finalImageName = "localhost/homeassistant-a";
  };

  esphomeImage = pkgs.dockerTools.pullImage {
    imageName = "ghcr.io/esphome/esphome";
    imageDigest = "sha256:fdb7390acb8882e11648b96b1fb40c0dff3955ae49ff3c589e111bec717ca122";
    sha256 = "sha256-ywNMyQLsTlDlf2j9vgwnKkkgSomiiTmVvya5vy5tpUs=";
    finalImageTag = "a";
    finalImageName = "localhost/esphome-a";
  };

  maImage = pkgs.dockerTools.pullImage {
    imageName = "ghcr.io/music-assistant/server";
    imageDigest = "sha256:bc5fc89e943cd4821ee8af1c810a426c95121d9021cc4d8c7fd1105463bf84cc";
    sha256 = "sha256-yajH5Xj6xTyvm3DoAdYarNe6u+oScmNCLCJLVIoz4Js=";
    finalImageTag = "a";
    finalImageName = "localhost/musicassistant-a";
  };

  ytdlpPotServerImage = pkgs.dockerTools.pullImage {
    imageName = "brainicism/bgutil-ytdlp-pot-provider";
    imageDigest = "sha256:d7d34108b76e52c7d3b575fe9e797e4bf41c1b2a08f80c5292eff6f851ce8472";
    sha256 = "sha256-FgaENP4bWqLMG3414ABETpL0Ez96Huk2a1n4ZU0SbqA=";
    finalImageTag = "a";
    finalImageName = "localhost/ytdlp-pot-server-a";
  };
in {
  options.a.services.homeassistant = {
    enable = lib.mkEnableOption "Enable homeassistant service";
    host = lib.mkOption {
      type = lib.types.str;
      description = "Host to bind on";
    };
  };

  config = lib.mkIf cfg.enable {
    a.services.mowbark-rf.enable = false;
    a.services.cec.enable = true;
    a.services.lirc.enable = true;
    virtualisation.oci-containers = {
      containers = {
        homeassistant = {
          volumes = [
            "/var/home-assistant:/config"
            "/etc/timezone:/etc/timezone:ro"
            "/etc/localtime:/etc/localtime:ro"
            "/run/lirc:/lircd"
            "/dev:/dev"
          ];
          imageFile = haImage;
          image = "localhost/homeassistant-a:a";
          #image = "ghcr.io/cirrusneptune/homeassistant-mowbark:sha256-f8c8f7b4ff489822490aa40a5343e9772431b640069176da086e132a839d0c25";
          #image = "localhost/hatest";
          ports = [
            "${cfg.host}:80:8123"
          ];
          extraOptions = [
            "--hostuser=homeassistant"
            "--group-add=3"
            "--group-add=26"
            "--group-add=27"
            "--device-cgroup-rule=\"c *:* rw\""
            "--cap-add=SYS_TTY_CONFIG"
            "--cap-add=SETPCAP"
            "--dns=10.0.0.1"
          ];
          user = "homeassistant";
        };
        esphome = {
          volumes = [
            "/var/esphome:/config"
            "/etc/timezone:/etc/timezone:ro"
            "/etc/localtime:/etc/localtime:ro"
          ];
          imageFile = esphomeImage;
          image = "localhost/esphome-a:a";
          networks = [ "host" ];
          extraOptions = [
            "--hostuser=homeassistant"
          ];
          user = "homeassistant";
          environment = {
            USERNAME = "puppy";
            PASSWORD = "bark";
          };
        };
        musicassistant = {
          volumes = [
            "/var/music-assistant:/data"
            "/b/multimedia/music:/media/music:ro"
            "/etc/timezone:/etc/timezone:ro"
            "/etc/localtime:/etc/localtime:ro"
          ];
          imageFile = maImage;
          image = "localhost/musicassistant-a:a";
          networks = [ "host" ];
          environment = {
            LOG_LEVEL = "info";
          };
        };
        ytdlp-pot-server = {
          volumes = [
            "/etc/timezone:/etc/timezone:ro"
            "/etc/localtime:/etc/localtime:ro"
          ];
          imageFile = ytdlpPotServerImage;
          image = "localhost/ytdlp-pot-server-a:a";
          ports = [
            "${cfg.host}:4416:4416"
          ];
        };
      };
    };

    # Voice assistant services
    services.wyoming = {
      faster-whisper.servers = {
        hass-whisper = {
          enable = false;
          uri = "tcp://0.0.0.0:10300";
          language = "en";
          model = "distil-small.en";
        };
      };
      piper.servers = {
        hass-piper = {
          enable = false;
          voice = "en-us-ryan-medium";
          uri = "tcp://0.0.0.0:10200";
        };
      };
      openwakeword = {
        enable = false;
        uri = "tcp://0.0.0.0:10400";
      };
    };
    services.zwave-js = {
      enable = false;
      serialPort = "/dev/ttyZWA";
      secretsConfigFile = "/secrets/zwave-js-keys.json";
    };
    services.zwave-js-ui = {
      enable = true;
      serialPort = "/dev/ttyZWA";
      settings = {
        HOST = "0.0.0.0";
        PORT = "8091";
      };
    };

    services.esphome = {
      enable = false;
      address = "10.0.0.3";
    };

    # Allow VT_ACTIVATE for switching tty
    #systemd.services.podman-homeassistant.serviceConfig.AmbientCapabilities = [ "CAP_SYS_TTY_CONFIG" ];

    # udev rules for hardware
    services.udev.packages = [ tty0UdevRule zwaUdevRule ];

    users = {
      users.homeassistant = {
        isNormalUser = true;
        group = "homeassistant";
        extraGroups = [ "video" "tty" "dialout" ];
        uid = 1100;
      };
      groups.homeassistant = {
        gid = 1100;
      };
    };
  };
}
