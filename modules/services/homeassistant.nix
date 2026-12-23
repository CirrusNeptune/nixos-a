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
    imageDigest = "sha256:35bdc9ed5dc2eb311fd42f236924126e5daaf17bbee7e91f92f5d83d708cefb0";
    sha256 = "sha256-LSq5UhyOCucsDSVMhh8xcZKMLAeoq4ulH2yjPu9pkPk=";
    finalImageTag = "a";
    finalImageName = "localhost/homeassistant-a";
  };

  esphomeImage = pkgs.dockerTools.pullImage {
    imageName = "ghcr.io/esphome/esphome";
    imageDigest = "sha256:d44877f4c99d11ab34546d2b101e78b76a3e8c583fed2de17ea673edffaaf5ec";
    sha256 = "sha256-ahgV254G4SqOLIRNF4i0lUm3w/8KnlHNyVLiwOPHSlA=";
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
    imageName = "ghcr.io/cirrusneptune/ytdlp-pot-server";
    imageDigest = "sha256:009857f4fd6370546893c2c3010701f4cc39c1d2dcfd144c12ddf26638e1e22d";
    sha256 = "sha256-wgmclHLkdlmCZ9938bYP/JifAZ2YhBhN4hYF6Wm+oQ8=";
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
          ports = [
            "${cfg.host}:6052:6052"
          ];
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
          enable = true;
          uri = "tcp://0.0.0.0:10300";
          language = "en";
          model = "distil-small.en";
        };
      };
      piper.servers = {
        hass-piper = {
          enable = true;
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
