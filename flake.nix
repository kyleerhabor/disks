{
  outputs = { self }: {
    overlays.default = final: prev: {
      disks = final.callPackage ./nix/packages/disks.nix {};
    };
  };
}
