{
  lib,
  stdenv,
  java,
  jre-generate-cacerts,
  maven,
  writers,
}:
let
  buildMavenPackage =
    {
      src,
      sourceRoot ? null,
      buildOffline ? false,
      # Whether the test suite is expected to pass. The dependency fetch
      # resolves test-scoped artifacts when true; the release build always
      # skips tests and passthru.tests.build runs them.
      doCheck ? true,
      prePatch ? null,
      patches ? [ ],
      postPatch ? null,
      pname,
      version,
      mvnJdk ? java,
      mvnHash ? "",
      mvnFetchExtraArgs ? { },
      mvnDepsParameters ? "",
      manualMvnArtifacts ? [ ],
      manualMvnSources ? [ ],
      mvnParameters ? "",
      ...
    }@args:

    # originally extracted from dbeaver
    # created to allow using maven packages in the same style as rust

    let
      mvnSkipTests = lib.optionalString (!doCheck) "-DskipTests";

      writeProxySettings = writers.writePython3 "write-proxy-settings" { } ./maven-proxy.py;

      fetchedMavenDeps = stdenv.mkDerivation (
        {
          pname = "maven-deps-${pname}";
          inherit
            src
            sourceRoot
            prePatch
            patches
            postPatch
            version
            ;

          nativeBuildInputs = [
            maven
          ]
          ++ args.nativeBuildInputs or [ ];

          env = mvnFetchExtraArgs.env or { } // {
            JAVA_HOME = mvnJdk;
          };

          impureEnvVars = lib.fetchers.proxyImpureEnvVars;

          buildPhase = ''

            MAVEN_EXTRA_ARGS="-B"

            # handle proxy
            if [[ -n "''${HTTP_PROXY-}" ]] || [[ -n "''${HTTPS_PROXY-}" ]] || [[ -n "''${NO_PROXY-}" ]];then
              mvnSettingsFile="$(mktemp -d)/settings.xml"
              ${writeProxySettings} $mvnSettingsFile
              MAVEN_EXTRA_ARGS="$MAVEN_EXTRA_ARGS -s=$mvnSettingsFile"
            fi

            # handle cacert by populating a trust store on the fly
            if [[ -n "''${NIX_SSL_CERT_FILE-}" ]] && [[ "''${NIX_SSL_CERT_FILE-}" != "/no-cert-file.crt" ]];then
              echo "using ''${NIX_SSL_CERT_FILE-} as trust store"
              ${jre-generate-cacerts} ${lib.getBin java}/bin/keytool $NIX_SSL_CERT_FILE

              MAVEN_EXTRA_ARGS="$MAVEN_EXTRA_ARGS -Djavax.net.ssl.trustStore=cacerts -Djavax.net.ssl.trustStorePassword=changeit"
            fi
          ''
          + lib.optionalString buildOffline ''
            mvn $MAVEN_EXTRA_ARGS de.qaware.maven:go-offline-maven-plugin:1.2.8:resolve-dependencies -Dmaven.repo.local=$out/.m2 ${mvnDepsParameters}

            for artifactId in ${toString manualMvnArtifacts}
            do
              echo "downloading manual $artifactId"
              mvn $MAVEN_EXTRA_ARGS dependency:get -Dartifact="$artifactId" -Dmaven.repo.local=$out/.m2
            done

            for artifactId in ${toString manualMvnSources}
            do
              group=$(echo $artifactId | cut -d':' -f1)
              artifact=$(echo $artifactId | cut -d':' -f2)
              echo "downloading manual sources $artifactId"
              mvn $MAVEN_EXTRA_ARGS dependency:sources -DincludeGroupIds="$group" -DincludeArtifactIds="$artifact" -Dmaven.repo.local=$out/.m2
            done
          ''
          + lib.optionalString (!buildOffline) ''
            mvn $MAVEN_EXTRA_ARGS package -Dmaven.repo.local=$out/.m2 ${mvnSkipTests} ${mvnParameters}
          ''
          + "";

          # keep only *.{pom,jar,sha1,nbm} and delete all ephemeral files with lastModified timestamps inside
          installPhase = ''

            find $out -type f \( \
              -name \*.lastUpdated \
              -o -name resolver-status.properties \
              -o -name _remote.repositories \) \
              -delete

          '';

          # don't do any fixup
          dontFixup = true;
          outputHashAlgo = if mvnHash != "" then null else "sha256";
          outputHashMode = "recursive";
          outputHash = mvnHash;
        }
        // (removeAttrs mvnFetchExtraArgs [ "env" ])
      );
    in
    stdenv.mkDerivation (
      finalAttrs:
      removeAttrs args [ "mvnFetchExtraArgs" ]
      // {
        inherit fetchedMavenDeps;

        doCheck = false;

        nativeBuildInputs = args.nativeBuildInputs or [ ] ++ [
          maven
        ];

        env = args.env or { } // {
          JAVA_HOME = mvnJdk;
        };

        buildPhase = ''

          mvnDeps=$(cp -dpR ${fetchedMavenDeps}/.m2 ./ && chmod +w -R .m2 && pwd)
          runHook afterDepsSetup
          mvnTestFlags=()
          if [[ -z "''${doCheck-}" ]]; then
            mvnTestFlags+=(-DskipTests)
          fi
          mvn package -o -nsu "-Dmaven.repo.local=$mvnDeps/.m2" "''${mvnTestFlags[@]}" ${mvnParameters}

        '';

        passthru = args.passthru or { } // {
          tests =
            lib.optionalAttrs (!stdenv.isCross && doCheck) {
              build = finalAttrs.finalPackage.overrideAttrs { doCheck = true; };
            }
            // args.passthru.tests or { };
        };

        meta = args.meta or { } // {
          platforms = args.meta.platforms or maven.meta.platforms;
        };
      }
    );
in
fnOrAttrs:
let
  finalPackage =
    if !lib.isFunction fnOrAttrs then
      buildMavenPackage fnOrAttrs
    else
      let
        finalAttrs = fnOrAttrs (finalAttrs // { inherit finalPackage; });
      in
      buildMavenPackage finalAttrs;
in
finalPackage
