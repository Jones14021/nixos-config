{ config, pkgs, ... }:

let
  nmcli = "${pkgs.networkmanager}/bin/nmcli";
  user = "hoj43157";
  gateway = "sslvpn.oth-regensburg.de:443";
  realm = "vpn-default";
  trustedCert = "2d275478298edc3577bd3ca1e22a898b916e149d677aea8f507758424fa47603";
in {
  # Make sure NetworkManager and the OpenConnect plugin (Fortinet protocol) are installed
  home.packages = with pkgs; [
    networkmanager
    networkmanager-openconnect
  ];

  systemd.user.services."setup-oth-vpn" = {
    Unit = {
      Description = "One-shot: create OTH Fortinet SSL VPN connection in NetworkManager";
      After = [ "network.target" "NetworkManager.service" ];
    };

    Service = {
      Type = "oneshot";
      Environment = "PATH=${pkgs.lib.makeBinPath [ pkgs.networkmanager ]}";

      # Create the connection if missing, then update its VPN parameters.
      ExecStart = "${pkgs.writeShellScript "setup-oth-vpn-script" ''
        NMCLI="${nmcli}"

        # Migrate an existing connection left over from the removed fortisslvpn plugin
        if "$NMCLI" con show "OTH" >/dev/null 2>&1; then
          svc_type="$("$NMCLI" -g vpn.service-type con show "OTH" 2>/dev/null || true)"
          if [[ "$svc_type" != "org.freedesktop.NetworkManager.openconnect" ]]; then
            "$NMCLI" con delete "OTH"
          fi
        fi

        # Check if the connection exists (sends output to null)
        if ! "$NMCLI" con show "OTH" >/dev/null 2>&1; then
          # If it doesn't exist, create it
          "$NMCLI" con add type vpn vpn-type org.freedesktop.NetworkManager.openconnect con-name "OTH"
        fi

        # Always update the configuration in case gateway, realm, cert, or user changes.
        # Using `+vpn.secrets` merges individual keys and will NOT overwrite an existing
        # stored password (`form:_login:credential`).
        # OpenConnect derives the Fortinet realm from the gateway URL path, and stores
        # trusted cert hashes and form defaults in `vpn.secrets` (`certificate:<host>:<port>`
        # and `form:_login:username`).
        "$NMCLI" con mod "OTH" vpn.data "gateway=${gateway}/${realm},protocol=fortinet"
        "$NMCLI" con mod "OTH" +vpn.secrets "autoconnect=yes"
        "$NMCLI" con mod "OTH" +vpn.secrets "save_passwords=yes"
        "$NMCLI" con mod "OTH" +vpn.secrets "lasthost=${gateway}/${realm}"
        "$NMCLI" con mod "OTH" +vpn.secrets "certificate:${gateway}=sha256:${trustedCert}"
        "$NMCLI" con mod "OTH" +vpn.secrets "form:_login:username=${user}"
      ''}";

      # NOTE:
      # - To set the VPN password permanently (without overwriting the keys above), run:
      #     nmcli con mod OTH +vpn.secrets "form:_login:credential=YOUR_STRONG_PASSWORD"
      #
      # - Note on OpenConnect vs. fortisslvpn: NetworkManager-openconnect requires a fresh
      #   session cookie per connection, so the keys above pre-fill host/cert/user/password
      #   and enable autoconnect, avoiding manual entry, though KDE's OpenConnect auth dialog
      #   still handles the cookie exchange on activation.
      #
      # - This service intentionally does NOT bring the VPN up.
      #   You must activate it manually, either via the NetworkManager UI
      #   or with:
      #     nmcli con up OTH
      #
      # - If you ever want to recreate the connection, just re-run:
      #     systemctl --user start setup-oth-vpn.service
    };

    Install = {
      WantedBy = [ "default.target" ];
    };
  };
}
