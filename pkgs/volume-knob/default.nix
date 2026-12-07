{ python3, wireplumber, playerctl, writeShellApplication }:

let
  python = python3.withPackages (packages: [ packages.pyserial ]);
in
writeShellApplication {
  name = "volume-knob";
  text = ''
    exec ${python}/bin/python ${./volume-knob.py} \
      /dev/volume-knob ${wireplumber}/bin/wpctl ${playerctl}/bin/playerctl
  '';
}
