# Sota Connect for NixOS

Independent packaging of the official Sota Connect Linux ARM64 release.
The desktop client and optional system helper are separate from VPN
accounts, subscriptions, routing policy and workstation configuration.

```sh
nix flake check --no-update-lock-file
nix build --no-update-lock-file --no-link --print-out-paths
# Launch the GUI only when ready:
nix run .
```

The build fetches the hash-pinned upstream v1.9.8 ARM64 Debian package
from GitHub. It extracts files without executing maintainer scripts and
checks desktop integration, dynamic dependencies and 16 KiB ELF alignment.
It does not start the client or test VPN connectivity. The upstream binary
is unfree. Review its terms before redistributing any built outputs.

The desktop command is `sotavpn`. Installing the package alone does not
install a service, change groups or start a tunnel. Connections require
`kittend`. Keep credentials and session state in the client's private
runtime storage, not in flake inputs, derivations or command arguments.

## Optional NixOS helper

Import `sota-connect.nixosModules.default` and explicitly allow the unfree
`sota-connect` package in the host package set. The module is off by default.
Enable the helper and grant access only to trusted users. For example:

```nix
services.sota-connect = {
  enable = true;
  autoStart = true;
  users = [ "alice" ];
};
```

`autoStart` starts the helper at boot and can start it during activation.
It does not launch the GUI or configure VPN auto-connect. Omit `autoStart`
for manual startup with `sudo systemctl start sota-connect.service`.
Install the GUI separately in the user profile. Log out of the desktop and
back in after activation so the client inherits the new group membership.

The helper runs as root. The upstream capability set allows TUN, routes,
network sockets, DNS and state directory management. Per-application routing
also requires inspecting other processes (`SYS_PTRACE`, `DAC_READ_SEARCH`).
The group can control the tunnel and access sensitive configuration. Do not
enable this for untrusted users. The module does not add firewall rules,
provision credentials or select a DNS or routing policy.

Plan for loss of connectivity before starting `sota-connect.service`. Avoid
competing tunnels. To retire it, disconnect first, stop the unit, remove the
module settings and rebuild. State under `/var/lib/sota-connect` is not erased.
