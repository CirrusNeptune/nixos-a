pkgs: with pkgs; {
  mowbark-rf = callPackage ./mowbark-rf {};
  #proton-mowbark = callPackage ./proton-mowbark {};
  lore = callPackage ./lore.nix {};
  zwave-js-ui = callPackage ./zwave-js-ui {};
}
