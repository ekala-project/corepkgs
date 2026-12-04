# Assertion checking for ekaos
# Allows modules to define assertions that are checked at evaluation time
{
  lib,
  ...
}:

with lib;

{
  options = {
    assertions = mkOption {
      type = types.listOf types.unspecified;
      default = [ ];
      description = ''
        List of assertions to check at evaluation time.
        Each assertion should be an attribute set with:
        - assertion: a boolean expression
        - message: error message to show if assertion fails
      '';
      example = literalExpression ''
        [
          {
            assertion = config.services.foo.enable -> config.services.bar.enable;
            message = "Service foo requires service bar to be enabled";
          }
        ]
      '';
    };

    warnings = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = ''
        List of warnings to display during evaluation.
        Warnings do not cause evaluation to fail.
      '';
      example = literalExpression ''
        [
          "The foo option is deprecated, please use bar instead"
        ]
      '';
    };
  };

  # Enforced by system.build.toplevel (system/toplevel.nix), which
  # throws on failed assertions and prints warnings when evaluated.
}
