# Generic builder for tcl packages/applications, generally based on mk-python-derivation.nix
{
  tcl,
  lib,
  makeWrapper,
  runCommand,
  writeScript,
}:

{
  buildInputs ? [ ],
  nativeBuildInputs ? [ ],
  propagatedBuildInputs ? [ ],
  checkInputs ? [ ],
  nativeCheckInputs ? [ ],

  # true if we should skip the configuration phase altogether
  dontConfigure ? false,

  # Extra flags passed to configure step
  configureFlags ? [ ],

  # Whether or not we should add common Tcl-related configure flags
  addTclConfigureFlags ? true,

  meta ? { },
  passthru ? { },
  # Release builds never run the test suite; passthru.tests.build does (when
  # the package defines a check). An explicit `doCheck` gates that test.
  doCheck ? true,
  ...
}@attrs:

let
  inherit (tcl) stdenv;
  inherit (lib) getBin optionalAttrs;

  defaultTclPkgConfigureFlags = [
    "--with-tcl=${tcl}/lib"
    "--with-tclinclude=${tcl}/include"
    "--exec-prefix=${placeholder "out"}"
  ];

  hasTests =
    attrs ? checkPhase || attrs ? installCheckPhase || checkInputs != [ ] || nativeCheckInputs != [ ];

  self = (
    stdenv.mkDerivation (
      finalAttrs:
      (removeAttrs attrs [
        "addTclConfigureFlags"
        "checkPhase"
        "checkInputs"
        "nativeCheckInputs"
        "doCheck"
      ])
      // {

        buildInputs = buildInputs ++ [ tcl.tclPackageHook ];
        nativeBuildInputs = nativeBuildInputs ++ [
          makeWrapper
          tcl
        ];
        propagatedBuildInputs = propagatedBuildInputs ++ [ tcl ];

        TCLSH = "${getBin tcl}/bin/tclsh";

        # Tests run after install, at which point we've done all TCLLIBPATH
        # setup. Only passthru.tests.build enables them.
        doInstallCheck = false;

        passthru = passthru // {
          tests =
            lib.optionalAttrs (!stdenv.isCross && doCheck && hasTests) {
              build = finalAttrs.finalPackage.overrideAttrs { doInstallCheck = true; };
            }
            // passthru.tests or { };
        };
        installCheckInputs = checkInputs ++ (attrs.installCheckInputs or [ ]);
        nativeInstallCheckInputs = nativeCheckInputs ++ (attrs.nativeInstallCheckInputs or [ ]);

        # Add typical values expected by TEA for configureFlags
        configureFlags =
          if (!dontConfigure && addTclConfigureFlags) then
            (configureFlags ++ defaultTclPkgConfigureFlags)
          else
            configureFlags;

        meta = {
          platforms = tcl.meta.platforms;
        }
        // meta;

        ${if (attrs ? checkPhase) then "installCheckPhase" else null} = attrs.checkPhase;
      }
    )
  );

in
lib.extendDerivation true (removeAttrs passthru [ "tests" ]) self
