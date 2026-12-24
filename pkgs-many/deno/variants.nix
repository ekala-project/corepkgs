{
  v2_6 = {
    version = "2.6.10";
    src-hash = "sha256-youaF9YERkGUwN0sg6IzV8OAyahSDbFt0psn/p4iOVY=";
    cargo-hash = "sha256-goaqxj8Y5Gqo4et4AkyZ3Uv74Q3M3V0VExUA/AMYNMI=";
    librusty-v8-version = "145.0.0";
    librusty-v8-hashes = {
      x86_64-linux = "sha256-chV1PAx40UH3Ute5k3lLrgfhih39Rm3KqE+mTna6ysE=";
      aarch64-linux = "sha256-4IivYskhUSsMLZY97+g23UtUYh4p5jk7CzhMbMyqXyY=";
      aarch64-darwin = "sha256-yHa1eydVCrfYGgrZANbzgmmf25p7ui1VMas2A7BhG6k=";
    };
    build-features = [ "__vendored_zlib_ng" ];
  };

  v2_9 = {
    version = "2.9.10";
    src-hash = "sha256-F392u4Ijv3pQxXYYc2jFufMOeV7gubERjzc+MrzkIHU=";
    cargo-hash = "sha256-qJtK4HYh7w/ffhKnz4feRPunKWG+5psotPBM9v8u7/4=";
    librusty-v8-version = "158.0.0";
    librusty-v8-hashes = {
      x86_64-linux = "sha256-uJ7ZOuMcS6ZrNmC3Nt8qJ/jpOC3O7HASbxW2tV9Wvwc=";
      aarch64-linux = "sha256-6urYAdpzhE7b9Yqg2o/5u4K+TCe0/IofQ0IHDgxO5dA=";
      aarch64-darwin = "sha256-ID6IESfaFOko9P/23lQzv9bJNRmCjunIInhoNvY7w1g=";
    };
    build-features = [ "v8" ];
  };
}
