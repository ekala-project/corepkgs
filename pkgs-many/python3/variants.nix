{
  v3_10 = {
    version = "3.10.22";
    src-hash = "sha256-xh/psaGn7CoLA4jmZBh8N4pTJaieNgbSIKv1vfzLJUM=";
  };

  v3_11 = {
    version = "3.11.18";
    src-hash = "sha256-kSDgplOGj242mNNs3ZnlpYkD7JRp5EjyHZj3sW2PopA=";
  };

  v3_12 = {
    version = "3.12.16";
    src-hash = "sha256-tXlpFdxF/3Rc+06ZCn58k9b1RjKKECzjFEjWnrw3V1w=";
  };

  v3_13 = {
    version = "3.13.18";
    src-hash = "sha256-q7AQLm1K4CdQm8uCMn2d2FUVtEo7qK1TjPxemEcCn2g=";
  };

  v3_14 = {
    version = "3.14.11";
    src-hash = "sha256-cAtlRMOdq1jc3i2TWOd6NAiZWqG/n6brURBUMv5OYzU=";
  };

  v3_15 = {
    version = "3.15.3";
    src-hash = "sha256-VmYvmqQQ4Ed5d7IdzaX4GITl4Ag8kV5yWdL0zN5Psag=";
  };

  v3_16 = {
    version = "3.16.0a1";
    suffix = "a1";
    src-hash = "sha256-3KqQKUNrcj4zQSxoyhfwEwvnMFjkejp8BJy4zfYDTuk=";
  };

  minimal = {
    withMinimalDeps = true;
    pythonAttr = "python3Minimal";
  };
}
