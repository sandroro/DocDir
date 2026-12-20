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
    hash = "sha256-3pjRj1tcxyVGblKyF469dbsA5aFcKYT228t/iNQSp7g=";
  };

  nativeBuildInputs = [
    yarnConfigHook
    yarnInstallHook
    nodejs
  ];
}
