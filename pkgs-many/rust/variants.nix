{
  v1_91 = {
    version = "1.91.1";
    rustcVersion = "1.91.1";
    rustcSha256 = "sha256-ONziBdOfYVcSYfBEQjehzp7+y5cOdg2OxNlXr1tEVyM=";
    selectRustPackage = pkgs: pkgs.rust.v1_91;
    bootstrapVersion = "1.91.1";
    bootstrapHashes = {
      i686-unknown-linux-gnu = "b596ac56c67cf893e58ecf3263e59ac10157e9f50047e8d3d84faf288273ea47";
      x86_64-unknown-linux-gnu = "1c955c040dd087e4751d15588ddec288b4208bea16f8ec5046c164877e55fff7";
      x86_64-unknown-linux-musl = "e690ea46a73b11268c0487a4bca440142d69de7c0ca062fcdf2b99ad0e42e8e5";
      arm-unknown-linux-gnueabihf = "4899619845a875b2e51825943fad66cf42dced0e1f66470222ff0653776bd59e";
      armv7-unknown-linux-gnueabihf = "c51a61f304c0019c57169b964ec26f7a7ff7dcefaf42b973237f96fb457b25c8";
      aarch64-unknown-linux-gnu = "50213385f288b8760b2efd54ac066ef9a76475e778cbe3b0fcbd3f898fc00674";
      aarch64-unknown-linux-musl = "d374258cd00b4069e44266ab58b321208187511606236ebcc791a5a2d86554e1";
      aarch64-apple-darwin = "f6727c9ab64a5b2a15623f29a023faf0c6a6aeb1347d102b88d595e5c1d9beae";
      powerpc64-unknown-linux-gnu = "94d86d13af288c4a06c8ea8b563e3889d55cc6064a06defd3b612eeeda902b93";
      powerpc64le-unknown-linux-gnu = "355f8043cd506fa718892eeedeebc9d6cc3de1a7757fdb8385c7bdc4cbc853ac";
      powerpc64le-unknown-linux-musl = "c17d51f54c00a371fbab80519b454a901a4b36b9f5a3a692e8816480d8f87067";
      riscv64gc-unknown-linux-gnu = "08230d9c59105270b2e06c5e87078a2a478efcacef8a88aedcccca9f317fa492";
      s390x-unknown-linux-gnu = "fb87330d72636d30f0a9b4b640f994186fc3ad0c0f3c89b2e0f7f31cfd7885f6";
      loongarch64-unknown-linux-gnu = "be6f676ae2ad80d4242798429915f708e3ecae7c895936c5fee172a4f7f2eec8";
      loongarch64-unknown-linux-musl = "7b071bc98d1e42dd802cc5b5bb83a9467d02ad6621231363519c869d322dcd5f";
      x86_64-unknown-freebsd = "9e231fa573b6bb99654a689687aede2014d4c21ac3c8422534c990c859632f50";
    };
  };

  v1_92 = {
    version = "1.92.0";
    rustcVersion = "1.92.0";
    rustcSha256 = "sha256-ng0sp1x+J1/cdYJVv0sDr7PWXRVDYCdGkHyTO2kBw7g=";
    rustcPatches = [ ./patches/core-os-allow-missing-docs.patch ];
    selectRustPackage = pkgs: pkgs.rust.v1_92;
    bootstrapVersion = "1.92.0";
    bootstrapHashes = {
      i686-unknown-linux-gnu = "0028378e76fc10255677a5398886664f619c15757f3e830d7464f3c716bc3f7e";
      x86_64-unknown-linux-gnu = "6e5efd6c25953b2732d4e6b1842512536650c68cf72a8b99a0fc566012dd6ca5";
      x86_64-unknown-linux-musl = "1a257be51efac7bea14d5566e521777b85c473ee42524a38abb181c6443c38e4";
      arm-unknown-linux-gnueabihf = "e8d400cc169f858915f8c5bd23070d5b7f63ca8b1d14a5ef53423d952e33a794";
      armv7-unknown-linux-gnueabihf = "1c0f84532a91f3ce7223613565f15f8992a8e09859d699c163a7782d15d6beef";
      aarch64-unknown-linux-gnu = "c812028423c3d7dd7ba99f66101e9e1aa3f66eab44a1285f41c363825d49dca4";
      aarch64-unknown-linux-musl = "ad412daf7b31aadbeb12f836ed14983f5d1d0717bd444e305f94ee68ea822fcd";
      aarch64-apple-darwin = "235a6cca2dd4881130a9ae61ad1149bbf28bba184dd4621700f0c98c97457716";
      powerpc64-unknown-linux-gnu = "189dd8a254202d32066f123b42497b88f809a11680842e67c68e48a4200b6caf";
      powerpc64le-unknown-linux-gnu = "e2fe00a3c91f21c52947ebf96b4da016c9def5ccfedd1c335f30746db58bbf35";
      powerpc64le-unknown-linux-musl = "4655468ef2ccc3d6eaf55015054970ab4a8fb79d853add830c9e4016551b7101";
      riscv64gc-unknown-linux-gnu = "c2d1b80d3c69edcca5c0d2b2042fad43fdb06fa614a8cd09063c1c259dca8a7e";
      s390x-unknown-linux-gnu = "1ca05b6bd892c358ae0a12acbb605560529d80633abebb43ec004142205d7bd2";
      loongarch64-unknown-linux-gnu = "2f9a85ff1816d6e28a96c1f5b9c9c5d9fe710a20a36f172c41bc289cc780956e";
      loongarch64-unknown-linux-musl = "4fe07780b1ac08baee71de2ddbd275ba14cc082df54ea5a95055514130152546";
      x86_64-unknown-freebsd = "f32b7d8d5ad5c186fa496dd0b7202899f89e93870940e41c37e576f324494189";
    };
  };

  v1_93 = {
    version = "1.93.1";
    rustcVersion = "1.93.1";
    rustcSha256 = "sha256-TCMKRLPZyfPO+VCUNxn4OABY0nyR/aXjapqUfvAT4B8=";
    rustcPatches = [ ./patches/core-os-allow-missing-docs.patch ];
    selectRustPackage = pkgs: pkgs.rust.v1_93;
    bootstrapVersion = "1.93.1";
    bootstrapHashes = {
      i686-unknown-linux-gnu = "ef2a03ba7b314c32c464f7d1f51053808b270fa46e0334c3962751e63c5a607a";
      x86_64-unknown-linux-gnu = "fa99eb4e823fdeb8ee25e486c7973b4803013ac68c64e8f74880da788db9739c";
      x86_64-unknown-linux-musl = "5a6c766ce05ad7229aadbb365bad2c9c809c9e378706f123c156821fe6ab2711";
      arm-unknown-linux-gnueabihf = "a33bb432cf0ff752a628be3d73670ae053be8675f39414af1f17ada62257449a";
      armv7-unknown-linux-gnueabihf = "0177f471c457b0a29ff81bf99d1078b676d652e6a7ebb31dfbeceb63a274e38c";
      aarch64-unknown-linux-gnu = "bbe822f0aae2c1d31fa950a78446d4749e07ed67e974f87bf0c69146df2a9d9c";
      aarch64-unknown-linux-musl = "859d2e973ba1b0106aaeb5df7db72673cb82b9de417339e28ae9b5074756db5b";
      aarch64-apple-darwin = "6bafa3b5367019c576751741295e06717f8f28c9d0e6631dcb9496cd142a386a";
      powerpc64-unknown-linux-gnu = "1b7869988be45153d86703c9ef4c970053b251745ac1571831dcd5f52d512cbf";
      powerpc64le-unknown-linux-gnu = "59dfda4a3ba76113406ce80c802161ec669da49d5b7c0214abc5b99bff633e39";
      powerpc64le-unknown-linux-musl = "2164eec8312e07d5e696cd46c10b5e3bcee06418d9aec47135d81bda2fa0198d";
      riscv64gc-unknown-linux-gnu = "4c2e2697c4911d32bf16dc7361f4205a08aeb557a3843403de1c554cd09ae601";
      s390x-unknown-linux-gnu = "1fafb56fb2d006561d8683c3943d355090bd4350b6692c7643d6f69fee301fd0";
      loongarch64-unknown-linux-gnu = "b0ceb4393dddd0eb3567c4fc7aa4d8b46c21bdb7558289223ffd7336cbaac130";
      loongarch64-unknown-linux-musl = "234fc65d9ae378ce2f55d273cc71841d09d38d6a4c41d873468ed017230d17df";
      x86_64-unknown-freebsd = "61c78738716543c1e217c813bab3ac58d0524afbaeb5fbd40dfdcd3f2c3992a2";
    };
  };

  v1_94 = {
    version = "1.94.1";
    rustcVersion = "1.94.1";
    rustcSha256 = "sha256-TBQqYl8S4833FsaK4Z9PYNmK0UgmJ7CFebFYOOla1RQ=";
    rustcPatches = [ ./patches/core-os-allow-missing-docs.patch ];
    selectRustPackage = pkgs: pkgs.rust.v1_94;
    bootstrapVersion = "1.94.1";
    bootstrapHashes = {
      i686-unknown-linux-gnu = "b458db6cf8366fa9f830bf05b15e3866fbb2b7e0a1921b91fd52aff9accfb405";
      x86_64-unknown-linux-gnu = "ea7866c5cab0d8c99e7416bcc5f9ecf0e122d396b85c7e7dee5669f10ee80194";
      x86_64-unknown-linux-musl = "5568d1b7992dcb0cabc9936476a0569ff314a3f1322886b4f414eb2d07b0ffd6";
      arm-unknown-linux-gnueabihf = "0b5d43c00ef1a72352f7b08937018ab52f624047f1403e0d2c4d7c67456eff16";
      armv7-unknown-linux-gnueabihf = "31b7deb5f38a504e21865a8bd98ff546884e66910ee11ed55e51a976ac7a645a";
      aarch64-unknown-linux-gnu = "99dba6decb780158b2b94f0054ec15c8cd4a04a497c84349fb86fb7a70722c78";
      aarch64-unknown-linux-musl = "caa1d50676518532cc9b4c4c491f219edbdcb9ebf9e6624432b5b43b87d8cc0a";
      aarch64-apple-darwin = "630349bd157632ff65aafd1b5753e6a09153278cdac8196e8678b40b30cf1ecb";
      powerpc64-unknown-linux-gnu = "ef5ece383b3b0c2e3b020b95420020b247d73e6885cc9d8b328456b84cfcb6e6";
      powerpc64le-unknown-linux-gnu = "e4375d9081ce229786849ac4cd1be56e3a4ff117371d557ebcdb832c5ec20a4e";
      powerpc64le-unknown-linux-musl = "80fc13d8a78427a7065208a8aac17f542a173efd73c217be11b75de83c2f661f";
      riscv64gc-unknown-linux-gnu = "58038bca429819cc4cd52b9c364983c2e8a4c1dade8beaa0e4edd767e952ebf8";
      s390x-unknown-linux-gnu = "9b1043df30e406bf87cd73be5e5472f0353313ea081bd2ab1feb3b3d45f03e76";
      loongarch64-unknown-linux-gnu = "462881b156c5bd838943c6074649ad296dc87162753010fd328c2b698655b6ec";
      loongarch64-unknown-linux-musl = "5100cd191031a9549b2689b774306e5f37902dcc259a99b9e2de502720c52c0c";
      x86_64-unknown-freebsd = "68b687b408a4b443faeb2c81e2cb1c51f8f738da30ce04b0584db81068d77229";
    };
  };

  v1_95 = {
    version = "1.95.0";
    rustcVersion = "1.95.0";
    rustcSha256 = "sha256-6puCqD5GlnU3w1ac6db6FoEcBDqW5lE3bDSecCQcpRU=";
    selectRustPackage = pkgs: pkgs.rust.v1_95;
    bootstrapVersion = "1.95.0";
    bootstrapHashes = {
      i686-unknown-linux-gnu = "3ef2320bdfa9b69b19c6ca42f950b6bfb9d2af3b925b0c43a6bfecc4d355a66e";
      x86_64-unknown-linux-gnu = "a47ac940abd12399d59ad15c877e7113fa35f2b9ec7e6a8a045d4fd8b9741dea";
      x86_64-unknown-linux-musl = "059086762ac6f4ebe15b5b10e629e4e33e96b372765e65741251f75c4fdfb4e0";
      arm-unknown-linux-gnueabihf = "7d742098e8bb0d10415775634eed83240ae88c1bae6bc73b470ccf0be4629b4c";
      armv7-unknown-linux-gnueabihf = "23a201e72c082c285e957a32b40e1c30805b15d344b84b984be3659e9aefadf6";
      aarch64-unknown-linux-gnu = "3b9385d3144ac57616befa0ccbac524f857ba1b4ab074226e73a24d43568a98e";
      aarch64-unknown-linux-musl = "ad35bcc6928ccb4fd8a12fe19ce88c8fb6e6e3690578a0cb4e0839008017484f";
      aarch64-apple-darwin = "ec23ad2e0e15a7397d2c3c232356149cc871b7df7f47e25c2acb1070157f5398";
      powerpc64-unknown-linux-gnu = "6d89e3739cfb7b3a05880734513361d5860492385217dcd166d033f3e974e823";
      powerpc64le-unknown-linux-gnu = "29e3430f38406c926ee24ff911357dba0c46ff1d3ea59e91625b03677bd51b30";
      powerpc64le-unknown-linux-musl = "b8856b651d64f4f4a2e2ee009366d99ea6135bdf88d15cf2134fc9e166745030";
      riscv64gc-unknown-linux-gnu = "8b527cb1a09f53f83aa3420b4e763c9ea64a54d89e6d7242da35c8aeaa325593";
      s390x-unknown-linux-gnu = "e9598bdd3bc1438d965208ef5186f0dd671826cddd4bcbb20e22a3cec14c111d";
      loongarch64-unknown-linux-gnu = "18038ce7a910930c6742cc76e06fdd4b21b879466a3e67d63a0b6cae955bb4dc";
      loongarch64-unknown-linux-musl = "eef910858c7e833b13c9cb32e79e59d89434999bc2a7d0b6447ab4046eb40461";
      x86_64-unknown-freebsd = "0ffb7aa1999ea12363bbfaea500e152565bb4918ad5a73e9713be40510d75e49";
    };
  };

  v1_96 = {
    version = "1.96.1";
    rustcVersion = "1.96.1";
    rustcSha256 = "sha256-0Km1GYxBhoU4rhKvKAZBY1UdBtzOqxHvCxvJqm6Yt6c=";
    selectRustPackage = pkgs: pkgs.rust.v1_96;
    bootstrapVersion = "1.96.1";
    bootstrapHashes = {
      i686-unknown-linux-gnu = "9a3ef03fa419d662fbaf9b152a81db96379781771e6853ca06e31215fb177449";
      x86_64-unknown-linux-gnu = "b177534946e6e5422d8a75398b39625c08eabad675c08bd3d6565d3ba90c8450";
      x86_64-unknown-linux-musl = "12404d68457d3344877fbba3fde2c68743cd200fc70475451568e18076cc2a3d";
      arm-unknown-linux-gnueabihf = "c0c4b52bf5614dfcf6b9e94876f97509c71831fc09b8f0f0e228e13ce896ea92";
      armv7-unknown-linux-gnueabihf = "59320d46850c750b0a0d3e49939c00c3eed9917fab9a633300fb4d04bd8cfebc";
      aarch64-unknown-linux-gnu = "212cebf45b0669b2176eb08ffa17c90b07f9de2689d6aae3604d78699fa4f5c2";
      aarch64-unknown-linux-musl = "9e936f24cfd76db8a45ab352919336978531c0fb4eab7a7bdecc76b9562fcbdb";
      aarch64-apple-darwin = "c080e506af9cba3ca9472c17d989c2d8d5bcfc818eb5e196c77beee982788b50";
      powerpc64-unknown-linux-gnu = "7133e2e1ccf0eb66c4feeca8a2bbf21ad3223904a3459b3f228ff7c8dfc76871";
      powerpc64le-unknown-linux-gnu = "4cde26acb968f98fdb2f7f52e7f78b75a24afdea38abed7217e1cd02c6acbe06";
      powerpc64le-unknown-linux-musl = "d20d271134a11b3ba74c1c54fb926ea09f1c629321dcf53fb5d510f1ac1125a6";
      riscv64gc-unknown-linux-gnu = "b4c54315491239d2a4816535cea22a57ad1021e2529812ccfc938e64c53da276";
      s390x-unknown-linux-gnu = "17cb4a74048429dc03be326f976b35500c96290af248ed212071bafb4e366762";
      loongarch64-unknown-linux-gnu = "7f646ab7f798e7258db25286cbaed4fb54cae90afe44efebc7ff6c6120e4d3d9";
      loongarch64-unknown-linux-musl = "fd8e5e02e5c4bf879a54a31ebc4c24bbd2feb353a54b4e690e1cd04a97c60354";
      x86_64-unknown-freebsd = "8f5f247b7195a8925c092949c4eea96a6228d67e643dc10d97b1ed7c17e4c433";
    };
  };

  v1_97 = {
    version = "1.97.1";
    rustcVersion = "1.97.1";
    rustcSha256 = "sha256-YiwrQpxTy/3A3TpR0DVU6RzWPr7BkSwfVwlkDN/vGp0=";
    selectRustPackage = pkgs: pkgs.rust.v1_97;
    bootstrapVersion = "1.97.1";
    bootstrapHashes = {
      i686-unknown-linux-gnu = "914c2702deada0b9cf1d64bb3495d76e55cb3eba07d508472dde8b55a93e3759";
      x86_64-unknown-linux-gnu = "b4cdbc7cc6b0ee0a2666b1872769fdb2ad8393b28b63952f6493b4b400e4832b";
      x86_64-unknown-linux-musl = "40dbea28193cf2b488cf3e4a89274ccfb60efa50883f19917a382f84fd05bdc4";
      arm-unknown-linux-gnueabihf = "ba62fe07ad85b507907705a14adc1e8bc258de5f6177ba41d77bbff9f469a4ce";
      armv7-unknown-linux-gnueabihf = "e89c5e33aaddc6ef56857000c9117875c2997e9a1a500bd7b16277c9874b002f";
      aarch64-unknown-linux-gnu = "2f2496c70bd336a66a4c8baf2d303ba161f3552f192444c3639ba903c7c1e2c5";
      aarch64-unknown-linux-musl = "c5f45b5c6eb7f8fdb277c54c08402b7c931516740fbd4eccc26ba148f7cd5d57";
      aarch64-apple-darwin = "cbd14c36f039f6f11f38148a6295d8234d18ddf20bea53031c86f119423a8b26";
      powerpc64-unknown-linux-gnu = "2b507d5eb9b5c4c041b50e93e069db56d094f02e6df103dc74c016155141bfae";
      powerpc64le-unknown-linux-gnu = "ff524eef5a59d801df09ccad5cdaf9ea1f0a07d75cbed2a7e9f013a9eb76a3c1";
      powerpc64le-unknown-linux-musl = "15630f33fbea2dd9661f8482b6c612da271549aba40401444aaa53650e646b9b";
      riscv64gc-unknown-linux-gnu = "59bec35d8febb2ab918fa41cffbaa5b07146a63bdc33f029ff756d70a3151ece";
      s390x-unknown-linux-gnu = "808268af9e880d41b8cb32b242e38c9bd3ea7aba6409b02fbffa0fbc5370c538";
      loongarch64-unknown-linux-gnu = "d5a925962854730ae7641420d8337af93988ea4ff47b503a856ec53776c87841";
      loongarch64-unknown-linux-musl = "3fb653299d228e3e0726afb179b07dd10a51a2ecc3cdfcd740011b1d8420ca97";
      x86_64-unknown-freebsd = "77866a4c449bcccb40e9d6712bf3eb899d29018ed8e841fd9d8d59370751f152";
    };
  };

  v1_98 = {
    version = "1.98.1";
    rustcVersion = "1.98.1";
    rustcSha256 = "sha256-3J+LkXsyRE1sesQ8wbQJAT06mmMzOLtgwUza4dFe5lo=";
    selectRustPackage = pkgs: pkgs.rust.v1_98;
    bootstrapVersion = "1.98.1";
    bootstrapHashes = {
      i686-unknown-linux-gnu = "22b82030ccbcb5c77f8740b06cb03a880ca9779e1b1ed9674eabb7b99eae55fc";
      x86_64-unknown-linux-gnu = "24ba1338a2d35c5a3247936546429e163fa674d726102af18bdf624582c57aea";
      x86_64-unknown-linux-musl = "4178195a7f39f2eeec01cc90d579707787a73c0f42d2bf943f78b8dbbac69c04";
      arm-unknown-linux-gnueabihf = "c00bcf4ffe13e48f9fb89e5d643a58af1231baad6d189d1df5ca7b8d2ac71724";
      armv7-unknown-linux-gnueabihf = "50fcf1a6832d0709edec54b022453902ff88cfe4d0532826b42a51913b1462df";
      aarch64-unknown-linux-gnu = "f00ba576645cef658e1deed96fab8f707958e9d58808b16343448b5d1c4f7407";
      aarch64-unknown-linux-musl = "d134f371064241e21ad9dba15887b9ba805410948e05b93284d05a68b943950d";
      aarch64-apple-darwin = "cfc171d8120d401b10a1028c52646dd8e00e3e66852f949061ce087845f55afd";
      powerpc64-unknown-linux-gnu = "a261153ab51f3d1dacde9455f7180110a73c7a956713d19b375a66750928db0b";
      powerpc64le-unknown-linux-gnu = "8fe46e66f8e28d6ba6d40dcb127a0bd0454b7a1fb6a6bf43b97f55cb64e18897";
      powerpc64le-unknown-linux-musl = "fa49cfe9c5fb146901c35ce8652b59f673fa5158a8be3d72dc5cec0ccd4f6928";
      riscv64gc-unknown-linux-gnu = "df44f22fa550f0df5cd32230bd0712e7ce4a9ac9d77f02a33ac105317e0689c4";
      s390x-unknown-linux-gnu = "07a2d8eecad17d2015c7eaa7972ec4e1ada617195bbbb5f6cf8f36b29e5dadd0";
      loongarch64-unknown-linux-gnu = "16c60c1e0612acc52618f9ae7d44486554d63ef9649a3a0516c75e100870dab9";
      loongarch64-unknown-linux-musl = "dd9bfa7281725faf5c95f6be30470f499efcbf81cb0b8b71e7305150291095d0";
      x86_64-unknown-freebsd = "a89cdfd2c7099a5d25c2d398b00fe8cbf641b156b5af75ea572db3f0142b27dd";
    };
  };

  v1_99 = {
    version = "1.99.1";
    rustcVersion = "1.99.1";
    rustcSha256 = "sha256-21a7xk20kc7aa3iigRptEhxjkziQb9lE9yAonL0CJFw=";
    selectRustPackage = pkgs: pkgs.rust.v1_99;
    bootstrapVersion = "1.99.1";
    bootstrapHashes = {
      i686-unknown-linux-gnu = "4ec7d2dece30bbf56c2423c24b87c50dd556fd08e3c803c6c300bcb3343bc42c";
      x86_64-unknown-linux-gnu = "aded4e6c1d580415e7b594a3080d8e23e9cbe06f159f97e300aa6875211f71bf";
      x86_64-unknown-linux-musl = "553f0b4f8789da1552514e99a23d5733e2afb62059c56b8965c8e4b03e6f70a3";
      arm-unknown-linux-gnueabihf = "3ae3d8424847bfa7376b83a576f223e55028cb16f9c8e8b3e20b00450b5c6f9e";
      armv7-unknown-linux-gnueabihf = "60e6c555137de78d29ddfc1cc8a879f418da462ab28ce97701b93a581b1a5ab0";
      aarch64-unknown-linux-gnu = "703b190f0d723ae68985797f3bb5f62f01b1723f138464c6f30f32b766eb0abf";
      aarch64-unknown-linux-musl = "83dc2ff5a720b3d7665dde0524b9d8d5cabb893b8c52ca3485d28702741ec384";
      aarch64-apple-darwin = "b73b6a78c4e7171a8fe1b4bee5342273605c5c9a9a4997554c15bb3ce2753b6a";
      powerpc64-unknown-linux-gnu = "3b37ee1866ff6657139d77c0046c2071299e698487da29ab11ded59989b81c67";
      powerpc64le-unknown-linux-gnu = "efed6b2c054100a8fe3d333e4f09941fb2d72daf2d4d6a73baa11be9e355f032";
      powerpc64le-unknown-linux-musl = "3ff2a27b4b7ee1ae0e75450f4e446cd4b27685b2e229a82bee633f3df28dd41c";
      riscv64gc-unknown-linux-gnu = "b66f5a0ce75cab10fa38b6f1ec989d0b2f4310da5efd24f3dd2573e6fae2dfd3";
      s390x-unknown-linux-gnu = "6998cd09229d60468ee2002d3c3bb0db4084e1a6582ef551b3322b520bc3127d";
      loongarch64-unknown-linux-gnu = "cb387b33f097fe9e2c64dd1d3a18200dc36910124eb2aa121b8e406344fb972d";
      loongarch64-unknown-linux-musl = "72ff7e74b93cb78ecb4109dbded6cc50d1a22d8a2c89d6b7ca74e33878b2a5f9";
      x86_64-unknown-freebsd = "ae86ea93813f33003fc329b404bcd9343502621a7a6a0a6f758bfcd16a1f5d87";
    };
  };

  v1_100 = {
    version = "1.100.1";
    rustcVersion = "1.100.1";
    rustcSha256 = "sha256-Z6blGbF3tfYss2haIAUn/A/Ghd9AozyiAX8Uuv1r9xA=";
    selectRustPackage = pkgs: pkgs.rust.v1_100;
    bootstrapVersion = "1.100.1";
    bootstrapHashes = {
      i686-unknown-linux-gnu = "1b27023e907f08ffb6730f2628141afd433322dd53c52f2f2fddfc5681f04e4f";
      x86_64-unknown-linux-gnu = "0b9af2dbe8d25733adcaac2da452fbe3e43cf4300255102d20d4d1c2e386935d";
      x86_64-unknown-linux-musl = "6eaa7d05e600627ee1e8aadb219cd5ce05340a20ad2b94ebf0b2a8f6a92e6090";
      arm-unknown-linux-gnueabihf = "ea548e10c11b5086b65f496c8875d2b29fb6265b3ce468be5c3cd2c7f56f852a";
      armv7-unknown-linux-gnueabihf = "52c9e9c91d055f386cff27fb86880d0954afbc8144d1ab051207dadfbd8b875c";
      aarch64-unknown-linux-gnu = "f86f656ac30e656a306e3af48b8333fe9e9616454301714358c05a91dfd2754e";
      aarch64-unknown-linux-musl = "7eb70befcbc1d16043f2739980fd11e7f374283f3040e151bbfdb7d8e3ce1091";
      aarch64-apple-darwin = "260b1c6e421cfb932227fad97cf3a0556c8ab85517aa1ac574e7489487c238f9";
      powerpc64-unknown-linux-gnu = "29ea8eb1cee305262972d43bd9b1b5a7220e9ae118a49fad9c07a60d9af7fa2f";
      powerpc64le-unknown-linux-gnu = "3622e07b266351bb7116146d5939473d2cddb04dbc25c25a63798cf841df9139";
      powerpc64le-unknown-linux-musl = "945c8585c405d2d0d1b4c75bdb8724a3fd8db00dfe1a6edfd7965d4d81f68171";
      riscv64gc-unknown-linux-gnu = "2cd24bfa2d1c5b7f608576131c343bcffa7abce1831d8ce426076501f3df62f1";
      s390x-unknown-linux-gnu = "0c2ac944ff8522eb14dd80cd63432d59d38b8227b8879315dd35d9882b685549";
      loongarch64-unknown-linux-gnu = "65905768192e74d8713e3e600a6899e904a4e76b5a5065f8239480e32672fb46";
      loongarch64-unknown-linux-musl = "7c8e0099347440275fe5ef290212be8815cfaaf706379bbd1aba0ca4e1323215";
      x86_64-unknown-freebsd = "64b4de8f44117ec23a15bb1760d4e50d6cb26dbe4d99d61d3315a268e8da8718";
    };
  };

  v1_101 = {
    version = "1.101.0";
    rustcVersion = "1.101.0";
    rustcSha256 = "sha256-g9pKW/4vTnmC4Dz3uoAwBqbn0oihx7bYqY68sutaDt8=";
    selectRustPackage = pkgs: pkgs.rust.v1_101;
    bootstrapVersion = "1.101.0";
    bootstrapHashes = {
      i686-unknown-linux-gnu = "7dcf69753647872a5f50cf081f95d6b7c4881824bab8a35d4cf78f892977406b";
      x86_64-unknown-linux-gnu = "1b475e3379079ae73240afe6dac0bef2c2319a8d999cd5a8f7eea708b59168fd";
      x86_64-unknown-linux-musl = "f3889f6e1df55553e80811b6fafbc46f0d6ef60be637aca0ba787b63199353d4";
      arm-unknown-linux-gnueabihf = "abd804cb80fa6a0f60e21c92ab13dce29cfb75259e85734ceddbe4627ec45a7d";
      armv7-unknown-linux-gnueabihf = "17a8890beaf1168b48b8c64d6957d93723cfe7ed434a6f80649bc8842efa0be4";
      aarch64-unknown-linux-gnu = "d0f91aacd377d8f16d4b8eb6bb22e82bba763ac55764bcce113c94c10704e4f7";
      aarch64-unknown-linux-musl = "22533e9584814eb24338a04460ed158b228492e0c805e6b2a5103ca444341353";
      aarch64-apple-darwin = "14542a187258f8635fb61a0b37efed2df5b02026fe1fa09f35be7e2187c694b4";
      powerpc64-unknown-linux-gnu = "59e7f537be1d76fd6e159969490dcef8b8f4c3e290d11ed9438b23c2375e8679";
      powerpc64le-unknown-linux-gnu = "2e3436acb6933d9c0118f4a481da21f5dc16d36c9f470e9ea589ee8497357247";
      powerpc64le-unknown-linux-musl = "3d9e944b00aa51061c7b57c39b08c23fc1dd993e1c5371e4a3d0ed8706a8cbe9";
      riscv64gc-unknown-linux-gnu = "9099d93e2fb6d7f75e5291da1fce517642a3758f4031006e680d0f99566843e7";
      s390x-unknown-linux-gnu = "0afa10c091a5435b088313ae4c228862d46971121a4e6c9b3018c011871144ad";
      loongarch64-unknown-linux-gnu = "74b77efbf6a48fa0f27eabb1dca6d8bebe20b019bd8ac7bc6863cbec69cd6c92";
      loongarch64-unknown-linux-musl = "198a336b7ddf7c3d5fbc56be350886f926e18bc0e4212785f74658f7eecb3045";
      x86_64-unknown-freebsd = "9bae5c0ca18e5d5c8e830e17baa646d0d3fefd6a4773a53096d526a29ee5a50d";
    };
  };
}
