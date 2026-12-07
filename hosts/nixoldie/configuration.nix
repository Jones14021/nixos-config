{ config, pkgs, lib, ... }:

let
  volumeKnob = pkgs.callPackage ../../pkgs/volume-knob { };
in
{
  imports = [
    ../../modules/common-packages.nix
    ../../modules/linux-kernel.nix
    ../../modules/printing.nix
    ../../modules/scanning.nix
    # host/role specific modules here    
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "nixoldie";
  time.timeZone = "Europe/Berlin";

  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "de_DE.UTF-8";
    LC_IDENTIFICATION = "de_DE.UTF-8";
    LC_MEASUREMENT = "de_DE.UTF-8";
    LC_MONETARY = "de_DE.UTF-8";
    LC_NAME = "de_DE.UTF-8";
    LC_NUMERIC = "de_DE.UTF-8";
    LC_PAPER = "de_DE.UTF-8";
    LC_TELEPHONE = "de_DE.UTF-8";
    LC_TIME = "de_DE.UTF-8";
  };

  users.users.jonas = {
    isNormalUser = true;
    description = "Jonas Hoermann";
    # To grant your user access to the scanner, add the user to the 'scanner' group or the 'lp' group if your device is also a printer
    extraGroups = [ "networkmanager" "wheel" "fuse" "dialout" "wireshark" "scanner" "lp" "docker" "plugdev"];
  };

  environment.systemPackages = with pkgs; [
    volumeKnob
    # host specific packages here

    # Host-specific packages: Add or override systemPackages inside the host config
    # as needed. Nix modules will merge (but not de-duplicate!) all package lists.
  ];

  services.udev.packages = [
    (pkgs.writeTextDir "lib/udev/rules.d/69-volume-knob.rules" ''
      SUBSYSTEM=="tty", ENV{ID_VENDOR_ID}=="1a86", ENV{ID_MODEL_ID}=="7523", ENV{ID_USB_INTERFACE_NUM}=="00", ENV{ID_PATH}=="pci-0000:00:14.0-usb-0:10:1.0", SYMLINK+="volume-knob", OWNER="root", GROUP="root", MODE="0600", TAG+="uaccess", ENV{ID_MM_DEVICE_IGNORE}="1"
    '')
  ];

  systemd.user.services.volume-knob = {
    description = "Serial volume knob";
    wantedBy = [ "default.target" ];
    serviceConfig = {
      ExecStart = "${volumeKnob}/bin/volume-knob";
      Restart = "on-failure";
      RestartSec = 5;
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ProtectHome = "read-only";
      PrivateTmp = true;
    };
  };

  nixpkgs.overlays = [
    (final: prev: {
      google-chrome = prev.google-chrome.override {
        commandLineArgs = "--ozone-platform=x11";
      };
    })
  ];

  nix.settings.experimental-features = [ "flakes" "nix-command" ];

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "25.05";
}
