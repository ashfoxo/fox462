# etebase-server 0.15.1, vendored from nixpkgs PR #602424 (tests dropped).
# nixpkgs ships 0.14.2, which the current Android app (2.8.0) fails against
# with HTTP 422 on sync and delete.
# shortcut: delete this file and the patch, and use pkgs.etebase-server, once nixpkgs ships 0.15.1
{
  lib,
  fetchFromGitHub,
  python3,
}:

let
  # exactly upstream pyproject.toml's list (v0.15.1), checked 2026-12-16
  deps = with python3.pkgs;
    [
      aiofiles
      django          # 5.2.20 in 26.11; upstream wants >=5.2,<6.0
      fastapi
      msgpack
      pydantic
      pynacl
      redis
      typing-extensions
      uvicorn
    ]
    ++ uvicorn.optional-dependencies.standard;
in
python3.pkgs.buildPythonApplication (finalAttrs: {
  pname = "etebase-server";
  version = "0.15.1";
  format = "pyproject";

  src = fetchFromGitHub {
    owner = "etesync";
    repo = "server";
    tag = "v${finalAttrs.version}";
    hash = "sha256-D6x9nYAdr0l3I+sBhuxO3CvG3zW+9x1AQ10iIK62oPk=";
  };

  # config secret_file default: None instead of a hardcoded path
  patches = [ ./etebase-server-secret.patch ];

  nativeBuildInputs = with python3.pkgs; [ setuptools ];

  propagatedBuildInputs = deps;

  postInstall = ''
    install -Dm755 manage.py $out/bin/etebase-server
    # so the CLI (createsuperuser) works from a shell, not just the service
    wrapProgram $out/bin/etebase-server --prefix PYTHONPATH : "$PYTHONPATH"
  '';

  doCheck = false;

  # the NixOS module builds the service PYTHONPATH from this
  passthru = {
    python = python3;
    pythonPath = python3.pkgs.makePythonPath deps;
  };

  meta = {
    homepage = "https://github.com/etesync/server";
    description = "Etebase (EteSync 2.0) server so you can run your own";
    mainProgram = "etebase-server";
    license = lib.licenses.agpl3Only;
  };
})
