{ cctools }:
rec {
  unwrapped-all-targets = v2_46 // {
    variant = "unwrapped-all-targets";
    unwrapped = true;
    withAllTargets = true;
  };
  v2_47 = {
    variant = "v2_47";
    implementation = "upstream";
    unwrapped = false;
    withAllTargets = false;
    version = "2.47";
    hash = "sha256-FUqyO2AHDo8nATwil38RKUJdZ9HorNbhMBDmF4EeTP8=";
  };
  v2_46 = {
    variant = "v2_46";
    implementation = "upstream";
    unwrapped = false;
    withAllTargets = false;
    version = "2.46.1";
    hash = "sha256-5t/jYBJt8l/+sgE1k7lFcqxxKhQz8h4ZxEytnkDTbNU=";
  };
  v2_44 = {
    variant = "v2_44";
    implementation = "upstream";
    unwrapped = false;
    withAllTargets = false;
    version = "2.44";
    hash = "sha256-NHM+pJXMDlDnDbTliQ3sKKxB8OFMShZeac8n+5moxMg=";
  };
  v2_38 = {
    variant = "v2_38";
    implementation = "legacy";
    unwrapped = false;
    withAllTargets = false;
    version = "2.38";
    hash = "sha256-Bw7HHPB3pqWOC5WfBaCaNQFTeMLYpR6Q866r/jBZDvg=";
  };
  darwin = {
    variant = "darwin";
    implementation = "darwin";
    unwrapped = false;
    withAllTargets = false;
    version = cctools.version;
  };
}
