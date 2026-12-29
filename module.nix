{ config, lib, pkgs, ... }:

let
  cfg = config.services.sota-connect;
in
{
  options.services.sota-connect = {
    enable = lib.mkEnableOption "the privileged Sota Connect VPN helper";
    autoStart = lib.mkEnableOption "starting the helper at boot (not VPN auto-connect)";
    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ./package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ./package.nix { }";
      description = "Sota Connect package containing kittend.";
    };
    users = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Trusted users allowed to control the VPN and read its tunnel configuration.";
    };
  };

  config = lib.mkIf cfg.enable {
    users.groups.sota-connect.members = cfg.users;
    systemd.services.sota-connect = {
      description = "Sota Connect VPN helper";
      wantedBy = lib.optional cfg.autoStart "multi-user.target";
      after = [ "network.target" ];
      serviceConfig = {
        ExecStart = "${cfg.package}/libexec/sota-connect/kittend"
          + " --state-dir /var/lib/sota-connect"
          + " --endpoint /run/sota-connect/kittend.sock --socket-group sota-connect";
        Group = "sota-connect";
        RuntimeDirectory = "sota-connect";
        RuntimeDirectoryMode = "0750";
        StateDirectory = "sota-connect";
        StateDirectoryMode = "0710";
        Restart = "on-failure";
        RestartSec = 5;
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        RestrictAddressFamilies = [ "AF_UNIX" "AF_INET" "AF_INET6" "AF_NETLINK" ];
        # Upstream needs the last two capabilities for per-app split routing.
        CapabilityBoundingSet = [
          "CAP_NET_ADMIN" "CAP_NET_RAW" "CAP_NET_BIND_SERVICE"
          "CAP_CHOWN" "CAP_FOWNER" "CAP_SYS_PTRACE" "CAP_DAC_READ_SEARCH"
        ];
        SystemCallFilter = [ "~open_by_handle_at name_to_handle_at" ];
        SyslogIdentifier = "kittend";
      };
    };
  };
}
