{ stdenvNoCC
, fetchYarnDeps
, yarnConfigHook
, yarnInstallHook
, nodejs
}:
stdenvNoCC.mkDerivation {
  pname = "json2ics";
  version = "0.0.1";
  src = ./.;

  yarnOfflineCache = fetchYarnDeps {
    yarnLock = ./yarn.lock;
    hash = "sha256-ODWdGDdmpHUhlmmjrRnyo6Zm/CmCKyztP5qqj725mg4=";
  };

  nativeBuildInputs = [
    yarnConfigHook
    yarnInstallHook
    nodejs
  ];
}
