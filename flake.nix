{
  description = "Minimal macOS GitHub Actions Nix worker with key-only sshd for stigi-darwin + pi";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      systems = [ "aarch64-darwin" "x86_64-darwin" "x86_64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f (import nixpkgs { inherit system; }));
    in {
      packages = forAllSystems (pkgs:
        let
          startSshd = pkgs.writeShellApplication {
            name = "start-sshd";
            runtimeInputs = [ pkgs.openssh pkgs.curl pkgs.coreutils ];
            text = ''
              GH_USER="''${1:-vic}"
              PORT="''${2:-2222}"
              LISTEN_ADDR="''${3:-127.0.0.1}"
              STATE_DIR="''${SSHD_STATE_DIR:-/tmp/gha-sshd}"
              mkdir -p "$STATE_DIR"
              chmod 700 "$STATE_DIR"

              AUTH_KEYS="$STATE_DIR/authorized_keys"
              curl -fsSL "https://github.com/''${GH_USER}.keys" > "$AUTH_KEYS"
              if [ ! -s "$AUTH_KEYS" ]; then
                echo "ERROR: no SSH keys found at https://github.com/''${GH_USER}.keys" >&2
                exit 1
              fi
              chmod 600 "$AUTH_KEYS"

              HOST_KEY="$STATE_DIR/ssh_host_ed25519_key"
              [ -f "$HOST_KEY" ] || ssh-keygen -q -t ed25519 -N "" -f "$HOST_KEY"

              SSHD_USER="$(id -un)"
              CFG="$STATE_DIR/sshd_config"
              cat > "$CFG" <<EOF
              Port ''${PORT}
              ListenAddress ''${LISTEN_ADDR}
              HostKey ''${HOST_KEY}
              PidFile ''${STATE_DIR}/sshd.pid
              AuthorizedKeysFile ''${AUTH_KEYS}
              PubkeyAuthentication yes
              PasswordAuthentication no
              KbdInteractiveAuthentication no
              ChallengeResponseAuthentication no
              UsePAM no
              PermitRootLogin no
              AllowUsers ''${SSHD_USER}
              AllowTcpForwarding yes
              GatewayPorts no
              X11Forwarding no
              PrintMotd no
              StrictModes no
              EOF

              echo "SSHD_READY user=''${SSHD_USER} listen=''${LISTEN_ADDR}:''${PORT} keys=''${AUTH_KEYS} ($(wc -l < "$AUTH_KEYS") key(s))"
              exec "$(command -v sshd)" -D -e -f "$CFG"
            '';
          };
        in {
          default = startSshd;
          start-sshd = startSshd;
        });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [
            self.packages.${pkgs.stdenv.hostPlatform.system}.start-sshd
            pkgs.openssh
            pkgs.bore-cli
            pkgs.curl
            pkgs.jq
            pkgs.just
            pkgs.git
            pkgs.jujutsu
            pkgs.ripgrep
            pkgs.llvmPackages.clang
            pkgs.llvmPackages.llvm
          ];
        };
      });
    };
}
