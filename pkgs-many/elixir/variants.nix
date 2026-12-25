{
  v1_17 = {
    version = "1.17.3";
    # Elixir 1.17 (Compatible with OTP 25-27)
    src-hash = "sha256-YRbBTV5h7DASQM6+rL+elxJaTUXNkHHmXguVjV6/OJA=";
    minimumOTPVersion = "25";
    # The default erlang (v27) is actually OTP 29, which is incompatible.
    # Pin to erlang v26 (OTP 26) which is within the supported range.
    erlangVariant = "v26";
  };

  v1_18 = {
    version = "1.18.6";
    # Elixir 1.18+ requires OTP 27+
    src-hash = "sha256-b9FlWeJSZkRkSqATyHcwZvQyj6+bbnfqaGHLu7qBYIg=";
    minimumOTPVersion = "27";
    # The default erlang (v27) is actually OTP 29, which is incompatible.
    # Pin to erlang v28 (OTP 28) which satisfies the OTP 27+ requirement.
    erlangVariant = "v28";
  };
  v1_19 = {
    version = "1.19.7";
    src-hash = "sha256-qPoIKe2rX7oTlN8YstuIRTK+MgaX4vW9jN94vZr0F7M=";
    minimumOTPVersion = "27";
    erlangVariant = "v28";
  };
  v1_20 = {
    version = "1.20.5";
    src-hash = "sha256-PZny4SlBiACBfg5aPOSBLDRTejLVDjdXgYnpDHnecGI=";
    minimumOTPVersion = "27";
    erlangVariant = "v28";
  };
}
