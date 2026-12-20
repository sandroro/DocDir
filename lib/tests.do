#!/bin/sh
exec nix-instantiate --eval --strict --expr 'import ./tests.nix { }'
