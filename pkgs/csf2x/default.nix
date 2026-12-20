{ stdenvNoCC
, fetchYarnDeps
, yarnConfigHook
, yarnInstallHook
, nodejs
}:
stdenvNoCC.mkDerivation {
  pname = "csf2x";
  version = "1.0.0";
  src = ./.;

  yarnOfflineCache = fetchYarnDeps {
    yarnLock = ./yarn.lock;
    hash = "sha256-77e2kDmASo9mcVQyLvb8Xefo5TIrWXTWcFxw9DJnkXM=";
  };

  nativeBuildInputs = [
    yarnConfigHook
    yarnInstallHook
    nodejs
  ];
}
