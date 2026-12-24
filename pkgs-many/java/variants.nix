{
  v8 = {
    version = "8u514";
    build = "b01";
    # OpenJDK 8 (legacy)
    src-hash = {
      x86_64-linux = "sha256-J+2oVEgdIIBtkYswzdQXxr7U/RWILiTzWV3Irn+10JU=";
      aarch64-linux = "sha256-QeMoT2MLqNNUPn9zla5DNAa+3/kmwjznCpc3OqiTD5I=";
    };
  };

  v11 = {
    version = "11.0.33.1";
    build = "1";
    # OpenJDK 11 LTS
    src-hash = {
      x86_64-linux = "sha256-MRm23RdUPo5h/QGG+TJUFL8mAScL8e34oxS5pRxfuJ0=";
      aarch64-linux = "sha256-J1uOn0yIktbL4aIAnjkSTUb4oilEybVyLIHt0yeUdpI=";
      aarch64-darwin = "sha256-jnegtfkrJhqB1Kkey1Q/aDQl1v/ZfiVOOfhC6zKv8ZA=";
    };
  };

  v17 = {
    version = "17.0.21.1";
    build = "2";
    # OpenJDK 17 LTS
    src-hash = {
      x86_64-linux = "sha256-CwrF6rbbarrsaMmRO83bMTIeXaQRxFBz1SDZwSXm97Q=";
      aarch64-linux = "sha256-HYCPS1WOneY9i6Pq0h/8i53iBIlO/zwZ1SwUgKoXzFg=";
      aarch64-darwin = "sha256-KojMsESo+wCVe+kyRdpjV8EbVXF1EVCdFHy8xdk7IQk=";
    };
  };

  v21 = {
    version = "21.0.13.1";
    build = "2";
    # OpenJDK 21 LTS (Latest LTS)
    src-hash = {
      x86_64-linux = "sha256-u4qT+a5uemk7K3Iehdvv8mrhp3RHmFqNevzdnHz2Ii4=";
      aarch64-linux = "sha256-jHKBamswiELV7R8T5YJracVn2keE9yONfoAO+nH+VLE=";
    };
  };

  v23 = {
    version = "23.0.2";
    build = "7";
    # OpenJDK 23
    src-hash = {
      x86_64-linux = "sha256-hwrIwFxv5WPno4eKR9AjS4PAUOg2UdLEfouCLsdFEt0=";
      aarch64-linux = "sha256-+0OuEgJAKEJVnLYiOIbsFmO5D/vsSEeau8uSySyQEus=";
      aarch64-darwin = "sha256-dJmT51HwhceucTFABmqQgAB15K7t+sUKXtDFRXExxaA=";
    };
  };

  v25 = {
    version = "25.0.5.1";
    build = "2";
    # OpenJDK 25 LTS
    src-hash = {
      x86_64-linux = "sha256-dg+Rsiw+/JvRtk/5UFmCMb6CkozIB+MGkaDnoplaYsA=";
      aarch64-linux = "sha256-w3h54NCO6xuqafy7d1jNRVt7HAzqseKhNsyxcTxTCYQ=";
    };
  };

  v27 = {
    version = "27.0.1.1";
    build = "4";
    # OpenJDK 27
    src-hash = {
      x86_64-linux = "sha256-AF5X7oYJeKz+7/G+KzD3cGZP4rlB6bgDxhx2mSCG0Qc=";
      aarch64-linux = "sha256-/GmGgVFl/JUG62oBrOAJQvXJHJkxAjVasBzqPi3pc20=";
    };
  };
}
