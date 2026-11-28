# The blog: built on push by a Forgejo runner, served by Caddy.
{ config, pkgs, srv, ... }:
let
  domain = config.fox.server.domain;
  inherit (srv) notify plainLog secHeaders;
  # The blog runner's UUID. Not secret: it only names the runner. It is the
  # "uuid" field of the runner's .runner file on fox-red.
  runnerUuid = "f46eff90-8e11-4c5a-aa01-92adec0a4bc8";
in
{
  # forgejo-runner-token: the blog runner's own token, just the token with no
  # TOKEN= prefix: the "token" field of its .runner file. Since 26.11 the
  # runner doesn't register itself; its UUID and token are set up front.
  fox.server.secretNames = [ "forgejo-runner-token" ];
  assertions = [ {
    assertion = runnerUuid != "REPLACE-WITH-UUID";
    message = "blog.nix: set runnerUuid to the uuid in fox-red's old runner .runner file.";
  } ];

  # setgid: everything the runner creates stays in the blog group.
  systemd.tmpfiles.rules = [
    "d /var/lib/blog 2775 root blog -"
    "d /var/lib/blog/releases 2775 root blog -"
  ];

  # The blog: plain files from the latest build (see the runner above).
  # current is a symlink each build switches in one step, so a visitor
  # never sees half a site.
  services.caddy.virtualHosts."${domain}".extraConfig = ''
    ${secHeaders}
    ${plainLog domain}

    root * /var/lib/blog/current
    encode zstd gzip

    # Ghost's old addresses, so existing links and feed readers follow.
    # Post and tag addresses are unchanged.
    redir /rss /rss.xml permanent
    redir /rss/ /rss.xml permanent
    @ghostImage path_regexp ghostImage ^/content/images/(?:size/[^/]+/)?(?:format/[^/]+/)?(.+)$
    redir @ghostImage /images/{re.ghostImage.1} permanent

    file_server

    handle_errors 404 {
      root * /var/lib/blog/current
      rewrite * /404.html
      file_server
    }
  '';

  # The blog (an Astro site in its own repo on this Forgejo) is built by this
  # runner on every push to main, and published to /var/lib/blog:
  #   releases/<commit>/   one finished build per commit, newest 5 kept
  #   current -> releases/<commit>/   switched atomically; Caddy serves it
  #
  # "native:host" runs jobs directly on the server, not in a container, as a
  # throwaway systemd user with a read-only view of the system. The only
  # thing it may write is /var/lib/blog, through the blog group.
  users.groups.blog = { };

  services.forgejo-runner.instances.blog = {
    enable = true;
    settings.server.connections.default = {
      url = "https://git.${domain}";
      uuid = runnerUuid;
    };
    secrets.server.connections.default.token_url = "/run/secrets/forgejo-runner-token";
    settings.runner.labels = [ "native:host" ];
    # What a job can run. Node matches the blog's own dev shell.
    hostPackages = with pkgs; [
      bash coreutils findutils gnugrep gnused gnutar gzip git nodejs_24
    ];
    settings.runner.capacity = 1;
    # Jobs run in /var/lib/blog/work. The runner's own state directory is
    # mounted noexec by systemd (DynamicUser), so npm's build tools
    # (esbuild) cannot run there.
    settings.host.workdir_parent = "/var/lib/blog/work";
  };

  # A build runs the blog's whole npm dependency tree here, so the runner is
  # fenced off from what it doesn't need:
  #   - /mnt: the Storage Box, Matrix media included, is world-readable.
  #   - Loopback and NetBird addresses: the Syncthing API, the bridges and
  #     arr apps on localhost, and every private site (Caddy lets 127.0.0.0/8
  #     and 100.64.0.0/10 in, and this host's own NetBird IP is local).
  # git.arlofox.net and npm resolve to public addresses, so builds still work.
  systemd.services.forgejo-runner-blog.serviceConfig = {
    SupplementaryGroups = [ "blog" ];
    ReadWritePaths = [ "/var/lib/blog" ];
    InaccessiblePaths = [ "-/mnt" ];
    IPAddressDeny = [ "127.0.0.0/8" "::1/128" "100.64.0.0/10" ];
    UMask = "0002";
  };

  # A failed build writes /var/lib/blog/build-failed (commit and log link).
  # The runner cannot read the ntfy token, so root sends the alert instead.
  systemd.paths.blog-build-failed = {
    wantedBy = [ "multi-user.target" ];
    pathConfig.PathModified = "/var/lib/blog/build-failed";
  };
  systemd.services.blog-build-failed = {
    description = "Push an ntfy alert when a blog build fails";
    serviceConfig.Type = "oneshot";
    script = ''
      [ -s /var/lib/blog/build-failed ] || exit 0
      ${notify} "${config.networking.hostName}: blog build FAILED" \
        "The live site is unchanged. $(cat /var/lib/blog/build-failed)" \
        high
    '';
  };
}
