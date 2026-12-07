{
  lib,
  stdenv,
  buildPythonPackage,
  fetchFromGitHub,
  replaceVars,
  isPy310,
  pythonOlder,

  # build-system
  cython,
  pkgconfig ? null,
  setuptools,

  # native dependencies
  llhttp,
  pkg-config,

  # dependencies
  aiohappyeyeballs ? null,
  aiosignal ? null,
  async-timeout ? null,
  attrs,
  backports-zstd ? null,
  frozenlist ? null,
  multidict,
  propcache ? null,
  typing-extensions,
  yarl ? null,

  # optional dependencies
  aiodns ? null,
  brotlicffi,

  # tests
  blockbuster ? null,
  freezegun ? null,
  gunicorn ? null,
  isa-l ? null,
  isal ? null,
  proxy-py ? null,
  pytest-codspeed ? null,
  pytest-cov-stub ? null,
  pytest-mock ? null,
  pytest-timeout,
  pytest-xdist ? null,
  pytestCheckHook ? null,
  re-assert ? null,
  trustme ? null,
  zlib-ng ? null,
}:

buildPythonPackage (finalAttrs: {
  pname = "aiohttp";
  version = "3.14.5";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "aio-libs";
    repo = "aiohttp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-gSxqab8AYJ6PsMP1PYWUxQ8TJ9KtEehoekLD8ziBt+g=";
  };

  postPatch = ''
    rm -r vendor
    patchShebangs tools
    touch .git  # tools/gen.py uses .git to find the project root

    # don't install Cython using pip
    substituteInPlace Makefile \
      --replace-fail "cythonize: .install-cython" "cythonize:"

    # the warning filter imports coverage, which pytest-cov-stub does not provide
    substituteInPlace pytest.ini \
      --replace-fail "ignore:Couldn't import C tracer:coverage.exceptions.CoverageWarning" ""
  '';

  build-system = [
    cython
    pkgconfig
    setuptools
  ];

  nativeBuildInputs = [
    pkg-config # used by pkgconfig to locate llhttp
    multidict # tools/gen.py imports multidict at build time
  ];

  preBuild = ''
    make cythonize
  '';

  buildInputs = [
    llhttp
  ];

  env.AIOHTTP_USE_SYSTEM_DEPS = true;

  dependencies =
    lib.filter (x: x != null) [
      aiohappyeyeballs
      aiosignal
      attrs
      frozenlist
      multidict
      propcache
      yarl
    ]
    ++ lib.optionals (pythonOlder "3.11") [
      async-timeout
    ]
    ++ lib.optionals (pythonOlder "3.13") [
      typing-extensions
    ]
    ++ finalAttrs.optional-dependencies.speedups;

  optional-dependencies.speedups = lib.filter (x: x != null) [
    aiodns
    backports-zstd
    # the Brotli Python bindings are not packaged (`brotli` is the C library);
    # aiohttp tries brotlicffi first anyway
    brotlicffi
  ];

  nativeCheckInputs = [
    blockbuster
    freezegun
    gunicorn
    # broken on aarch64-darwin
    (if lib.meta.availableOn stdenv.hostPlatform isa-l then isal else null)
    proxy-py
    pytest-codspeed
    pytest-cov-stub
    pytest-mock
    pytest-timeout
    pytest-xdist
    pytestCheckHook
    re-assert
    trustme
    zlib-ng
  ];

  disabledTests = [
    # Disable tests that require network access
    "test_client_session_timeout_zero"
    "test_mark_formdata_as_processed"
    "test_requote_redirect_url_default"
    "test_tcp_connector_ssl_shutdown_timeout_nonzero_passed"
    "test_tcp_connector_ssl_shutdown_timeout_zero_not_passed"
    "test_invalid_idna"
    # don't run benchmarks
    "test_import_time"
    # racy
    "test_uvloop_secure_https_proxy"
    # Cannot connect to host example.com:443 ssl:default [Could not contact DNS servers]
    "test_tcp_connector_ssl_shutdown_timeout_passed_to_create_connection"
  ]
  # imports aiohttp.worker, which needs gunicorn
  ++ lib.optionals (gunicorn == null) [ "test_no_warnings and worker" ]
  # these tests fail with python310 but succeeds with 11+
  ++ lib.optionals isPy310 [
    "test_https_proxy_unsupported_tls_in_tls"
    "test_tcp_connector_raise_connector_ssl_error"
  ]
  ++ lib.optionals stdenv.hostPlatform.is32bit [ "test_cookiejar" ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [
    "test_addresses" # https://github.com/aio-libs/aiohttp/issues/3572, remove >= v4.0.0
    "test_close"
  ];

  disabledTestPaths = [
    # pytest-codspeed is not packaged
    "tests/test_benchmarks_*.py"
    # needs docker (python-on-whales) and the autobahn test suite
    "tests/autobahn"
  ]
  # test modules importing test dependencies that are not packaged yet
  ++ lib.optionals (proxy-py == null) [ "tests/test_proxy_functional.py" ]
  ++ lib.optionals (freezegun == null) [ "tests/test_cookiejar.py" ];

  testPaths = [
    "tests"
    "pytest.ini"
    # test_static_file_directory_traversal_attack serves this file
    "README.rst"
  ];

  __darwinAllowLocalNetworking = true;

  preCheck = ''
    touch tests/data.unknown_mime_type # has to be modified after 1 Jan 1990

    export HOME=$(mktemp -d)
  ''
  + lib.optionalString stdenv.hostPlatform.isDarwin ''
    # Work around "OSError: AF_UNIX path too long"
    export TMPDIR="/tmp"
  '';

  pythonImportsCheck = [ "aiohttp" ];

  meta = {
    changelog = "https://docs.aiohttp.org/en/${finalAttrs.src.tag}/changes.html";
    description = "Asynchronous HTTP Client/Server for Python and asyncio";
    license = lib.licenses.asl20;
    homepage = "https://github.com/aio-libs/aiohttp";
    platforms = lib.platforms.unix;
  };
})
