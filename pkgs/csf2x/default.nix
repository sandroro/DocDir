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
    hash = "sha256-es4DAJW+HgP1EdNebdWyFqtYbUDNqAfkyLT8yKXWra0=";
  };

  nativeBuildInputs = [
    yarnConfigHook
    yarnInstallHook
    nodejs
  ];
}
