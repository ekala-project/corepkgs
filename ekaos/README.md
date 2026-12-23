# ekaos (boot-test subset)

EkaOS lives in [ekapkgs](https://github.com/ekala-project/ekapkgs): the
system evaluator, all service/program/home/language modules, the full test
suite, `mkDevShell` and the cross-service-manager library are maintained
there.

This directory keeps only what corepkgs needs to assert that its packages
still boot a system:

- `eval-config.nix` — module evaluator
- `modules/` — the minimal module set listed in `modules/module-list.nix`
  (kernel, initrd, stage-2, systemd, systemd-boot, GRUB, users, networking,
  getty, sshd, QEMU guest)
- `lib/` — disk image/initrd builders, bootloader installers, the Python
  test driver and the `ekaosTest` framework
- `tests/` — boot tests, exposed as `pkgs.ekaosTests`

```sh
nix-build -A ekaosTests.simple             # systemd-boot (UEFI)
nix-build -A ekaosTests.ab-boot            # systemd-boot A/B slots
nix-build -A ekaosTests.grub               # GRUB on BIOS and UEFI
nix-build -A ekaosTests.boot-process
nix-build -A ekaosTests.boot-to-multiuser  # no disk image, 9p store
```

`../services/lib` holds the service-definition library these modules are
built on.

Do not add feature modules here; add them to ekapkgs.
