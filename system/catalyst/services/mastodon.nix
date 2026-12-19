_:
{
  # The module generates its secrets on first activation.
  services.mastodon = {
    enable = true;
    localDomain = "mastodon.emmberkat.com";
    configureNginx = true;
    smtp.fromAddress = "noreply@mastodon.emmberkat.com";
    extraConfig.SINGLE_USER_MODE = "true";
    streamingProcesses = 15;
  };
}
